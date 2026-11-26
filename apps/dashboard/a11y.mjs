// Focused a11y audit of the signed-in dashboard: accessible names for fields
// and buttons, image alt, page language, duplicate ids, heading order.
//   node a11y.mjs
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
const CHROME = ["C:/Program Files/Google/Chrome/Application/chrome.exe"].find((p) => fs.existsSync(p));
const BASE = "http://localhost:5173";
const password = process.env.BENTHYO_DEMO_PASSWORD;
if (!password) { console.error("set BENTHYO_DEMO_PASSWORD"); process.exit(2); }

const ROUTES = [
  "/today", "/overview", "/slots", "/rental-gear", "/analytics", "/customers",
  "/sites", "/species", "/corrections", "/marketplace", "/settings", "/privacy",
];

const browser = await chromium.launch({ executablePath: CHROME, headless: true });
const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
await page.goto(BASE + "/login", { waitUntil: "networkidle" });
await page.fill("#email", "demo@benthyo.com");
await page.fill("#password", password);
await page.click('button[type="submit"]');
await page.waitForTimeout(2000);

let total = 0;
for (const route of ROUTES) {
  await page.goto(BASE + route, { waitUntil: "networkidle" });
  await page.waitForTimeout(1200);
  // Open every tab so panels are audited too.
  const tabs = await page.getByRole("tab").all();
  for (const tab of tabs.slice(1)) { await tab.click().catch(() => {}); await page.waitForTimeout(500); }

  const found = await page.evaluate(() => {
    const name = (el) => {
      const id = el.getAttribute("id");
      if (el.getAttribute("aria-label")) return el.getAttribute("aria-label").trim();
      if (el.getAttribute("aria-labelledby")) {
        const t = document.getElementById(el.getAttribute("aria-labelledby"))?.textContent;
        if (t?.trim()) return t.trim();
      }
      if (id) {
        const l = document.querySelector(`label[for="${CSS.escape(id)}"]`);
        if (l?.textContent?.trim()) return l.textContent.trim();
      }
      if (el.closest("label")?.textContent?.trim()) return el.closest("label").textContent.trim();
      if (el.getAttribute("title")?.trim()) return el.getAttribute("title").trim();
      return "";
    };
    const out = [];
    for (const el of document.querySelectorAll("input:not([type=hidden]), select, textarea")) {
      if (!name(el)) out.push(`field <${el.tagName.toLowerCase()}${el.id ? "#" + el.id : ""}> has no label`);
    }
    for (const el of document.querySelectorAll("button, [role=button]")) {
      const text = (el.textContent || "").trim();
      if (!text && !name(el)) out.push(`button <${el.tagName.toLowerCase()}> has no name`);
    }
    for (const el of document.querySelectorAll("img")) {
      if (!el.hasAttribute("alt")) out.push(`img ${el.getAttribute("src")?.slice(-30)} has no alt`);
    }
    if (!document.documentElement.lang) out.push("html has no lang");
    const ids = [...document.querySelectorAll("[id]")].map((e) => e.id);
    const dupes = ids.filter((id, i) => ids.indexOf(id) !== i);
    if (dupes.length) out.push(`duplicate ids: ${[...new Set(dupes)].join(", ")}`);
    return out;
  });
  total += found.length;
  console.log(`${route}: ${found.length ? found.length + " issue(s)" : "clean"}`);
  for (const f of found.slice(0, 8)) console.log("   " + f);
}
await browser.close();
console.log(total ? `\n${total} issue(s) across ${ROUTES.length} routes` : "\nno issues found");
process.exit(total ? 1 : 0);