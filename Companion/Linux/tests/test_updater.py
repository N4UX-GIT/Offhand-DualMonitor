"""The one-click updater: finding the newest release, how this copy was installed, verified downloads, and the
install itself (system packages through pkexec, the per-user install by its install.sh)."""
import hashlib
import io
import json
import os
import tarfile
import tempfile
import unittest
from unittest.mock import patch

from offhand_companion import __version__, updater


def release(tag, files):
    """A fake release whose assets serve the given bytes, with a matching SHA256SUMS.txt."""
    files = {**dict.fromkeys(updater.ASSETS.values(), b"unused"), **files}
    sums = "".join("%s  %s\n" % (hashlib.sha256(data).hexdigest(), name) for name, data in files.items())
    files = dict(files, **{"SHA256SUMS.txt": sums.encode()})
    rel = {"tag_name": tag, "assets": [{"name": n, "browser_download_url": "https://dl.test/" + n} for n in files]}
    return rel, files


def serve(releases, files):
    def urlopen(req, *a, **kw):
        url = req.full_url
        if url.startswith("https://api.github.com/"):
            return io.BytesIO(json.dumps(releases).encode())
        return io.BytesIO(files[url.rsplit("/", 1)[1]])
    return patch.object(updater.urllib.request, "urlopen", side_effect=urlopen)


class Versions(unittest.TestCase):
    def test_only_a_newer_version_is_an_update(self):
        with serve([release("linux-companion-v" + __version__, {})[0]], {}):
            self.assertIsNone(updater.available())
            self.assertIn("Up to date", updater.check_message())
        official = release("linux-companion-v99.0.0", {})[0]
        with serve([release("linux-companion-v0.0.1", {})[0], official], {}):
            self.assertEqual(updater.available()[0], "linux-companion-v99.0.0")

    def test_shared_repository_excludes_unrelated_or_incomplete_releases(self):
        others = [release(tag, {})[0] for tag in ("v99.0.0", "linux-probe-v99.0.0", "notes",
                                                  "linux-companion-99.0.0", "linux-companion-vbad")]
        linux = release("linux-companion-v99.0.0", {})[0]
        others.extend([dict(linux, draft=True), dict(linux, prerelease=True),
                       dict(linux, assets=linux["assets"][:-1]), dict(linux, assets=linux["assets"][1:])])
        with serve(others, {}):
            self.assertIsNone(updater.available())
        with serve(others + [release("linux-companion-v88.0.0", {})[0]], {}):
            self.assertEqual(updater.available()[0], "linux-companion-v88.0.0")

    def test_offline_says_where_to_download(self):
        with patch.object(updater.urllib.request, "urlopen", side_effect=OSError("offline")):
            with self.assertRaisesRegex(updater.UpdateError, "blob/main/Companion/Linux.md"):
                updater.available()


class InstallKind(unittest.TestCase):
    def test_source_checkout_is_not_updated(self):
        self.assertIsNone(updater.install_kind(os.path.dirname(os.path.dirname(updater.__file__))))

    def test_per_user_install(self):
        with tempfile.TemporaryDirectory() as data, patch.dict(os.environ, {"XDG_DATA_HOME": data}):
            os.makedirs(os.path.join(data, "offhand-companion"))
            self.assertEqual(updater.install_kind(os.path.join(data, "offhand-companion")), "user")

    def test_system_package_owner(self):
        class R:
            def __init__(self, code, out=""):
                self.returncode, self.stdout = code, out
        cases = {"deb": {"dpkg-query": R(0, "install ok installed")},
                 "arch": {"dpkg-query": R(1), "pacman": R(0)},
                 "fedora": {"rpm": R(0)}}
        for kind, answers in cases.items():
            with patch.object(updater.shutil, "which", side_effect=lambda c: c in answers), \
                    patch.object(updater, "_quiet", side_effect=lambda cmd: answers.get(cmd[0], R(1))), \
                    patch.object(updater, "_os_release", return_value=" fedora"), \
                    patch.object(updater.os.path, "realpath", side_effect=lambda p: p):
                self.assertEqual(updater.install_kind(updater.SYSTEM_APP), kind)
        with patch.object(updater.shutil, "which", side_effect=lambda c: c == "rpm"), \
                patch.object(updater, "_quiet", return_value=R(0)), \
                patch.object(updater, "_os_release", return_value=" opensuse-tumbleweed suse opensuse"), \
                patch.object(updater.os.path, "realpath", side_effect=lambda p: p):
            self.assertEqual(updater.install_kind(updater.SYSTEM_APP), "opensuse")

    def test_system_installs_ask_for_the_password(self):
        for kind in ("deb", "fedora", "opensuse", "arch"):
            cmd = updater.install_command(kind, "/tmp/x")
            self.assertEqual(cmd[0], "pkexec")
            self.assertEqual(cmd[-1], "/tmp/x")
        self.assertIn("--allow-unsigned-rpm", updater.install_command("opensuse", "/tmp/x"))


