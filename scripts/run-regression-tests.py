#!/usr/bin/env python3
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parent.parent


def declaration(source, marker):
    if source.count(marker) != 1:
        raise ValueError(f"Expected one production declaration: {marker}")
    start = source.index(marker)
    opening = source.index("{", start)
    depth = 1
    position = opening + 1
    while depth and position < len(source):
        depth += (source[position] == "{") - (source[position] == "}")
        position += 1
    if depth:
        raise ValueError(f"Unclosed production declaration: {marker}")
    return source[start:position]


def isolated_ax_source(source):
    source = re.sub(r"\bAXUIElementPerformAction\s*\(", "AXFixture.performAction(", source)
    for api in ["AXObserverAddNotification", "AXObserverRemoveNotification"]:
        source = re.sub(r"\b" + api + r"\s*\(", "AXFixture.forbiddenObserverCall(", source)
    calls = set(re.findall(r"\b(AX[A-Za-z0-9_]+)\s*\(", source))
    permitted = {"AXUIElementCreateApplication", "AXBudget", "AXMenuReader", "AXMenuSession",
                 "AXContextWitness", "AXPathStep", "AXCommandReference", "AXMenuCursor"}
    unexpected = calls - permitted
    if unexpected:
        raise ValueError(f"Unisolated AX API or unknown constructor: {sorted(unexpected)}")
    return source


class CommandFailed(RuntimeError):
    def __init__(self, returncode, command, log):
        super().__init__(f"exit {returncode}: {' '.join(map(str, command))}; {log}")
        self.log = log


def run(command, directory, log, environment=None):
    with log.open("w", encoding="utf-8") as output:
        result = subprocess.run(command, cwd=directory, env=environment,
                                stdout=output, stderr=subprocess.STDOUT, timeout=180)
    if result.returncode:
        raise CommandFailed(result.returncode, command, log)
    return log.read_text(encoding="utf-8")


def executable(path, content):
    path.write_text(content, encoding="utf-8")
    path.chmod(0o755)


def shell_regression(output):
    records = []
    for plugins_present in [False, True]:
        folder = output / ("plugin present" if plugins_present else "plugin absent")
        fixture = folder / "repository with spaces"
        fixture.mkdir(parents=True)
        (fixture / "scripts").mkdir()
        for name in ["verify.sh", "check-source.py", "test-verification.py", "run-regression-tests.py"]:
            shutil.copy2(ROOT / "scripts" / name, fixture / "scripts" / name)
        for name in ["Package.swift", "README.md", "README.ja.md", "AGENTS.md", "LICENSE", "docs", "Resources", "Sources"]:
            (fixture / name).symlink_to(ROOT / name, target_is_directory=(ROOT / name).is_dir())
        shims = folder / "shims"
        shims.mkdir()
        swift = folder / "toolchain/bin/swift"
        swift.parent.mkdir(parents=True)
        swift.write_text("fixture\n", encoding="utf-8")
        plugins = swift.parent.parent / "lib/swift/host/plugins/testing"
        if plugins_present:
            plugins.mkdir(parents=True)
        command_log = folder / "commands.jsonl"
        environment = os.environ.copy()
        environment.update(PATH=str(shims) + os.pathsep + environment.get("PATH", ""),
                           TRANSOM_TEST_COMMANDS=str(command_log), TRANSOM_TEST_SWIFT=str(swift),
                           TRANSOM_TEST_PYTHON=sys.executable)
        executable(shims / "uname", '#!/bin/bash\nprintf "%s\\n" Darwin\n')
        executable(shims / "xcrun", f'''#!{sys.executable}
import json, os, sys
from pathlib import Path

args = sys.argv[1:]
products = ["Transom", "TransomLab"]
bin_path = Path.cwd() / ".build" / "debug"
with open(os.environ["TRANSOM_TEST_COMMANDS"], "a", encoding="utf-8") as output:
    output.write(json.dumps(args) + "\\n")
if args == ["swift", "package", "describe", "--type", "json"]:
    print(json.dumps(dict(products=[dict(name=name, type=dict(executable=None)) for name in products])))
elif args == ["--find", "swift"]:
    print(os.environ["TRANSOM_TEST_SWIFT"])
elif args[:2] == ["swift", "test"]:
    bin_path.mkdir(parents=True)
    for name in products:
        path = bin_path / name
        path.write_text("fixture\\n", encoding="utf-8")
        path.chmod(0o755)
elif args == ["swift", "build", "--show-bin-path"]:
    print(bin_path)
else:
    sys.exit(2)
''')
        executable(shims / "python3", f'''#!{sys.executable}
import json, os, sys
if sys.argv[1:] == ["scripts/run-regression-tests.py"]:
    with open(os.environ["TRANSOM_TEST_COMMANDS"], "a", encoding="utf-8") as output:
        output.write(json.dumps(["regression-runner"]) + "\\n")
else:
    os.execv(os.environ["TRANSOM_TEST_PYTHON"], [os.environ["TRANSOM_TEST_PYTHON"], *sys.argv[1:]])
''')
        run(["/bin/bash", "scripts/verify.sh"], fixture, folder / "verify.log", environment)
        actual = [json.loads(line) for line in command_log.read_text(encoding="utf-8").splitlines()]
        test_command = ["swift", "test"]
        if plugins_present:
            test_command += ["-Xswiftc", "-plugin-path", "-Xswiftc", str(plugins)]
        expected = [["swift", "package", "describe", "--type", "json"], ["--find", "swift"],
                    test_command, ["swift", "build", "--show-bin-path"], ["regression-runner"]]
        if actual != expected:
            raise AssertionError(f"verify.sh commands differ: {actual!r} != {expected!r}")
        records.append({"plugins_present": plugins_present, "commands": actual})
    (output / "shell-results.json").write_text(json.dumps(records, indent=2) + "\n", encoding="utf-8")
    result = "".join(f"CASE shell {record['plugins_present']}\n" for record in records)
    result += f"RESULT shell passed={len(records)} total={len(records)}\n"
    check_result("shell", result)
    print(result, end="", flush=True)


