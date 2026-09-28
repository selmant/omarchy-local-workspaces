"""Run from any directory: python3 tests/navigation.py (requires node and jq)."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

REPO = Path(__file__).resolve().parents[1]


def workspace(ident, monitor, windows=1):
    return {"id": ident, "monitorID": monitor, "windows": windows}


cases = []
for monitor in (0, 1, 3):
    base = monitor * 10
    for local in ([], [1], [1, 3], [5], list(range(1, 11))):
        native = [base + offset for offset in local]
        guests = [ident for ident in (1, 11, 21, 41) if not base < ident <= base + 10]
        for current in native + [base + 7] + guests + [99]:
            values = [workspace(ident, monitor) for ident in native + guests]
            if current not in native + guests:
                values.append(workspace(current, monitor, 0))
            values += [workspace(-99, monitor), workspace(101, 10), workspace(98, monitor, 0)]
            visible = native.copy()
            next_empty = max(native, default=base) + 1
            if next_empty <= base + 10:
                visible.append(next_empty)
            if base < current <= base + 10:
                visible.append(current)
            visible = sorted(set(visible)) + sorted(set(guests + ([current] if current == 99 else [])))
            cases.append(dict(monitor=monitor, current=current, workspaces=values, expected=visible))

# Execute the real QML functions with data matching Hyprland's IPC model.
javascript = r"""
const fs = require('fs'), vm = require('vm'), assert = require('assert');
const input = JSON.parse(fs.readFileSync(0, 'utf8'));
const qml = fs.readFileSync(input.qml, 'utf8');
const functions = qml.slice(qml.indexOf('  function workspaceById'),
                            qml.indexOf('  // Counts in lastIpcObject'));
for (const c of input.cases) {
  const state = {monitor:{id:c.monitor}, workspaceBase:c.monitor*10,
    Hyprland:{focusedWorkspace:null, workspaces:{values:c.workspaces.map(w => ({
      id:w.id, monitor:{id:w.monitorID}, active:w.id===c.current,
      lastIpcObject:{windows:w.windows}, toplevels:{values:Array(w.windows)}
    }))}}};
  vm.createContext(state); vm.runInContext(functions, state);
  assert.deepStrictEqual(Array.from(state.workspaceIds()), c.expected);
  state.monitor=null;
  assert.deepStrictEqual(Array.from(state.workspaceIds()), []);
}

// A 13 -> 12 compaction can leave client membership cached under 13.
// The real IPC counts must control both the buttons and their occupancy.
const state = {monitor:{id:1}, workspaceBase:10, Hyprland:{workspaces:{values:[
  {id:11, monitor:{id:1}, active:false, lastIpcObject:{windows:1}, toplevels:{values:[{}]}},
  {id:12, monitor:{id:1}, active:true, lastIpcObject:{windows:2}, toplevels:{values:[]}},
  {id:13, monitor:{id:1}, active:false, lastIpcObject:{windows:0}, toplevels:{values:[{},{}]}}
]}}};
vm.createContext(state); vm.runInContext(functions, state);
assert.deepStrictEqual(Array.from(state.workspaceIds()), [11,12,13]);
assert.strictEqual(state.workspaceOccupied(state.workspaceById(12)), true);
assert.strictEqual(state.workspaceOccupied(state.workspaceById(13)), false);
// Also ignore stale memberships for guest workspaces and tolerate a new
// workspace whose first IPC snapshot has not arrived yet.
state.Hyprland.workspaces.values.push({id:21, monitor:{id:1}, active:false,
  lastIpcObject:{windows:0}, toplevels:{values:[{}]}});
assert.deepStrictEqual(Array.from(state.workspaceIds()), [11,12,13]);
assert.strictEqual(state.workspaceOccupied(null), false);
assert.strictEqual(state.workspaceOccupied({id:22}), false);
"""
subprocess.run(["node", "-e", javascript], input=json.dumps(dict(qml=str(REPO / "Workspaces.qml"), cases=cases)), text=True, check=True)

with tempfile.TemporaryDirectory(prefix="workspace-navigation-") as directory:
    mock = Path(directory) / "hyprctl"
    mock.write_text('''#!/usr/bin/env bash
case "$1" in
activeworkspace) printf '%s\\n' "$TEST_ACTIVE" ;;
workspaces) printf '%s\\n' "$TEST_WORKSPACES" ;;
dispatch) printf '%s\\n' "$2" ;;
*) exit 1 ;;
esac
''')
    mock.chmod(0o755)
    for case in cases:
        env = dict(os.environ, PATH=directory + ":" + os.environ["PATH"],
                   TEST_ACTIVE=json.dumps(dict(id=case["current"], monitorID=case["monitor"])),
                   TEST_WORKSPACES=json.dumps(case["workspaces"]))
        cycle = case["expected"]
        for action, step in (("next", 1), ("previous", -1)):
            result = subprocess.run([str(REPO / "bin/omarchy-local-workspace"), action],
                                    env=env, check=True, text=True, capture_output=True)
            expected = cycle[(cycle.index(case["current"]) + step) % len(cycle)]
            assert result.stdout.strip() == f'hl.dsp.focus({{ workspace = "{expected}" }})', (case, action, result.stdout)

print(f"Navigation: {len(cases)} bar states and {len(cases) * 2} next/previous scenarios passed")
