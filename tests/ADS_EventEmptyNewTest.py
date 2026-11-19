"""Every network event class must define emptyNew().

The engine decodes each received packet with eventClass.emptyNew() before
readStream. A class registered with InitEventClass but without emptyNew makes
Server.lua:540 fail with "attempt to call a nil value" and drops the request
(issue #273). Single player never decodes packets, so only multiplayer shows it.
"""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
INIT = re.compile(r"^\s*InitEventClass\(\s*([A-Za-z_][\w.]*)\s*,", re.M)
ALIAS = re.compile(r"^\s*local\s+([A-Za-z_]\w*)\s*=\s*([A-Za-z_][\w.]*)\s*$", re.M)


def has_empty_new(source, name, names):
    for candidate in names:
        pattern = r"^\s*function\s+" + re.escape(candidate) + r"\.emptyNew\s*\("
        if re.search(pattern, source, re.M):
            return True
        pattern = r"^\s*" + re.escape(candidate) + r"\.emptyNew\s*=\s*function\b"
        if re.search(pattern, source, re.M):
            return True
    return False


def main():
    failures, checked = [], 0
    for path in sorted((ROOT / "scripts").rglob("*.lua")):
        source = path.read_text(encoding="utf-8-sig")
        aliases = {}
        for local, target in ALIAS.findall(source):
            aliases.setdefault(local, set()).add(target)
            aliases.setdefault(target, set()).add(local)
        for name in INIT.findall(source):
            checked += 1
            names = {name} | aliases.get(name, set())
            if not has_empty_new(source, name, names):
                failures.append(f"{path.relative_to(ROOT)}: {name} has no emptyNew()")
    if checked == 0:
        failures.append("no InitEventClass calls found")
    if failures:
        print("\n".join(failures))
        sys.exit(1)
    print(f"ADS_EventEmptyNewTest passed ({checked} event classes)")


if __name__ == "__main__":
    main()
