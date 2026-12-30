.pragma library

// What is said and in which colour, worked out from what heatpipe says. No QML in here, so that tests/ can run it.

// The mark's file is written at least every ten seconds while a machine is up. One that is older is from a daemon that is gone.
var STALE_MS = 30000

// A line from heatpipe, or null if it isn't one this version understands.
function parse(text) {
  var got = null
  try { got = JSON.parse(String(text || "")) } catch (e) { return null }
  if (!got || typeof got !== "object") return null
  var glance = got.glance || got
  return glance.v === 1 && typeof glance.state === "string" ? got : null
}

// What the mark shows. Nothing up and nobody there look the same: grey.
function markState(glance, now) {
  if (!glance) return "none"
  if (glance.state !== "none" && typeof glance.at === "number" && now - glance.at > STALE_MS) return "none"
  return ["idle", "starting", "running", "trouble"].indexOf(glance.state) !== -1 ? glance.state : "none"
}

// For how long the file may still be believed, in ms, or 0 if it doesn't go stale.
function freshFor(glance, now) {
  return !glance || glance.state === "none" ? 0 : Math.max(1, glance.at + STALE_MS - now + 200)
}

function two(n) { return (n < 10 ? "0" : "") + n }

// 0:34, 12:05, 1:02:03
function clock(ms) {
  var s = Math.max(0, Math.floor(ms / 1000))
  var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
  return h > 0 ? h + ":" + two(m) + ":" + two(s % 60) : m + ":" + two(s % 60)
}

// 34 s, 12 min, 3 h 20 min
function span(ms) {
  var minutes = Math.round(ms / 60000)
  if (ms < 59500) return Math.max(0, Math.round(ms / 1000)) + " s"
  if (minutes < 60) return minutes + " min"
  return Math.floor(minutes / 60) + " h" + (minutes % 60 > 0 ? " " + (minutes % 60) + " min" : "")
}

function dollars(n) { return "$" + n.toFixed(2) }
function whole(n) { return "$" + (Number.isInteger(n) ? n : n.toFixed(2)) }
function count(n, one) { return n + " " + one + (n === 1 ? "" : "s") }
function gigabytes(bytes) {
  var gb = bytes / 1073741824
  return gb >= 10 ? String(Math.round(gb)) : gb.toFixed(1)
}

function tooltip(glance, state, now, isOff) {
  if (isOff) return "heatpipe · off" + (state === "none" ? "" : ", a machine is finishing")
  if (state === "none") return "heatpipe · nothing up"
  if (state === "trouble") return "heatpipe · " + (glance.needs || "needs you")
  var f = glance.first
  if (f) {
    var text = f.command + (f.waits ? " waits, " : " ") + clock(now - f.at)
    return glance.more > 0 ? text + ", " + glance.more + " more" : text
  }
  if (state === "starting") return "heatpipe · a machine is starting"
  if (state === "running") return "heatpipe · packing the project on the machine"
  return "heatpipe · idle" + (glance.goesAt ? ", goes in " + span(glance.goesAt - now) : "")
}

// Under the title.
function headline(detail, state, isOff) {
  if (isOff) return detail && detail.machines.length > 0 ? "Off · " + count(detail.machines.length, "machine") + " finishing" : "Off · commands run here"
  if (!detail) return state === "none" ? "Nothing up" : ""
  if (detail.silent) return "No word from its daemon"
  var ms = detail.machines
  if (ms.length === 0) return "Nothing up"
  if (ms.every(function(m) { return m.state === "starting" })) return ms.length === 1 ? "A machine is starting" : ms.length + " machines are starting"
  var cores = ms.reduce(function(n, m) { return n + (m.cpus || 0) }, 0)
  return count(ms.length, "machine") + (cores > 0 ? " · " + cores + " cores" : "")
}

// The large number: commands that run, or how long until the last machine goes.
function figure(detail, now) {
  if (!detail) return ""
  var running = 0
  detail.machines.forEach(function(m) { m.runs.forEach(function(r) { if (!r.waits) running++ }) })
  if (running > 0) return String(running)
  return detail.glance.state === "idle" && detail.glance.goesAt ? clock(detail.glance.goesAt - now) : ""
}

// To the right of a machine's name.
function machineLine(m, now) {
  if (m.state === "starting") {
    var took = m.madeAt ? clock(now - m.madeAt) : ""
    return "starting" + (took ? ", " + took : "") + (took && m.about ? " of about " + clock(m.about) : "")
  }
  if (m.state === "idle") return "idle" + (m.goesAt ? ", goes in " + clock(m.goesAt - now) : "")
  if (m.state === "away") return "can't be reached"
  if (m.state === "saving") return "being saved"
  if (m.state === "leaving") return "being deleted"
  var parts = []
  if (m.state === "building") parts.push("packing the project")
  else if (m.madeAt) parts.push("up " + span(now - m.madeAt))
  if (m.own) parts.push("your own")
  else if (m.dollars !== null) parts.push(dollars(m.dollars))
  return parts.join(" · ")
}

// Next to a machine's name. One of your own often has the same name as its account. An older heatpipe doesn't say.
function accountOf(m) {
  return m.account && m.account !== m.short ? m.account : ""
}

function spentLine(a) { return dollars(a.spent) + " of " + whole(a.limit) }

function runLine(r) {
  if (r.waits === "machine") return r.project + " · waits for the machine"
  if (r.waits === "base") return r.project + " · waits for the packages"
  if (r.waits === "room") return r.project + " · waits for room"
  if (r.waits === "way") return r.project + " · on its way"
  return r.project + (r.cores !== null ? " · " + r.cores.toFixed(1) + " cores" : "")
}

function coresUsed(m) {
  return m.cores.reduce(function(n, c) { return n + c }, 0) / 100
}

// What the day's row shows: stretches of the same colour, as few as there are. `kind`: up, or later for what is still to come.
function stretches(steps, all) {
  var list = [], from = 0
  for (var i = 1; i <= steps.length; i++) {
    if (i < steps.length && steps[i] === steps[from]) continue
    if (steps[from] >= 0) list.push({ from: from / all, to: i / all, load: steps[from] })
    from = i
  }
  return list
}

// ------------------------------------------------------------------ colours

// A thermal camera's scale, the one in heatpipe's DESIGN.md. The darkest stop is where load begins, or an idle core would be a hole.
var HEAT = [[0.12, 22, 10, 58], [0.28, 74, 14, 118], [0.45, 158, 28, 112], [0.6, 222, 62, 62], [0.75, 250, 128, 26], [0.88, 255, 204, 62], [1, 255, 250, 224]]

// `percent` of load as [r, g, b], 0 to 1. The mark and the cores start a little up the scale, to be seen on black.
function heat(percent) {
  var v = 0.2 + Math.max(0, Math.min(100, percent)) / 100 * 0.8
  for (var i = 1; i < HEAT.length; i++) {
    if (v > HEAT[i][0] && i < HEAT.length - 1) continue
    var a = HEAT[i - 1], b = HEAT[i], p = Math.max(0, Math.min(1, (v - a[0]) / (b[0] - a[0])))
    return [1, 2, 3].map(function(k) { return (a[k] + (b[k] - a[k]) * p) / 255 })
  }
}
