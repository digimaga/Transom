#!/usr/bin/env python3
"""Exercise verification failures in disposable fixtures."""
import importlib.util
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("regression", ROOT / "scripts/run-regression-tests.py")
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)

with tempfile.TemporaryDirectory() as temp:
    fixture = Path(temp) / "fixture"
    fixture.mkdir()
    for name in ["Package.swift", "README.md", "README.ja.md", "AGENTS.md", "LICENSE", "docs"]:
        (fixture / name).symlink_to(ROOT / name, target_is_directory=(ROOT / name).is_dir())
    for name in ["scripts", "Resources", "Sources"]:
        shutil.copytree(ROOT / name, fixture / name)
    check = fixture / "scripts/check-source.py"
    def reject(expected):
        result = subprocess.run([sys.executable, str(check)], capture_output=True, text=True, encoding="utf-8")
        assert result.returncode != 0 and expected in result.stderr, result.stderr
    deep = fixture / "Sources/TransomApp/App/deep/violation.swift"
    deep.parent.mkdir(parents=True)
    deep.write_text('AXUIElementCopyAttributeValue()\n', encoding="utf-8")
    reject("Synchronous AX IPC outside worker boundary")
    deep.unlink()
    strings = fixture / "Resources/en.lproj/Localizable.strings"
    with strings.open("a", encoding="utf-8") as output:
        output.write('\n"数 %d" = "Count %@";\n')
    reject("Translation format mismatch for key: 数 %d")
    existing = Path(temp) / "existing"
    existing.mkdir()
    marker = existing / "marker"
    marker.write_text("unchanged", encoding="utf-8")
    # The runner is macOS-only; set its platform for this filesystem-only check.
    code = ('import runpy, sys; path=sys.argv[2]; sys.platform="darwin"; '
            'sys.argv=["runner", "--output-dir", sys.argv[1]]; runpy.run_path(path, run_name="__main__")')
    result = subprocess.run([sys.executable, "-c", code, str(existing), str(ROOT / "scripts/run-regression-tests.py")],
                            capture_output=True, text=True, encoding="utf-8")
    assert result.returncode != 0 and "already exists" in result.stderr
    assert list(existing.iterdir()) == [marker] and marker.read_text(encoding="utf-8") == "unchanged"
    cases = [f"case{i}" for i in range(runner.EXPECTED_CASES["menu"])]
    for cases in [[], cases[:-1], cases[:-1] + [cases[0]]]:
        output = "".join(f"CASE menu {case}\n" for case in cases)
        output += f"RESULT menu passed={len(cases)} total={len(cases)}\n"
        try:
            runner.check_result("menu", output)
        except AssertionError:
            pass
        else:
            raise AssertionError(f"Invalid cases accepted: {cases}")
print("Verification self-tests passed (nested AX, format, output directory, missing/duplicate cases).")