class Install(unittest.TestCase):
    def test_up_to_date_installs_nothing(self):
        with serve([release("linux-companion-v" + __version__, {})[0]], {}), patch.object(updater.subprocess, "run") as run:
            self.assertIsNone(updater.install_update(lambda m: None, kind="deb"))
            run.assert_not_called()

    def test_checksum_mismatch_installs_nothing(self):
        rel, files = release("linux-companion-v99.0.0", {"offhand-companion_all.deb": b"real"})
        files["offhand-companion_all.deb"] = b"tampered"
        with serve([rel], files), patch.object(updater.shutil, "which", return_value="/usr/bin/pkexec"), \
                patch.object(updater.subprocess, "run") as run:
            with self.assertRaisesRegex(updater.UpdateError, "checksum"):
                updater.install_update(lambda m: None, kind="deb")
            run.assert_not_called()

    def test_only_https_downloads(self):
        for which in ("offhand-companion_all.deb", "SHA256SUMS.txt"):
            rel, files = release("linux-companion-v99.0.0", {"offhand-companion_all.deb": b"real"})
            next(a for a in rel["assets"] if a["name"] == which)["browser_download_url"] = "file:///etc/passwd"
            with serve([rel], files), patch.object(updater.shutil, "which", return_value="/usr/bin/pkexec"), \
                    patch.object(updater.subprocess, "run") as run:
                with self.assertRaisesRegex(updater.UpdateError, "https"):
                    updater.install_update(lambda m: None, kind="deb")
                run.assert_not_called()

    def test_system_package_installed_through_pkexec(self):
        rel, files = release("linux-companion-v99.0.0", {"offhand-companion_all.deb": b"deb bytes"})
        seen = {}
        class Done:
            returncode, stdout, stderr = 0, "", ""
        def run(cmd, **kw):
            seen["cmd"] = cmd
            with open(cmd[-1], "rb") as f:
                seen["data"] = f.read()
            return Done()
        with serve([rel], files), patch.object(updater.shutil, "which", return_value="/usr/bin/pkexec"), \
                patch.object(updater.subprocess, "run", side_effect=run):
            self.assertEqual(updater.install_update(lambda m: None, kind="deb"), updater.SYSTEM_LAUNCHER)
        self.assertEqual(seen["cmd"][:4], ["pkexec", "apt-get", "install", "-y"])
        self.assertEqual(seen["data"], b"deb bytes")
        self.assertFalse(os.path.exists(seen["cmd"][-1]))          # the download was cleaned up

    def test_closed_password_prompt_changes_nothing(self):
        rel, files = release("linux-companion-v99.0.0", {"offhand-companion-fedora.noarch.rpm": b"rpm"})
        class Cancelled:
            returncode, stdout, stderr = 126, "", ""
        with serve([rel], files), patch.object(updater.shutil, "which", return_value="/usr/bin/pkexec"), \
                patch.object(updater.subprocess, "run", return_value=Cancelled()):
            with self.assertRaisesRegex(updater.UpdateError, "cancelled"):
                updater.install_update(lambda m: None, kind="fedora")

    def test_per_user_update_runs_its_install_script(self):
        with tempfile.TemporaryDirectory() as tmp:
            marker = os.path.join(tmp, "installed")
            buf = io.BytesIO()
            with tarfile.open(fileobj=buf, mode="w:gz") as tar:
                script = ("echo ok > '%s'\n" % marker).encode()
                info = tarfile.TarInfo("offhand-companion-99.0.0/install.sh")
                info.size = len(script)
                tar.addfile(info, io.BytesIO(script))
            rel, files = release("linux-companion-v99.0.0", {"offhand-companion-per-user.tar.gz": buf.getvalue()})
            with serve([rel], files):
                result = updater.install_update(lambda m: None, kind="user")
            self.assertTrue(os.path.exists(marker))
            self.assertEqual(result, os.path.expanduser("~/.local/bin/offhand-companion"))

    def test_unpackaged_copy_points_to_the_download(self):
        with serve([release("linux-companion-v99.0.0", {})[0]], {}), patch.object(updater, "install_kind", return_value=None):
            with self.assertRaisesRegex(updater.UpdateError, "releases/tag/linux-companion-v99.0.0"):
                updater.install_update(lambda m: None)


