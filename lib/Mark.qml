import QtQuick
import qs.Commons
import qs.Commons as Commons
import "words.js" as Words

// heatpipe's mark, alive: a base, the laptop, with six cores above it that take the colour of the machines' load.
//
// The logo is drawn on a grid of 14, which is no size of Omarchy's. So its gaps are redrawn for the two there are, and every edge falls on a
// whole pixel of a screen at twice the scale: 12 in the bar (Style.bar.iconSize), and 24 at the head of a panel (Style.font.display).
Item {
  id: mark

  // none, starting, running, idle or trouble.
  property string shows: "none"
  property var heat: []
  property bool inTheme: false
  property color ink: Commons.Color.foreground
  property color urgent: Commons.Color.urgent
  // For 12 rather than 24: the gaps are wider for their size, or a square this full would look larger than the icons beside it.
  property bool small: false
  // heatpipe is turned off: struck through, as Omarchy does with Tailscale.
  property bool crossed: false
  readonly property real cell: width * (small ? 3 / 12 : 7 / 24)
  readonly property real gap: width * (small ? 1.5 / 12 : 1.5 / 24)

  implicitWidth: small ? 12 : 24
  implicitHeight: implicitWidth

  // While a machine starts, the cores fill from the bottom, over and over.
  property int step: 0
  Timer {
    interval: 260
    repeat: true
    running: mark.shows === "starting" && mark.visible && !Style.reduceMotion
    onTriggered: mark.step = (mark.step + 1) % 8
    onRunningChanged: mark.step = 0
  }

  readonly property color cold: mark.inTheme ? Commons.Color.accent : "#5aa9d6"
  function shade(percent) {
    if (mark.inTheme) return Util.alpha(mark.ink, 0.2 + 0.8 * Math.min(1, percent / 100))
    var c = Words.heat(percent)
    return Qt.rgba(c[0], c[1], c[2], 1)
  }
  function core(i) {
    if (mark.shows === "trouble") return mark.urgent
    if (mark.shows === "idle") return mark.inTheme ? Util.alpha(mark.ink, 0.35) : "#54329a"
    if (mark.shows === "running") return mark.shade(mark.heat.length === 6 ? mark.heat[i] : 50)
    // The lower row, 3 to 5, comes first.
    if (mark.shows === "starting") return mark.step > (i + 3) % 6 ? mark.cold : Util.alpha(mark.ink, 0.18)
    return Util.alpha(mark.ink, 0.42)
  }
  readonly property color base: {
    if (mark.shows === "none") return Util.alpha(mark.ink, 0.42)
    if (mark.shows === "trouble") return mark.urgent
    if (mark.shows === "starting") return mark.cold
    return mark.inTheme ? mark.ink : "#7440d8"
  }

  Repeater {
    model: 6

    Rectangle {
      required property int index
      x: (index % 3) * (mark.cell + mark.gap)
      y: Math.floor(index / 3) * (mark.cell + mark.gap)
      width: mark.cell
      height: width
      radius: 0.175 * mark.cell
      color: mark.core(index)
      Behavior on color { ColorAnimation { duration: Style.duration(240) } }
    }
  }

  Rectangle {
    y: 2 * (mark.cell + mark.gap)
    width: mark.width
    height: mark.cell
    radius: 0.25 * mark.cell
    color: mark.base
    Behavior on color { ColorAnimation { duration: Style.duration(240) } }
  }

  // (at this length its ends stay within the square, so the bar doesn't make the mark smaller for it)
  Rectangle {
    visible: mark.crossed
    anchors.centerIn: parent
    anchors.alignWhenCentered: false  // (a whole pixel would be off the middle)
    width: mark.width * 1.22
    height: Math.max(2, mark.width * 0.14)
    radius: height / 2
    color: mark.ink
    rotation: -45
  }
}