EXPECTED_CASES = {"menu": 12, "gesture": 2, "shell": 2}


def check_result(suite, result):
    summaries = re.findall(r"^RESULT " + suite + r" passed=(\d+) total=(\d+)$", result, re.M)
    if len(summaries) != 1 or int(summaries[0][0]) == 0 or summaries[0][0] != summaries[0][1]:
        raise AssertionError(f"Missing or failing result for {suite}: {result}")
    if suite in EXPECTED_CASES:
        cases = re.findall(r"^CASE " + suite + r" (\S+)$", result, re.M)
        if len(cases) != EXPECTED_CASES[suite] or len(set(cases)) != len(cases) or int(summaries[0][0]) != len(cases):
            raise AssertionError(f"Unexpected cases for {suite}: {cases}")


def controller_source(read):
    controller = read("Sources/TransomApp/App/AppController.swift")
    runtime = read("Sources/TransomApp/App/RuntimeModels.swift")
    server = read("Sources/TransomApp/WindowServer/WindowServer.swift")
    methods = ["follow(", "worker(for ", "snapshot(for ", "valid(", "observeWorkspace()",
               "cancelPendingActivation()", "cancelPendingPlacement()", "activate(",
               "pressWindowButton(", "shouldReportSupersededPlacement(", "statusReservedPlacement(", "toggleMaximize(",
               "toggleVerticalMaximize(", "reserveOnBar(", "reposition(", "focusedCandidate()",
               "retire(", "removePanel(", "scan(pid:", "trackedWindowIDs()", "recordInteraction()", "transition()",
               "observeMouseInteraction()", "recordMouseInteraction(", "suspend()"]
    def controller_declaration(marker):
        try:
            return declaration(controller, marker)
        except ValueError as error:
            raise ValueError(f"Sources/TransomApp/App/AppController.swift: {error}") from error
    bodies = [controller_declaration("private func " + marker) for marker in methods]
    bodies.append(controller_declaration("private func render()").replace("func render()", "func productionRender()", 1))
    bodies.append(controller_declaration("private func confirmNativePanel("))
    bodies.append(controller_declaration("@objc private func reserveFocused()"))
    bodies = [re.sub(r"\bNSEvent\b", "FixtureEvent", body) for body in bodies]
    storage_names = ["workers", "panels", "metadata", "enabled", "trusted", "running", "sleeping",
                     "inactiveSession", "notificationTokens", "lastApplicationsRefresh", "quarantineUntil",
                     "dirtyApplications", "reservePermit", "reserveTarget", "restoreFrames", "verticalRestoreFrames",
                     "extraPermits", "pendingActivation", "fastPollUntil", "lastFrontmostPID", "barHeight", "interactionUntil",
                     "localMouseMonitor", "globalMouseMonitor"]
    fields = []
    for name in storage_names:
        matches = re.findall(r"^    private var " + re.escape(name) + r"\b[^\n]*", controller, re.M)
        if len(matches) != 1:
            raise ValueError(f"Sources/TransomApp/App/AppController.swift: Production storage not found exactly once: {name}")
        fields.append(matches[0])
    bindings = []
    for marker in ["tracker.onFrames =", "tracker.windowIDs =", "drag.onMoved ="]:
        matches = [line.strip() for line in controller.splitlines() if marker in line]
        if len(matches) != 1:
            raise ValueError(f"Sources/TransomApp/App/AppController.swift: Production binding not found exactly once: {marker}")
        bindings.append(matches[0])
    template = (ROOT / "Tests/Regression/ControllerTests.swift.in").read_text(encoding="utf-8")
    assembled = template.replace("__CONTROLLER_STORAGE__", "\n".join(fields))
    assembled = assembled.replace("__CONTROLLER_METHODS__", "\n\n".join(bodies))
    assembled = assembled.replace("__TRACKER_BINDINGS__", "\n".join(bindings))
    assembled = assembled.replace("NSRunningApplication", "FixtureApplication").replace("NSWorkspace", "FixtureWorkspace")
    shared = [runtime[:runtime.index("struct ScreenGeometry {")], read("Sources/TransomApp/WindowServer/NativeDragPanelPlacement.swift"), declaration(server, "struct ServerWindow {"),
              declaration(server, "struct ServerSnapshot {"), "@MainActor\n" + controller_declaration("private final class WorkerState")]
    return "import AppKit\nimport TransomCore\n" + "\n".join(shared) + "\n" + assembled


