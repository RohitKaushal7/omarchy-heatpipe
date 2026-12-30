// heatpipe on the bar: its mark, coloured by what the machines do, and a panel with the machines, their commands and the day.
//
// The bar costs nothing while nothing happens. heatpipe's daemon keeps a small file in memory, and the system says when it changes
// (lib/words.js knows what is in it). Only an open panel runs a program, `heatpipe status --follow`, which ends when it closes.
//
// Button and panel live together on Ui/Panel, like the other dev.reuk widgets, so SUPER + CTRL + <n> and Tab between panels work.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "lib"
import "lib/words.js" as Words

Panel {
  id: root
  moduleName: "dev.reuk.heatpipe"
  ipcTarget: "dev.reuk.heatpipe"
  // The shell already routes summon, hide and toggle to bar widgets.
  manageIpc: false

  readonly property color ink: bar ? bar.barForeground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property bool inTheme: String(setting("colors", "Heat")).toLowerCase() === "theme"
  readonly property bool hideWhenIdle: flag("hideWhenIdle", false)

  // A setting written from the command line without --json arrives as the string "false".
  function flag(name, fallback) {
    var value = setting(name, fallback)
    return typeof value === "string" ? value.trim().toLowerCase() === "true" : value === true
  }

  // --------------------------------------------------------------- the bar

  readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || ""
  WatchedFile {
    id: file
    path: root.runtime === "" ? "" : root.runtime + "/heatpipe.json"
  }
  readonly property var glance: Words.parse(file.text)
  onGlanceChanged: root.now = Date.now()
  // This file is there while heatpipe is turned off, also after a restart, when nothing of heatpipe has run yet.
  WatchedFile {
    id: offFile
    path: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/heatpipe/off"
  }
  readonly property bool isOff: offFile.text !== ""

  // The time as far as anything shown here goes by it. It only moves when something asks for it.
  property double now: Date.now()
  readonly property string mark: Words.markState(root.glance, root.now)

  // One look when the file would be too old to believe. It is written again before that, unless the daemon is gone.
  Timer {
    interval: Words.freshFor(root.glance, root.now)
    running: interval > 0 && root.mark !== "none"
    onTriggered: root.now = Date.now()
  }

  implicitWidth: button.visible ? button.implicitWidth : 0
  implicitHeight: button.visible ? button.implicitHeight : 0

  // (the shared button, so that the mark is as large as every other icon)
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    hasVisualContent: !root.hideWhenIdle || root.mark !== "none" || root.isOff || root.opened
    tooltipText: Words.tooltip(root.glance, root.mark, root.now, root.isOff)
    // (before the tooltip is shown, so that it counts from this moment)
    onTooltipHoveredChanged: if (tooltipHovered) root.now = Date.now()
    onPressed: function(which) {
      if (which === Qt.RightButton) root.openPage()
      else root.toggle()
    }

    iconComponent: Mark {
      small: true
      width: Style.bar.iconSize
      height: width
      shows: root.mark
      crossed: root.isOff
      heat: root.glance ? root.glance.heat : []
      inTheme: root.inTheme
      ink: root.ink
      urgent: root.urgent
    }
  }

  // ------------------------------------------------------------- the panel

  property var detail: null
  property double detailAt: 0
  // The day's row as text, so that it is only drawn anew when it has changed.
  property string dayText: ""
  property var day: []
  property string failure: ""

  function take(line) {
    var got = Words.parse(line)
    if (!got || !got.glance) return
    root.now = Date.now()
    root.failure = ""
    root.detail = got
    root.detailAt = root.now
    var text = JSON.stringify(got.today.steps)
    if (text === root.dayText) return
    root.dayText = text
    root.day = Words.stretches(got.today.steps, 288)
  }

  onOpenedChanged: {
    root.now = Date.now()
    // (a file can't be watched while its folder isn't there, as before heatpipe was ever set up)
    offFile.reread()
    if (root.opened) {
      root.cursorKey = ""
      // What was up then may be gone. What is over stays over.
      if (root.detail && root.detail.machines.length > 0 && root.now - root.detailAt > 3000) root.detail = null
      if (panel.loadedContent) panel.loadedContent.reset()
    } else {
      root.pending = null
      root.notice = ""
      root.failure = ""
    }
  }

  Process {
    id: follower
    command: ["heatpipe", "status", "--follow"]
    running: root.opened
    stdout: SplitParser { onRead: function(line) { root.take(line) } }
    onRunningChanged: {
      if (running || !root.opened) return
      root.failure = root.detailAt > 0 ? "heatpipe status --follow ended. Trying again." : "heatpipe doesn't start. Is it installed, and new enough for status --follow?"
      again.restart()
    }
  }
  Timer {
    id: again
    interval: 3000
    onTriggered: if (root.opened) follower.running = true
  }
  Timer {
    interval: 1000
    repeat: true
    running: root.opened
    onTriggered: root.now = Date.now()
  }

  // ----------------------------------------------------------- the pointer

  // By name, not by place: a command that ends above it would otherwise slide it onto another one.
  property string cursorKey: ""
  readonly property var targets: {
    var list = []
    var ms = root.detail ? root.detail.machines : []
    for (var i = 0; i < ms.length; i++) {
      list.push({ key: "m " + ms[i].name, machine: ms[i], run: null })
      for (var k = 0; k < ms[i].runs.length; k++)
        if (ms[i].runs[k].id) list.push({ key: "r " + ms[i].runs[k].id, machine: ms[i], run: ms[i].runs[k] })
    }
    return list
  }
  readonly property var target: {
    for (var i = 0; i < root.targets.length; i++) if (root.targets[i].key === root.cursorKey) return root.targets[i]
    return null
  }
  function moveCursor(dy) {
    if (root.targets.length === 0) return
    var at = -1
    for (var i = 0; i < root.targets.length; i++) if (root.targets[i].key === root.cursorKey) at = i
    var next = at < 0 ? (dy > 0 ? 0 : root.targets.length - 1) : Math.max(0, Math.min(root.targets.length - 1, at + dy))
    root.cursorKey = root.targets[next].key
  }

  // ----------------------------------------------------------- what it does

  // What was asked for and waits for a yes.
  property var pending: null
  property string busyKey: ""
  property string notice: ""
  property bool noticeIsError: false

  function openPage() {
    Quickshell.execDetached(["omarchy-launch-or-focus-tui", "--app-id=org.omarchy.heatpipe", "heatpipe", "status"])
    root.close()
  }
  readonly property bool canStop: !!root.target && !!root.target.run
  readonly property bool canDelete: !!root.target && !root.target.machine.own && root.target.machine.name.indexOf("heatpipe-") === 0
  function ask(what) {
    if (root.busyKey !== "" || (what === "stop" ? !root.canStop : !root.canDelete)) return
    var t = root.target
    var n = t.machine.runs.filter(function(r) { return !r.waits }).length
    root.pending = what === "stop"
      ? { key: t.key, verb: "Stop", text: "Stop " + t.run.command + "?", command: ["heatpipe", "stop", t.run.id] }
      : { key: "m " + t.machine.name, verb: "Delete", text: "Delete " + t.machine.short + "?" + (n > 0 ? " It is running " + Words.count(n, "command") + "." : ""),
          command: ["heatpipe", "down", "--force", t.machine.name] }
  }
  function confirm() {
    var p = root.pending
    root.pending = null
    if (!p || actor.running) return
    root.busyKey = p.key
    actor.command = p.command
    actor.running = true
  }
  function turn() {
    if (actor.running || root.pending) return
    root.busyKey = "turn"
    actor.command = ["heatpipe", root.isOff ? "on" : "off"]
    actor.running = true
  }
  function say(text, isError) {
    root.notice = text.replace(/^heatpipe: /, "").slice(0, 300)
    root.noticeIsError = isError
    noticeTimer.restart()
  }
  Process {
    id: actor
    stderr: StdioCollector { id: said }
    onExited: function(code) {
      root.busyKey = ""
      offFile.reread()
      root.say(said.text.trim().split("\n").pop() || (code === 0 ? "Done." : "That did not work."), code !== 0)
    }
  }
  Timer {
    id: noticeTimer
    interval: 6000
    onTriggered: root.notice = ""
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(720))
    content: Card { host: root }
  }
}
