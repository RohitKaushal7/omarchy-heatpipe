#!/usr/bin/env bash
# Opens the real panel in a desktop of its own that nobody sees (sway without a screen), with a heatpipe that is only pretended, and types into
# it: tests/panel.sh OUT_DIR. It fails if something doesn't happen. Needs sway, wtype and grim.
set -uo pipefail
plugin=$(realpath "$(dirname "$0")/..")
out=$(mkdir -p "$1" && realpath "$1")
work=$(mktemp -d /tmp/heatpipe-panel-XXXX); mkdir -m 700 "$work/run"; mkdir "$work/config" "$work/bin"
trap 'kill $(jobs -p) 2>/dev/null; pkill -f "$work" 2>/dev/null; rm -rf "$work"' EXIT
for item in "${OMARCHY_PATH:-/usr/share/omarchy}"/shell/*; do
  [[ ${item##*/} == shell.qml ]] || ln -s "$item" "$work/config/"
done
cat > "$work/bin/heatpipe" <<SH
#!/usr/bin/env bash
echo "\$*" >> "$work/calls"
[[ \$* == off ]] && { mkdir -p "$work/data/heatpipe"; echo off > "$work/data/heatpipe/off"; echo 'heatpipe: turned off.' >&2; exit 0; }
[[ \$* == on ]] && { rm "$work/data/heatpipe/off"; echo 'heatpipe: turned on.' >&2; exit 0; }
[[ \$* == "status --follow" ]] || { echo 'heatpipe: "cargo build --release" is asked to stop.' >&2; exit 0; }
while :; do
  jq -c --argjson by "\$(( \$(date +%s%3N) - \$(jq .now "$plugin/tests/states.json") ))" \
    '.states.running | walk(if type == "number" and . > 1e12 then . + \$by else . end)' "$plugin/tests/states.json"
  sleep 1
done
SH
chmod +x "$work/bin/heatpipe"
cat > "$work/config/shell.qml" <<QML
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

ShellRoot {
  PanelWindow {
    id: strip
    anchors { top: true; left: true; right: true }
    implicitHeight: 26
    color: "black"
    QtObject {
      id: fake
      property string position: "top"
      property bool vertical: false
      property int barSize: 26
      property color foreground: "#efefef"
      property color barForeground: "#efefef"
      property color urgent: "#d35f5f"
      property string fontFamily: Style.font.family
      property bool foregroundAnimationEnabled: true
      property var activePopout: null
      function showTooltip(item, text) { console.log("TIP " + text) }
      function hideTooltip(item) {}
    }
    Loader {
      id: slot
      x: parent.width - 60
      height: 26
      Component.onCompleted: setSource("file://$plugin/Panel.qml", { bar: fake })
      onLoaded: { width = Qt.binding(function() { return item.implicitWidth }) }
    }
  }
  IpcHandler {
    target: "test"
    function toggle(): void { slot.item.toggle() }
    function cursor(): string { return slot.item.cursorKey }
    function asks(): string { return slot.item.pending ? slot.item.pending.text : "" }
    // As large as Omarchy has a bar's icons, and in the middle.
    function icon(): string {
      for (var i = 0; i < slot.item.children.length; i++) {
        var b = slot.item.children[i]
        if (b.componentPaintedWidth === undefined) continue
        var off = Math.max(Math.abs(b.opticalCenterErrorX), Math.abs(b.opticalCenterErrorY))
        return b.componentPaintedWidth + " by " + b.componentPaintedHeight + " of " + Style.bar.iconSize + (off < 0.01 ? "" : ", off by " + off)
      }
      return "none"
    }
    function mark(): string { return slot.item.mark }
    function off(): string { return String(slot.item.isOff) }
    function notice(): string { return slot.item.notice }
  }
}
QML
cat > "$work/sway" <<'CONF'
output HEADLESS-1 resolution 900x760 scale 1
xwayland disable
CONF
export XDG_RUNTIME_DIR=$work/run XDG_DATA_HOME=$work/data PATH=$work/bin:$PATH
# (no bus: the desktop's own services have no business in here)
export DBUS_SESSION_BUS_ADDRESS=unix:path=/nowhere
unset WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK
WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman sway -c "$work/sway" > "$work/sway.log" 2>&1 &
for _ in {1..50}; do WAYLAND_DISPLAY=$(cd "$XDG_RUNTIME_DIR" && ls wayland-? 2>/dev/null | head -1); [[ -n $WAYLAND_DISPLAY ]] && break; sleep 0.1; done
export WAYLAND_DISPLAY QT_QUICK_BACKEND=software QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE=
quickshell -p "$work/config" --no-color > "$work/log" 2>&1 &
ask() { quickshell ipc -p "$work/config" call test "$@" 2>/dev/null; }
# (what is typed right after wtype has started gets lost)
type() { wtype -s 200 -d 40 "$@"; }
failed=0
# until WHAT WANT: waits up to 6 seconds for an answer.
until_is() { local got; for _ in {1..40}; do got=$(ask "$1"); [[ $got == "$2" ]] && { echo "ok    $1 is '$2'"; return; }; sleep 0.15; done; echo "WRONG $1 is '$got', not '$2'"; failed=1; }
runs() { local n; for _ in {1..40}; do n=$(pgrep -fc "$work/bin/heatpipe status --follow"); [[ $n == "$1" ]] && { echo "ok    $1 of status --follow runs"; return; }; sleep 0.15; done; echo "WRONG $n of status --follow run, not $1"; failed=1; }
write() { printf '{"v":1,"state":"%s","machines":1,"heat":[90,70,40,100,20,60],"first":null,"more":0,"goesAt":null,"needs":null,"at":%s}' "$1" "$2" > "$work/run/t" && mv "$work/run/t" "$work/run/heatpipe.json"; }

until_is mark none                         # no file yet
until_is icon "12 by 12 of 12"
write running "$(date +%s%3N)"; until_is mark running   # it comes
write idle "$(date +%s%3N)"; until_is mark idle         # it is replaced
write running "$(( $(date +%s%3N) - 28000 ))"; until_is mark running; until_is mark none  # nobody writes any more
runs 0
write running "$(date +%s%3N)"
ask toggle; runs 1; sleep 1.2; grim "$out/open.png"
type jjj; until_is cursor "r 7be2f4"
type x; until_is asks "Stop cargo build --release?"; sleep 0.3; grim "$out/asks.png"
type n; until_is asks ""
type xy; until_is notice '"cargo build --release" is asked to stop.'
type d; until_is asks "Delete kvqmna? It is running 3 commands."
type y; sleep 0.5
type t; until_is off true; until_is notice "turned off."; sleep 0.3; grim "$out/off.png"  # the switch, and its folder wasn't there before
type t; until_is off false
heatpipe off 2> /dev/null; until_is off true; until_is icon "12 by 12 of 12"  # from elsewhere, and the mark stays as large
heatpipe on 2> /dev/null; until_is off false
type -k Escape; runs 0
want=$'status --follow\nstop 7be2f4\ndown --force heatpipe-kvqmna\noff\non\noff\non'
if [[ $(cat "$work/calls") == "$want" ]]; then echo "ok    heatpipe was called as it should be"; else echo "WRONG calls:"; cat "$work/calls"; failed=1; fi
grep -E "WARN|ERROR" "$work/log" | grep -F "$plugin" | sort -u && failed=1
exit $failed
