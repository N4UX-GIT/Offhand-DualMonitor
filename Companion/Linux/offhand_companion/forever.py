"""Build the Forever fallback from closed-game SavedVariables containing only Lua literals."""
import hashlib
from pathlib import Path
import re

from . import topology, window

LIMIT = 16 * 1024 * 1024
TOKEN = re.compile(r"""(?:\s+|--[^\r\n]*|"(?:[^"\\\r\n]|\\[\s\S])*"|'(?:[^'\\\r\n]|\\[\s\S])*'|-?(?:0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)|[A-Za-z_][A-Za-z_0-9]*|[][{}=,;])""")


def literal_table(text, name):
    """Accept a single assignment to a literal table. Never execute source or evaluate expressions."""
    clean = []
    def tokens():
        pos = 0
        while pos < len(text):
            m = TOKEN.match(text, pos)
            if not m:
                raise ValueError("Unsupported SavedVariables syntax")
            pos = m.end()
            t = m[0]
            if not t.isspace() and not t.startswith("--"):
                clean.append(t)
                yield t
        yield ""
    stream = tokens()
    token = next(stream)

    def take(want=None):
        nonlocal token
        if not token or (want is not None and token != want):
            raise ValueError("Incomplete SavedVariables table")
        old, token = token, next(stream)
        return old

    def scalar(t):
        return t in ("nil", "true", "false") or t[:1] in ('"', "'") or re.fullmatch(
            r"-?(?:0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)", t)

    def value(depth):
        if depth > 100:
            raise ValueError("SavedVariables nested too deeply")
        if token != "{":
            if not scalar(token):
                raise ValueError("Expected a literal SavedVariables value")
            take()
            return
        take("{")
        while token != "}":
            if token == "[":
                take("[")
                if not scalar(token) or token == "nil":
                    raise ValueError("Invalid SavedVariables key")
                take()
                take("]")
                take("=")
                value(depth+1)
            elif token and (token[0].isalpha() or token.startswith("_")) and not scalar(token):
                take()
                take("=")
                value(depth+1)
            else:
                value(depth+1)
            if token != "}":
                if token not in (",", ";"):
                    raise ValueError("Expected table separator")
                take()
        take("}")
    take(name)
    take("=")
    if token != "{":
        raise ValueError("Expected SavedVariables table")
    value(0)
    if token == ";":
        take()
    if token:
        raise ValueError("Unexpected content after SavedVariables")
    return " ".join(clean) + "\n"


def game_running():
    if window.wow_windows():
        return True
    if not Path("/proc/self/stat").exists():
        raise ValueError("Cannot verify that WoW is closed on this system.")
    for cmd in Path("/proc").glob("[0-9]*/cmdline"):
        try:
            argv = cmd.read_bytes().split(b"\0", 2)
            for arg in argv[:2]:
                name = re.split(rb"[/\\]", arg)[-1].decode("utf-8", "replace")
                if window.is_game_class([name]):
                    return True
        except (PermissionError, FileNotFoundError, ProcessLookupError):
            continue
    return False


def read(path, name):
    with path.open("rb") as f:
        raw = f.read(LIMIT+1)
    if len(raw) > LIMIT:
        raise ValueError("SavedVariables exceed snapshot size limit")
    return literal_table(raw.decode("utf-8-sig"), name)


def snapshot(folder):
    root = Path(folder)
    account = root / "WTF/Account"
    core = root / "Interface/AddOns/Offhand/Core"
    if root.name.lower() != "_forever_" or not account.is_dir() or not core.is_dir():
        raise ValueError("Select the installed Forever client with Offhand and saved account data.")
    if game_running():
        raise ValueError("Close all WoW clients before creating the Forever snapshot.")
    candidates = sorted(account.glob("*/SavedVariables/Offhand.lua"), key=lambda p: p.stat().st_mtime_ns, reverse=True)
    for path in candidates:
        try:
            account_text = read(path, "OffhandDB")
            break
        except (OSError, ValueError):
            continue
    else:
        raise ValueError("No valid account SavedVariables found.")
    records = []
    total = len(account_text.encode())
    for character in sorted(path.parents[1].glob("*/*/SavedVariables/Offhand.lua")):
        data = read(character, "OffhandCharDB")
        total += len(data.encode())
        if total > LIMIT:
            raise ValueError("Combined Forever snapshot exceeds the size limit.")
        records.append("do\nlocal OffhandCharDB\n" + data + "table.insert(OffhandForeverCharacterRecovery.characters, OffhandCharDB)\nend\n")
    payload = account_text + "OffhandForeverCharacterRecovery = {schema=1, characters={}}\n" + "".join(records)
    version = hashlib.sha256(payload.encode()).hexdigest()
    generated = ('local build = select(4, GetBuildInfo())\nif build >= 16000 and build < 17000 then\n'
                 'OffhandForeverStateBridgeVersion = "' + version + '"\n'
                 'local key = "offhandForeverRecoveryVersion"\n'
                 'local register = RegisterCVar or (C_CVar and C_CVar.RegisterCVar)\n'
                 'if register then pcall(register, key, "") end\n'
                 'local get = GetCVar or (C_CVar and C_CVar.GetCVar)\n'
                 'if not get or get(key) ~= OffhandForeverStateBridgeVersion then\n' + payload +
                 'local guid = UnitGUID and UnitGUID("player")\nif guid and guid ~= "" then\n'
                 'for _, c in ipairs(OffhandForeverCharacterRecovery.characters) do\n'
                 'if c.characterGUID == guid then OffhandCharDB = c; break end\nend\nend\nend\nend\n').encode()
    if game_running():
        raise ValueError("WoW started during snapshot preparation. Try again after exit.")
    target = core / "ForeverState.lua"
    if target.exists():
        previous = target.read_bytes()
        if generated == previous:
            return "Forever snapshot is current."
        topology.write_bytes(str(target) + ".bak", previous)
    topology.write_bytes(str(target), generated)
    return "Saved the Forever account and %d character records." % len(records)
