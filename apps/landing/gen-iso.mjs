const rings = (cx, cy, base, n) => {
  let out = [];
  for (let k = 0; k < n; k++) {
    const r = base * (1 - k * 0.155);
    const pts = [];
    const m = 9;
    for (let i = 0; i < m; i++) {
      const a = (i / m) * Math.PI * 2;
      const wob = 1 + 0.13 * Math.sin(i * 2.3 + k * 1.7) + 0.06 * Math.sin(i * 5.1 - k);
      pts.push([cx + Math.cos(a) * r * wob, cy + Math.sin(a) * r * 0.68 * wob]);
    }
    let d = `M${pts[0][0].toFixed(0)} ${pts[0][1].toFixed(0)}`;
    for (let i = 0; i < m; i++) {
      const p0 = pts[(i - 1 + m) % m], p1 = pts[i], p2 = pts[(i + 1) % m], p3 = pts[(i + 2) % m];
      const c1 = [p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6];
      const c2 = [p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6];
      d += ` C${c1[0].toFixed(0)} ${c1[1].toFixed(0)} ${c2[0].toFixed(0)} ${c2[1].toFixed(0)} ${p2[0].toFixed(0)} ${p2[1].toFixed(0)}`;
    }
    out.push(d + 'Z');
  }
  return out;
};
console.log('<g transform="translate(0,0)">');
rings(1085, 360, 500, 7).forEach((d, i) => console.log(`              <path d="${d}" />`));
console.log('            </g>');
console.log('<g transform="translate(0,0)">');
rings(70, 830, 260, 4).forEach((d) => console.log(`              <path d="${d}" />`));
console.log('            </g>');
