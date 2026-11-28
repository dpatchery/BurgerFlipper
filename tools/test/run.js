// Runs a Lua test file in fengari (Lua 5.3 in Node), with:
//   LoadAddonFile(path, addonName, ns)  load an addon file the way the game does (varargs)
//   ReadFile(path)                      a file's text (paths relative to the AddOns folder)
// Needs fengari: run `npm install` in BurgerFlipper/tools once (a copy in another AddOns/*/tools works too).
// Run from the AddOns folder:  node BurgerFlipper/tools/test/run.js BurgerFlipper/tools/test/logic.lua
const path = require("path");
const fs = require("fs");
const addons = path.resolve(__dirname, "..", "..", "..");
// fengari from BurgerFlipper/tools/node_modules, else from another addon's tools folder
function FindFengari() {
  try { return require(require.resolve("fengari", { paths: [path.resolve(__dirname, "..")] })); } catch (e) { /* look further */ }
  for (const dir of fs.readdirSync(addons)) {
    const p = path.join(addons, dir, "tools", "node_modules", "fengari");
    if (fs.existsSync(p)) return require(p);
  }
  console.error("fengari not found: run `npm install` in BurgerFlipper/tools");
  process.exit(2);
}
const { lua, lauxlib, lualib, to_luastring } = FindFengari();

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

lua.lua_pushjsfunction(L, (L) => {
  const file = lua.lua_tojsstring(L, 1);
  const src = fs.readFileSync(path.join(addons, file));
  if (lauxlib.luaL_loadbuffer(L, src, null, to_luastring("@" + file)) !== 0) return lua.lua_error(L);
  lua.lua_pushvalue(L, 2);
  lua.lua_pushvalue(L, 3);
  lua.lua_call(L, 2, 0);
  return 0;
});
lua.lua_setglobal(L, to_luastring("LoadAddonFile"));

lua.lua_pushjsfunction(L, (L) => {
  const file = lua.lua_tojsstring(L, 1);
  lua.lua_pushstring(L, to_luastring(fs.readFileSync(path.join(addons, file), "utf8")));
  return 1;
});
lua.lua_setglobal(L, to_luastring("ReadFile"));

const test = process.argv[2];
const status = lauxlib.luaL_loadbuffer(L, fs.readFileSync(path.resolve(test)), null, to_luastring("@" + test));
if (status !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
  console.error("Lua error: " + lua.lua_tojsstring(L, -1));
  process.exit(1);
}
