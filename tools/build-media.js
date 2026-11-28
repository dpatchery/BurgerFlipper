// Draws Burger Flipper's textures (uncompressed 32-bit TGA, power-of-two sizes) into Media/.
// Run from the AddOns folder:   node BurgerFlipper/tools/build-media.js [previewDir]
// With previewDir, also writes enlarged PNG previews there (for checking the art).
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const media = path.resolve(__dirname, "..", "Media");
const previewDir = process.argv[2];
fs.mkdirSync(media, { recursive: true });

// ---------------------------------------------------------------------------
// Image helpers. A drawing is a function (x, y) -> [r, g, b, a] (0..1) over continuous
// pixel coordinates (y down); each pixel averages SS x SS samples.

const SS = 4;
function render(w, h, fn) {
  const px = new Float64Array(w * h * 4);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let sy = 0; sy < SS; sy++) {
        for (let sx = 0; sx < SS; sx++) {
          const c = fn(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS);
          r += c[0] * c[3]; g += c[1] * c[3]; b += c[2] * c[3]; a += c[3];
        }
      }
      const i = (y * w + x) * 4;
      const n = SS * SS;
      px[i] = a > 0 ? r / a : 0;
      px[i + 1] = a > 0 ? g / a : 0;
      px[i + 2] = a > 0 ? b / a : 0;
      px[i + 3] = a / n;
    }
  }
  return { w, h, px };
}

const clamp = (v, lo = 0, hi = 1) => Math.max(lo, Math.min(hi, v));
const byte = (v) => Math.round(clamp(v) * 255);

function writeTGA(name, img) {
  const { w, h, px } = img;
  if ((w & (w - 1)) || (h & (h - 1))) throw new Error(name + ": size must be a power of two");
  const buf = Buffer.alloc(18 + w * h * 4);
  buf[2] = 2;              // uncompressed true colour
  buf.writeUInt16LE(w, 12);
  buf.writeUInt16LE(h, 14);
  buf[16] = 32;            // bits per pixel
  buf[17] = 0x08;          // 8 alpha bits, bottom-left origin
  let o = 18;
  for (let y = h - 1; y >= 0; y--) {
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      buf[o++] = byte(px[i + 2]); buf[o++] = byte(px[i + 1]); buf[o++] = byte(px[i]); buf[o++] = byte(px[i + 3]);
    }
  }
  fs.writeFileSync(path.join(media, name + ".tga"), buf);
  if (previewDir) writePNG(path.join(previewDir, name + ".png"), img, Math.max(1, Math.floor(256 / Math.max(w, h))));
}

// PNG preview, scaled up, over a checkerboard so transparency shows.
function writePNG(file, img, scale) {
  const { w, h, px } = img;
  const W = w * scale, H = h * scale;
  const raw = Buffer.alloc((W * 3 + 1) * H);
  let o = 0;
  for (let y = 0; y < H; y++) {
    raw[o++] = 0;
    for (let x = 0; x < W; x++) {
      const i = (Math.floor(y / scale) * w + Math.floor(x / scale)) * 4;
      const bg = ((Math.floor(x / 8) + Math.floor(y / 8)) % 2) ? 0.35 : 0.25;
      const a = px[i + 3];
      for (let c = 0; c < 3; c++) raw[o++] = byte(px[i + c] * a + bg * (1 - a));
    }
  }
  const crcTable = [];
  for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcTable[n] = c >>> 0; }
  const crc = (b) => { let c = 0xffffffff; for (const v of b) c = crcTable[(c ^ v) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type), data]);
    const c = Buffer.alloc(4); c.writeUInt32BE(crc(td));
    return Buffer.concat([len, td, c]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(W, 0); ihdr.writeUInt32BE(H, 4); ihdr[8] = 8; ihdr[9] = 2;
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", ihdr), chunk("IDAT", zlib.deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]));
}