if __name__ == "__main__":
    unittest.main()


class Addon(unittest.TestCase):
    class Status:
        def __init__(self, version, release, installed=True):
            self.version, self.release, self.installed = version, release, installed

    def test_installed_version_from_the_toc(self):
        self.assertEqual(updater.installed_addon_version(self.Status("2.1.5", "beta.42")), "2.1.5-beta.42")
        self.assertEqual(updater.installed_addon_version(self.Status("2.1.5", None)), "2.1.5")
        self.assertIsNone(updater.installed_addon_version(self.Status("2.1.5", "beta.42", installed=False)))
        self.assertIsNone(updater.installed_addon_version(None))

    def test_only_addon_zips_count(self):
        def rel(tag, assets, pre=True, draft=False):
            return {"tag_name": tag, "prerelease": pre, "draft": draft, "html_url": "https://page/" + tag,
                    "assets": [{"name": a} for a in assets]}
        releases = [
            rel("v2.1.9-beta.4", ["OffhandCompanion-v2.1.9-beta.4.zip"]),            # Companion only: ignored
            rel("v2.1.5-beta.42", ["Offhand-v2.1.5-beta.42.zip", "Offhand-Complete-v2.1.5-beta.42.zip"]),
            rel("v2.1.5-beta.43", ["Offhand-v2.1.5-beta.43.zip"], draft=True),        # draft: ignored
        ]
        status = self.Status("2.1.5", "beta.42")
        with serve(releases, {}):
            self.assertIsNone(updater.addon_update(status))
            releases.append(rel("v2.1.5-beta.44", ["Offhand-v2.1.5-beta.44.zip"]))
            self.assertEqual(updater.addon_update(status), ("2.1.5-beta.44", "https://page/v2.1.5-beta.44"))
            # a stable install isn't offered betas
            self.assertIsNone(updater.addon_update(self.Status("2.1.5", None)))

    def test_scan_is_quiet_offline(self):
        with patch.object(updater.urllib.request, "urlopen", side_effect=OSError("offline")):
            self.assertEqual(updater.scan(self.Status("2.1.5", "beta.42")), {"companion": None, "addon": None})


