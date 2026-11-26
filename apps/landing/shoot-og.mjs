// Render og.html to assets/og.jpg at 1200x630 (the share card size).
//   node shoot-og.mjs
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
].find((p) => p && fs.existsSync(p));

const browser = await chromium.launch({ executablePath: CHROME, headless: true });
const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, deviceScaleFactor: 1 });
await page.goto(pathToFileURL(path.join(here, "og.html")).href, { waitUntil: "networkidle" });
await page.evaluate(() => document.fonts.ready);
const overflow = await page.evaluate(() => ({
  x: document.documentElement.scrollWidth - 1200,
  y: document.documentElement.scrollHeight - 630,
}));
await page.screenshot({ path: path.join(here, "assets", "og.jpg"), type: "jpeg", quality: 88 });
console.log(`og.jpg 1200x630 written; overflow ${overflow.x}x${overflow.y}`);
await browser.close();