// Screenshot the dashboard at desktop and phone width, signed in as the demo
// operator, and report console/API errors per route so failing pages are named.
//   node shots.mjs [baseUrl]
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
const BASE = (process.argv[2] || "http://localhost:5199").replace(/\/$/, "");
const OUT = path.join(here, "shots");
fs.mkdirSync(OUT, { recursive: true });

const EMAIL = "demo@benthyo.com";
const PASSWORD = process.env.BENTHYO_DEMO_PASSWORD;
if (!PASSWORD) { console.error("set BENTHYO_DEMO_PASSWORD"); process.exit(2); }

const ROUTES = [
  ["login", "/login"],
  ["today", "/today"],
  ["overview", "/overview"],
  ["slots", "/slots"],
  ["rental-gear", "/rental-gear"],
  ["analytics", "/analytics"],
  ["customers", "/customers"],
  ["sites", "/sites"],
  ["species", "/species"],
  ["corrections", "/corrections"],
  ["marketplace", "/marketplace"],
  ["settings", "/settings"],
  ["privacy", "/privacy"],
];

const browser = await chromium.launch({ executablePath: CHROME, headless: true });
for (const [name, width] of [["desktop", 1440], ["phone", 390]]) {
  const ctx = await browser.newContext({ viewport: { width, height: width > 800 ? 1600 : 900 } });
  const page = await ctx.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push("pageerror " + e.message));
  page.on("console", (m) => { if (m.type() === "error") errors.push("console " + m.text().slice(0, 200)); });
  page.on("requestfailed", (r) => errors.push("failed " + r.url().slice(0, 120)));

  await page.goto(BASE + "/login", { waitUntil: "networkidle" });
  await page.fill("#email", EMAIL);
  await page.fill("#password", PASSWORD);
  await Promise.all([
    page.waitForURL((u) => !u.pathname.includes("/login"), { timeout: 30000 }).catch(() => {}),
    page.click('button[type="submit"]'),
  ]);
  await page.waitForTimeout(2500);
  console.log(`\n== ${name} ${width}px  after login: ${new URL(page.url()).pathname}`);

  for (const [label, route] of ROUTES) {
    errors.length = 0;
    await page.goto(BASE + route, { waitUntil: "networkidle" });
    await page.waitForTimeout(1200);
    const info = await page.evaluate(() => ({
      h: document.documentElement.scrollHeight,
      overflowX: document.documentElement.scrollWidth - document.documentElement.clientWidth,
      text: (document.querySelector("main")?.innerText || "").replace(/\s+/g, " ").slice(0, 90),
    }));
    await page.screenshot({ path: path.join(OUT, `${name}-${label}.png`), fullPage: true });
    const shown = errors.filter((e) => !/favicon|posthog|sentry/i.test(e)).slice(0, 3);
    console.log(`  ${label.padEnd(10)} h=${String(info.h).padStart(5)} overflowX=${info.overflowX} "${info.text}"`);
    for (const e of shown) console.log("      " + e);
  }
  await ctx.close();
}
await browser.close();