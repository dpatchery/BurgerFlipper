-- Stash for the shift. At the bank, one click puts everything you don't need for cooking in the
-- bank, to clear bag room for meat, mats and food, and remembers what went in. After the shift
-- the other button takes back exactly those things. While anything is stashed, the window's
-- footer says so, and so does chat when you log in, open the bank or deliver an order.
--
-- Kept in your bags (1.2.11, the user's rule): your hearthstone and the things you could be
-- cooking, i.e. the meat, mats and food of every recipe you know (and any you tick), plus your
-- keep list (/bf keep). Everything else goes, quest items and fire-making things included.
--
-- Items are moved by picking them up and putting them down in an empty slot
-- (C_Container.PickupContainerItem). They are never "used": with the bank closed, using an item
-- would eat it, equip it or cast it. Every move checks that the bank is still open first.
-- What's stashed is saved per character (ns.char.stash = { [itemID] = count }).
local _, ns = ...
local U, UI, R = ns.U, ns.UI, ns.R
local B = {}
ns.Bank = B

local PLAYER_BAGS = { 0, 1, 2, 3, 4, 5 }   -- 5: the reagent bag, where the client has one
local ALWAYS_KEEP = { [6948] = true }   -- Hearthstone
local TICK, MAX_TRIES = 0.1, 20
local bankOpen = false
local job

local function NumSlots(bag)
  local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
  return ok and tonumber(n) or 0
end
local function Info(bag, slot)
  local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
  return ok and type(info) == "table" and info.itemID and info or nil
end
local function Holding() return CursorHasItem and CursorHasItem() end

-- The character's own bank: the main slots and its bags (or tabs). Never a shared account bank,
-- and never the keyring: on this client Enum.BagIndex says Keyring = -1, the number older clients
-- use for the bank's main slots (1.2.10: stashing put things "into -1" and the server never
-- answered; the bank is tabs 6, 7, 8...). Whatever Enum.BagIndex names a keyring, a reagent bag,
-- an account bank or a whole-bank wildcard ("Characterbanktab") is left out.
function B.Containers()
  local list, seen, never = {}, {}, {}
  local bi = Enum and type(Enum.BagIndex) == "table" and Enum.BagIndex or {}
  for k, v in pairs(bi) do
    if type(k) == "string" and type(v) == "number" then
      local l = k:lower()
      if l:find("^keyring") or l:find("^reagent") or l:find("^account") or l:find("banktab$") then never[v] = true end
    end
  end
  local function add(id)
    if type(id) == "number" and not seen[id] and not never[id] and (id < 0 or id > 5) then seen[id] = true; list[#list + 1] = id end
  end
  add(bi.Bank)
  add(-1)
  for i = 6, 11 do add(i) end
  for k, v in pairs(bi) do
    if type(k) == "string" and (k:find("^BankBag") or k:find("^CharacterBankTab")) then add(v) end
  end
  table.sort(list)
  return list
end

-- Open from BANKFRAME_OPENED to BANKFRAME_CLOSED. Blizzard's BankFrame can show a moment AFTER
-- the event (1.2.9: the log said "BankFrame shown=false" on opening and the buttons never came),
-- so the frame only counts once it has been seen this visit: shown, then hidden = closed.
local seenFrame = false
local function FrameShown() return BankFrame and BankFrame.IsShown and BankFrame:IsShown() and true or false end

function B.IsOpen()
  return bankOpen and not (seenFrame and not FrameShown())
end

function B.Stashed() return ns.char and ns.char.stash or {} end

function B.Count()
  local n = 0
  for _, c in pairs(B.Stashed()) do n = n + c end
  return n
end

-- What stays in your bags: { [itemID] = true }
function B.Keep()
  local keep = {}
  for id in pairs(ALWAYS_KEEP) do keep[id] = true end
  for id, on in pairs(ns.S.keep or {}) do if on then keep[tonumber(id) or id] = true end end
  for _, r in ipairs(R.All()) do
    if R.IsSelected(r) or R.IsKnown(r) then
      if r.product then keep[r.product] = true end
      for _, g in ipairs(r.reagents or {}) do keep[g[1]] = true end
    end
  end
  return keep
end

-- The stacks that would go in the bank: { {bag, slot, id, count} }, and how many things.
function B.Stashable()
  local keep, stacks, n = B.Keep(), {}, 0
  for _, bag in ipairs(PLAYER_BAGS) do
    for slot = 1, NumSlots(bag) do
      local info = Info(bag, slot)
      if info and not keep[info.itemID] and not info.isLocked then
        local c = info.stackCount or 1
        stacks[#stacks + 1] = { bag = bag, slot = slot, id = info.itemID, count = c }
        n = n + c
      end
    end
  end
  return stacks, n
end

-- What stays in your bags: { [itemID] = count }, and how many things.
function B.Kept()
  local keep, counts, n = B.Keep(), {}, 0
  for _, bag in ipairs(PLAYER_BAGS) do
    for slot = 1, NumSlots(bag) do
      local info = Info(bag, slot)
      if info and keep[info.itemID] then
        counts[info.itemID] = (counts[info.itemID] or 0) + (info.stackCount or 1)
        n = n + (info.stackCount or 1)
      end
    end
  end
  return counts, n
end

-- The bank stacks to take back (up to what was stashed), and what's stashed but not in the bank.
function B.ToTakeBack()
  local need = {}
  for id, c in pairs(B.Stashed()) do need[id] = c end
  local stacks, n = {}, 0
  for _, bag in ipairs(B.Containers()) do
    for slot = 1, NumSlots(bag) do
      local info = Info(bag, slot)
      local want = info and need[info.itemID]
      if want and want > 0 then
        local c = math.min(want, info.stackCount or 1)
        stacks[#stacks + 1] = { bag = bag, slot = slot, id = info.itemID, count = c }
        need[info.itemID] = want - c
        n = n + c
      end
    end
  end
  local missing = {}
  for id, c in pairs(need) do if c > 0 then missing[id] = c end end
  return stacks, n, missing
end

---------------------------------------------------------------------------
-- Moving
--
-- A put-down isn't a move yet: the server can refuse it ("That item doesn't go in that
-- container") and send the item back a moment later. So each move stays "in flight" until the
-- item sits unlocked in its new slot (counted) or is back where it came from (refused: that
-- container isn't used again this time, and the stack tries elsewhere). Up to 4 in flight.
-- Containers with a bag family (keyring, quiver, soul or herb bag...) only get their kind.

local INFLIGHT, REFUSED_AFTER, TIMEOUT = 4, 0.3, 6

local function Band(a, b)
  if bit and bit.band then return bit.band(a, b) end
  local r, p = 0, 1
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + p end
    a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
  end
  return r
end
local function Family(bag)
  local ok, _, fam = pcall(C_Container.GetContainerNumFreeSlots, bag)
  return ok and tonumber(fam) or 0
end
local function ItemFamily(id)
  local f = (C_Item and C_Item.GetItemFamily) or GetItemFamily
  if not f then return 0 end
  local ok, fam = pcall(f, id)
  return ok and tonumber(fam) or 0
end
B.Family, B.ItemFamily = Family, ItemFamily

local function Takes(bag, id)
  local fam = job.fam[bag]
  if fam == nil then fam = Family(bag); job.fam[bag] = fam end
  return fam == 0 or Band(fam, ItemFamily(id)) ~= 0
end

local function FindEmpty(id)
  for _, bag in ipairs(job.dests) do
    if not job.refuse[bag] and Takes(bag, id) then
      for slot = 1, NumSlots(bag) do
        local key = bag .. ":" .. slot
        if not job.reserved[key] and not Info(bag, slot) then return bag, slot, key end
      end
    end
  end
end

local function Requeue(s, why)
  job.why[why] = (job.why[why] or 0) + 1
  s.tries = (s.tries or 0) + 1
  if s.tries < MAX_TRIES then job.stacks[#job.stacks + 1] = s end
end

-- Puts one stack down. Returns true (in flight), or false and why: "cursor", "gone", "locked",
-- "full", "pickup", "closed", "refused" (and the container).
local function Issue(s)
  if Holding() then return false, "cursor" end
  local info = Info(s.bag, s.slot)
  if not info or info.itemID ~= s.id then return false, "gone" end
  if info.isLocked then return false, "locked" end
  local have = info.stackCount or 1
  local n = math.min(s.count, have)
  local bag, slot, key = FindEmpty(s.id)
  if not bag then return false, "full" end
  if not B.IsOpen() then return false, "closed" end
  if n < have and C_Container.SplitContainerItem then
    C_Container.SplitContainerItem(s.bag, s.slot, n)
  else
    n = have
    C_Container.PickupContainerItem(s.bag, s.slot)
  end
  if not Holding() then return false, "pickup" end
  if not B.IsOpen() then ClearCursor(); return false, "closed" end
  C_Container.PickupContainerItem(bag, slot)
  job.reserved[key] = true
  if Holding() then
    ClearCursor()   -- refused on the spot: back where it was
    return false, "refused", bag
  end
  job.pending[#job.pending + 1] = { s = s, n = n, have = have, bag = bag, slot = slot, t = GetTime() }
  return true
end

local function Refuse(bag, id)
  if job.refuse[bag] then return end
  job.refuse[bag] = true
  ns.Log("warn", "bank: %s doesn't go in container %d (bag family %s, item family %s, %d slots): not used this time",
    U.ItemName(id), bag, tostring(Family(bag)), tostring(ItemFamily(id)), NumSlots(bag))
end

local function Record(p)
  local stash, id = ns.char.stash, p.s.id
  if job.kind == "stash" then
    stash[id] = (stash[id] or 0) + p.n
  else
    local left = (stash[id] or 0) - p.n
    stash[id] = left > 0 and left or nil
  end
  job.moved, job.stacksMoved = job.moved + p.n, job.stacksMoved + 1
end

-- The moves in flight: landed, sent back, or still going.
local function Settle()
  local now, still = GetTime(), {}
  for _, p in ipairs(job.pending) do
    local id = p.s.id
    local d, src = Info(p.bag, p.slot), Info(p.s.bag, p.s.slot)
    local back = src and src.itemID == id and not src.isLocked and (src.stackCount or 1) >= p.have
    if d and d.itemID == id and not d.isLocked and not back then
      Record(p)
    elseif back and not (d and d.itemID == id) and now - p.t >= REFUSED_AFTER then
      Refuse(p.bag, id)
      Requeue(p.s, "refused")
    elseif now - p.t > TIMEOUT then
      ns.Log("warn", "bank: no answer for %s into %d:%d after %ds (dest %s, source %s)", U.ItemName(id), p.bag, p.slot,
        TIMEOUT, d and tostring(d.itemID) or "empty", src and tostring(src.itemID) or "empty")
      job.why.timeout = (job.why.timeout or 0) + 1
    else
      still[#still + 1] = p
    end
  end
  job.pending = still
end

local function Step()
  if not job then return end
  if not B.IsOpen() then return B.Stop("the bank closed") end
  Settle()
  while #job.pending < INFLIGHT do
    job.i = job.i + 1
    local s = job.stacks[job.i]
    if not s then job.i = job.i - 1; break end
    local ok, why, bag = Issue(s)
    if not ok then
      if why == "cursor" then return B.Stop("you're holding an item: put it down and click again") end
      if why == "closed" then return B.Stop("the bank closed") end
      if why == "full" then
        -- no room for this one (others may still fit: a bag made for their kind)
        job.full = true
        job.why.full = (job.why.full or 0) + 1
      elseif why == "refused" then
        Refuse(bag, s.id)
        job.why.refused = (job.why.refused or 0) + 1
        job.i = job.i - 1   -- the same stack, somewhere else
      elseif why == "locked" or why == "pickup" then
        Requeue(s, why)
      else
        job.why[why] = (job.why[why] or 0) + 1
      end
    end
  end
  if #job.pending == 0 and not job.stacks[job.i + 1] then return B.Finish() end
  ns.After(TICK, Step)
end

-- Never more stashed than the bank holds (a move the server refused, things taken out by hand).
function B.Reconcile(why)
  local stash = ns.char and ns.char.stash
  if not stash then return 0 end
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not count then return 0 end
  local fixed = {}
  for id, c in pairs(stash) do
    local okA, all = pcall(count, id, true)
    local okB, bags = pcall(count, id)
    if okA and okB and tonumber(all) and tonumber(bags) then
      local bank = math.max(0, all - bags)
      if c > bank then
        stash[id] = bank > 0 and bank or nil
        fixed[#fixed + 1] = string.format("%s %d->%d", U.ItemName(id), c, bank)
      end
    end
  end
  if #fixed > 0 then
    ns.Log("info", "bank: stash corrected to what the bank holds (%s): %s", tostring(why), table.concat(fixed, ", "))
    if B.Count() == 0 then ns.char.stashTime = nil end
    ns.Send("BANK")
  end
  return #fixed
end

local function Start(kind, stacks, dests, missing)
  if job then return end
  if not B.IsOpen() then return ns.Print("open your bank first.") end
  if Holding() then return ns.Print("you're holding an item: put it down first.") end
  if #stacks == 0 then return B.Update() end
  if kind == "stash" and B.Count() == 0 then ns.char.stashTime = time and time() or 0 end
  job = { kind = kind, stacks = stacks, dests = dests, missing = missing or {}, i = 0, moved = 0, stacksMoved = 0,
    reserved = {}, why = {}, pending = {}, refuse = {}, fam = {} }
  ns.Log("info", "bank: %s %d stacks (into containers %s)", kind, #stacks, table.concat(dests, ","))
  B.Update()
  Step()
end

function B.StashAll()
  local stacks = B.Stashable()
  Start("stash", stacks, B.Containers())
end

function B.TakeBack()
  local stacks, _, missing = B.ToTakeBack()
  if #stacks == 0 and next(missing) then
    -- nothing of it is in the bank any more (taken out by hand): forget it
    local t = {}
    for id, c in pairs(missing) do t[#t + 1] = c .. " " .. U.ItemName(id) end
    ns.Log("info", "bank: stashed things not in the bank, forgotten: %s", table.concat(t, ", "))
    wipe(ns.char.stash)
    ns.Print("none of what you stashed is in the bank any more: forgotten.")
    ns.Send("BANK")
    return B.Update()
  end
  Start("take", stacks, PLAYER_BAGS, missing)
end

local function Why(j)
  local t = {}
  for k, v in pairs(j.why) do t[#t + 1] = k .. "=" .. v end
  table.sort(t)
  return #t > 0 and table.concat(t, " ") or "none"
end

function B.Finish()
  local j = job
  job = nil
  if not j then return end
  ns.Log("info", "bank: %s done: %d things in %d stacks, full=%s, skipped: %s", j.kind, j.moved, j.stacksMoved,
    tostring(j.full or false), Why(j))
  if j.kind == "stash" then
    if j.moved > 0 then
      ns.Print(ns.Text("bankStashed", j.moved, j.stacksMoved)
        .. (j.full and " The bank is full: the rest stayed in your bags." or ""))
    elseif j.full then
      ns.Print("the bank is full: nothing went in.")
    end
  else
    if not j.full then
      -- stashed but not found in the bank (taken out by hand): forget it
      for id, c in pairs(j.missing) do
        local left = (ns.char.stash[id] or 0) - c
        ns.char.stash[id] = left > 0 and left or nil
      end
    end
    local left = B.Count()
    if j.moved > 0 then ns.Print(ns.Text("bankTookBack", j.moved)) end
    if left > 0 then
      ns.Print(string.format("%d more %s in the bank: %s", left, U.Plural(left, "thing"),
        j.full and "your bags are full." or "some couldn't be moved (/bf log says why)."))
    end
  end
  if B.Count() == 0 then ns.char.stashTime = nil end
  ns.Send("BANK")
  B.Update()
  ns.After(1, function() if B.Reconcile("after moving") > 0 then B.Update() end end)
end

function B.Stop(why)
  if why then ns.Print("bank: " .. why .. ".") end
  if job then
    -- moves still in flight: into the bank, counted (the check against the bank's count trims
    -- any that didn't land); into your bags, counted only if they're there
    for _, p in ipairs(job.pending) do
      local d = job.kind ~= "stash" and Info(p.bag, p.slot)
      if job.kind == "stash" or (d and d.itemID == p.s.id) then Record(p) end
    end
    job.pending = {}
  end
  ns.Log("info", "bank: stopped (%s)%s", tostring(why or "done"),
    job and string.format(" after %d things", job.moved) or "")
  job = nil
  ns.Send("BANK")
  B.Update()
  ns.After(1, function() if B.Reconcile("after stopping") > 0 then B.Update() end end)
end

function B.Job() return job end

---------------------------------------------------------------------------
-- The buttons, above the bank window

local stashButton, takeButton

local function ListTip(title, counts, max)
  GameTooltip:SetText(title)
  local list = {}
  for id, n in pairs(counts) do list[#list + 1] = { id = id, n = n, name = U.ItemName(id) } end
  table.sort(list, function(a, b) return a.name < b.name end)
  for i, it in ipairs(list) do
    if i > max then
      GameTooltip:AddLine(string.format("... and %d more", #list - max), 0.7, 0.7, 0.7)
      break
    end
    GameTooltip:AddDoubleLine(it.name, tostring(it.n), 1, 1, 1, 1, 1, 1)
  end
end

function B.Update()
  if not stashButton then return end
  local show = ns.ready and B.IsOpen()
  if not show then stashButton:Hide(); takeButton:Hide(); return end
  local stacks, n = B.Stashable()
  local stashed = B.Count()
  stashButton:SetActive(not job and n > 0)
  takeButton:SetActive(not job)
  local working = job and "Moving... " .. job.moved or nil
  takeButton:SetShown(stashed > 0 or (job and job.kind == "take"))
  takeButton:SetLabel(job and job.kind == "take" and working or ns.Text("bankTakeBack", stashed))
  -- only a character that cooks here stashes for a shift: no button on alts and new characters
  local cooks = ns.R.CooksAny()
  if not cooks and not (job and job.kind == "stash") then
    stashButton:Hide()
    if takeButton:IsShown() then
      takeButton:ClearAllPoints()
      if FrameShown() then takeButton:SetPoint("BOTTOMRIGHT", BankFrame, "TOPRIGHT", 0, 4)
      else takeButton:SetPoint("TOP", UIParent, "TOP", 0, -110) end
    end
    B.anchoredTo = FrameShown() and "BankFrame" or "screen"
    return
  end
  stashButton:Show()
  stashButton:SetLabel(job and job.kind == "stash" and working or (n > 0 and ns.Text("bankStash", n) or ns.Text("bankNothing")))
  stashButton:SetStyle(stashed > 0 and "secondary" or "primary")
  stashButton.stacks = stacks
  -- above the bank window when it's up, else at the top of the screen (the bank is open either way);
  -- the take-back button on the right, the stash button beside it
  takeButton:ClearAllPoints()
  stashButton:ClearAllPoints()
  local onFrame = FrameShown()
  local first = takeButton:IsShown() and takeButton or stashButton
  if onFrame then
    first:SetPoint("BOTTOMRIGHT", BankFrame, "TOPRIGHT", 0, 4)
  else
    first:SetPoint("TOP", UIParent, "TOP", takeButton:IsShown() and 103 or 0, -110)
  end
  if first == takeButton then stashButton:SetPoint("RIGHT", takeButton, "LEFT", -6, 0) end
  B.anchoredTo = onFrame and "BankFrame" or "screen"
end

local function Setup()
  if stashButton then return end
  -- on UIParent, not on BankFrame: they show even if the bank window isn't Blizzard's BankFrame
  local t = UI.Button(UIParent, "", 200, 24, "primary", "small")
  t:SetFrameStrata("HIGH")
  t:Hide()
  UI.OnClick(t, B.TakeBack)
  UI.Tip(t, function()
    ListTip("Burger Flipper: take back what you stashed", B.Stashed(), 15)
    GameTooltip:AddLine("Into your bags, as much as fits.", 0.7, 0.7, 0.7, true)
  end)
  local s = UI.Button(UIParent, "", 200, 24, "primary", "small")
  s:SetFrameStrata("HIGH")
  s:Hide()
  UI.OnClick(s, B.StashAll)
  UI.Tip(s, function(self)
    local counts = {}
    for _, st in ipairs(self.stacks or {}) do counts[st.id] = (counts[st.id] or 0) + st.count end
    if next(counts) then
      ListTip("Burger Flipper: room for the shift", counts, 15)
      GameTooltip:AddLine("Puts these in the bank. The take-back button brings exactly these back.", 0.7, 0.7, 0.7, true)
    else
      GameTooltip:SetText("Burger Flipper: room for the shift")
      GameTooltip:AddLine("Everything in your bags is your hearthstone or for cooking, so there's nothing to put away.", 1, 1, 1, true)
    end
    local kept = B.Kept()
    if next(kept) then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Kept in your bags:", 1, 0.82, 0)
      local list = {}
      for id, c in pairs(kept) do list[#list + 1] = { name = U.ItemName(id), n = c } end
      table.sort(list, function(a, b) return a.name < b.name end)
      for i, it in ipairs(list) do
        if i > 10 then GameTooltip:AddLine(string.format("... and %d more", #list - 10), 0.7, 0.7, 0.7); break end
        GameTooltip:AddDoubleLine(it.name, tostring(it.n), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
      end
    end
    GameTooltip:AddLine("Kept: your hearthstone, the meat, mats and food of every recipe you know, "
      .. "and your keep list (/bf keep <item> adds or removes one).", 0.7, 0.7, 0.7, true)
  end)
  stashButton, takeButton = s, t
  -- follow the bank window: it may show after BANKFRAME_OPENED (a post-hook only; it changes nothing of Blizzard's)
  if BankFrame and BankFrame.HookScript then
    BankFrame:HookScript("OnShow", ns.Wrap(function()
      if bankOpen then seenFrame = true end
      ns.Soon("bankButtons", 0.05, B.Update)
    end))
    BankFrame:HookScript("OnHide", ns.Wrap(function() ns.Soon("bankButtons", 0.05, B.Update) end))
  end
  ns.Log("info", "bank buttons made (BankFrame=%s, SplitContainerItem=%s, GetItemFamily=%s)", tostring(BankFrame ~= nil),
    tostring(C_Container.SplitContainerItem ~= nil), tostring(((C_Item and C_Item.GetItemFamily) or GetItemFamily) ~= nil))
  local names = {}
  if Enum and type(Enum.BagIndex) == "table" then
    for k, v in pairs(Enum.BagIndex) do names[#names + 1] = tostring(k) .. "=" .. tostring(v) end
    table.sort(names)
  end
  ns.Log("info", "bank: Enum.BagIndex %s", #names > 0 and table.concat(names, " ") or "missing")
end

-- Each container once a bank visit: slots, free, bag family (0 = takes anything).
function B.LogContainers()
  local parts = {}
  for _, bag in ipairs(B.Containers()) do
    local n = NumSlots(bag)
    if n > 0 then
      local okF, free, fam = pcall(C_Container.GetContainerNumFreeSlots, bag)
      parts[#parts + 1] = string.format("%d: %d slots, %s free, family %s", bag, n, okF and tostring(free) or "?", okF and tostring(fam) or "?")
    end
  end
  for _, bag in ipairs(PLAYER_BAGS) do
    local okF, free, fam = pcall(C_Container.GetContainerNumFreeSlots, bag)
    if okF and NumSlots(bag) > 0 and tonumber(fam) and fam ~= 0 then
      parts[#parts + 1] = string.format("bag %d: family %s", bag, tostring(fam))
    end
  end
  ns.Log("info", "bank containers: %s", table.concat(parts, "; "))
end

---------------------------------------------------------------------------
-- Reminders

local function Remind(key)
  B.Reconcile(key)
  local n = B.Count()
  if n > 0 then ns.Print(ns.Text(key, n)) end
end

ns.On("BANKFRAME_OPENED", function()
  bankOpen = true
  seenFrame = FrameShown()
  Setup()
  B.LogContainers()
  B.Update()
  local stacks, n = B.Stashable()
  local _, kept = B.Kept()
  ns.Log("info", "bank opened: %d things to stash (%d stacks), %d kept in the bags, %d stashed; BankFrame shown=%s, buttons=%s",
    n, #stacks, kept, B.Count(), tostring(BankFrame and BankFrame.IsShown and BankFrame:IsShown()),
    tostring(stashButton and stashButton:IsShown()))
  Remind("bankAtBank")
  ns.After(0.5, function()
    if not bankOpen then return end
    seenFrame = seenFrame or FrameShown()
    B.Update()
    ns.Log("info", "bank, half a second later: BankFrame shown=%s, buttons=%s above %s",
      tostring(FrameShown()), tostring(stashButton and stashButton:IsShown()), tostring(B.anchoredTo))
  end)
end)
ns.On("BANKFRAME_CLOSED", function()
  if job then B.Stop("the bank closed") end
  bankOpen, seenFrame = false, false
  B.Update()
end)
-- the game's own refusals, while moving: logged (the in-flight check does the rest)
ns.On("UI_ERROR_MESSAGE", function(_, _, msg)
  if job then
    job.errors = (job.errors or 0) + 1
    if job.errors <= 3 then ns.Log("warn", "bank: the game said %s", tostring(msg)) end
  end
end)
ns.On("BAG_UPDATE_DELAYED", function()
  if B.IsOpen() and not job then ns.Soon("bankButtons", 0.3, B.Update) end
end)
ns.On("PLAYER_LOGIN", function() ns.After(6, Remind, "bankLogin") end)
ns.Listen("SOLD", function() ns.Soon("bankRemind", 1.5, function() Remind("bankAfterSale") end) end)
for _, msg in ipairs({ "SELECTION", "RECIPES" }) do ns.Listen(msg, function() B.Update() end) end

-- /bf keep: items that never go in the bank
function B.ToggleKeep(id)
  ns.S.keep = ns.S.keep or {}
  local on = not ns.S.keep[id]
  ns.S.keep[id] = on or nil
  B.Update()
  return on
end
