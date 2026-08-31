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

  function workspaceIds() {
    var highestOccupied = 0
    var focusedLocal = 0

    for (var localId = 1; localId <= 10; localId++) {
      var workspace = workspaceById(workspaceBase + localId)
      if (workspace !== null && workspace.toplevels.values.length > 0)
        highestOccupied = localId
      if (Hyprland.focusedWorkspace !== null
          && Hyprland.focusedWorkspace.id === workspaceBase + localId)
        focusedLocal = localId
    }

    var visibleThrough = Math.min(10, Math.max(highestOccupied + 1, focusedLocal))
    var ids = []
    for (var index = 1; index <= visibleThrough; index++)
      ids.push(workspaceBase + index)
    return ids
  }

  function focusWorkspace(id) {
    Quickshell.execDetached([
      "hyprctl", "dispatch", "hl.dsp.focus({ workspace = \"" + id + "\" })"
    ])
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : root.workspaceIds().length
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    Repeater {
      model: root.workspaceIds()

      WidgetButton {
        required property int modelData

        readonly property var workspace: root.workspaceById(modelData)
        readonly property bool occupied: workspace !== null && workspace.toplevels.values.length > 0
        readonly property bool focused: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === modelData

        bar: root.bar
        text: focused ? "\uDB85\uDCFB" : String(modelData - root.workspaceBase)
        opacity: occupied || focused ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize : Style.space(20)
        fixedHeight: root.barSize
        onPressed: function() { root.focusWorkspace(modelData) }
      }
    }
  }
}
