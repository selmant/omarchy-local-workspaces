import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "selmant.local-workspaces"

  readonly property var monitor: root.QsWindow.window && root.QsWindow.window.screen
    ? Hyprland.monitorFor(root.QsWindow.window.screen) : null
  readonly property int workspaceBase: monitor !== null ? monitor.id * 10 : 0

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
    if (monitor === null) return []

    var highestOccupied = 0
    var ids = []

    for (var localId = 1; localId <= 10; localId++) {
      var workspace = workspaceById(workspaceBase + localId)
      if (workspaceOccupied(workspace)) {
        highestOccupied = localId
        ids.push(workspace.id)
      } else if (workspace !== null && workspace.active) {
        ids.push(workspace.id)
      }
    }

    var nextEmpty = workspaceBase + highestOccupied + 1
    if (highestOccupied < 10 && ids.indexOf(nextEmpty) === -1)
      ids.push(nextEmpty)
    ids.sort(function(a, b) { return a - b })

    // Hyprland moves workspaces off disconnected/disabled outputs. Their IDs
    // stay the same, so include occupied guests on the screen hosting them.
    var guests = []
    var values = Hyprland.workspaces.values
    for (var i = 0; i < values.length; i++) {
      var guest = values[i]
      if (guest.id > 0 && !isLocalWorkspace(guest.id)
          && guest.monitor !== null && guest.monitor.id === monitor.id
          && (workspaceOccupied(guest) || guest.active))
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
    Quickshell.execDetached([
      "hyprctl", "dispatch", "hl.dsp.focus({ workspace = \"" + id + "\" })"
    ])
  }

  // Counts in lastIpcObject are snapshots. Refresh after changes to membership
  // as well as ID swaps, once compaction has settled.
  Component.onCompleted: workspaceRefresh.restart()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (["changeworkspaceid", "openwindow", "closewindow", "movewindow",
           "movewindowv2", "createworkspacev2", "destroyworkspacev2",
           "moveworkspacev2", "monitoraddedv2", "monitorremoved",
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
      Hyprland.refreshToplevels()
    }
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : Math.max(1, root.workspaceIds().length)
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    Repeater {
      model: root.workspaceIds()

      WidgetButton {
        required property int modelData

        readonly property var workspace: root.workspaceById(modelData)
        readonly property bool occupied: root.workspaceOccupied(workspace)
        readonly property bool shown: workspace !== null && workspace.active

        bar: root.bar
        text: shown ? "\uDB85\uDCFB" : root.workspaceLabel(modelData)
        opacity: occupied || shown ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize
          : (root.isLocalWorkspace(modelData) ? Style.space(20) : -1)
        fixedHeight: root.barSize
        onPressed: function() { root.focusWorkspace(modelData) }
      }
    }
  }
}
