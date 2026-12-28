import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "selmant.local-workspaces"

  readonly property var monitor: root.QsWindow.window && root.QsWindow.window.screen
    ? Hyprland.monitorFor(root.QsWindow.window.screen) : null
  property var blocks: ({})
  readonly property int workspaceBase: baseForMonitor(monitor, blocks)
  readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
  readonly property var visibleIds: workspaceIds()
  property real wheelAccumulator: 0

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/monitors/workspaces"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.blocks = root.parseBlocks(text())
    onLoadFailed: root.blocks = ({})
  }

  function parseBlocks(text) {
    var result = {}
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      var fields = lines[i].split("\t")
      if (fields.length >= 3 && fields[1] && /^\d+$/.test(fields[0]))
        result[fields[1]] = Number(fields[0])
    }
    return result
  }

  function baseForMonitor(output, mapping) {
    if (!output) return 0
    var block = mapping[output.name]
    return (typeof block === "number" ? block : output.id) * 10
  }

  function workspaceById(id) {
    var values = Hyprland.workspaces.values
    for (var i = 0; i < values.length; i++) {
      if (values[i].id === id) return values[i]
    }
    return null
  }

  function workspaceOccupied(workspace) {
    // Quickshell's per-workspace toplevel lists can retain old memberships
    // after an ID swap, even after refreshToplevels(). Use Hyprland's count.
    return workspace !== null && workspace.lastIpcObject !== undefined
      && workspace.lastIpcObject.windows > 0
  }

  function workspaceIds() {
    if (!monitor) return []

    var highestOccupied = 0
    var ids = []

    for (var localId = 1; localId <= 10; localId++) {
      var workspace = workspaceById(workspaceBase + localId)
      if (workspace && workspace.monitor && workspace.monitor.id !== monitor.id) continue
      if (workspaceOccupied(workspace)) {
        highestOccupied = localId
        ids.push(workspace.id)
      } else if (workspaceBase + localId === activeId) {
        ids.push(activeId)
      }
    }

    var nextEmpty = workspaceBase + highestOccupied + 1
    while (nextEmpty <= workspaceBase + 10) {
      var slot = workspaceById(nextEmpty)
      if (!slot || !slot.monitor || slot.monitor.id === monitor.id) {
        if (ids.indexOf(nextEmpty) === -1) ids.push(nextEmpty)
        break
      }
      nextEmpty++
    }
    ids.sort(function(a, b) { return a - b })

    // Hyprland moves workspaces off disconnected/disabled outputs. Their IDs
    // stay the same, so include occupied guests on the screen hosting them.
    var guests = []
    var values = Hyprland.workspaces.values
    for (var i = 0; i < values.length; i++) {
      var guest = values[i]
      if (guest.id > 0 && !isLocalWorkspace(guest.id)
          && guest.monitor && guest.monitor.id === monitor.id
          && (workspaceOccupied(guest) || guest.id === activeId))
        guests.push(guest.id)
    }
    guests.sort(function(a, b) { return a - b })
    return ids.concat(guests)
  }

  function isLocalWorkspace(id) {
    return id > workspaceBase && id <= workspaceBase + 10
  }

  function workspaceLabel(id) {
    // The arrow distinguishes a guest's global ID from a local shortcut.
    return isLocalWorkspace(id) ? String(id - workspaceBase) : "\u21b3" + id
  }

  function focusWorkspace(id) {
    Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + id + "\" })")
  }

  function scrollWorkspaces(delta) {
    var wheel = Util.wheelSteps(wheelAccumulator, delta)
    wheelAccumulator = wheel.remainder
    var index = visibleIds.indexOf(activeId)
    if (index < 0 || !wheel.steps) return
    var target = index - wheel.steps
    if (target >= 0 && target < visibleIds.length) focusWorkspace(visibleIds[target])
  }

  // Counts in lastIpcObject are snapshots. Refresh after changes to membership
  // as well as ID swaps, once compaction has settled.
  Component.onCompleted: workspaceRefresh.restart()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event) return
      if (["workspacev2", "focusedmon", "changeworkspaceid", "openwindow", "closewindow", "movewindow",
           "movewindowv2", "createworkspacev2", "destroyworkspacev2",
           "moveworkspacev2", "monitoraddedv2", "monitorremoved", "monitorremovedv2",
           "configreloaded"].indexOf(event.name) !== -1)
        workspaceRefresh.restart()
    }
  }

  Timer {
    id: workspaceRefresh
    interval: 20
    onTriggered: {
      Hyprland.refreshWorkspaces()
      Hyprland.refreshMonitors()
    }
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : Math.max(1, root.visibleIds.length)
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    Repeater {
      model: root.visibleIds

      WidgetButton {
        required property int modelData

        readonly property var workspace: root.workspaceById(modelData)
        readonly property bool occupied: root.workspaceOccupied(workspace)
        readonly property bool shown: root.activeId === modelData

        bar: root.bar
        text: shown ? "\uDB85\uDCFB" : root.workspaceLabel(modelData)
        opacity: occupied || shown ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize
          : (root.isLocalWorkspace(modelData) ? Style.space(20) : -1)
        fixedHeight: root.barSize
        onPressed: function() { root.focusWorkspace(modelData) }
        onWheelMoved: function(delta) { root.scrollWorkspaces(delta) }
      }
    }
  }
}