def swift_fixture_sources(suite, directory, read):
    files = []
    gesture_runtime = None
    if suite == "accessibility":
        utilities = read("Sources/TransomApp/Accessibility/AXUtilities.swift")
        budget_source = declaration(utilities, "final class AXBudget {")
        sheet_source = declaration(utilities, "enum SheetPresence {")
        sheet_method = declaration(utilities, "static func hasSheet(")
        batch_type = declaration(utilities, "enum BatchValue {")
        batch_method = declaration(utilities, "static func batchValue(")
        menu_children = declaration(utilities, "static func menuChildren(")
        path = directory / "SheetPresence.swift"
        path.write_text("import Foundation\nimport ApplicationServices\nimport TransomCore\n" + budget_source + "\n" + sheet_source +
                        "\nextension AX {\n" + batch_type + "\n" + batch_method + "\n" + sheet_method
                        + "\n" + menu_children + "\n}\n")
        files.append(path)
        for relative in ["Accessibility/AXAppWorker.swift", "Accessibility/AXMenuStore.swift", "App/RuntimeModels.swift"]:
            source = read("Sources/TransomApp/" + relative)
            isolated = isolated_ax_source(source)
            path = directory / Path(relative).name
            path.write_text(isolated, encoding="utf-8")
            if path.name == "RuntimeModels.swift" and isolated != source:
                gesture_runtime = source
            files.append(path)
        files += [ROOT / "Tests/Regression/AccessibilityFixture.swift", ROOT / "Tests/Regression/AccessibilityTests.swift"]
    elif suite == "controller":
        path = directory / "Controller.swift"
        path.write_text(controller_source(read), encoding="utf-8")
        tracker = directory / "FrameTracker.swift"
        tracker.write_text(read("Sources/TransomApp/WindowServer/FrameTracker.swift"), encoding="utf-8")
        files = [path, tracker]
    elif suite == "gesture":
        path = directory / "HeaderView.swift"
        path.write_text(read("Sources/TransomApp/Header/HeaderView.swift"), encoding="utf-8")
        runtime = directory / "RuntimeModels.swift"
        if not runtime.exists():
            runtime.write_text(read("Sources/TransomApp/App/RuntimeModels.swift"), encoding="utf-8")
        files = [path, runtime, ROOT / "Tests/Regression/GestureTests.swift"]
    else:
        path = directory / "Menu.swift"
        source = read("Sources/TransomApp/Menu/MenuCoordinator.swift")
        for name in ["NSMenuItem", "NSMenu", "NSMenuDelegate", "NSRunningApplication", "NSWorkspace"]:
            source = re.sub(r"\b" + name + r"\b", "Fixture" + name.removeprefix("NS"), source)
        path.write_text(source + "\n" + (ROOT / "Tests/Regression/MenuTests.swift").read_text(encoding="utf-8"), encoding="utf-8")
        files = [path]
    return files, gesture_runtime


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--suite", choices=["all", "accessibility", "controller", "menu", "gesture", "shell"], default="all")
    parser.add_argument("--output-dir", type=Path)
    arguments = parser.parse_args()
    if sys.platform != "darwin":
        parser.error("App regression fixtures require macOS; portable tests use swift test")
    if arguments.output_dir:
        output = arguments.output_dir.absolute()
        try:
            output.mkdir(parents=True, exist_ok=False)
        except FileExistsError:
            parser.error(f"output directory already exists: {output}")
    else:
        (ROOT / ".build").mkdir(exist_ok=True)
        output = Path(tempfile.mkdtemp(prefix="regression-", dir=ROOT / ".build"))
    sources = {}

    def read(relative):
        source = (ROOT / relative).read_text(encoding="utf-8")
        sources[relative] = hashlib.sha256(source.encode()).hexdigest()
        (output / "source-hashes.json").write_text(json.dumps(sources, sort_keys=True, indent=2) + "\n", encoding="utf-8")
        return source

    print(f"Regression evidence: {output}", flush=True)
    selected = ["accessibility", "controller", "menu", "gesture", "shell"] if arguments.suite == "all" else [arguments.suite]
    if any(suite != "shell" for suite in selected):
        core = sorted((ROOT / "Sources/TransomCore").glob("*.swift"))
        for path in core:
            read(str(path.relative_to(ROOT)))
        run(["xcrun", "swiftc", "-swift-version", "5", "-emit-library", "-emit-module", "-module-name", "TransomCore",
             *map(str, core), "-emit-module-path", str(output / "TransomCore.swiftmodule"),
             "-o", str(output / "libTransomCore.dylib")], ROOT, output / "core-build.log")
    commands = {}
    generation_errors = {}
    gesture_runtime = None
    for suite in selected:
        if suite == "shell":
            continue
        try:
            files, original_runtime = swift_fixture_sources(suite, output, read)
        except Exception as error:
            generation_errors[suite] = error
            break
        if original_runtime is not None:
            gesture_runtime = original_runtime
        commands[suite] = ["xcrun", "swiftc", "-swift-version", "5", "-parse-as-library",
                           "-I", str(output), "-L", str(output), "-lTransomCore",
                           "-Xlinker", "-rpath", "-Xlinker", str(output),
                           *map(str, files), "-o", str(output / suite)]

    builds = {}
    with ThreadPoolExecutor(max_workers=2) as compiler:
        for suite, command in commands.items():
            # An AX substitution requires restoring the original before the gesture build.
            if suite == "gesture" and gesture_runtime is not None:
                continue
            builds[suite] = compiler.submit(run, command, ROOT, output / (suite + "-build.log"))

    # Report generation, build, and test failures in suite order. Run fixtures serially.
    for suite in selected:
        if suite == "shell":
            read("scripts/verify.sh")
            shell_regression(output)
            continue
        if suite in generation_errors:
            raise generation_errors[suite]
        if suite in builds:
            builds[suite].result()
        else:
            (output / "RuntimeModels.swift").write_text(gesture_runtime, encoding="utf-8")
            run(commands[suite], ROOT, output / (suite + "-build.log"))
        binary = output / suite
        result = run([str(binary)], ROOT, output / (suite + "-results.log"))
        check_result(suite, result)
        print(result, end="", flush=True)
    (output / "source-hashes.json").write_text(json.dumps(sources, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print("Regression fixtures passed; live AX and GUI acceptance are separate.", flush=True)


if __name__ == "__main__":
    try:
        main()
    except CommandFailed as error:
        print(error.log.read_text(encoding="utf-8"), file=sys.stderr)
        raise RuntimeError(str(error)) from None
