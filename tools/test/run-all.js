// Runs every BurgerFlipper test. From the AddOns folder:  node BurgerFlipper/tools/test/run-all.js
const path = require("path");
const fs = require("fs");
const { spawnSync } = require("child_process");

const dir = __dirname;
const addons = path.resolve(dir, "..", "..", "..");
const tests = fs.readdirSync(dir).filter((f) => f.endsWith(".lua") && f !== "env.lua").sort();
let failed = 0;
for (const t of tests) {
  const file = path.relative(addons, path.join(dir, t)).replace(/\\/g, "/");
  const r = spawnSync(process.execPath, [path.join(dir, "run.js"), file], { cwd: addons, encoding: "utf8" });
  process.stdout.write(r.stdout);
  if (r.status !== 0) {
    failed++;
    process.stdout.write(`FAILED ${t}\n${r.stderr}\n`);
  }
}
console.log(failed ? `${failed} of ${tests.length} test files failed` : `all ${tests.length} test files passed`);
process.exit(failed ? 1 : 0);
