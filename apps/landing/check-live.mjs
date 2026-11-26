// Check the deployed page: load it, report errors, overflow and network misses, shoot it.
//   node check-live.mjs
import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const SKILL = "C:/Users/alefare/scuba/.agents/skills/App Designer/app-designer";
let chromium;
for (const base of [here, SKILL]) {
  try { ({ chromium } = createRequire(path.join(base, "package.json"))("playwright-core")); break; } catch {}
}
const CHROME = [process.env.APP_DESIGNER_CHROME, "C:/Program Files/Google/Chrome/Application/chrome.exe"].find((p) => p && fs.existsSync(p));
const URL_ = process.argv[2] || "https://benthyo.pages.dev/";
const OUT = path.join(here, "shots");

const browser = await chromium.launch({ executablePath: CHROME, headless: true });
let failed = 0;
for (const [name, width, height] of [["live-desktop", 1440, 900], ["live-phone", 390, 844]]) {
  const page = await browser.newPage({ viewport: { width, height } });
  const errors = [];
  page.on("pageerror", (e) => errors.push("pageerror: " + e.message));
  page.on("console", (m) => { if (m.type() === "error") errors.push("console: " + m.text()); });
  page.on("requestfailed", (r) => errors.push("request failed: " + r.url()));
  const resp = await page.goto(URL_, { waitUntil: "networkidle" });
  await page.evaluate(() => document.fonts.ready);
  const info = await page.evaluate(() => ({
    title: document.title,
    status: 0,
    overflowX: document.documentElement.scrollWidth - document.documentElement.clientWidth,
    h1: getComputedStyle(document.querySelector("h1")).fontFamily,
    imgs: [...document.images].map((i) => `${i.src.split("/").pop()} ${i.naturalWidth}x${i.naturalHeight}`),
  }));
  await page.screenshot({ path: path.join(OUT, `${name}.png`), fullPage: true });
  console.log(`${name} ${resp.status()} "${info.title}"  overflowX ${info.overflowX}  h1 ${info.h1}`);
  console.log(`  images: ${info.imgs.join(", ")}`);
  for (const e of errors) { console.log("  " + e); failed++; }
  await page.close();
}
await browser.close();
console.log(failed ? `FAIL: ${failed} problem(s)` : "OK: no errors on the live page");
process.exit(failed ? 1 : 0);