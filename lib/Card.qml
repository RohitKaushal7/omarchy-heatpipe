import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "words.js" as Words

// What the panel shows. `host` is Panel.qml's root: it has the data, the cursor and what can be done.
PanelKeyCatcher {
  id: card
  required property var host

  readonly property var detail: host.detail
  readonly property var machines: detail ? detail.machines : []
  readonly property color ink: Commons.Color.popups.text
  readonly property color dim: Qt.darker(ink, 1.55)
  readonly property bool single: machines.length === 1
  // How far the light behind a chosen line reaches beyond its text.
  readonly property real reach: Style.space(6)

  implicitHeight: layout.implicitHeight
  anchors.fill: parent

  function reset() { flick.contentY = 0 }

  onCloseRequested: if (host.pending) host.pending = null; else host.close()
  onTabRequested: function(direction) {
    if (host.pending) confirm.selectedIndex = 1 - confirm.selectedIndex
    else host.switchPanel(direction)
  }
  onMoveRequested: function(dx, dy) {
    if (host.pending) { if (dx !== 0) confirm.selectedIndex = 1 - confirm.selectedIndex }
    else if (dy !== 0) host.moveCursor(dy)
  }
  onActivateRequested: {
    if (!host.pending) host.openPage()
    else if (confirm.selectedIndex === 1) host.confirm()
    else host.pending = null
  }
  onDeleteRequested: if (!host.pending) host.ask(host.canStop ? "stop" : "delete")
  onTextKey: function(t) {
    if (host.pending) {
      if (t === "y") host.confirm()
      else if (t === "n") host.pending = null
    } else if (t === "x") host.ask("stop")
    else if (t === "d") host.ask("delete")
    else if (t === "o") host.openPage()
    else if (t === "t") host.turn()
  }

  // The panel's colours of load: the mark has them already.
  Mark { id: shades; visible: false; inTheme: card.host.inTheme; ink: card.ink }
  function coreColor(m, i) {
    if (m.state === "idle") return shades.inTheme ? Util.alpha(card.ink, 0.35) : "#54329a"
    return i < m.cores.length ? shades.shade(m.cores[i]) : Util.alpha(card.ink, 0.12)
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: card.ink
    font.family: card.host.fontFamily
    font.pixelSize: Style.font.body
  }
  component Small: Label {
    color: card.dim
    font.pixelSize: Style.font.caption
  }
  // A name on the left, a word more about it in small, and what goes with it on the right. The small word gives way first, then the name.
  component Pair: Item {
    id: pair
    property string name: ""
    property string note: ""
    property string value: ""
    property color nameColor: card.ink
    property color valueColor: card.dim
    property bool strong: false
    property real size: Style.font.body
    property real tracking: 0
    readonly property real lineHeight: nameText.implicitHeight
    readonly property real room: Math.max(0, pair.width - valueText.implicitWidth - Style.space(10))
    width: parent ? parent.width : 0
    implicitHeight: Math.max(nameText.implicitHeight, valueText.implicitHeight)
    Label {
      id: nameText
      width: Math.min(implicitWidth, pair.room)
      text: pair.name
      color: pair.nameColor
      font.pixelSize: pair.size
      font.bold: pair.strong
      font.letterSpacing: pair.tracking
      elide: Text.ElideRight
    }
    Small {
      anchors.left: nameText.right
      anchors.leftMargin: Style.space(8)
      anchors.baseline: nameText.baseline
      width: Math.min(implicitWidth, pair.room - nameText.width - Style.space(8))
      // (two letters and a dot say nothing)
      visible: text !== "" && width > Math.min(implicitWidth - 1, Style.space(24))
      text: pair.note
      elide: Text.ElideRight
    }
    Label {
      id: valueText
      anchors.right: parent.right
      anchors.baseline: nameText.baseline
      text: pair.value
      color: pair.valueColor
      font.pixelSize: pair.size
    }
  }
  component Head: Pair {
    nameColor: Qt.darker(card.ink, 1.4)
    size: Style.font.caption
    strong: true
    tracking: 1.2
  }

  Column {
    id: layout
    width: parent.width
    spacing: Style.space(12)

    PanelHero {
      width: parent.width
      title: "heatpipe"
      meta: Words.headline(card.detail, card.host.mark, card.host.isOff)
      foreground: card.ink
      fontFamily: card.host.fontFamily
      iconComponent: Mark {
        width: Style.font.display
        height: width
        shows: card.host.mark
        crossed: card.host.isOff
        heat: card.detail ? card.detail.glance.heat : (card.host.glance ? card.host.glance.heat : [])
        inTheme: card.host.inTheme
        ink: card.ink
        urgent: card.host.urgent
      }
      trailingControl: Row {
        spacing: Style.space(6)
        Label {
          anchors.verticalCenter: parent.verticalCenter
          text: Words.figure(card.detail, card.host.now)
          font.pixelSize: Style.font.displayLarge
          font.bold: true
        }
        ToggleSwitch {
          id: power
          anchors.verticalCenter: parent.verticalCenter
          checked: !card.host.isOff
          busy: card.host.busyKey !== ""
          foreground: card.ink
          onToggled: card.host.turn()
          PanelToolTip {
            visible: power.containsMouse
            fontFamily: card.host.fontFamily
            text: card.host.isOff ? "Turn heatpipe on" : "Turn heatpipe off: commands run here"
          }
        }
      }
    }

    // What only a person can put right, then what came of the last thing done here.
    Repeater {
      model: card.detail ? card.detail.needs : []
      Small {
        required property string modelData
        width: layout.width
        text: modelData
        color: card.host.urgent
        wrapMode: Text.Wrap
      }
    }
    Small {
      width: parent.width
      visible: text !== ""
      text: card.host.failure || card.host.notice
      color: card.host.failure !== "" || card.host.noticeIsError ? card.host.urgent : card.dim
      wrapMode: Text.Wrap
    }

    PanelSeparator { visible: card.machines.length > 0; foreground: card.ink }

    Flickable {
      id: flick
      visible: card.machines.length > 0
      x: -card.reach
      width: parent.width + 2 * card.reach
      height: Math.min(list.implicitHeight, Style.space(400))
      contentHeight: list.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height
      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

      function reveal(item) {
        var top = item.mapToItem(list, 0, 0).y
        if (top < contentY) contentY = top
        else if (top + item.height > contentY + height) contentY = top + item.height - height
      }

      Column {
        id: list
        x: card.reach
        width: flick.width - 2 * card.reach
        spacing: Style.space(12)

        // By number, not by the list itself: that is a new one every second, and everything would be built anew.
        Repeater {
          model: card.machines.length
          MachineBlock {}
        }
      }
    }

    PanelSeparator { visible: today.visible; foreground: card.ink }
    Column {
      id: today
      visible: !!card.detail
      width: parent.width
      spacing: Style.space(6)
      Head {
        name: "TODAY"
        value: card.detail && card.detail.today.upMs > 0 ? Words.span(card.detail.today.upMs) + " up" : "no machine yet"
      }
      DayRow { width: parent.width }
    }

    PanelSeparator { visible: last.visible; foreground: card.ink }
    Column {
      id: last
      visible: !!card.detail && card.detail.last.length > 0
      width: parent.width
      spacing: Style.space(6)
      Head { name: "LAST" }
      Repeater {
        model: card.detail ? card.detail.last.length : 0
        Item {
          id: old
          required property int index
          readonly property var run: card.detail ? card.detail.last[index] : null
          width: last.width
          implicitHeight: line.implicitHeight
          Label {
            text: !old.run ? "" : old.run.code === 0 ? "✓" : "✗"
            color: old.run && old.run.code === 0 ? card.dim : card.host.urgent
          }
          Pair {
            id: line
            x: Style.space(20)
            width: parent.width - x
            name: old.run ? old.run.command : ""
            nameColor: Qt.darker(card.ink, 1.2)
            value: old.run ? Words.clock(old.run.ms) : ""
          }
        }
      }
    }

    PanelSeparator { visible: month.visible; foreground: card.ink }
    Column {
      id: month
      // (an older heatpipe doesn't say it for each account)
      readonly property var accounts: card.detail && card.detail.month ? card.detail.month : []
      visible: accounts.length > 0
      width: parent.width
      spacing: Style.space(6)
      Head { name: "THIS MONTH" }
      Repeater {
        model: month.accounts.length
        Pair {
          required property int index
          readonly property var account: month.accounts[index]
          name: account ? account.account : ""
          nameColor: Qt.darker(card.ink, 1.2)
          value: account ? Words.spentLine(account) : ""
        }
      }
    }

    PanelSeparator { visible: keys.visible; foreground: card.ink }
    // Only what does something now.
    Small {
      id: keys
      visible: !!card.detail
      text: (card.host.canStop ? "x stop   " : "") + (card.host.canDelete ? "d delete   " : "") + (card.host.targets.length > 0 && !card.host.target ? "↓ choose   " : "") + (card.host.isOff ? "t turn on   " : "t turn off   ") + "↵ full page"
    }
  }

  ConfirmDialog {
    id: confirm
    anchors.fill: parent
    // (all of the panel, with the light of a chosen line)
    anchors.margins: -Style.spacing.popupPadding
    z: 10
    opened: !!card.host.pending
    message: card.host.pending ? card.host.pending.text : ""
    confirmText: card.host.pending ? card.host.pending.verb : ""
    background: Commons.Color.popups.background
    foreground: card.ink
    fontFamily: card.host.fontFamily
    // The safe answer is the one that is chosen already.
    onOpenedChanged: if (opened) selectedIndex = 0
    onCanceled: card.host.pending = null
    onConfirmed: card.host.confirm()
  }

  // One that the cursor can be on: it lights up, and scrolls into view.
  component Spot: CursorSurface {
    id: spot
    property string key: ""
    x: -card.reach
    width: (parent ? parent.width : 0) + 2 * card.reach
    foreground: card.ink
    hasCursor: key !== "" && card.host.cursorKey === key
    opacity: key !== "" && card.host.busyKey === key ? 0.45 : 1
    onHasCursorChanged: if (hasCursor && !mouse.containsMouse) flick.reveal(spot)
    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      onEntered: if (spot.key !== "") card.host.cursorKey = spot.key
    }
  }

  // A machine heads what runs on it.
  component MachineBlock: Column {
    id: block
    required property int index
    readonly property var machine: card.machines[index] || ({ name: "", short: "", state: "", runs: [], cores: [], cpus: 0, own: false, dollars: null })
    readonly property int count: Math.max(machine.cpus || 0, machine.cores.length)
    // Alone it has room for large ones, in rows of eight or sixteen.
    readonly property int columns: Math.max(1, !card.single || count <= 8 ? count : count <= 16 ? Math.ceil(count / 2) : 16)
    width: parent ? parent.width : 0
    spacing: Style.space(6)

    Spot {
      key: "m " + block.machine.name
      implicitHeight: title.implicitHeight + Style.space(6)
      Pair {
        id: title
        anchors.verticalCenter: parent.verticalCenter
        x: card.reach
        width: parent.width - 2 * x
        name: block.machine.short
        note: Words.accountOf(block.machine)
        strong: true
        value: Words.machineLine(block.machine, card.host.now)
      }
    }

    Grid {
      id: cores
      visible: block.count > 0
      columns: block.columns
      readonly property int gap: block.columns > 24 ? 1 : 2
      columnSpacing: gap
      rowSpacing: gap
      readonly property real side: (block.width - gap * (block.columns - 1)) / block.columns
      Repeater {
        model: block.count
        Rectangle {
          required property int index
          width: cores.side
          height: Style.space(card.single ? 14 : 7)
          color: card.coreColor(block.machine, index)
          Behavior on color { ColorAnimation { duration: Style.duration(240) } }
        }
      }
    }

    Pair {
      visible: card.single && block.machine.cores.length > 0
      name: visible ? Words.coresUsed(block.machine).toFixed(1) + " of " + block.count + " cores" : ""
      nameColor: card.dim
      value: visible && block.machine.ram && block.machine.memory ? Words.gigabytes(block.machine.ram) + " of " + Words.gigabytes(block.machine.memory) + " GB" : ""
    }

    Repeater {
      model: block.machine.runs.length
      Spot {
        id: row
        required property int index
        readonly property var run: block.machine.runs[index] || ({ id: null, command: "", project: "", at: 0, cores: null, waits: null })
        key: run.id ? "r " + run.id : ""
        implicitHeight: texts.implicitHeight + Style.space(6)
        Rectangle {
          x: card.reach + Style.space(1)
          y: texts.y + (what.lineHeight - height) / 2
          width: Style.space(7)
          height: width
          radius: width / 2
          color: row.run.waits ? "transparent" : shades.inTheme ? card.ink : "#fa801a"
          border.width: row.run.waits ? 1 : 0
          border.color: shades.cold
        }
        Column {
          id: texts
          x: card.reach + Style.space(20)
          width: parent.width - x - card.reach
          anchors.verticalCenter: parent.verticalCenter
          Pair {
            id: what
            name: row.run.command
            strong: true
            value: Words.clock(card.host.now - row.run.at)
            valueColor: card.ink
          }
          Small {
            width: parent.width
            text: Words.runLine(row.run)
            elide: Text.ElideRight
          }
        }
      }
    }
  }

  // Midnight to midnight. Where nothing was up there is only the ground, and what is still to come is darker.
  component DayRow: Item {
    id: row
    implicitHeight: Style.space(6)
    readonly property real passed: card.detail ? card.detail.today.steps.length / 288 : 0
    Rectangle {
      width: Math.round(row.width * row.passed)
      height: parent.height
      color: Util.alpha(card.ink, 0.13)
    }
    Rectangle {
      x: Math.round(row.width * row.passed)
      width: row.width - x
      height: parent.height
      color: Util.alpha(card.ink, 0.05)
    }
    Repeater {
      model: card.host.day
      Rectangle {
        required property var modelData
        x: Math.round(row.width * modelData.from)
        width: Math.max(1, Math.round(row.width * modelData.to) - x)
        height: row.height
        color: modelData.load < 3 ? (shades.inTheme ? Util.alpha(card.ink, 0.3) : "#3a2a62") : shades.shade(modelData.load)
      }
    }
    MouseArea {
      id: over
      anchors.fill: parent
      anchors.margins: -Style.space(4)
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
      readonly property int step: Math.max(0, Math.min(287, Math.floor((mouseX - Style.space(4)) / row.width * 288)))
      readonly property var load: card.detail ? card.detail.today.steps[step] : undefined
      PanelToolTip {
        visible: over.containsMouse && over.load !== undefined
        fontFamily: card.host.fontFamily
        text: Words.two(Math.floor(over.step / 12)) + ":" + Words.two(over.step % 12 * 5) + "  " + (over.load === undefined || over.load < 0 ? "nothing up" : over.load < 3 ? "idle" : over.load + "% of the cores")
      }
    }
  }
}
