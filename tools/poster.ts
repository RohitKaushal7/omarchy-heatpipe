// Draws preview.png, the picture on GitHub and in the marketplace: bun tools/poster.ts [OUT_FILE]. The panel in it is the real one, drawn by
// tests/look.sh with made-up machines. Needs Chrome or Chromium.
// The marketplace cuts its cards off at the top and the bottom, so the first and the last 80 pixels stay empty.
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";

const root = path.resolve(import.meta.dir, "..");
const out = path.resolve(process.argv[2] ?? `${root}/preview.png`);
const [WIDTH, HEIGHT, PANEL] = [1600, 1000, 640];

const text = (await Bun.file(`${root}/lib/words.js`).text()).replace(".pragma library", "");
const heatOf = new Function(`${text}\nreturn heat`)() as (percent: number) => number[];
const heat = (percent: number) => `rgb(${heatOf(percent).map((v) => Math.round(v * 255)).join(" ")})`;

// ---------------------------------------------------------------- the panel

const MINUTE = 60_000;
const now = new Date("2027-01-15T16:20:00").getTime();
const cores = [100, 92, 84, 71, 60, 48, 35, 88, 22, 12, 64, 97, 78, 41, 55, 8];
/** Up from one time to another, with how busy it was in each five minutes, over and over. */
const day = Array<number>(196).fill(-1);
for (const [from, to, loads] of [
  ["09:40", "10:35", [12, 45, 78, 96, 88, 60, 30, 8]],
  ["11:20", "12:50", [20, 66, 92, 40, 15, 72, 100, 84, 52]],
  ["14:05", "15:10", [8, 34, 58, 90, 70, 26]],
  ["16:05", "16:20", [30, 74, 95]],
] as const) {
  const step = (time: string) => (Number(time.slice(0, 2)) * 60 + Number(time.slice(3))) / 5;
  for (let i = step(from); i < step(to); i++) day[i] = loads[(i - step(from)) % loads.length]!;
}
const run = (o: object) => ({ waits: null, ...o });
const last = (command: string, ms: number, code: number) => ({ id: command, command, project: "shop", ms, endedAt: now - 9 * MINUTE, code });
const state = {
  glance: { v: 1, state: "running", machines: 1, heat: [96, 72, 57, 17, 80, 35], first: null, more: 1, goesAt: null, needs: null },
  ...{ silent: false, needs: [] },
  machines: [
    {
      ...{ name: "heatpipe-kvqmna", short: "kvqmna", account: "work", own: false, state: "up", madeAt: now - 14 * MINUTE },
      ...{ about: null, goesAt: null, cpus: 16, memory: 32 * 2 ** 30, cores, ram: 10.2 * 2 ** 30, dollars: 0.117 },
      runs: [
        run({ id: "a", command: "cargo build --release", project: "engine", at: now - 72_000, cores: 5.8 }),
        run({ id: "b", command: "pnpm test packages/web", project: "shop", at: now - 21_000, cores: 3.5 }),
      ],
    },
  ],
  today: { from: new Date(now).setHours(0, 0, 0, 0), steps: day, upMs: day.filter((s) => s >= 0).length * 5 * MINUTE },
  last: [last("pnpm test packages/core", 25_507, 0), last("tsc --noEmit", 18_810, 0)],
  month: [{ account: "work", spent: 20.81, limit: 50 }, { account: "personal", spent: 3.4, limit: 10 }],
};

const work = await mkdtemp(path.join(tmpdir(), "heatpipe-poster-"));
await Bun.write(`${work}/states.json`, JSON.stringify({ now, states: { panel: state } }));
// Twice as large as it is shown. (388: the panel's own width)
const env = { ...process.env, STATES: `${work}/states.json`, SCALE: String((2 * PANEL) / 388) };
await Bun.$`${root}/tests/look.sh ${work}`.env(env).quiet();

// ---------------------------------------------------------------- the rest

