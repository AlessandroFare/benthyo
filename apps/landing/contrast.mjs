// Contrast check for the landing's text colours. WCAG 2.1 AA: 4.5 for body
// text, 3.0 for text at 24px+ (or 18.66px+ bold).
//   node contrast.mjs
const hex = (h) => h.replace("#", "").match(/../g).map((x) => parseInt(x, 16) / 255);
const lum = (h) => {
  const [r, g, b] = hex(h).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const ratio = (a, b) => {
  const [x, y] = [lum(a), lum(b)].sort((m, n) => n - m);
  return (x + 0.05) / (y + 0.05);
};

const GROUND = "#041820", RAISED = "#07242f", PAPER = "#f2f7f8", SHEET = "#ffffff";
const checks = [
  ["hero lede        ink2/ground", "#a9c7ca", GROUND, 4.5],
  ["hero note        ink3/ground", "#7b9c9f", GROUND, 4.5],
  ["eyebrow dark     data/ground", "#67e0d2", GROUND, 4.5],
  ["body dark        ink/ground", "#eaf6f7", GROUND, 4.5],
  ["nav link         ink2/ground", "#a9c7ca", GROUND, 4.5],
  ["store small      ink3/raised", "#7b9c9f", RAISED, 4.5],
  ["section lede     ink2/paper", "#42646a", PAPER, 4.5],
  ["eyebrow salt     deep/paper", "#0e7c86", PAPER, 4.5],
  ["eyebrow salt new deep2/paper", "#0a6b74", PAPER, 4.5],
  ["reason body      ink2/white", "#42646a", SHEET, 4.5],
  ["faq answer       ink2/paper", "#42646a", PAPER, 4.5],
  ["rule number      deep/white", "#0e7c86", SHEET, 4.5],
  ["caption          ink3p/paper", "#5f7f84", PAPER, 4.5],
  ["caption new      #52737a/paper", "#52737a", PAPER, 4.5],
  ["footer copy      ink2/inkonpaper", "#a9c7ca", "#08262e", 4.5],
  ["faq marker       ink2p/paper", "#42646a", PAPER, 4.5],
  ["btn label        onsignal/signal", "#10202a", "#ff7a55", 4.5],
];
let fail = 0;
for (const [name, fg, bg, min] of checks) {
  const r = ratio(fg, bg);
  const ok = r >= min;
  if (!ok) fail++;
  console.log(`${ok ? "pass" : "FAIL"}  ${r.toFixed(2)}  ${min}  ${name}`);
}
console.log(fail ? `${fail} below target` : "all meet AA");
process.exit(fail ? 1 : 0);