// Signed distance helpers (negative inside).
const len = (x, y) => Math.hypot(x, y);
function sdRoundRect(x, y, cx, cy, hw, hh, r) {
  const qx = Math.abs(x - cx) - hw + r, qy = Math.abs(y - cy) - hh + r;
  return len(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - r;
}
function sdEllipse(x, y, cx, cy, rx, ry) {
  const k = len((x - cx) / rx, (y - cy) / ry);
  return (k - 1) * Math.min(rx, ry);
}
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
// Fill with an outline: d is the shape's distance, fill and line colours, line width.
function layer(d, fill, line, lw) {
  if (d > 0) return null;
  return d > -lw ? line : fill;
}

// Deterministic noise.
function rng(seed) { let s = seed >>> 0; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }

// ---------------------------------------------------------------------------
// Burger icon (64x64)

const BROWN_LINE = [0.22, 0.11, 0.04];
const seeds = [[22, 17, 0.5], [31, 14, -0.3], [40, 17, 0.2], [27, 22, -0.6], [36, 22, 0.7], [45, 23, -0.2], [18, 24, 0.4]];
writeTGA("burger", render(64, 64, (x, y) => {
  let c = null;
  const put = (col) => { if (col) c = col; };
  // bottom bun
  const bb = sdRoundRect(x, y, 32, 51, 22.5, 6, 5.5);
  put(layer(bb, mix([0.93, 0.62, 0.25], [0.72, 0.4, 0.13], clamp((y - 46) / 10)), BROWN_LINE, 1.6));
  // patty: bumpy edges
  const pd = sdRoundRect(x, y, 32, 41.5, 25, 5.5, 5.5) + 0.6 * Math.sin(x * 1.3) * Math.sin(y * 0.9);
  let patty = mix([0.47, 0.24, 0.11], [0.3, 0.14, 0.06], clamp((y - 37) / 10));
  if (Math.abs(((x + y * 0.5) % 9) - 4.5) < 0.7 && pd < -2) patty = [0.24, 0.11, 0.04];   // grill marks
  put(layer(pd, patty, BROWN_LINE, 1.5));
  // cheese: a slice with drips
  let cd = sdRoundRect(x, y, 32, 35.5, 25.5, 2, 1);
  for (const dx of [17, 33, 46]) {
    const t = clamp((y - 35) / 6);
    const tri = Math.max(Math.abs(x - dx) - 3.5 * (1 - t), y - 41.5, 35 - y);
    cd = Math.min(cd, tri);
  }
  put(layer(cd, [1, 0.8, 0.16], [0.6, 0.38, 0.02], 1.2));
  // lettuce: wavy band
  const wave = 1.4 * Math.sin(x * 0.95);
  const ld = Math.max(Math.abs(y - (32.5 + wave * 0.4)) - 2.2 - Math.max(0, wave), Math.abs(x - 32) - 27);
  put(layer(ld, mix([0.5, 0.86, 0.26], [0.28, 0.62, 0.15], clamp((y - 30) / 5)), [0.12, 0.33, 0.06], 1.2));
  // top bun: a dome with a flat bottom
  const td = Math.max(sdEllipse(x, y, 32, 31.5, 25.5, 22), y - 31.5);
  const tdr = Math.max(td, -sdRoundRect(x, y, 32, 40, 40, 8.5, 0)) ; // keep the dome only
  if (tdr <= 0) {
    let col = mix([0.98, 0.7, 0.3], [0.78, 0.43, 0.13], clamp((y - 10) / 22));
    const hl = sdEllipse(x, y, 23, 17, 9, 4.5);
    if (hl < 0) col = mix(col, [1, 0.92, 0.7], clamp(-hl / 3) * 0.55);
    put(layer(tdr, col, BROWN_LINE, 1.6));
  }
  // sesame seeds
  for (const [sx, sy, rot] of seeds) {
    const cs = Math.cos(rot), sn = Math.sin(rot);
    const lx = (x - sx) * cs + (y - sy) * sn, ly = -(x - sx) * sn + (y - sy) * cs;
    if (sdEllipse(lx, ly, 0, 0, 1.9, 1.1) < 0) put([1, 0.96, 0.82]);
  }
  return c ? [...c, 1] : [0, 0, 0, 0];
}));

// ---------------------------------------------------------------------------
// Star (32x32), white: tinted in game (gold earned, grey not).

function starPoly(cx, cy, ro, ri, n = 5) {
  const pts = [];
  for (let i = 0; i < n * 2; i++) {
    const a = -Math.PI / 2 + i * Math.PI / n;
    const r = i % 2 ? ri : ro;
    pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
  }
  return pts;
}
function inPoly(x, y, pts) {
  let inside = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [xi, yi] = pts[i], [xj, yj] = pts[j];
    if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}
const STAR = starPoly(16, 17, 15, 6.4);
writeTGA("star", render(32, 32, (x, y) => (inPoly(x, y, STAR) ? [1, 1, 1, 1] : [0, 0, 0, 0])));

// Sparkle (32x32): a four-point twinkle, white.
writeTGA("sparkle", render(32, 32, (x, y) => {
  const dx = Math.abs(x - 16), dy = Math.abs(y - 16);
  const d = Math.pow(dx, 0.5) + Math.pow(dy, 0.5);
  const core = clamp(1 - len(dx, dy) / 7);
  const a = clamp((3.2 - d) / 1.4) + core * 0.6;
  return [1, 1, 1, clamp(a)];
}));

// ---------------------------------------------------------------------------
// Diner checkers (16x16, tiles): ketchup red and cream.

writeTGA("checker", render(16, 16, (x, y) => {
  const odd = (Math.floor(x / 8) + Math.floor(y / 8)) % 2;
  return odd ? [0.76, 0.15, 0.13, 1] : [0.97, 0.93, 0.84, 1];
}));

// Grain (128x128, tiles): white with noisy alpha, for chalkboard dust and paper fibre.
{
  const r = rng(7);
  const G = 16;
  const lattice = Array.from({ length: G * G }, () => r());
  const fine = Array.from({ length: 128 * 128 }, () => r());
  const smooth = (t) => t * t * (3 - 2 * t);
  writeTGA("grain", render(128, 128, (x, y) => {
    const gx = (x / 128) * G, gy = (y / 128) * G;
    const x0 = Math.floor(gx), y0 = Math.floor(gy);
    const tx = smooth(gx - x0), ty = smooth(gy - y0);
    const L = (i, j) => lattice[((j + G) % G) * G + ((i + G) % G)];
    const v = (L(x0, y0) * (1 - tx) + L(x0 + 1, y0) * tx) * (1 - ty) + (L(x0, y0 + 1) * (1 - tx) + L(x0 + 1, y0 + 1) * tx) * ty;
    const f = fine[Math.floor(y) % 128 * 128 + Math.floor(x) % 128];
    return [1, 1, 1, clamp(0.25 + 0.45 * v + 0.3 * f)];
  }));
}

// Ticket edge (16x8, tiles sideways): paper teeth pointing down, white (tinted to paper).
writeTGA("zigzag", render(16, 8, (x, y) => {
  const edge = 1 + 6 * (1 - Math.abs(x - 8) / 8);
  return y < edge ? [1, 1, 1, 1] : [0, 0, 0, 0];
}));

// Rubber stamp frame (128x64): rough double outline, white (tinted red in game).
{
  const r = rng(42);
  const holes = Array.from({ length: 60 }, () => [r() * 128, r() * 64, 0.6 + r() * 1.8]);
  writeTGA("stamp", render(128, 64, (x, y) => {
    const outer = Math.abs(sdRoundRect(x, y, 64, 32, 60, 28, 7)) - 2.2;
    const inner = Math.abs(sdRoundRect(x, y, 64, 32, 54, 22, 4)) - 0.9;
    let a = (outer < 0 || inner < 0) ? 1 : 0;
    for (const [hx, hy, hr] of holes) if (len(x - hx, y - hy) < hr) a *= 0.15;
    return [1, 1, 1, a];
  }));
}

// Soft glow (64x64): white radial falloff.
writeTGA("glow", render(64, 64, (x, y) => {
  const d = len(x - 32, y - 32) / 32;
  return [1, 1, 1, Math.pow(clamp(1 - d), 2)];
}));

// Pin / nail head (16x16): a shaded white ball with a shine (tinted per theme) and a shadow.
writeTGA("pin", render(16, 16, (x, y) => {
  const d = len(x - 8, y - 7.5);
  if (d > 5.5) {
    const sh = len(x - 9, y - 9.5);
    return sh < 5.5 ? [0, 0, 0, 0.35] : [0, 0, 0, 0];
  }
  let c = mix([1, 1, 1], [0.45, 0.45, 0.45], clamp(d / 5.5));
  const hl = len(x - 6.3, y - 5.8);
  if (hl < 2) c = mix(c, [1, 1, 1], clamp(1 - hl / 2));
  return [...c, 1];
}));

// Skull (32x32), bone white with dark sockets: the Undercity rating mark (tinted per theme).
writeTGA("skull", render(32, 32, (x, y) => {
  const cranium = sdEllipse(x, y, 16, 13, 11, 10);
  const jaw = sdRoundRect(x, y, 16, 23, 6.5, 4.5, 2.5);
  const d = Math.min(cranium, jaw);
  if (d > 0) return [0, 0, 0, 0];
  const eyeL = sdEllipse(x, y, 11.5, 14, 3.2, 3.6), eyeR = sdEllipse(x, y, 20.5, 14, 3.2, 3.6);
  const nose = Math.max(Math.abs(x - 16) - (y - 17.5) * 0.7, y - 21, 17.5 - y);
  const teeth = y > 23.5 && y < 27 && (Math.abs(((x - 16) % 3 + 3) % 3 - 1.5) < 0.35) && Math.abs(x - 16) < 5.5;
  if (eyeL < 0 || eyeR < 0 || nose < 0 || teeth) return [0.12, 0.1, 0.08, 1];
  if (d > -1.2) return [0.35, 0.33, 0.28, 1];
  const shade = clamp((y - 4) / 26) * 0.25 + clamp(len(x - 11, y - 7) / 14) * 0.15;
  return [1 - shade, 1 - shade, 0.96 - shade, 1];
}));

// Stone bricks (64x64, tiles): grey bricks and mortar, for sewer-stone header bands.
{
  const r = rng(99);
  const tone = Array.from({ length: 32 }, () => 0.75 + r() * 0.25);
  const speck = Array.from({ length: 64 * 64 }, () => r());
  writeTGA("bricks", render(64, 64, (x, y) => {
    const row = Math.floor(y / 16);
    const off = row % 2 ? 16 : 0;
    const col = Math.floor(((x + off) % 64) / 32);
    const bx = ((x + off) % 32), by = y % 16;
    const mortar = Math.min(bx, 32 - bx, by, 16 - by);
    const t = tone[(row * 2 + col) % 32];
    const s = speck[(Math.floor(y) % 64) * 64 + (Math.floor(x) % 64)];
    if (mortar < 1.2) return [0.3, 0.3, 0.3, 1];
    const edge = clamp(mortar / 3);
    const v = t * (0.75 + 0.25 * edge) - s * 0.12;
    return [v, v, v, 1];
  }));
}

// Slime drips (64x16, tiles sideways): a band with drips hanging down, white (tinted per theme).
{
  const drips = [[6, 9, 2.6], [19, 6, 2.0], [31, 10.5, 3.0], [44, 7, 2.2], [55, 9.5, 2.6]];
  writeTGA("drip", render(64, 16, (x, y) => {
    let d = y - 4.5 - 0.9 * Math.sin(x * 0.4);
    for (const [dx, dl, dw] of drips) {
      const stem = Math.max(Math.abs(x - dx) - dw * 0.8 * (1 - 0.25 * clamp(y / dl)), y - dl);
      const bulb = len(x - dx, y - dl) - dw;
      d = Math.min(d, stem, bulb);
    }
    return d < 0 ? [1, 1, 1, clamp(-d * 1.5)] : [0, 0, 0, 0];
  }));
}

// Thunder Bluff: a painted hide band (64x64, tiles sideways, drawn once top to bottom): tan hide,
// red ochre stripes with a turquoise line inside each, and a row of diamonds between them. In
// colour (the theme's header colour only darkens it a little).
{
  const r = rng(1456);
  const G = 8;
  const lattice = Array.from({ length: G * G }, () => r());
  const smooth = (t) => t * t * (3 - 2 * t);
  const mottle = (x, y) => {
    const gx = (x / 64) * G, gy = (y / 64) * G;
    const x0 = Math.floor(gx), y0 = Math.floor(gy);
    const tx = smooth(gx - x0), ty = smooth(gy - y0);
    const L = (i, j) => lattice[((j + G) % G) * G + ((i + G) % G)];
    return (L(x0, y0) * (1 - tx) + L(x0 + 1, y0) * tx) * (1 - ty) + (L(x0, y0 + 1) * (1 - tx) + L(x0 + 1, y0 + 1) * tx) * ty;
  };
  const RED = [0.66, 0.2, 0.11], TURQ = [0.22, 0.62, 0.64], CREAM = [0.95, 0.88, 0.7], DARK = [0.24, 0.13, 0.06];
  writeTGA("totem", render(64, 64, (x, y) => {
    const m = mottle(x, y);
    let c = mix([0.6, 0.44, 0.28], [0.74, 0.57, 0.38], m);
    const paint = (col, a) => { c = mix(c, col, a * (0.82 + 0.18 * m)); };
    const dy = Math.min(y, 64 - y);                   // distance from the nearer edge (mirrored)
    if (dy > 3 && dy < 8.5) paint(RED, 1);
    if (dy > 10 && dy < 11.8) paint(TURQ, 1);
    // diamonds at x = 16 and 48, red half-triangles at the tile edges between them
    const lx = ((x % 32) + 32) % 32;
    const dd = Math.abs(lx - 16) + Math.abs(y - 32);
    if (dd < 15.5) paint(dd > 13.8 ? DARK : (dd > 8 ? TURQ : (dd > 6.3 ? DARK : CREAM)), 1);
    const ex = Math.min(lx, 32 - lx);                 // distance from a tile edge
    if (y > 14 && y < 50 && Math.abs(y - 32) + ex * 1.6 < 12) paint(RED, 1);
    return [...c, 1];
  }));
}

// Leather fringe (64x16, tiles sideways): a strip of hide with thongs hanging down, a bead
// on some. In colour (headerEdge white).
{
  const thongs = [];
  for (let i = 0; i < 16; i++) thongs.push([2 + i * 4, 9 + ((i * 7) % 5), i % 4 === 1 ? (i % 8 === 1 ? "t" : "r") : null]);
  writeTGA("fringe", render(64, 16, (x, y) => {
    if (y < 3.5) return [...mix([0.5, 0.33, 0.18], [0.38, 0.24, 0.12], clamp(y / 3.5)), 1];
    for (const [tx, tl, bead] of thongs) {
      if (bead) {
        const bd = len(x - tx, y - (tl - 2.5));
        if (bd < 1.9) return [...(bead === "t" ? [0.3, 0.75, 0.76] : [0.75, 0.22, 0.12]), 1];
      }
      const w = 0.85 - 0.25 * clamp((y - 3.5) / (tl - 3.5));
      if (Math.abs(x - tx) < w && y < tl) return [...mix([0.55, 0.37, 0.2], [0.42, 0.27, 0.13], clamp((y - 3) / 12)), 1];
    }
    return [0, 0, 0, 0];
  }));
}

// Feather (32x32), white with a grey quill: the Thunder Bluff rating mark (tinted per theme).
writeTGA("feather", render(32, 32, (x, y) => {
  // along the feather (u, from the tip at the top right to the quill at the bottom left) and across it (v)
  const ax = 25.5, ay = 4.5, bx = 6.5, by = 27.5;
  const L = len(bx - ax, by - ay), ux = (bx - ax) / L, uy = (by - ay) / L;
  const u = (x - ax) * ux + (y - ay) * uy, v = -(x - ax) * uy + (y - ay) * ux;
  const t = u / L;
  if (t < 0 || t > 1) return [0, 0, 0, 0];
  if (Math.abs(v) < 0.7 && t > 0.05) return [0.55, 0.52, 0.48, 1];       // the quill
  if (t > 0.86) return [0, 0, 0, 0];                                    // bare quill at the end
  const half = 5 * Math.pow(Math.sin(Math.PI * Math.pow(t / 0.86, 0.55)), 0.7);
  const notch = (v > 0 && Math.abs(t - 0.52) < 0.025) || (v < 0 && Math.abs(t - 0.36) < 0.025);
  if (Math.abs(v) > half || notch) return [0, 0, 0, 0];
  const barb = 0.88 + 0.12 * Math.sin((u + Math.abs(v) * 1.2) * 2.2);
  const s = barb * (1 - 0.25 * clamp(Math.abs(v) / half));
  return [s, s, s, 1];
}));

// Stormwind: a tabard band (64x64, tiles sideways, drawn once top to bottom): royal blue cloth,
// gold borders with a white line inside, and a gold diamond lattice with studs between. In colour.
{
  const r = rng(1453);
  const weave = Array.from({ length: 64 * 64 }, () => r());
  const BLUE_HI = [0.17, 0.3, 0.62], BLUE_LO = [0.08, 0.15, 0.36], GOLD = [0.92, 0.74, 0.3], WHITE = [0.9, 0.9, 0.86];
  writeTGA("heraldry", render(64, 64, (x, y) => {
    const w = weave[(Math.floor(y) % 64) * 64 + (Math.floor(x) % 64)];
    let c = mix(BLUE_HI, BLUE_LO, clamp(Math.abs(y - 32) / 34) * 0.6 + w * 0.12);
    const dy = Math.min(y, 64 - y);
    if (dy > 2.5 && dy < 7) c = mix(GOLD, [0.7, 0.52, 0.18], clamp((dy - 2.5) / 4.5) * 0.5);
    else if (dy > 8.2 && dy < 9.6) c = WHITE;
    else if (dy >= 11) {
      // diagonal lines 16px apart both ways make diamonds; a stud where they cross
      const a = ((x + y) % 16 + 16) % 16, b = ((x - y) % 16 + 16) % 16;
      const line = Math.min(a, 16 - a, b, 16 - b);
      if (line < 0.7) c = mix(c, GOLD, 0.6);
      const sx = Math.round((x + y) / 16) * 16, sy = Math.round((x - y) / 16) * 16;
      const cx = (sx + sy) / 2, cy = (sx - sy) / 2;
      if (len(x - cx, y - cy) < 1.9) c = GOLD;
    }
    return [...c, 1];
  }));
}

// Pennants (64x16, tiles sideways): a gold rod with gold-edged blue pennants hanging from it.
// In colour (headerEdge white).
writeTGA("pennant", render(64, 16, (x, y) => {
  if (y < 2.2) return [...mix([1, 0.85, 0.42], [0.72, 0.54, 0.2], y / 2.2), 1];
  const lx = ((x % 16) + 16) % 16;
  const half = 6.5 * (1 - (y - 2.2) / 12.5);           // a triangle 13 wide, 12.5 long
  const d = Math.abs(lx - 8) - half;
  if (d > 0 || y > 14.7) return [0, 0, 0, 0];
  if (d > -1.1) return [0.92, 0.74, 0.3, 1];
  return [...mix([0.18, 0.32, 0.66], [0.1, 0.18, 0.42], (y - 2) / 13), 1];
}));

// Crown (32x32), white with grey shading and dark jewels: the Stormwind rating mark (tinted gold).
writeTGA("crown", render(32, 32, (x, y) => {
  const band = sdRoundRect(x, y, 16, 23.5, 11.5, 3.5, 1);
  // the top: three points with a ball on each, between the band and y = 8
  const pts = [[4.5, 19.8], [4.5, 10], [10, 15.5], [16, 7.5], [22, 15.5], [27.5, 10], [27.5, 19.8]];
  const top = inPoly(x, y, pts);
  const ball = Math.min(len(x - 4.5, y - 8.6), len(x - 16, y - 6), len(x - 27.5, y - 8.6)) - 2.1;
  if (!(band < 0 || top || ball < 0)) return [0, 0, 0, 0];
  if (band < 0 && Math.min(len(x - 9.5, y - 23.5), len(x - 16, y - 23.5), len(x - 22.5, y - 23.5)) < 1.6) return [0.2, 0.22, 0.3, 1];
  if (band > -0.9 && band < 0) return [0.55, 0.55, 0.55, 1];
  const s = 1 - 0.3 * clamp((y - 6) / 22);
  return [s, s, s, 1];
}));

// Value noise that tiles every 64 px (G cells across), 0..1.
function tileNoise(seed, G) {
  const r = rng(seed);
  const lattice = Array.from({ length: G * G }, () => r());
  const smooth = (t) => t * t * (3 - 2 * t);
  return (x, y) => {
    const gx = (x / 64) * G, gy = (y / 64) * G;
    const x0 = Math.floor(gx), y0 = Math.floor(gy);
    const tx = smooth(gx - x0), ty = smooth(gy - y0);
    const L = (i, j) => lattice[(((j % G) + G) % G) * G + (((i % G) + G) % G)];
    return (L(x0, y0) * (1 - tx) + L(x0 + 1, y0) * tx) * (1 - ty) + (L(x0, y0 + 1) * (1 - tx) + L(x0 + 1, y0 + 1) * tx) * ty;
  };
}

// Orgrimmar: rusted iron plates (64x64, tiles sideways, drawn once top to bottom), two per tile,
// riveted at the corners, with a red band across the middle. In colour.
{
  const n = tileNoise(1454, 8), fine = tileNoise(54, 32);
  writeTGA("warplate", render(64, 64, (x, y) => {
    const lx = x % 32;
    const seam = Math.min(lx, 32 - lx, y, 64 - y);
    const rust = clamp(n(x, y) * 1.3 - 0.25 + fine(x, y) * 0.3);
    let c = mix([0.32, 0.3, 0.29], [0.5, 0.24, 0.12], rust);
    if (Math.abs(y - 32) < 7) c = mix(c, [0.55, 0.08, 0.05], 0.8);           // the red war band
    if (Math.abs(Math.abs(y - 32) - 7) < 0.8) c = [0.12, 0.08, 0.07];
    if (seam < 1.3) c = [0.1, 0.08, 0.07];
    else if (seam < 2.6) c = mix(c, [0.62, 0.58, 0.54], 0.3);              // the plate's bevel
    for (const [rx, ry] of [[5, 5], [27, 5], [5, 59], [27, 59]]) {
      const d = len(lx - rx, y - ry);
      if (d < 2.3) c = mix([0.7, 0.66, 0.6], [0.2, 0.18, 0.17], clamp(len(lx - rx + 0.8, y - ry + 0.8) / 2.6));
    }
    return [...c, 1];
  }));
}

// Iron spikes (64x16, tiles sideways): a black iron rail with spikes pointing down. In colour.
writeTGA("spikes", render(64, 16, (x, y) => {
  if (y < 2.6) return [...mix([0.4, 0.36, 0.34], [0.14, 0.12, 0.11], y / 2.6), 1];
  const lx = ((x % 8) + 8) % 8;
  const long = Math.floor(x / 8) % 2 === 0;
  const tip = long ? 15 : 10;
  const half = 3.1 * (1 - (y - 2.6) / (tip - 2.6));
  if (Math.abs(lx - 4) > half || y > tip) return [0, 0, 0, 0];
  const lit = lx < 4 ? 0.36 : 0.16;
  return [lit, lit * 0.92, lit * 0.88, 1];
}));

// Axe (32x32), white with grey shading: the Orgrimmar rating mark (tinted per theme).
writeTGA("axe", render(32, 32, (x, y) => {
  // along the handle (u, from the butt at the bottom left) and across it (v)
  const ax = 6, ay = 29, bx = 24, by = 4;
  const L = len(bx - ax, by - ay), ux = (bx - ax) / L, uy = (by - ay) / L;
  const u = (x - ax) * ux + (y - ay) * uy, v = (x - ax) * -uy + (y - ay) * ux;
  const uc = L * 0.76;
  // the blade flares out to the right of the handle, with a curved cutting edge
  const du = u - uc;
  if (v > 0.8 && Math.abs(du) < 2.8 + (v - 0.8) * 0.85 && v < 12.5 - du * du / 11) {
    const edge = v > 11.2 - du * du / 11;
    const s = edge ? 1 : 0.8 - 0.12 * clamp(v / 10);
    return [s, s, s, 1];
  }
  // a back spike on the other side
  if (v < -0.8 && v > -5.5 && Math.abs(du) < 1.8 * (1 - (-v - 0.8) / 4.7)) return [0.72, 0.72, 0.72, 1];
  if (u > 0 && u < L && Math.abs(v) < 1.3) {
    const wrap = u < 9 && ((u % 2.6) + 2.6) % 2.6 < 1.1;
    const s = wrap ? 0.78 : 0.6;
    return [s, s, s, 1];
  }
  return [0, 0, 0, 0];
}));

// Ironforge: a carved granite band (64x64, tiles sideways, drawn once top to bottom): grey stone,
// bronze trim top and bottom, and a carved key pattern (a running square spiral) between. In colour.
{
  const n = tileNoise(1455, 16);
  const BRONZE = [0.78, 0.55, 0.26], BRONZE_DK = [0.42, 0.26, 0.1];
  writeTGA("runestone", render(64, 64, (x, y) => {
    let c = mix([0.36, 0.35, 0.34], [0.5, 0.49, 0.47], n(x, y));
    const dy = Math.min(y, 64 - y);
    if (dy < 6) return [...mix(BRONZE, BRONZE_DK, clamp(Math.abs(dy - 3) / 3) * 0.7), 1];
    if (dy < 7.2) return [0.16, 0.14, 0.12, 1];
    // the key pattern: in each 16x16 cell (rows 16..48), a hook of carved grooves
    if (y >= 16 && y < 48) {
      const cx = x % 16, cy = (y - 16) % 16, row = Math.floor((y - 16) / 16);
      const gx = row ? 15 - cx : cx;                       // the second row mirrors the first
      const g = (x0, y0, x1, y1) => gx >= x0 && gx < x1 && cy >= y0 && cy < y1;
      const groove = g(1, 1, 15, 3) || g(13, 1, 15, 13) || g(5, 11, 15, 13) || g(5, 5, 7, 13) || g(5, 5, 11, 7) || g(1, 1, 3, 16);
      if (groove) c = mix(c, [0.14, 0.13, 0.13], 0.75);
      else if (g(1, 0, 16, 1) || g(0, 0, 1, 16)) c = mix(c, [0.65, 0.64, 0.6], 0.3);   // a lit edge
    }
    return [...c, 1];
  }));
}

// Chain (64x16, tiles sideways): bronze trim with heavy iron links hanging along it. In colour.
writeTGA("chain", render(64, 16, (x, y) => {
  if (y < 2.4) return [...mix([0.85, 0.62, 0.3], [0.45, 0.28, 0.1], y / 2.4), 1];
  const lx = ((x % 16) + 16) % 16;
  // an oval link seen face on at 8, the link between seen edge on at 0/16
  const ring = Math.abs(sdEllipse(lx, y, 8, 8.5, 5.2, 4)) - 1.1;
  const side = Math.max(Math.abs(Math.min(lx, 16 - lx)) - 3.2, Math.abs(y - 8.5) - 1.1);
  const d = Math.min(ring, side);
  if (d > 0) return [0, 0, 0, 0];
  const s = 0.25 + 0.35 * clamp(1 - (y - 4) / 10);
  return [s, s * 0.96, s * 0.92, 1];
}));

// Anvil (32x32), white with grey shading: the Ironforge rating mark (tinted bronze).
writeTGA("anvil", render(32, 32, (x, y) => {
  const face = sdRoundRect(x, y, 17, 10.5, 10, 2.5, 0.8);
  const horn = inPoly(x, y, [[7.5, 8], [7.5, 13], [1.5, 9.2]]);
  const waist = Math.max(Math.abs(x - 17) - (4 + 0.6 * Math.max(0, y - 18)), y - 25, 13 - y);
  const foot = sdRoundRect(x, y, 17, 26, 10, 2.5, 0.8);
  const d = Math.min(face, waist, foot);
  if (!(d < 0 || horn)) return [0, 0, 0, 0];
  const s = y < 12 ? 1 : 0.62 + 0.18 * clamp((x - 8) / 18);
  return [s, s, s, 1];
}));

// Darnassus: a night-violet band (64x64, tiles sideways, drawn once top to bottom): silver lines
// top and bottom and a silver vine waving through the middle with leaves on it. In colour.
{
  const n = tileNoise(1457, 8);
  const SILVER = [0.82, 0.85, 0.94], LEAF = [0.45, 0.78, 0.62], LEAF_DK = [0.22, 0.48, 0.4];
  const stars = []; { const r = rng(89); for (let i = 0; i < 14; i++) stars.push([r() * 64, 12 + r() * 40, 0.4 + r() * 0.6]); }
  writeTGA("leafband", render(64, 64, (x, y) => {
    let c = mix([0.13, 0.1, 0.26], [0.22, 0.16, 0.38], n(x, y) * 0.8 + 0.2 * (1 - Math.abs(y - 32) / 32));
    for (const [sx, sy, sb] of stars) {
      const d = len(((x - sx + 96) % 64) - 32, y - sy);
      if (d < 1.1) c = mix(c, [0.9, 0.92, 1], sb * (1 - d / 1.1));
    }
    const dy = Math.min(y, 64 - y);
    if (dy > 3 && dy < 4.6) return [...SILVER, 1];
    if (dy > 6.2 && dy < 7) return [...mix(SILVER, [0.2, 0.16, 0.36], 0.4), 1];
    // the vine: one wave per tile; leaves alternate above and below it
    const vy = 32 + 7 * Math.sin((x / 64) * Math.PI * 2);
    if (Math.abs(y - vy) < 0.9) c = SILVER;
    for (const [lx, up] of [[8, -1], [24, 1], [40, -1], [56, 1]]) {
      const by = 32 + 7 * Math.sin((lx / 64) * Math.PI * 2);
      const tipx = lx + 4, tipy = by + up * 8;
      // a leaf: a pointed oval from the vine out to the tip
      const mx = (lx + tipx) / 2, my = (by + tipy) / 2;
      const L = len(tipx - lx, tipy - by), ux = (tipx - lx) / L, uy = (tipy - by) / L;
      const u = (x - mx) * ux + (y - my) * uy, v = -(x - mx) * uy + (y - my) * ux;
      const w = 2.6 * (1 - Math.pow(Math.abs(u) / (L / 2), 1.6));
      if (Math.abs(u) < L / 2 && Math.abs(v) < w) c = Math.abs(v) < 0.35 ? LEAF_DK : mix(LEAF, LEAF_DK, clamp(v / w + 0.3));
    }
    return [...c, 1];
  }));
}

// Hanging vines (64x16, tiles sideways): a silver-green tendril line with leaves dangling. In colour.
writeTGA("vines", render(64, 16, (x, y) => {
  const lineY = 1.6 + 0.8 * Math.sin(x * 0.2);
  if (Math.abs(y - lineY) < 0.9) return [0.6, 0.78, 0.72, 1];
  for (const [vx, vl] of [[5, 10], [18, 13], [29, 8], [42, 12], [54, 9]]) {
    const sway = 1.2 * Math.sin(y * 0.5 + vx);
    if (Math.abs(x - vx - sway) < 0.55 && y < vl) return [0.4, 0.62, 0.52, 1];
    const d = sdEllipse(x, y, vx + 1.2 * Math.sin(vl * 0.5 + vx), vl + 1, 1.8, 2.8);
    if (d < 0) return [...mix([0.5, 0.82, 0.66], [0.24, 0.5, 0.42], clamp((y - vl + 2) / 5)), 1];
  }
  return [0, 0, 0, 0];
}));

// Crescent moon (32x32), white with soft shading: the Darnassus rating mark (tinted per theme).
writeTGA("moon", render(32, 32, (x, y) => {
  const outer = len(x - 16, y - 16) - 12;
  const inner = len(x - 21.5, y - 12) - 10.5;
  if (!(outer < 0 && inner > 0)) return [0, 0, 0, 0];
  const s = 0.75 + 0.25 * clamp(-outer / 4);
  return [s, s, s, 1];
}));

// Rounded box (32x32, for 9-slicing by hand isn't needed): a soft-cornered white plate.
writeTGA("plate", render(32, 32, (x, y) => {
  const d = sdRoundRect(x, y, 16, 16, 15.5, 15.5, 6);
  return [1, 1, 1, clamp(-d)];
}));

console.log("textures written to " + media + (previewDir ? ", previews in " + previewDir : ""));
