I couldn't write the file to disk or run it in a browser in this session, so this is untested. Save it as `liquid-cat.html` and open it.

```html
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Liquid Cat</title>
<style>
  html, body { height: 100%; margin: 0; }
  body { display: grid; place-items: center; background: #2b2430; }
  svg {
    display: block;
    width: min(96vw, calc(96vh * 1000 / 480));
    aspect-ratio: 1000 / 480;
    height: auto;
    border-radius: 18px;
    box-shadow: 0 18px 60px rgba(0, 0, 0, .45);
    cursor: pointer;
    user-select: none;
  }
  .fx {
    font: 900 34px "Comic Sans MS", "Chalkboard SE", "Marker Felt", "Segoe Print", system-ui, sans-serif;
    fill: #fff; stroke: #5b3413; stroke-width: 7px;
    paint-order: stroke; stroke-linejoin: round; pointer-events: none;
  }
</style>
</head>
<body>
<svg id="stage" viewBox="0 40 1000 480" role="img"
     aria-label="A cartoon cat pours itself through a narrow glass tube">
  <defs>
    <linearGradient id="gWall" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#fff4e6"/><stop offset="1" stop-color="#fbdcc6"/>
    </linearGradient>
    <linearGradient id="gWood" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#cf9566"/><stop offset="1" stop-color="#b97c50"/>
    </linearGradient>
  </defs>

  <!-- room -->
  <rect x="0" y="40" width="1000" height="480" fill="url(#gWall)"/>
  <g transform="translate(790 78)">
    <rect width="130" height="96" rx="6" fill="#fff8ee" stroke="#b9855a" stroke-width="6"/>
    <path d="M30 48q28-26 58 0q-30 26-58 0zM88 48l18-14v28z" fill="#8fd0e0" stroke="#4d93a6"
          stroke-width="3" stroke-linejoin="round"/>
    <circle cx="46" cy="44" r="3" fill="#2c5f6e"/>
  </g>

  <!-- ground -->
  <rect x="0" y="435" width="1000" height="85" fill="#c9a077"/>
  <rect x="0" y="435" width="1000" height="7" fill="#e0bd95"/>

  <!-- counter -->
  <rect x="-10" y="207" width="350" height="228" fill="url(#gWood)"/>
  <rect x="-10" y="195" width="364" height="14" rx="5" fill="#a96d42"/>
  <rect x="26" y="232" width="282" height="76" rx="9" fill="none" stroke="#a2683d" stroke-width="3"/>
  <circle cx="167" cy="270" r="6" fill="#8d5731"/>
  <rect x="26" y="330" width="282" height="76" rx="9" fill="none" stroke="#a2683d" stroke-width="3"/>
  <circle cx="167" cy="368" r="6" fill="#8d5731"/>

  <g id="tubeBack"></g>
  <g id="cat"></g>
  <g id="tubeFront"></g>
  <g id="fx"></g>
</svg>

<script>
(() => {
  'use strict';
  const NS = 'http://www.w3.org/2000/svg';
  const $ = id => document.getElementById(id);
  const el = (tag, attrs, parent) => {
    const e = document.createElementNS(NS, tag);
    for (const k in attrs) e.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(e);
    return e;
  };

  /* ------------------------------------------------------------------
     1. The route: a centreline the cat flows along (arc-length table)
     ------------------------------------------------------------------ */
  const R = 16;            // tube inner radius
  const WALL = 5;          // glass thickness
  const C = R + WALL;      // centreline height above the floor outside the tube
  const BR = 60;           // bend radius
  const Y1 = 174, Y2 = Y1 + 2 * BR, Y3 = Y2 + 2 * BR;
  const X0 = -320, X_IN = 330, XB1 = 620, XB2 = 470, X_OUT = 600, X_END = 1500;

  const raw = [];
  const addLine = (x1, y1, x2, y2) => {
    const n = Math.ceil(Math.hypot(x2 - x1, y2 - y1));
    for (let i = 0; i < n; i++) raw.push([x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n]);
  };
  const addArc = (cx, cy, r, a0, a1) => {
    const n = Math.ceil(Math.abs(a1 - a0) * r);
    for (let i = 0; i < n; i++) {
      const a = a0 + (a1 - a0) * i / n;
      raw.push([cx + r * Math.cos(a), cy + r * Math.sin(a)]);
    }
  };
  addLine(X0, Y1, XB1, Y1);
  addArc(XB1, Y1 + BR, BR, -Math.PI / 2, Math.PI / 2);
  addLine(XB1, Y2, XB2, Y2);
  addArc(XB2, Y2 + BR, BR, -Math.PI / 2, -1.5 * Math.PI);
  addLine(XB2, Y3, X_END, Y3);
  raw.push([X_END, Y3]);

  const cum = [0];
  for (let i = 1; i < raw.length; i++) {
    cum.push(cum[i - 1] + Math.hypot(raw[i][0] - raw[i - 1][0], raw[i][1] - raw[i - 1][1]));
  }
  const PLEN = Math.floor(cum[cum.length - 1]);
  const PX = new Float64Array(PLEN + 1), PY = new Float64Array(PLEN + 1);
  const PNX = new Float64Array(PLEN + 1), PNY = new Float64Array(PLEN + 1);
  for (let i = 0, j = 0; i <= PLEN; i++) {
    while (j < raw.length - 2 && cum[j + 1] < i) j++;
    const f = (i - cum[j]) / (cum[j + 1] - cum[j] || 1);
    PX[i] = raw[j][0] + (raw[j + 1][0] - raw[j][0]) * f;
    PY[i] = raw[j][1] + (raw[j + 1][1] - raw[j][1]) * f;
  }
  for (let i = 0; i <= PLEN; i++) {
    const a = Math.max(0, i - 1), b = Math.min(PLEN, i + 1);
    let tx = PX[b] - PX[a], ty = PY[b] - PY[a];
    const l = Math.hypot(tx, ty) || 1;
    tx /= l; ty /= l;
    PNX[i] = ty; PNY[i] = -tx;          // "up" for something travelling along the path
  }

  const pt = { x: 0, y: 0, nx: 0, ny: -1 };   // shared scratch object
  function pathAt(s) {
    if (s <= 0) { pt.x = PX[0] + s; pt.y = PY[0]; pt.nx = 0; pt.ny = -1; return pt; }
    if (s >= PLEN) { pt.x = PX[PLEN] + (s - PLEN); pt.y = PY[PLEN]; pt.nx = 0; pt.ny = -1; return pt; }
    const i = s | 0, f = s - i;
    pt.x = PX[i] + (PX[i + 1] - PX[i]) * f;
    pt.y = PY[i] + (PY[i + 1] - PY[i]) * f;
    pt.nx = PNX[i] + (PNX[i + 1] - PNX[i]) * f;
    pt.ny = PNY[i] + (PNY[i + 1] - PNY[i]) * f;
    return pt;
  }

  const S_IN = X_IN - X0;
  const S_OUT = (XB1 - X0) + Math.PI * BR + (XB1 - XB2) + Math.PI * BR + (X_OUT - XB2);

  /* ------------------------------------------------------------------
     2. The container: how much room there is above / below the centreline
     ------------------------------------------------------------------ */
  const FLARE = 115, FL_IN = 70, FL_OUT = 60;
  function wallTop(s) {
    if (s < S_IN) { const d = (S_IN - s) / FL_IN; return R + FLARE * d * d; }
    if (s > S_OUT) { const d = (s - S_OUT) / FL_OUT; return R + FLARE * d * d; }
    return R;
  }
  function wallBot(s) {
    const d = s < S_IN ? S_IN - s : s > S_OUT ? s - S_OUT : 0;
    const k = Math.min(1, d / 14);
    return R + WALL * k * k * (3 - 2 * k);
  }

  /* ------------------------------------------------------------------
     3. The cat at rest: a loaf described by top/bottom height profiles
        u = distance behind the nose tip, y = height above the floor
     ------------------------------------------------------------------ */
  const L = 200, N = 250, DU = L / N, YM = 24, HM = 86;
  const EARS = [{ u: 24, w: 15, h: 26 }, { u: 68, w: 15, h: 22 }];

  function dome(u) {
    const xi = u / L, a = Math.abs(2 * xi - 1), p = xi < 0.5 ? 4 : 2.4;
    return YM + (HM - YM) * Math.pow(Math.max(0, 1 - Math.pow(a, p)), 1 / p);
  }
  function restTop(u) {
    let y = dome(u);
    for (const e of EARS) {
      const k = 1 - Math.abs(u - e.u) / e.w;
      if (k > 0) y += e.h * Math.pow(k, 0.85);
    }
    return y;
  }
  function restBot(u) {
    const a = Math.abs(2 * u / L - 1);
    return YM * (1 - Math.pow(Math.max(0, 1 - Math.pow(a, 5)), 0.2));
  }
  const YT = new Float64Array(N + 1), YB = new Float64Array(N + 1);
  for (let i = 0; i <= N; i++) { YT[i] = restTop(i * DU); YB[i] = restBot(i * DU); }

  /* ------------------------------------------------------------------
     4. Liquid solver: every slice keeps its area, so wherever the
        container squeezes it thinner it has to get longer.
     ------------------------------------------------------------------ */
  const S = new Float64Array(N + 1);    // path position of each slice
  const NT = new Float64Array(N + 1);   // top offset from centreline
  const NB = new Float64Array(N + 1);   // bottom offset from centreline
  const LAM = new Float64Array(N + 1);  // stretch factor of each slice

  let t = 0, jelly = 0, jv = 0, ripple = 0, walk = 0;

  const smin = (a, b, k) => {
    const h = Math.max(k - Math.abs(a - b), 0) / k;
    return Math.min(a, b) - h * h * k * 0.25;
  };

  function roundEnd(i0, dir) {
    const s0 = S[i0];
    for (let k = 0; k < 70; k++) {
      const i = i0 + dir * k;
      const d = Math.abs(S[i] - s0);
      const rc = (wallTop(S[i]) + wallBot(S[i])) * 0.5;
      if (d >= rc) break;
      const cap = Math.sqrt(d * (2 * rc - d));
      const half = (NT[i] - NB[i]) * 0.5;
      if (half > cap) {
        const mid = (NT[i] + NB[i]) * 0.5;
        NT[i] = mid + cap; NB[i] = mid - cap;
      }
    }
  }

  function solve(sTip) {
    const base = 1 + jelly + walk;
    let s = sTip;
    for (let i = 0; i <= N; i++) {
      const w = base + ripple * Math.sin(0.07 * i * DU - 14 * t);
      const nt = smin(YT[i] * w - C, wallTop(s), 10);
      let nb = Math.max(YB[i] * w - C, -wallBot(s));
      if (nb > nt) nb = nt;
      const H0 = YT[i] - YB[i];
      const lam = H0 < 1 ? 1 / w : Math.min(6, Math.max(0.4, H0 / Math.max(nt - nb, 1)));
      S[i] = s; NT[i] = nt; NB[i] = nb; LAM[i] = lam;
      s -= DU * lam;
    }
    roundEnd(0, 1);
    roundEnd(N, -1);
  }

  // rest-space point (u, y) -> screen
  const mp = [0, 0];
  function mapPt(u, y) {
    let f = u / DU;
    if (f < 0) f = 0; else if (f > N - 1e-6) f = N - 1e-6;
    const i = f | 0, k = f - i;
    const s = S[i] + (S[i + 1] - S[i]) * k;
    const nt = NT[i] + (NT[i + 1] - NT[i]) * k, nb = NB[i] + (NB[i + 1] - NB[i]) * k;
    const yt = YT[i] + (YT[i + 1] - YT[i]) * k, yb = YB[i] + (YB[i + 1] - YB[i]) * k;
    const v = yt - yb > 0.5 ? (y - yb) / (yt - yb) : 0.5;
    const n = nb + (nt - nb) * v;
    const p = pathAt(s);
    mp[0] = p.x + p.nx * n; mp[1] = p.y + p.ny * n;
    return mp;
  }
  const mapPoly = (poly, closed) => {
    let d = '';
    for (let i = 0; i < poly.length; i++) {
      const q = mapPt(poly[i][0], poly[i][1]);
      d += (i ? 'L' : 'M') + q[0].toFixed(1) + ' ' + q[1].toFixed(1);
    }
    return closed ? d + 'Z' : d;
  };
  const mapAll = (polys, closed) => {
    let d = '';
    for (const p of polys) d += mapPoly(p, closed);
    return d;
  };

  /* ------------------------------------------------------------------
     5. Cat artwork, defined in rest space and pushed through the solver
     ------------------------------------------------------------------ */
  const densify = (pts, closed, step) => {
    const out = [], n = pts.length, m = closed ? n : n - 1;
    for (let i = 0; i < m; i++) {
      const a = pts[i], b = pts[(i + 1) % n];
      const k = Math.max(1, Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / step));
      for (let q = 0; q < k; q++) out.push([a[0] + (b[0] - a[0]) * q / k, a[1] + (b[1] - a[1]) * q / k]);
    }
    if (!closed) out.push(pts[n - 1]);
    return out;
  };
  const ellipse = (cu, cy, ru, ry, n) => {
    const o = [];
    for (let i = 0; i < n; i++) {
      const a = i / n * Math.PI * 2;
      o.push([cu + ru * Math.cos(a), cy + ry * Math.sin(a)]);
    }
    return o;
  };
  const line = (u1, y1, u2, y2) => densify([[u1, y1], [u2, y2]], false, 3);
  const arc = (cu, cy, r, a0, a1) => {
    const o = [];
    for (let i = 0; i <= 8; i++) {
      const a = a0 + (a1 - a0) * i / 8;
      o.push([cu + r * Math.cos(a), cy + r * Math.sin(a)]);
    }
    return o;
  };
  const stripe = (uc, hw, depth) => {
    const pts = [], n = Math.ceil(2 * hw / 1.5);
    for (let i = 0; i <= n; i++) {
      const u = uc - hw + 2 * hw * i / n;
      pts.push([u, restTop(u) + 0.3]);
    }
    pts.push([uc + hw * 0.25, restTop(uc) - depth]);
    pts.push([uc - hw * 0.25, restTop(uc) - depth]);
    return densify(pts, true, 3);
  };
  const arcEye = (cu, cy, amp) => {
    const o = [];
    for (let i = 0; i <= 10; i++) {
      const a = Math.PI * i / 10;
      o.push([cu + 5.6 * Math.cos(a), cy + amp * Math.sin(a)]);
    }
    return o;
  };

  const F = {
    stripes: [stripe(108, 6.5, 23), stripe(128, 6.5, 26), stripe(148, 6.5, 24), stripe(168, 6, 18),
              stripe(46, 2.4, 10), stripe(39.5, 1.8, 7), stripe(52.5, 1.8, 7)],
    muzzle: [ellipse(46, 38.5, 13, 8.5, 26)],
    paws: [ellipse(31, 6.5, 10, 5.5, 22), ellipse(60, 6.5, 10, 5.5, 22)],
    ears: EARS.map(e => {
      const b = dome(e.u);
      return densify([[e.u - e.w * 0.45, b + e.h * 0.15], [e.u + e.w * 0.45, b + e.h * 0.15],
                      [e.u, b + e.h * 0.72]], true, 3);
    }),
    cheeks: [ellipse(18.5, 41.5, 5.5, 3.4, 16), ellipse(73.5, 41.5, 5.5, 3.4, 16)],
    whiskers: [line(15, 43.5, 3, 46.5), line(15, 39.5, 3, 38), line(77, 43.5, 91, 46.5), line(77, 39.5, 91, 38)],
    nose: [densify([[43.2, 43.6], [48.8, 43.6], [46, 40.4]], true, 1.5)]
  };
  const EYES = [28, 64], EY = 51;
  const FACE = {
    open: EYES.map(c => ellipse(c, EY, 5, 6.6, 20)),
    openS: EYES.map(c => ellipse(c - 1.6, EY + 2.3, 1.8, 1.8, 10)),
    wide: EYES.map(c => ellipse(c, EY, 6.2, 8, 22)),
    wideS: EYES.map(c => ellipse(c - 1.8, EY + 3, 2.4, 2.4, 10)),
    happy: EYES.map(c => arcEye(c, EY - 2.5, 5.2)),
    blink: EYES.map(c => arcEye(c, EY, -1.6)),
    stem: [line(46, 40.4, 46, 38.4)],
    smile: [arc(49.6, 38.4, 3.6, Math.PI, 2 * Math.PI), arc(42.4, 38.4, 3.6, 0, -Math.PI)],
    ooh: [ellipse(46, 36.4, 3, 3.6, 14)]
  };

  const FUR = '#f7a64a', DARK = '#dc7c2a', INK = '#5b3413', CREAM = '#ffe8c8';
  const cat = $('cat');
  const round = { 'stroke-linecap': 'round', 'stroke-linejoin': 'round', fill: 'none' };
  const eTailO = el('path', Object.assign({ stroke: INK, 'stroke-width': 17 }, round), cat);
  const eTailF = el('path', Object.assign({ stroke: FUR, 'stroke-width': 11 }, round), cat);
  const eTailT = el('path', Object.assign({ stroke: DARK, 'stroke-width': 11 }, round), cat);
  const eBody = el('path', { fill: FUR }, cat);
  const eStripes = el('path', { fill: DARK }, cat);
  const eMuzzle = el('path', { fill: CREAM }, cat);
  const ePaws = el('path', { fill: CREAM, stroke: INK, 'stroke-width': 2.2, 'stroke-linejoin': 'round' }, cat);
  const eEars = el('path', { fill: '#ffa9a9' }, cat);
  const eCheeks = el('path', { fill: '#ff8f8f', opacity: 0.5 }, cat);
  const eLine = el('path', { fill: 'none', stroke: INK, 'stroke-width': 3.2, 'stroke-linejoin': 'round' }, cat);
  const eWhisk = el('path', Object.assign({ stroke: INK, 'stroke-width': 1.8 }, round), cat);
  const eNose = el('path', { fill: '#e2607a' }, cat);
  const eEyes = el('path', { fill: '#3a2210' }, cat);
  const eEyesL = el('path', Object.assign({ stroke: '#3a2210', 'stroke-width': 2.6 }, round), cat);
  const eShine = el('path', { fill: '#fff' }, cat);

  function bodyD() {
    let d = '';
    for (let i = 0; i <= N; i++) {
      const p = pathAt(S[i]);
      d += (i ? 'L' : 'M') + (p.x + p.nx * NT[i]).toFixed(1) + ' ' + (p.y + p.ny * NT[i]).toFixed(1);
    }
    for (let i = N; i >= 0; i--) {
      const p = pathAt(S[i]);
      d += 'L' + (p.x + p.nx * NB[i]).toFixed(1) + ' ' + (p.y + p.ny * NB[i]).toFixed(1);
    }
    return d + 'Z';
  }

  // Tail: a fixed-length chain that curls up when free and lies flat when confined
  const TK = 22, TSEG = 4.6, TRAD = 8.5;
  function tailPoints(wag) {
    const f = (L - 10) / DU, i = f | 0, k = f - i;
    let s = S[i] + (S[i + 1] - S[i]) * k;
    const nt = NT[i] + (NT[i + 1] - NT[i]) * k, nb = NB[i] + (NB[i + 1] - NB[i]) * k;
    let n = nb + (nt - nb) * 0.4;
    const out = [];
    for (let q = 0; q <= TK; q++) {
      const p = pathAt(s);
      out.push(p.x + p.nx * n, p.y + p.ny * n);
      const tau = q / TK;
      const psi = 0.15 + 1.25 * tau * tau * (3 - 2 * tau) +
                  wag * Math.sin(3.1 * t - 3 * tau) * (0.3 + 0.7 * tau);
      let dn = TSEG * Math.sin(psi);
      const hi = wallTop(s) - TRAD, lo = TRAD - wallBot(s);
      if (n + dn > hi) dn = hi - n;
      if (n + dn < lo) dn = lo - n;
      if (dn > TSEG) dn = TSEG; else if (dn < -TSEG) dn = -TSEG;
      s -= Math.sqrt(TSEG * TSEG - dn * dn);
      n += dn;
    }
    return out;
  }
  const tailD = (pts, from) => {
    let d = '';
    for (let k = from; k < pts.length / 2; k++) {
      d += (k === from ? 'M' : 'L') + pts[2 * k].toFixed(1) + ' ' + pts[2 * k + 1].toFixed(1);
    }
    return d;
  };

  /* ------------------------------------------------------------------
     6. The glass tube (static)
     ------------------------------------------------------------------ */
  const offsetPts = (s0, s1, step, off) => {
    const out = [];
    for (let s = s0; ; s += step) {
      if (s > s1) s = s1;
      const o = off(s), p = pathAt(s);
      out.push([p.x + p.nx * o, p.y + p.ny * o]);
      if (s >= s1) break;
    }
    return out;
  };
  const toD = (pts, closed) =>
    pts.map((p, i) => (i ? 'L' : 'M') + p[0].toFixed(1) + ' ' + p[1].toFixed(1)).join('') + (closed ? 'Z' : '');

  (function buildTube() {
    const back = $('tubeBack'), front = $('tubeFront');
    const A0 = S_IN - 22, A1 = S_OUT + 20;
    const inner = toD(offsetPts(A0, A1, 3, wallTop)
      .concat(offsetPts(A0, A1, 3, s => -wallBot(s)).reverse()), true);
    const walls = toD(offsetPts(A0, A1, 3, s => wallTop(s) + WALL / 2)) +
                  toD(offsetPts(S_IN - 1, S_OUT + 1, 3, () => -(R + WALL / 2)));
    el('path', { d: inner, fill: '#e4f5fb', opacity: 0.75 }, back);
    el('path', { d: inner, fill: '#9fdcf0', opacity: 0.2 }, front);
    el('path', { d: walls, fill: 'none', stroke: '#6db4cc', 'stroke-width': WALL,
                 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }, front);
    el('path', { d: toD(offsetPts(S_IN + 10, S_OUT - 10, 3, s => -pathAt(s).ny * R * 0.5)),
                 fill: 'none', stroke: '#fff', 'stroke-width': 3, 'stroke-linecap': 'round',
                 opacity: 0.6, 'stroke-dasharray': '130 18 34 240' }, front);
    // wall clamps
    for (const s of [S_IN + 150, (XB1 - X0) + Math.PI * BR + 75]) {
      const p = pathAt(s), o = R + WALL + 3;
      const x1 = p.x + p.nx * o, y1 = p.y + p.ny * o, x2 = p.x - p.nx * o, y2 = p.y - p.ny * o;
      el('line', { x1, y1, x2, y2, stroke: '#8d99a8', 'stroke-width': 9, 'stroke-linecap': 'round' }, front);
      el('line', { x1, y1, x2, y2, stroke: '#c0c9d3', 'stroke-width': 3.5, 'stroke-linecap': 'round' }, front);
    }
  })();

  /* ------------------------------------------------------------------
     7. Comic text
     ------------------------------------------------------------------ */
  const mkFx = (txt, x, y, rot) => {
    const e = el('text', { class: 'fx', 'text-anchor': 'middle', opacity: 0 }, $('fx'));
    e.textContent = txt;
    return { e, x, y, rot, life: 0 };
  };
  const FX = [mkFx('?', 296, 112, 10), mkFx('sluuurp', 470, 128, -5), mkFx('plop!', 778, 300, 7)];
  function drawFx(dt) {
    for (const f of FX) {
      if (f.life <= 0) continue;
      f.life -= dt / 1.1;
      const a = Math.max(0, f.life);
      f.e.setAttribute('transform',
        `translate(${f.x} ${(f.y - 16 * (1 - a)).toFixed(1)}) rotate(${f.rot}) scale(${(0.85 + 0.3 * (1 - a)).toFixed(3)})`);
      f.e.setAttribute('opacity', Math.min(1, a * 3).toFixed(2));
    }
  }

  /* ------------------------------------------------------------------
     8. Choreography
        0 scoot in · 1 ponder · 2 flow through the tube · 3 settle
        4 be pleased · 5 scoot off
     ------------------------------------------------------------------ */
  const S_START = -40 - X0, S_STOP = 262 - X0;
  const S_REST = S_OUT + 295, S_EXIT = S_OUT + 730;
  const V = 430;      // speed of cat-stuff inside the tube (px/s)
  const ACC = 1300;
  const W0 = 5.5;     // settle spring

  let phase = 0, ph = 0, tip = S_START, vel = 0, vmat = 0;
  let popped = false, slurped = false, leaveFrom = 0;
  const setPhase = p => { phase = p; ph = 0; };

  function step(dt) {
    t += dt; ph += dt; walk = 0;
    let target = 0;
    switch (phase) {
      case 0: {
        const k = Math.min(1, ph / 2.6), e = 1 - (1 - k) * (1 - k);
        tip = S_START + (S_STOP - S_START) * e;
        walk = 0.055 * Math.sin(t * 11) * (1 - k);
        if (k >= 1) { setPhase(1); jv += 0.9; FX[0].life = 1; }
        break;
      }
      case 1: {
        const k = (ph - 1.0) / 0.5;                     // crouch before the dive
        if (k > 0) { const c = Math.min(1, k); target = -0.13 * c * c * (3 - 2 * c); }
        if (ph > 1.6) { setPhase(2); vmat = 0; vel = 0; popped = false; slurped = false; }
        break;
      }
      case 2: {
        vmat = Math.min(V, vmat + ACC * dt);
        // whatever is in the tube moves at vmat; the re-inflating part in front is slower
        let lam = 1;
        if (S[0] > S_OUT) {
          for (let i = 0; i <= N; i++) { if (S[i] <= S_OUT) { lam = LAM[i]; break; } }
        }
        const dv = vmat / lam - vel;
        vel += dv > 0 ? Math.min(dv, 2600 * dt) : Math.max(dv, -6000 * dt);
        tip += vel * dt;
        if (!slurped && S[0] > S_IN) { slurped = true; FX[1].life = 1; }
        if (!popped && S[0] > S_OUT) { popped = true; jv += 1.1; ripple = 0.035; }
        if (S[N] > S_OUT + 4) { setPhase(3); jv -= 2.2; ripple = 0.06; FX[2].life = 1; }
        break;
      }
      case 3: {
        vel += (-W0 * W0 * (tip - S_REST) - 2 * W0 * vel) * dt;
        tip += vel * dt;
        if (ph > 1.5) setPhase(4);
        break;
      }
      case 4: {
        if (ph > 1.7) { setPhase(5); leaveFrom = tip; }
        break;
      }
      case 5: {
        const k = Math.min(1, ph / 2.6);
        tip = leaveFrom + (S_EXIT - leaveFrom) * k * k;
        walk = 0.055 * Math.sin(t * 11) * Math.min(1, k * 3);
        if (k >= 1) { setPhase(0); tip = S_START; jelly = 0; jv = 0; ripple = 0; }
        break;
      }
    }
    // jelly spring (squash & stretch)
    jv += (-260 * (jelly - target) - 7 * jv) * dt;
    jelly += jv * dt;
    if (jelly > 0.3) jelly = 0.3; else if (jelly < -0.3) jelly = -0.3;
    ripple *= Math.exp(-2.2 * dt);
  }

  function render(dt) {
    const w0 = 1 + jelly + walk;
    solve(tip + 0.5 * L * (1 / w0 - 1));       // squash around the middle, not the nose

    const bd = bodyD();
    eBody.setAttribute('d', bd);
    eLine.setAttribute('d', bd);
    eStripes.setAttribute('d', mapAll(F.stripes, true));
    eMuzzle.setAttribute('d', mapAll(F.muzzle, true));
    ePaws.setAttribute('d', mapAll(F.paws, true));
    eEars.setAttribute('d', mapAll(F.ears, true));
    eCheeks.setAttribute('d', mapAll(F.cheeks, true));
    eNose.setAttribute('d', mapAll(F.nose, true));

    const wide = phase === 2 && ph > 0.12;
    const happy = phase === 3 || phase === 4;
    const blink = !wide && !happy && (t % 3.3) < 0.13;
    const shut = happy || blink;
    eEyes.setAttribute('d', shut ? '' :
      mapAll(wide ? FACE.wide : FACE.open, true) + (wide ? mapAll(FACE.ooh, true) : ''));
    eShine.setAttribute('d', shut ? '' : mapAll(wide ? FACE.wideS : FACE.openS, true));
    eEyesL.setAttribute('d', happy ? mapAll(FACE.happy, false) : blink ? mapAll(FACE.blink, false) : '');
    eWhisk.setAttribute('d', mapAll(F.whiskers, false) + mapAll(FACE.stem, false) +
      (wide ? '' : mapAll(FACE.smile, false)));

    const tp = tailPoints(phase === 1 || phase === 4 ? 0.5 : 0.2);
    const td = tailD(tp, 0);
    eTailO.setAttribute('d', td);
    eTailF.setAttribute('d', td);
    eTailT.setAttribute('d', tailD(tp, TK - 5));

    drawFx(dt);
  }

  /* ------------------------------------------------------------------
     9. Go
     ------------------------------------------------------------------ */
  let paused = false, last = performance.now();
  const toggle = () => { paused = !paused; };
  $('stage').addEventListener('click', toggle);
  addEventListener('keydown', e => { if (e.code === 'Space') { e.preventDefault(); toggle(); } });

  render(0);
  requestAnimationFrame(function frame(now) {
    const dt = Math.min(0.033, Math.max(0, (now - last) / 1000));
    last = now;
    if (!paused) { step(dt); render(dt); }
    requestAnimationFrame(frame);
  });
})();
</script>
</body>
</html>
```

What it should show: a loaf-shaped orange tabby scoots onto a counter, crouches, and gets slurped into a glass pipe. It travels the S-bend as a long striped noodle, balloons back out at the far end, lands with a jelly wobble, and scoots off before the loop restarts. Click or press Space to pause.

The liquid look comes from area conservation: the cat is cut into 250 slices that each keep their area, so where the tube squeezes a slice thinner it gets longer. The face, stripes, ears and paws are drawn through the same deformation, so they stretch and bend with the body.

The main knobs, all constants in the script:
- **`R`**: tube radius; smaller makes a longer noodle.
- **`V`**: flow speed inside the tube.
- **`BR` and the `X…` constants**: tube layout.
- **`-260` and `-7` in the jelly spring**: how wobbly the cat is.

If something looks off when you run it, tell me what you see and I'll fix it.