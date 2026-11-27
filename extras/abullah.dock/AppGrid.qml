import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Browse apps in a horizontal carousel. Type to narrow, arrows to move, Enter to launch.
Item {
  id: root

  property var appLibrary: null
  property var dock: null

  property bool opened: false
  // While an app is dragged out toward the dock, the grid steps aside so the
  // dock shows through, and the app's icon follows the pointer. The grid keeps
  // the pointer for as long as the button is held, and tells the dock where it
  // is.
  property bool dragging: false
  property var dragEntry: null
  property point dragPoint
  // The app waiting on the user to confirm uninstalling it.
  property var uninstallEntry: null
  // The app whose menu is open, and where it opened.
  property var menuEntry: null
  property point menuPoint
  property string filterText: ""
  property int selectedIndex: 0
  property var apps: []
  property int categoryIndex: 0
  readonly property var categories: [
    { label: "All Apps", ids: [] },
    { label: "Development", ids: ["Development"] },
    { label: "Internet", ids: ["Network"] },
    { label: "Creative", ids: ["Graphics", "AudioVideo"] },
    { label: "Utilities", ids: ["Utility", "System", "Settings"] }
  ]

  readonly property int iconSize: Style.space(84)
  readonly property int labelHeight: Math.ceil(labelMetrics.height) * 2
  readonly property int versionHeight: Math.ceil(versionMetrics.height)
  readonly property int cellGutter: Style.spacing.sm
  readonly property int cellPadding: Style.spacing.lg
  readonly property int cellHeight: cellPadding * 2 + iconSize + Style.spacing.md + labelHeight + Style.spacing.xs + versionHeight
  readonly property int borderWidth: Style.normalBorderWidth
  readonly property int contentMargin: Style.spacing.panelPadding
  readonly property int inset: contentMargin + borderWidth
  readonly property int headerHeight: Math.max(Style.space(36), Style.font.heading + Style.spacing.controlPaddingY * 2)
  readonly property int tabHeight: Style.space(36)
  readonly property int headerSpacing: Style.spacing.md
  readonly property int screenMargin: Style.space(40)

  readonly property int cardWidth: Math.min(panel.width - screenMargin * 2, Style.space(820))
  readonly property int toolbarHeight: headerHeight + tabHeight + headerSpacing * 2
  readonly property int cardHeight: Math.min(panel.height - screenMargin * 2, inset * 2 + toolbarHeight + cellHeight + Style.space(26))

  function open() {
    root.selectedIndex = 0
    if (root.appLibrary) {
      root.appLibrary.refreshIcons()
      if (typeof root.appLibrary.refreshVersions === "function")
        root.appLibrary.refreshVersions()
    }
    // The cells from last time are reused when nothing changed, so the grid
    // opens with its icons already drawn.
    if (root.appsStale || root.filterText !== "" || root.categoryIndex !== 0 || root.apps.length === 0) {
      root.filterText = ""
      root.categoryIndex = 0
      root.rebuild()
    }
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    if (root.dragging && root.dock) root.dock.endExternalDrag()
    root.opened = false
    root.uninstallEntry = null
    root.dragging = false
    root.dragEntry = null
    root.menuEntry = null
  }

  function dragTo(entry, point) {
    if (!root.dragging) {
      root.menuEntry = null
      root.dragEntry = entry
      root.dragging = true
    }
    root.dragPoint = point
    if (root.dock) root.dock.moveExternalDrag(panel.screen, point.x, point.y)
  }

  function dropDrag() {
    var entry = root.dragEntry
    if (entry && root.dock) root.dock.dropExternalDrag(panel.screen, root.dragPoint.x, root.dragPoint.y, String(entry.id || ""))
    root.close()
  }

  function requestUninstall(entry) {
    if (!entry) return
    root.menuEntry = null
    uninstallConfirm.selectedIndex = 1
    root.uninstallEntry = entry
  }

  function cancelUninstall() {
    root.uninstallEntry = null
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function confirmUninstall() {
    var entry = root.uninstallEntry
    root.uninstallEntry = null
    // The grid stays open: the app drops out of it once it is gone, and only
    // an uninstall that needs a terminal closes it.
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    if (entry && root.appLibrary) root.appLibrary.remove(entry.id, root.appLibrary.entryName(entry))
  }

  function openMenu(entry, point) {
    root.menuEntry = entry
    root.menuPoint = point
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function rebuild() {
    root.appsStale = false
    var rows = root.appLibrary ? root.appLibrary.sortedEntries(root.filterText) : []
    root.apps = rows.map(function(row) { return row.entry })
    if (root.categoryIndex > 0) {
      var ids = root.categories[root.categoryIndex].ids
      root.apps = root.apps.filter(function(entry) {
        return ids.some(function(id) { return (entry.categories || []).includes(id) })
      })
    }
    root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.apps.length - 1))
  }

  function setFilter(text) {
    root.filterText = text
    root.selectedIndex = 0
    root.rebuild()
  }

  function selectCategory(index) {
    root.categoryIndex = index
    root.menuEntry = null
    root.selectedIndex = 0
    root.rebuild()
  }

  function select(delta) {
    if (root.apps.length === 0) return
    root.menuEntry = null
    root.selectedIndex = (root.selectedIndex + delta + root.apps.length) % root.apps.length
  }

  function launch(index) {
    var entry = root.apps[index]
    if (!entry) return
    root.close()
    if (root.dock) root.dock.launchEntry(entry)
    else if (root.appLibrary) root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
    else Util.execDetached("uwsm-app -- gtk-launch " + Util.shellQuote(String(entry.id || "").replace(/\.desktop$/, "") + ".desktop"))
  }

  FontMetrics {
    id: labelMetrics
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
  }

  FontMetrics {
    id: versionMetrics
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.caption
  }

  // Apps installed or removed while the grid is closed are picked up when it
  // next opens.
  property bool appsStale: false

  Connections {
    target: root.appLibrary
    function onAppsChanged() {
      if (root.opened) root.rebuild()
      else root.appsStale = true
    }
    function onRemovalNeedsTerminal() {
      if (root.opened) root.close()
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-dock-apps"
    Rectangle {
      anchors.fill: parent
      color: Util.alpha(Commons.Color.menu.scrim, 0.20)
      opacity: root.dragging ? 0 : 1

      Behavior on opacity {
        id: scrimFade
        NumberAnimation { duration: Style.duration(scrimFade.targetValue > 0 ? 150 : 100); easing.type: Easing.OutCubic }
      }
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: {
        if (root.menuEntry) root.menuEntry = null
        else root.close()
      }
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      anchors.centerIn: parent
      radius: Style.space(24)
      color: Commons.Color.popups.background
      borderSpec: Border.flat(Util.alpha(Commons.Color.accent, 0.85), root.borderWidth)
      padding: root.contentMargin
      opacity: root.dragging ? 0 : 1

      Behavior on opacity {
        id: cardFade
        NumberAnimation { duration: Style.duration(cardFade.targetValue > 0 ? 150 : 100); easing.type: Easing.OutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.menuEntry = null
      }

      ConfirmDialog {
        id: uninstallConfirm

        anchors.fill: parent
        opened: !!root.uninstallEntry
        z: 10
        message: Commons.I18n.t("common.uninstallConfirm").arg(root.uninstallEntry && root.appLibrary ? root.appLibrary.entryName(root.uninstallEntry) : "")
        confirmText: Commons.I18n.t("common.uninstall")
        background: Commons.Color.menu.background
        foreground: Commons.Color.menu.text
        scrim: Commons.Color.menu.scrim
        selectedBackground: Commons.Color.menu.selectedBackground
        selectedText: Commons.Color.menu.selectedText
        fontFamily: Style.font.menuFamily
        cornerRadius: Style.cornerRadius
        onCanceled: root.cancelUninstall()
        onConfirmed: root.confirmUninstall()
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (root.uninstallEntry) {
            if (uninstallConfirm.handleKey(event)) event.accepted = true
            return
          }
          if (event.key === Qt.Key_Delete) {
            root.requestUninstall(root.apps[root.selectedIndex])
          } else if (event.key === Qt.Key_Escape) {
            if (root.menuEntry) root.menuEntry = null
            else if (root.filterText) root.setFilter("")
            else root.close()
          } else if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
            root.selectCategory((root.categoryIndex + 1) % root.categories.length)
          } else if (Util.editsFilter(event, root.filterText)) {
            root.setFilter(Util.editedFilter(event, root.filterText))
          } else if (Util.readingKey(event) === Qt.Key_Left) {
            root.select(-1)
          } else if (Util.readingKey(event) === Qt.Key_Right) {
            root.select(1)
          } else if (event.key === Qt.Key_Up) {
            root.select(-1)
          } else if (event.key === Qt.Key_Down) {
            root.select(1)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.launch(root.selectedIndex)
          } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
            root.setFilter(root.filterText + event.text)
          } else {
            return
          }
          event.accepted = true
        }
      }

      Column {
        width: card.width - card.contentLeftInset - card.contentRightInset
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: card.contentTopInset
        anchors.bottomMargin: card.contentBottomInset
        spacing: root.headerSpacing

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.min(parent.width, Style.space(400))
          height: root.headerHeight
          radius: height / 2
          color: Util.alpha(Commons.Color.menu.text, 0.08)
          border.width: Style.spacing.hairline
          border.color: Util.alpha(Commons.Color.menu.text, 0.14)

          Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.spacing.controlPaddingX
            anchors.rightMargin: Style.spacing.controlPaddingX
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.filterText || Commons.I18n.t("dock.searchApps")
            color: Commons.Color.menu.text
            opacity: root.filterText ? 1 : 0.58
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.heading
            elide: Text.ElideRight
          }
        }

        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.min(parent.width, Style.space(660))
          height: root.tabHeight
          spacing: Style.spacing.xs

          Repeater {
            model: root.categories

            Rectangle {
              required property var modelData
              required property int index
              readonly property bool current: index === root.categoryIndex
              width: (parent.width - parent.spacing * (root.categories.length - 1)) / root.categories.length
              height: root.tabHeight
              radius: height / 2
              color: current ? Util.alpha(Commons.Color.accent, 0.20)
                : tabMouse.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.08) : "transparent"

              Text {
                anchors.fill: parent
                anchors.margins: Style.spacing.xs
                textFormat: Text.PlainText
                text: modelData.label
                color: current ? Commons.Color.accent : Commons.Color.menu.text
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
              }

              MouseArea {
                id: tabMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.selectCategory(index)
              }
            }
          }
        }

        Item {
          width: parent.width
          height: Math.max(0, parent.height - root.toolbarHeight)

          PathView {
            id: carousel
            anchors.fill: parent
            model: root.apps
            clip: true
            interactive: false
            pathItemCount: 5
            currentIndex: root.selectedIndex
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: Style.duration(180)

            path: Path {
              startX: 0
              startY: carousel.height / 2
              PathAttribute { name: "cardScale"; value: 0.72 }
              PathLine { x: carousel.width / 2; y: carousel.height / 2 }
              PathAttribute { name: "cardScale"; value: 1.08 }
              PathLine { x: carousel.width; y: carousel.height / 2 }
              PathAttribute { name: "cardScale"; value: 0.72 }
            }

            WheelHandler {
              target: null
              onWheel: function(event) {
                var delta = event.angleDelta.x || event.angleDelta.y
                if (delta) root.select(delta < 0 ? 1 : -1)
                event.accepted = true
              }
            }

            delegate: Item {
              id: cell

              required property int index
              required property var modelData
              readonly property bool selected: index === root.selectedIndex
              property point pressPoint
              // A press that wanders is a drag in the making, not a click.
              property bool moved: false

              width: Math.min(Style.space(154), carousel.width / 4.6)
              height: root.cellHeight
              scale: PathView.cardScale ?? 1
              opacity: selected ? 1 : 0.55
              z: selected ? 1 : 0

              Rectangle {
                anchors.fill: parent
                radius: Style.space(22)
                color: cell.selected ? Util.alpha(Commons.Color.menu.background, 0.96)
                  : Util.alpha(Commons.Color.menu.text, 0.075)
                border.width: cell.selected ? Style.space(2) : 0
                border.color: Commons.Color.accent
              }

              Item {
                anchors.fill: parent
                layer.enabled: !cell.selected
                layer.effect: MultiEffect {
                  blurEnabled: true
                  blurMax: 12
                  blur: 0.48
                }

                Image {
                  id: icon
                  anchors.horizontalCenter: parent.horizontalCenter
                  y: root.cellPadding
                  width: root.iconSize
                  height: root.iconSize
                  sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                  source: root.appLibrary ? root.appLibrary.iconSource(cell.modelData.icon) : Quickshell.iconPath(cell.modelData.icon || "application-x-executable", true)
                  fillMode: Image.PreserveAspectFit
                  // Loaded with the cell, from Qt's image cache after the first
                  // open, so icons do not pop in after the grid has appeared.
                  asynchronous: false
                  smooth: true
                  mipmap: true
                }

                Text {
                  anchors.centerIn: icon
                  textFormat: Text.PlainText
                  text: "󰀻"
                  visible: icon.status === Image.Null || icon.status === Image.Error
                  color: Commons.Color.accent
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.displayLarge
                }

                Text {
                  id: label
                  anchors.top: icon.bottom
                  anchors.topMargin: Style.spacing.md
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: parent.width - (root.cellGutter + Style.spacing.md) * 2
                  textFormat: Text.PlainText
                  text: root.appLibrary ? root.appLibrary.entryName(cell.modelData) : (cell.modelData.name || cell.modelData.id || "")
                  color: cell.selected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.body
                  horizontalAlignment: Text.AlignHCenter
                  verticalAlignment: Text.AlignTop
                  wrapMode: Text.Wrap
                  maximumLineCount: 2
                  elide: Text.ElideRight
                }

                // The focused app reveals its version beneath its name.
                Text {
                  anchors.top: label.bottom
                  anchors.topMargin: Style.spacing.xs * 2
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: label.width
                  visible: cell.selected
                  textFormat: Text.PlainText
                  text: root.appLibrary && typeof root.appLibrary.version === "function"
                    ? root.appLibrary.version(cell.modelData) : ""
                  color: Commons.Color.menu.text
                  opacity: 0.58
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.caption
                  horizontalAlignment: Text.AlignHCenter
                  elide: Text.ElideRight
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                preventStealing: true
                onPressed: function(event) {
                  cell.moved = false
                  cell.pressPoint = Qt.point(event.x, event.y)
                }
                onPositionChanged: function(event) {
                  if (!(pressedButtons & Qt.LeftButton)) return
                  if (!cell.moved && Math.hypot(event.x - cell.pressPoint.x, event.y - cell.pressPoint.y) > Style.space(4)) cell.moved = true
                  if (cell.moved) root.dragTo(cell.modelData, cell.mapToItem(panel.contentItem, event.x, event.y))
                }
                onReleased: function(event) {
                  if (root.dragging && event.button === Qt.LeftButton) root.dropDrag()
                }
                onCanceled: if (root.dragging) root.close()
                onClicked: function(event) {
                  if (cell.moved) return
                  if (event.button === Qt.RightButton) {
                    root.openMenu(cell.modelData, cell.mapToItem(panel.contentItem, event.x, event.y))
                    return
                  }
                  root.menuEntry = null
                  if (cell.selected) root.launch(cell.index)
                  else root.selectedIndex = cell.index
                }
              }
            }
          }

          Text {
            anchors.centerIn: parent
            visible: root.apps.length === 0
            textFormat: Text.PlainText
            text: Commons.I18n.t("dock.noAppsMatch").arg(root.filterText)
            color: Commons.Color.menu.text
            opacity: 0.7
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.title
          }
        }
      }
    }
    // The dragged app's icon, under the pointer.
    Image {
      visible: root.dragging && !!root.dragEntry
      x: root.dragPoint.x - width / 2
      y: root.dragPoint.y - height / 2
      width: root.iconSize
      height: root.iconSize
      sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
      source: root.dragEntry && root.appLibrary ? root.appLibrary.iconSource(root.dragEntry.icon) : ""
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
    }

    // Right-click on an app: open it, or keep it in the dock or take it out.
    BorderSurface {
      id: menu

      readonly property var entry: root.menuEntry
      readonly property bool pinned: !!entry && !!root.dock && root.dock.isPinned(String(entry.id || ""))

      visible: !!entry && !root.dragging
      width: Math.max(Style.space(160), menuColumn.implicitWidth) + padding * 2
      height: menuColumn.implicitHeight + padding * 2
      // Opens along the reading direction from the pointer.
      x: LayoutMirroring.enabled
        ? Math.max(Style.gapsOut, root.menuPoint.x - width)
        : Math.min(root.menuPoint.x, panel.width - width - Style.gapsOut)
      y: Math.min(root.menuPoint.y, panel.height - height - Style.gapsOut)
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
      padding: Style.spacing.sm

      Column {
        id: menuColumn
        x: menu.contentLeftInset
        y: menu.contentTopInset
        width: menu.width - menu.contentLeftInset - menu.contentRightInset

        MenuRow {
          text: Commons.I18n.t("dock.open")
          onTriggered: {
            var entry = menu.entry
            root.close()
            if (entry && root.dock) root.dock.launchEntry(entry)
            else if (entry && root.appLibrary) root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
          }
        }

        MenuRow {
          visible: !!root.dock
          text: menu.pinned ? Commons.I18n.t("dock.removeFromDock") : Commons.I18n.t("dock.keepInDock")
          onTriggered: {
            if (root.dock && menu.entry) root.dock.setPinned(String(menu.entry.id || ""), !menu.pinned)
            root.menuEntry = null
          }
        }

        MenuRow {
          text: Commons.I18n.t("dock.uninstall")
          onTriggered: root.requestUninstall(menu.entry)
        }
      }
    }
  }

  component MenuRow: Rectangle {
    id: row

    property string text: ""
    signal triggered()

    width: parent ? parent.width : 0
    height: visible ? Style.spacing.popupRowHeight : 0
    radius: Style.cornerRadius
    color: rowMouse.containsMouse ? Style.hoverFill : "transparent"

    Text {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.leftMargin: Style.spacing.controlPaddingX
      textFormat: Text.PlainText
      text: row.text
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: row.triggered()
    }
  }
}
