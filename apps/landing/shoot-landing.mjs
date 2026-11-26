// Screenshot the landing at desktop / tablet / phone, full page, and report
// overflow or page errors. Run:
//   node shoot-landing.mjs
import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const SKILL = "C:/Users/alefare/scuba/.agents/skills/App Designer/app-designer";
let chromium;
for (const base of [here, SKILL]) {
  try { ({ chromium } = createRequire(path.join(base, "package.json"))("playwright-core")); break; } catch {}
}
if (!chromium) { console.error("playwright-core not found"); process.exit(2); }

const CHROME = [
  process.env.APP_DESIGNER_CHROME,
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
].find((p) => p && fs.existsSync(p));

const OUT = path.join(here, "shots");
fs.mkdirSync(OUT, { recursive: true });
const SRC = path.join(here, "index.html");

const browser = await chromium.launch({ executablePath: CHROME, headless: true });
for (const [name, width] of [["desktop", 1440], ["tablet", 834], ["phone", 390]]) {
  const page = await browser.newPage({
    viewport: { width, height: 900 },
    deviceScaleFactor: 1,
  });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("requestfailed", (r) => errors.push("request failed: " + r.url()));
  await page.goto(pathToFileURL(SRC).href, { waitUntil: "networkidle" });
  await page.evaluate(async () => { await document.fonts.ready; });
  const info = await page.evaluate(() => ({
    overflowX: document.documentElement.scrollWidth - document.documentElement.clientWidth,
    height: document.documentElement.scrollHeight,
    bodyFont: getComputedStyle(document.body).fontFamily,
    h1Font: getComputedStyle(document.querySelector("h1")).fontFamily,
    fonts: [...document.fonts].map((f) => f.family + " " + f.status),
  }));
  await page.screenshot({ path: path.join(OUT, `${name}.png`), fullPage: true });
  console.log(`${name} ${width}px -> shots/${name}.png   height ${info.height}  overflowX ${info.overflowX}`);
  console.log(`  h1 font: ${info.h1Font}`);
  console.log(`  loaded fonts: ${info.fonts.filter((f) => /Barlow/.test(f)).join(", ") || "(none of Barlow)"}`);
  if (errors.length) { console.log("  errors:"); for (const e of errors) console.log("    " + e); }
  await page.close();
}
await browser.close();
