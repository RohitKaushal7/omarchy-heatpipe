#!/usr/bin/env bash
# Draws the panel in every state of tests/states.json without a window, and says what QML complained about:
#   tests/look.sh OUT_DIR [Heat|Theme] [CURSOR_KEY]
# STATES is another file of states, and SCALE another size than twice as large.
# (omarchy agent look plugin shows the icon on the bar)
set -euo pipefail
plugin=$(realpath "$(dirname "$0")/..")
out=$(mkdir -p "$1" && realpath "$1"); colors=${2:-Heat}; cursor=${3:-}
states=$(realpath "${STATES:-$plugin/tests/states.json}"); scale=${SCALE:-2}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/config"
for item in "${OMARCHY_PATH:-/usr/share/omarchy}"/shell/*; do
  [[ ${item##*/} == shell.qml ]] || ln -s "$item" "$work/config/"
done
cat > "$work/config/shell.qml" <<QML
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "file://$plugin/lib"
import "file://$plugin/lib/words.js" as Words

ShellRoot {
  id: root
  readonly property var all: JSON.parse(seen.text)
  readonly property var names: Object.keys(root.all.states)
  property int at: 0
  WatchedFile { id: seen; path: "$states" }

  // What Panel.qml is to the card.
  QtObject {
    id: host
    property var detail: root.all.states[root.names[root.at]]
    property var glance: detail.glance
    property string mark: glance.state
    property double now: root.all.now
    property var day: Words.stretches(detail.today.steps, 288)
    property bool inTheme: "$colors" === "Theme"
    property bool isOff: detail.isOff === true
    function turn() {}
    property color urgent: Commons.Color.urgent
    property string fontFamily: Style.font.family
    property string failure: ""
    property string notice: ""
    property bool noticeIsError: false
    property string cursorKey: "$cursor"
    property string busyKey: ""
    property var pending: null
    property var targets: detail.machines
    property var target: cursorKey === "" ? null : ({ run: cursorKey[0] === "r" ? {} : null })
    property bool canStop: cursorKey[0] === "r"
    property bool canDelete: cursorKey !== ""
  }
  FloatingWindow {
    implicitWidth: 460
    implicitHeight: 900
    color: Commons.Color.popups.background
    Rectangle {
      id: frame
      width: Style.space(360) + 2 * Style.spacing.popupPadding
      height: card.implicitHeight + 2 * Style.spacing.popupPadding
      color: Commons.Color.popups.background
      Item {
        x: Style.spacing.popupPadding
        y: x
        width: Style.space(360)
        height: card.implicitHeight
        Card { id: card; host: host }
      }
    }
  }
  Timer {
    interval: 700
    repeat: true
    running: true
    onTriggered: {
      running = false
      frame.grabToImage(function(got) {
        got.saveToFile("$out/" + root.names[root.at] + ".png")
        if (root.at === root.names.length - 1) return Qt.quit()
        root.at++
        running = true
      }, Qt.size(frame.width * $scale, frame.height * $scale))
    }
  }
}
QML
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE= \
  timeout 40 quickshell -p "$work/config" --no-color > "$work/log" 2>&1 < /dev/null || true
grep -E "WARN|ERROR" "$work/log" | grep -E "$plugin|$work" | sort -u | head -20 || true
ls "$out"
