"""Run the mod tests from any working directory.

Usage: python tests/run_tests.py [ADS_WorkshopAPITest.lua ...]
       python tests/run_tests.py --network-cost [strict]
Dependencies: python -m pip install lupa numpy Pillow

Two integration tests also require local reference sources, which are not
distributed with this repository:
- ADS_DamageBarSelectionTest.lua:
  1_other_data/FS25_DamageBarSelection/DamageBarSelection.lua
- ADS_HydraulicScopesTest.lua:
  1_other_data/fs25_decompile/scripts/vehicles/specializations/
  with Cylindered.lua, AttacherJoints.lua and Attachable.lua.
Without those references, select other tests by filename, for example:
python tests/run_tests.py ADS_WorkshopAPITest.lua
An unfiltered run includes these integration tests and fails if sources are
missing; it does not silently skip them or report them as passed.

Each Lua test gets an isolated Lua 5.1 runtime with real dofile/io support.
No compatibility shims are injected: missing APIs must fail visibly.
Python tests run in separate processes using the same Python interpreter.
"""

import argparse
import os
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
TESTS = ROOT / "tests"


def run_lua_test(path, runtime_type):
    output = []
    lua = runtime_type(unpack_returned_tuples=True)
    lua.globals().print = lambda *args: output.append("\t".join(map(str, args)))
    try:
        lua.execute(path.read_text(encoding="utf-8-sig"), name="@tests/" + path.name)
    except Exception as error:
        output.append(str(error))
        return False, "\n".join(output)
    return True, "\n".join(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tests", nargs="*", help="Optional test filenames in tests/")
    parser.add_argument("--network-cost", nargs="?", const="report", choices=("report", "strict"),
                        help="Measure Lua stream payloads. Strict mode also fails on known open targets.")
    args = parser.parse_args()
    paths = sorted(TESTS.glob("*Test.lua")) + sorted(TESTS.glob("*Test.py"))
    if args.network_cost:
        if args.tests:
            parser.error("--network-cost selects its own tests")
        paths = sorted(TESTS.glob("ADS_Network*CostTest.lua"))
        if not paths:
            parser.error("No network cost tests found")
        print("Lua payload only, excluding node IDs, string framing, compression and transport overhead.")
    elif args.tests:
        available = {path.name: path for path in paths}
        names = [Path(name).name for name in args.tests]
        unknown = [name for name in names if name not in available]
        if unknown:
            parser.error("Unknown tests: " + ", ".join(unknown))
        paths = [available[name] for name in names]

    runtime_type = None
    if any(path.suffix == ".lua" for path in paths):
        try:
            from lupa.lua51 import LuaRuntime
        except ImportError:
            parser.exit(2, "Lua 5.1 runtime missing. Install it with: python -m pip install lupa\n")
        runtime_type = LuaRuntime

    os.chdir(ROOT)
    failures = 0
    for path in paths:
        if path.suffix == ".lua":
            passed, output = run_lua_test(path, runtime_type)
        else:
            result = subprocess.run(
                [sys.executable, str(path)], cwd=ROOT, capture_output=True, text=True
            )
            passed, output = result.returncode == 0, result.stdout + result.stderr
        known = [line for line in output.splitlines() if line.startswith("KNOWN ")]
        if known and args.network_cost == "strict":
            passed = False
        print(f"{'PASS' if passed else 'FAIL'} {path.name}", flush=True)
        if not passed:
            failures += 1
        if not passed or args.network_cost:
            print(output.rstrip(), flush=True)
        elif known:
            print("\n".join(known), flush=True)

    print(f"\n{len(paths) - failures} passed / {failures} failed / {len(paths)} total")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
