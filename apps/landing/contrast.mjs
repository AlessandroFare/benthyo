// Contrast check for the landing's text colours. WCAG 2.1 AA: 4.5 for body
// text, 3.0 for text at 24px+ (or 18.66px+ bold).
// The colours are the app's own tokens (apps/mobile lib/core/theme/app_theme.dart).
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

const GROUND = "#00161D", RAISED = "#05232B", PAPER = "#F1FBFF", SHEET = "#FFFFFF";
const checks = [
  ["hero lede        ink2/ground", "#A9C7CA", GROUND, 4.5],
  ["hero note        ink3/ground", "#7B9C9F", GROUND, 4.5],
  ["eyebrow dark     data/ground", "#67E0D2", GROUND, 4.5],
  ["body dark        ink/ground", "#EAF6F7", GROUND, 4.5],
  ["nav link         ink2/ground", "#A9C7CA", GROUND, 4.5],
  ["store small      ink3/raised", "#7B9C9F", RAISED, 4.5],
  ["section lede     ink2/paper", "#42646A", PAPER, 4.5],
  ["eyebrow salt     deep/paper", "#0E7C86", PAPER, 4.5],
  ["reason body      ink2/white", "#42646A", SHEET, 4.5],
  ["faq answer       ink2/paper", "#42646A", PAPER, 4.5],
  ["rule number      deep/white", "#0E7C86", SHEET, 4.5],
  ["caption          ink3p/paper", "#52737A", PAPER, 4.5],
  ["caption new      #52737a/paper", "#52737A", PAPER, 4.5],
  ["footer copy      ink2/inkonpaper", "#A9C7CA", "#08262E", 4.5],
  ["faq marker       ink2p/paper", "#42646A", PAPER, 4.5],
  ["btn label        onsignal/signal", "#10202A", "#FF7A55", 4.5],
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
