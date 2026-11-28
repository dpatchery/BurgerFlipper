// Builds the zip players install: tools/dist/BurgerFlipper-<version>.zip, holding a single
// BurgerFlipper folder with only what the game loads (the TOC, the files it lists, Media) and the
// README and CHANGELOG. tools/ (tests, build scripts) and anything else stays out.
// Run:  node BurgerFlipper/tools/package.js   (Node 22 or later, for zlib.crc32)
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const root = path.resolve(__dirname, "..");
const toc = fs.readFileSync(path.join(root, "BurgerFlipper.toc"), "utf8");
const version = (toc.match(/^## Version:\s*(\S+)/m) || [])[1] || "dev";

// What ships: the TOC, the files it lists, the media, and the two player docs.
const files = ["BurgerFlipper.toc", "README.md", "CHANGELOG.md"];
for (const line of toc.split(/\r?\n/)) {
  const f = line.trim();
  if (f && !f.startsWith("#")) files.push(f.replace(/\\/g, "/"));
}
for (const m of fs.readdirSync(path.join(root, "Media")).sort()) files.push("Media/" + m);

// A plain zip (deflate), paths with forward slashes so every unzip tool reads them.
const locals = [], centrals = [];
let offset = 0;
const now = new Date();
const dosTime = (now.getHours() << 11) | (now.getMinutes() << 5) | (now.getSeconds() >> 1);
const dosDate = ((now.getFullYear() - 1980) << 9) | ((now.getMonth() + 1) << 5) | now.getDate();
for (const f of files) {
  const from = path.join(root, f);
  if (!fs.existsSync(from)) { console.error("missing: " + f); process.exit(1); }
  const data = fs.readFileSync(from);
  const packed = zlib.deflateRawSync(data, { level: 9 });
  const name = Buffer.from("BurgerFlipper/" + f, "utf8");
  const crc = zlib.crc32(data);
  const head = Buffer.alloc(30);
  head.writeUInt32LE(0x04034b50, 0); head.writeUInt16LE(20, 4); head.writeUInt16LE(0, 6);
  head.writeUInt16LE(8, 8); head.writeUInt16LE(dosTime, 10); head.writeUInt16LE(dosDate, 12);
  head.writeUInt32LE(crc, 14); head.writeUInt32LE(packed.length, 18); head.writeUInt32LE(data.length, 22);
  head.writeUInt16LE(name.length, 26); head.writeUInt16LE(0, 28);
  locals.push(head, name, packed);
  const cen = Buffer.alloc(46);
  cen.writeUInt32LE(0x02014b50, 0); cen.writeUInt16LE(20, 4); cen.writeUInt16LE(20, 6); cen.writeUInt16LE(0, 8);
  cen.writeUInt16LE(8, 10); cen.writeUInt16LE(dosTime, 12); cen.writeUInt16LE(dosDate, 14);
  cen.writeUInt32LE(crc, 16); cen.writeUInt32LE(packed.length, 20); cen.writeUInt32LE(data.length, 24);
  cen.writeUInt16LE(name.length, 28); cen.writeUInt32LE(offset, 42);
  centrals.push(cen, name);
  offset += head.length + name.length + packed.length;
}
const central = Buffer.concat(centrals);
const end = Buffer.alloc(22);
end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(files.length, 8); end.writeUInt16LE(files.length, 10);
end.writeUInt32LE(central.length, 12); end.writeUInt32LE(offset, 16);

const out = path.join(__dirname, "dist");
fs.mkdirSync(out, { recursive: true });
const zip = path.join(out, `BurgerFlipper-${version}.zip`);
fs.writeFileSync(zip, Buffer.concat([...locals, central, end]));
console.log(`${files.length} files -> ${zip}`);
