-- Small helpers: items, bags, money and time formatting.
local _, ns = ...
local U = {}
ns.U = U

local BAGS = 4   -- backpack + 4 bags; the reagent bag (5) is left out

function U.IsSecret(v)
  return issecretvalue ~= nil and issecretvalue(v) or false
end

function U.Round(x) return math.floor(x + 0.5) end
function U.Clamp(x, lo, hi) if x < lo then return lo elseif x > hi then return hi end return x end

---------------------------------------------------------------------------
-- Items

local requested = {}
function U.RequestItem(id)
  if not id or requested[id] then return end
  requested[id] = true
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

function U.ItemName(id, fallback)
  if not id then return fallback or "?" end
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not name and GetItemInfo then name = GetItemInfo(id) end
  if not name then U.RequestItem(id) end
  return name or fallback or ("item " .. id)
end

function U.ItemIcon(id)
  local icon = id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
  if not icon and id and GetItemIcon then icon = GetItemIcon(id) end
  return icon or 134400   -- question mark
end

function U.ItemStack(id)
  local stack
  if C_Item and C_Item.GetItemMaxStackSizeByID then stack = C_Item.GetItemMaxStackSizeByID(id) end
  if not stack and GetItemInfo then stack = select(8, GetItemInfo(id)) end
  return (stack and stack > 0) and stack or 20
end

-- What a vendor pays for one (nil until the item is cached).
function U.SellPrice(id)
  local p
  if C_Item and C_Item.GetItemInfo then p = select(11, C_Item.GetItemInfo(id)) end
  if not p and GetItemInfo then p = select(11, GetItemInfo(id)) end
  if not p then U.RequestItem(id) end
  return p
end

-- How many you carry (bags only).
function U.Count(id)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id, false) or 0 end
  return GetItemCount and GetItemCount(id, false) or 0
end

-- Free slots that can hold food and mats. A bag with a family (quiver, ammo pouch, soul bag:
-- 1, 2, 4...) only takes its own kind of item, so its empty slots don't count.
local lastSkipped
function U.FreeSlots()
  local free, skipped = 0, {}
  for bag = 0, BAGS do
    local n, fam = C_Container.GetContainerNumFreeSlots(bag)
    fam = tonumber(fam) or 0
    if fam == 0 then
      free = free + (n or 0)
    else
      skipped[#skipped + 1] = string.format("bag %d (family %d, %d free)", bag, fam, n or 0)
    end
  end
  skipped = table.concat(skipped, ", ")
  if skipped ~= lastSkipped then
    lastSkipped = skipped
    if skipped ~= "" then ns.Log("info", "bag space: not counting %s", skipped) end
  end
  return free
end

-- Calls fn(bag, slot, info) for each item in the bags (not the reagent bag).
function U.EachBagItem(fn)
  for bag = 0, BAGS do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.itemID then
        if fn(bag, slot, info) then return end
      end
    end
  end
end

function U.ItemIDFromText(text)
  if type(text) ~= "string" then return nil end
  return tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
end

---------------------------------------------------------------------------
-- Money. Copper values may be fractional (Master Chef averages): rounded for display.

local function Plain(c)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = g .. "g" end
  if g > 0 or s > 0 then out[#out + 1] = s .. "s" end
  out[#out + 1] = k .. "c"
  return table.concat(out, " ")
end

-- "1g 75s 3c" with coin icons. nil gives "?".
function U.Money(c)
  if not c then return "?" end
  local neg = c < 0
  c = U.Round(math.abs(c))
  local s = GetMoneyString and GetMoneyString(c, true) or Plain(c)
  return neg and ("-" .. s) or s
end

-- Shorter for tight spots: drops copper from 1g up, silver from 100g up.
function U.MoneyShort(c)
  if not c then return "?" end
  local neg = c < 0
  local a = U.Round(math.abs(c))
  if a >= 1000000 then a = a - a % 10000 elseif a >= 10000 then a = a - a % 100 end
  local s = GetMoneyString and GetMoneyString(a, true) or Plain(a)
  return neg and ("-" .. s) or s
end

U.Plain = Plain

---------------------------------------------------------------------------
-- Colours: { r, g, b [, a] } tables

function U.Hex(c)
  return string.format("ff%02x%02x%02x", U.Round(c[1] * 255), U.Round(c[2] * 255), U.Round(c[3] * 255))
end

function U.Paint(text, c)
  if not c then return text end
  return "|c" .. U.Hex(c) .. text .. "|r"
end

---------------------------------------------------------------------------
-- Time

function U.Ago(t)
  if not t then return "never" end
  local s = time() - t
  if s < 90 then return "just now" end
  if s < 5400 then return math.floor(s / 60 + 0.5) .. "m ago" end
  if s < 129600 then return math.floor(s / 3600 + 0.5) .. "h ago" end
  return math.floor(s / 86400 + 0.5) .. "d ago"
end

-- "45s", "6m 40s", "1h 12m"
function U.Duration(s)
  if not s or s ~= s or s < 0 then return "-" end
  s = math.floor(s + 0.5)
  if s < 60 then return s .. "s" end
  local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
  if h > 0 then return string.format("%dh %dm", h, m) end
  return string.format("%dm %02ds", m, s % 60)
end

-- "6:40", "1:02:03"
function U.Clock(s)
  if not s or s ~= s or s < 0 then return "-" end
  s = math.floor(s + 0.5)
  local h, m, sec = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
  return string.format("%d:%02d", m, sec)
end

-- 2 -> "2", 2.3 -> "2.3"
function U.Num(x, places)
  if x == math.floor(x) then return string.format("%d", x) end
  return (string.format("%." .. (places or 1) .. "f", x):gsub("0+$", ""):gsub("%.$", ""))
end

function U.Plural(n, one, many)
  return n == 1 and one or (many or (one .. "s"))
end
