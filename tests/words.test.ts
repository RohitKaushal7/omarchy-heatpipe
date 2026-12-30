import { expect, test } from "bun:test";

// lib/words.js is QML's kind of JavaScript: a pragma in front, and no exports.
const text = (await Bun.file(`${import.meta.dir}/../lib/words.js`).text()).replace(".pragma library", "");
const names = [...text.matchAll(/^function (\w+)/gm)].map((m) => m[1]);
const w = new Function(`${text}\nreturn { ${names.join(", ")} }`)();

const NOW = 1_800_000_000_000;
const glance = (o = {}) => ({ v: 1, state: "running", machines: 1, heat: [], first: null, more: 0, goesAt: null, needs: null, at: NOW, ...o });
const machine = (o = {}) => ({ name: "heatpipe-abcdef", short: "abcdef", own: false, state: "up", madeAt: NOW - 840_000, about: null, goesAt: null, cpus: 16, memory: null, cores: [], ram: null, dollars: 0.117, runs: [], ...o });
const run = (o = {}) => ({ id: "a1b2c3", command: "pnpm test", project: "shop", at: NOW - 34_000, cores: 6.2, waits: null, ...o });

test("what isn't from heatpipe, or from one that speaks otherwise, is nothing", () => {
  for (const bad of ["", "{", "null", "[]", '{"v":2,"state":"idle"}', '{"glance":{"v":2,"state":"idle"}}', '"x"']) expect(w.parse(bad)).toBeNull();
  expect(w.parse(JSON.stringify(glance())).state).toBe("running");
  expect(w.parse(JSON.stringify({ glance: glance() })).glance.state).toBe("running");
});

test("the mark is grey when nothing is up, and when nobody has written for a while", () => {
  expect([null, glance({ state: "none" }), glance({ state: "odd" })].map((g) => w.markState(g, NOW))).toEqual(["none", "none", "none"]);
  expect(w.markState(glance(), NOW + 29_000)).toBe("running");
  expect(w.markState(glance(), NOW + 31_000)).toBe("none");
  expect(w.markState(glance({ state: "none", at: 0 }), NOW)).toBe("none");
  // A timer is only needed while something is up.
  expect([w.freshFor(null, NOW), w.freshFor(glance({ state: "none" }), NOW), w.freshFor(glance(), NOW)]).toEqual([0, 0, 30_200]);
  expect(w.freshFor(glance(), NOW + 90_000)).toBe(1);
});

test("times", () => {
  expect([0, 34_000, 725_000, 3_723_000, -5].map(w.clock)).toEqual(["0:00", "0:34", "12:05", "1:02:03", "0:00"]);
  expect([34_000, 59_900, 60_000, 720_000, 12_000_000, 7_200_000].map(w.span)).toEqual(["34 s", "1 min", "1 min", "12 min", "3 h 20 min", "2 h"]);
});

test("hovering says the one thing that matters", () => {
  const tip = (o: object, state = (o as { state?: string }).state ?? "running") => w.tooltip(glance(o), state, NOW);
  const first = { command: "pnpm test", at: NOW - 34_000, waits: false };
  expect(tip({ first, more: 1 })).toBe("pnpm test 0:34, 1 more");
  expect(tip({ first })).toBe("pnpm test 0:34");
  expect(tip({ state: "starting", first: { ...first, waits: true } })).toBe("pnpm test waits, 0:34");
  expect(tip({ state: "idle", goesAt: NOW + 372_000 })).toBe("heatpipe · idle, goes in 6 min");
  expect(tip({ state: "trouble", needs: "x can't be deleted" })).toBe("heatpipe · x can't be deleted");
  expect(tip({}, "none")).toBe("heatpipe · nothing up");
});

test("the panel's head", () => {
  const d = (machines: object[], o = {}) => ({ glance: glance(o), silent: false, machines });
  expect(w.headline(d([machine()]))).toBe("1 machine · 16 cores");
  expect(w.headline(d([machine(), machine({ cpus: 8 })]))).toBe("2 machines · 24 cores");
  expect(w.headline(d([machine({ state: "starting", cpus: 0 })]))).toBe("A machine is starting");
  expect(w.headline(d([]))).toBe("Nothing up");
  expect(w.headline({ ...d([machine()]), silent: true })).toBe("No word from its daemon");
  // Turned off, with the last commands still at work, or before anything is known.
  expect(w.headline(d([machine()]), "running", true)).toBe("Off · 1 machine finishing");
  for (const nothing of [d([]), null]) expect(w.headline(nothing, "none", true)).toBe("Off · commands run here");
  expect(w.tooltip(null, "none", NOW, true)).toBe("heatpipe · off");
  expect(w.tooltip(null, "running", NOW, true)).toBe("heatpipe · off, a machine is finishing");
  expect(w.figure(d([machine({ runs: [run(), run()] }), machine({ runs: [run({ waits: "base" })] })]), NOW)).toBe("2");
  expect(w.figure(d([machine()], { state: "idle", goesAt: NOW + 371_000 }), NOW)).toBe("6:11");
  expect(w.figure(d([]), NOW)).toBe("");
});

test("a machine and a command in one line each", () => {
  const line = (o: object) => w.machineLine(machine(o), NOW);
  expect(line({})).toBe("up 14 min · $0.12");
  expect(line({ state: "starting", madeAt: NOW - 21_000, about: 44_000 })).toBe("starting, 0:21 of about 0:44");
  expect(line({ state: "starting", madeAt: null })).toBe("starting");
  expect(line({ state: "idle", goesAt: NOW + 372_000 })).toBe("idle, goes in 6:12");
  expect(line({ own: true, madeAt: null, dollars: null })).toBe("your own");
  expect(line({ state: "away" })).toBe("can't be reached");
  expect([run(), run({ cores: null }), run({ waits: "machine" }), run({ waits: "base" }), run({ waits: "room" })].map(w.runLine)).toEqual([
    "shop · 6.2 cores",
    "shop",
    "shop · waits for the machine",
    "shop · waits for the packages",
    "shop · waits for room",
  ]);
});

test("whose account it is", () => {
  expect(w.accountOf(machine({ account: "work" }))).toBe("work");
  expect(w.accountOf(machine({ own: true, short: "attic", account: "attic" }))).toBe("");
  expect([machine(), machine({ account: null })].map(w.accountOf)).toEqual(["", ""]);
  expect([{ spent: 3.73, limit: 50 }, { spent: 0, limit: 12.5 }].map(w.spentLine)).toEqual(["$3.73 of $50", "$0.00 of $12.50"]);
});

test("the day's row has as few pieces as it has colours in a row", () => {
  expect(w.stretches([-1, -1, 0, 0, 50, -1], 12)).toEqual([
    { from: 2 / 12, to: 4 / 12, load: 0 },
    { from: 4 / 12, to: 5 / 12, load: 50 },
  ]);
  expect(w.stretches([], 288)).toEqual([]);
  expect(w.stretches([-1, 80], 2)).toEqual([{ from: 0.5, to: 1, load: 80 }]);
});

test("heat goes up the scale and never off it", () => {
  const hex = (p: number) => w.heat(p).map((v: number) => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
  expect(hex(100)).toBe("fffae0");
  expect(hex(50)).toBe("de3e3e");
  expect([hex(-5), hex(500)]).toEqual([hex(0), hex(100)]);
  const light = (p: number) => w.heat(p).reduce((a: number, b: number) => a + b, 0);
  for (let p = 5; p <= 100; p += 5) expect(light(p)).toBeGreaterThan(light(p - 5));
});