/** heatpipe's mark, with the gaps it has on the bar (lib/Mark.qml). */
function mark(size: number, core: (i: number) => string, base: string): string {
  const [cell, gap] = [3, 1.5];
  const cells = Array.from({ length: 6 }, (_, i) => {
    const [x, y] = [(i % 3) * (cell + gap), Math.floor(i / 3) * (cell + gap)];
    return `<rect x="${x}" y="${y}" width="${cell}" height="${cell}" rx=".5" fill="${core(i)}"/>`;
  });
  return `<svg width="${size}" height="${size}" viewBox="0 0 12 12">${cells.join("")}<rect y="9" width="12" height="3" rx=".75" fill="${base}"/></svg>`;
}
const GREY = "#6b6b6b";
const states: [string, string][] = [
  [mark(36, () => GREY, GREY), "nothing up"],
  [mark(36, (i) => (i > 2 || i === 0 ? "#5aa9d6" : "#2b2b2b"), "#5aa9d6"), "starting"],
  [mark(36, (i) => heat(state.glance.heat[i]!), "#7440d8"), "busy"],
  [mark(36, () => "#54329a", "#7440d8"), "idle"],
  [mark(36, () => "#ff6b5e", "#ff6b5e"), "needs you"],
];
const svg = (inside: string) => `<svg width="26" height="26" viewBox="0 0 26 26" fill="none" stroke="#fa801a" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">${inside}</svg>`; // biome-ignore format: a line
const features: [icon: string, title: string, about: string][] = [
  [svg([4, 11, 18].map((x) => `<path d="M${x + 1} 22V${x === 11 ? 5 : x === 4 ? 14 : 10}" stroke-width="5" stroke-linecap="butt"/>`).join("")), "Cores and commands", "how busy each core is, and how long each command has run"], // biome-ignore format: a line
  [svg('<path d="M2 13h4M10 13h6M20 13h4" stroke-width="7" stroke-linecap="butt"/>'), "Today in one row", "when machines were up, and how hard they worked"],
  [svg('<path d="M18 8.5c-1-2-3-2.800-5-2.800-3 0-5 1.400-5 3.600 0 5 10.400 2.400 10.400 7.400 0 2.200-2.200 3.700-5.400 3.700-2.400 0-4.500-1-5.500-3M13 3v20"/>'), "Cost of each account", "what you spent this month, next to your limit"],
  [svg('<circle cx="13" cy="13" r="10"/><path d="M10 10h6v6h-6z" fill="#fa801a"/>'), "Stop and delete", "end a command or a machine from the panel; it asks first"],
  [svg('<path d="M21 15.500A9 9 0 1 1 10.500 5a7 7 0 0 0 10.500 10.500z"/>'), "No polling", "while the panel is closed, it only waits for a file to change"],
];
await Bun.write(
  `${work}/poster.html`,
  `<!doctype html><meta charset="utf-8"><style>
  * { box-sizing: border-box; margin: 0 }
  body { width: ${WIDTH}px; height: ${HEIGHT}px; overflow: hidden; color: #f1f1f1; font: 20px/1.4 "JetBrainsMono Nerd Font", "JetBrains Mono", monospace; font-variant-ligatures: none;
    background:
      linear-gradient(#ffffff09 1px, transparent 1px) 0 0 / 40px 40px, linear-gradient(90deg, #ffffff09 1px, transparent 1px) 0 0 / 40px 40px,
      radial-gradient(700px 520px at 74% 34%, #9e1c7038, transparent), radial-gradient(760px 560px at 20% 8%, #4a0e7650, transparent), #0a090b; }
  .left { position: absolute; left: 96px; top: 84px; width: 712px; height: 832px; display: flex; flex-direction: column; justify-content: space-between }
  .name { color: #9a9a9a; letter-spacing: 3.4px; font-size: 21px; line-height: 1 }
  h1 { font-size: 74px; line-height: 1.1; letter-spacing: -1px; margin-top: 26px }
  h1 b { color: #fa801a }
  .about { color: #c4c4c4; font-size: 22.500px; line-height: 1.55 }
  ul { list-style: none; padding: 0; display: grid; gap: 13px }
  li { display: grid; grid-template-columns: 26px 1fr; gap: 0 20px; align-items: start }
  li svg { margin-top: 2px }
  li strong { display: block; font-size: 20px; line-height: 1.3 }
  li span { color: #9a9a9a; font-size: 18px; line-height: 1.35 }
  .bar { display: grid; grid-template-columns: repeat(5, 1fr); background: #000; border: 1px solid #2c2c2e; border-radius: 6px; padding: 18px 8px 12px; text-align: center }
  .bar svg { display: block; margin: 0 auto 8px }
  .bar span { color: #9a9a9a; font-size: 16px; line-height: 1.2 }
  .panel { position: absolute; right: 90px; top: 50%; transform: translateY(-50%); width: ${PANEL + 2}px; border: 1px solid #333336; border-radius: 6px; overflow: hidden; background: #000; box-shadow: 0 30px 90px #000c }
  .panel img { display: block; width: ${PANEL}px }
  </style>
  <div class="left">
    <div><div class="name">OMARCHY-HEATPIPE</div><h1>Cloud machines<br>on your bar<b>.</b></h1></div>
    <p class="about">heatpipe runs heavy commands on a cloud machine. This plugin shows when one is up, how busy it is, and what runs on it.</p>
    <ul>${features.map(([icon, title, about]) => `<li>${icon}<div><strong>${title}</strong><span>${about}</span></div></li>`).join("")}</ul>
    <div class="bar">${states.map(([icon, name]) => `<div>${icon}<span>${name}</span></div>`).join("")}</div>
  </div>
  <div class="panel"><img src="panel.png"></div>`,
);
const chrome = ["google-chrome-stable", "google-chrome", "chromium"].map((c) => Bun.which(c)).find(Boolean);
if (!chrome) throw new Error("This needs Chrome or Chromium.");
await Bun.$`timeout 40 ${chrome} --headless --disable-gpu --hide-scrollbars --user-data-dir=${work}/profile --window-size=${WIDTH},${HEIGHT} --screenshot=${out} file://${work}/poster.html`.quiet(); // biome-ignore format: a line
await rm(work, { recursive: true, force: true });
console.log(out);
