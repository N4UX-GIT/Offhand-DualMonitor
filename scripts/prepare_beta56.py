"""Prepare the paired Beta 56 and portable Beta 11 prereleases without publishing."""

import hashlib
import io
import zipfile

from reviewed_addon import CHECKSUMS, EXE, ReviewedAddon, ReviewedRelease, git

release = ReviewedAddon(
    beta=56,
    source="a24ed5fa429c0a263621f045de59c34702f0b655",
    addon="0bd382bc626c2d6ca95a73f17e73602cc4690d0d6aef3397fece0fba8c62b0c9",
    complete="277be2ea9f5f2c8a3feafd6ea74b517dacfae743416e5578c95c71a1f5f70b49",
    companion="2.1.9-beta.11",
    executable="0603d9d58b0e31a698e47c1b85f450a025824c6c038fd087039ff793df5f28aa",
    file_count=305,
)


class Portable(ReviewedRelease):
    source = release.source
    tag = f"v{release.companion}"
    archive = f"Offhand-Companion-{tag}.zip"
    hashes = {archive: "67f65b0fdefff86a7aec3a1589dee36b9fe23e898bad71109bb05c36ad136eb1"}
    document = "docs/COMPANION-BETA11-NOTES.md"

    def check_source(self, require_tag=False):
        release.check_source()
        self.check_tag(require_tag)
        if git("diff", "--name-only", self.source, "HEAD", "--", self.document):
            raise ValueError("Portable notes changed since review")

    def notes(self):
        body = git("show", f"{self.source}:{self.document}").decode("utf-8-sig").strip()
        if body.count(f"<!-- offhand-companion-version: {release.companion} -->") != 1:
            raise ValueError("Check the portable release version marker")
        return body + "\n"

    def metadata(self):
        # The second checksum is for the executable extracted from the ZIP.
        sums = f"{self.hashes[self.archive]}  {self.archive}\n{release.executable}  {EXE}\n"
        return {CHECKSUMS: sums.encode()}

    def verify_payload(self, data):
        content = data[self.archive]
        if hashlib.sha256(content).hexdigest() != self.hashes[self.archive]:
            raise ValueError("Unexpected portable archive bytes")
        with zipfile.ZipFile(io.BytesIO(content)) as portable:
            if sorted(portable.namelist()) != sorted(["LICENSE", EXE, "README.txt"]):
                raise ValueError("Unexpected portable contents")
            if hashlib.sha256(portable.read(EXE)).hexdigest() != release.executable:
                raise ValueError("Different embedded Companion")

    def prepare(self, source):
        payload = {self.archive: (source / self.archive).read_bytes()}
        self.verify_payload(payload)
        return {**payload, **self.metadata()}, self.notes()


portable = Portable()

if __name__ == "__main__":
    release.main(paired=portable)