class AddonInstall(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = self.tmp.name
        self.wow = os.path.join(root, "wow")
        self.target = os.path.join(self.wow, "Interface", "AddOns", "Offhand")
        os.makedirs(os.path.join(self.target, "Core"))
        with open(os.path.join(self.target, "Offhand.toc"), "w") as f:
            f.write("## Version: 2.1.5\n")
        with open(os.path.join(self.target, "Core", "CompanionTopology.lua"), "w") as f:
            f.write("OffhandCompanionTopology = {mine}\n")
        self.backups = os.path.join(root, "backups")
        self.status = Addon.Status("2.1.5", "beta.42")

    def tearDown(self):
        self.tmp.cleanup()

    def release(self, zip_entries):
        buf = io.BytesIO()
        with __import__("zipfile").ZipFile(buf, "w") as z:
            for name, data in zip_entries.items():
                z.writestr(name, data)
        data = buf.getvalue()
        name = "Offhand-v2.1.5-beta.43.zip"
        sums = ("%s  %s\n" % (hashlib.sha256(data).hexdigest().upper(), name)).encode()
        files = {name: data, "checksums-sha256.txt": sums}
        rel = {"tag_name": "v2.1.5-beta.43", "prerelease": True, "html_url": "https://page",
               "assets": [{"name": n, "browser_download_url": "https://dl.test/" + n} for n in files]}
        return rel, files

    def test_installs_verified_and_keeps_the_companion_files(self):
        rel, files = self.release({"Offhand/Offhand.toc": "## Version: 2.1.5\n## X-Offhand-Release: beta.43\n",
                                   "Offhand/Core/CompanionTopology.lua": "OffhandCompanionTopology = nil\n",
                                   "Offhand/Core/Init.lua": "-- new\n"})
        with serve([rel], files):
            self.assertEqual(updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[]),
                             "2.1.5-beta.43")
        with open(os.path.join(self.target, "Offhand.toc")) as f:
            self.assertIn("beta.43", f.read())
        self.assertTrue(os.path.isfile(os.path.join(self.target, "Core", "Init.lua")))
        with open(os.path.join(self.target, "Core", "CompanionTopology.lua")) as f:
            self.assertEqual(f.read(), "OffhandCompanionTopology = {mine}\n")      # the confirmed layout kept
        self.assertEqual(len(os.listdir(self.backups)), 1)                           # old addon saved outside WoW

    def test_keeps_the_two_newest_backups_whatever_their_versions(self):
        os.makedirs(self.backups)
        for name in ("Offhand-before-v2.1.9-20261101-120000", "Offhand-before-v2.1.10-20261201-120000"):
            os.makedirs(os.path.join(self.backups, name))
        rel, files = self.release({"Offhand/Offhand.toc": "## Version: 2.1.5\n## X-Offhand-Release: beta.43\n"})
        with serve([rel], files):
            updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[])
        kept = sorted(os.listdir(self.backups))
        self.assertEqual(len(kept), 2)
        self.assertIn("Offhand-before-v2.1.10-20261201-120000", kept)            # the newer one, not v2.1.9

    def test_not_while_wow_runs(self):
        rel, files = self.release({"Offhand/Offhand.toc": "x"})
        with serve([rel], files):
            with self.assertRaisesRegex(updater.UpdateError, "close WoW"):
                updater.install_addon(self.status, self.wow, self.backups, lambda m: None,
                                      cmdlines=["C:\\Program Files (x86)\\World of Warcraft\\_forever_\\Wow.exe -launch"])

    def test_without_a_checksums_file_github_s_own_digest_is_used(self):
        rel, files = self.release({"Offhand/Offhand.toc": "## Version: 2.1.5\n## X-Offhand-Release: beta.43\n"})
        zipname = "Offhand-v2.1.5-beta.43.zip"
        rel["assets"] = [a for a in rel["assets"] if a["name"] == zipname]
        del files["checksums-sha256.txt"]
        rel["assets"][0]["digest"] = "sha256:" + hashlib.sha256(files[zipname]).hexdigest()
        with serve([rel], files):
            self.assertEqual(updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[]),
                             "2.1.5-beta.43")
        # and a tampered file still fails against that digest
        files[zipname] += b"tampered"
        self.status = Addon.Status("2.1.5", "beta.42")
        with serve([rel], files):
            with self.assertRaisesRegex(updater.UpdateError, "checksum"):
                updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[])

    def test_no_checksum_anywhere_says_so_and_points_to_the_addon_page(self):
        rel, files = self.release({"Offhand/Offhand.toc": "x"})
        rel["assets"] = [a for a in rel["assets"] if a["name"] != "checksums-sha256.txt"]
        with serve([rel], files):
            with self.assertRaises(updater.UpdateError) as cm:
                updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[])
        msg = str(cm.exception)
        self.assertIn("no checksum", msg)
        self.assertIn("https://page", msg)
        self.assertNotIn(updater.LINUX_GUIDE, msg)

    def test_bad_checksum_or_odd_files_change_nothing(self):
        rel, files = self.release({"Offhand/Offhand.toc": "x"})
        files["Offhand-v2.1.5-beta.43.zip"] += b"tampered"
        with serve([rel], files):
            with self.assertRaisesRegex(updater.UpdateError, "checksum"):
                updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[])
        rel, files = self.release({"Offhand/Offhand.toc": "x", "../evil.lua": "x"})
        with serve([rel], files):
            with self.assertRaisesRegex(updater.UpdateError, "unexpected"):
                updater.install_addon(self.status, self.wow, self.backups, lambda m: None, cmdlines=[])
        with open(os.path.join(self.target, "Offhand.toc")) as f:
            self.assertNotIn("beta.43", f.read())
        self.assertFalse(os.path.exists(self.backups))

    def test_newest_already_installed(self):
        rel, files = self.release({"Offhand/Offhand.toc": "x"})
        with serve([rel], files):
            self.assertIsNone(updater.install_addon(Addon.Status("2.1.5", "beta.43"), self.wow, self.backups,
                                                    lambda m: None, cmdlines=[]))
