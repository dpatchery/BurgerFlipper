-- Mail the meat and mats to your cook: a button above the mailbox on your other characters
-- (same ruleset). One click: switch to the Send tab, attach this character's meat and vendor
-- mats for the recipes your cook flips (meat first, 12 stacks a mail; more mails follow by
-- themselves, up to 25), address it to the cook and send. Any mail with meat in it (yours too) is noted as "in the mail" for the
-- Stock (so its batches aren't trimmed before the cook opens the mailbox).
-- Mail frame names (MailFrame, SendMailFrame, MailFrameTab2) aren't verified in this client:
-- each step checks and logs (see README).
local _, ns = ...
local U, UI, P = ns.U, ns.UI, ns.P
local Stock = ns.Stock
local M = {}
ns.Mail = M

local MAX_MAILS = 25
local job          -- { to, mails, what, waiting } while sending
local pending      -- { to, items } for the mail being sent (from the SendMail hook)

-- On WoW Forever every character has a surname, and mail to the first name alone goes nowhere.
local function Surnames() return C_PlayerInfo and C_PlayerInfo.ShouldDisplaySurname ~= nil end

local function MaxAttach() return ATTACHMENTS_MAX_SEND or 12 end

local function SendShown() return SendMailFrame and SendMailFrame:IsVisible() end

-- What this character carries for the cook's recipes: the meat, then the vendor mats.
-- Returns { {bag, slot, id, count, mat} }, totals [id] = n, how much meat, how many mats.
function M.Goods()
  local meat, mats = {}, {}
  for _, r in ipairs(Stock.CookRecipes()) do
    for _, g in ipairs(r.reagents) do
      if P.IsVendorItem(g[1]) then mats[g[1]] = true else meat[g[1]] = true end
    end
  end
  local first, after, totals, nMeat, nMats = {}, {}, {}, 0, 0
  U.EachBagItem(function(bag, slot, info)
    local id, n = info.itemID, info.stackCount or 1
    if (meat[id] or mats[id]) and not info.isLocked then
      local mat = not meat[id]
      local t = mat and after or first
      t[#t + 1] = { bag = bag, slot = slot, id = id, count = n, mat = mat }
      totals[id] = (totals[id] or 0) + n
      if mat then nMats = nMats + n else nMeat = nMeat + n end
    end
  end)
  for _, s in ipairs(after) do first[#first + 1] = s end
  return first, totals, nMeat, nMats
end

-- "60 meat", "40 mats", "60 meat, 40 mats"
local function What(nMeat, nMats)
  local t = {}
  if nMeat > 0 then t[#t + 1] = nMeat .. " meat" end
  if nMats > 0 then t[#t + 1] = nMats .. " " .. U.Plural(nMats, "mat") end
  return table.concat(t, ", ")
end

-- Is this a character that should send (not the cook, and has a cook to send to)?
function M.CanSend()
  local cook = Stock.Cook()
  return cook ~= nil and cook:lower() ~= (ns.charName or ""):lower()
end

local function Attached()
  local items, any = {}, false
  for i = 1, MaxAttach() do
    local ok, _, itemID, _, count = pcall(GetSendMailItem, i)
    if ok and itemID then
      any = true
      if Stock.Meats()[itemID] then items[itemID] = (items[itemID] or 0) + (count or 1) end
    end
  end
  return items, any
end

-- One mail: attach up to 12 stacks and send. Returns true if a mail went off.
local function SendOne()
  local cook, sure = Stock.CookAddress()
  if not sure and Surnames() then
    return false, string.format("%s's last name isn't known yet: put the full name in Settings > Your cook (like %s Lastname)",
      cook, cook)
  end
  if not SendShown() then
    local tab = _G.MailFrameTab2
    if tab and tab.Click then pcall(tab.Click, tab) end
  end
  if not SendShown() then
    ns.Log("warn", "mail: the Send tab isn't on show (SendMailFrame=%s, MailFrameTab2=%s)",
      tostring(SendMailFrame ~= nil), tostring(_G.MailFrameTab2 ~= nil))
    return false, "couldn't open the Send tab: open it and click again"
  end
  local _, already = Attached()
  if already then return false, "the mail you're writing already has attachments: send or clear it first" end
  local stacks = M.Goods()
  if #stacks == 0 then return false, "no meat or mats to send" end
  local slot, meat = 0, false
  for _, s in ipairs(stacks) do
    if slot >= MaxAttach() then break end
    if not SendShown() then break end   -- never pick up and drop items with the mail closed
    slot = slot + 1
    if not s.mat then meat = true end
    C_Container.PickupContainerItem(s.bag, s.slot)
    ClickSendMailItemButton(slot)
    if CursorHasItem and CursorHasItem() then ClearCursor() end
  end
  local subject = meat and "Meat for the kitchen" or "Mats for the kitchen"
  if SendMailNameEditBox then SendMailNameEditBox:SetText(cook) end
  if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(subject) end
  -- the attachments show up a moment later; then send
  ns.After(0.3, function()
    if not SendShown() then return M.Stop("the mailbox closed") end
    local _, any = Attached()
    if not any then return M.Stop("nothing got attached") end
    local ok, err = pcall(SendMail, cook, subject, "")
    ns.Log(ok and "info" or "warn", "mail: SendMail to %s %s", cook, ok and "sent" or ("failed: " .. tostring(err)))
    if not ok then return M.Stop("the game wouldn't send it") end
    -- a wrong name gets no MAIL_FAILED here, only an error message (or nothing): don't wait forever
    local stamp = GetTime()
    if job then job.waiting = stamp end
    ns.After(8, function()
      if job and job.waiting == stamp then
        M.Stop(string.format("no word back from the mail to %s: if the name is wrong, fix it in Settings > Your cook", cook))
      end
    end)
  end)
  return true
end

local function Finish()
  if not job then return end
  local _, _, nMeat, nMats = M.Goods()
  ns.Print(string.format("mailed the %s to %s (%d %s)%s.", job.what, job.to, job.mails, U.Plural(job.mails, "mail"),
    nMeat + nMats > 0 and string.format("; %s still here: click again", What(nMeat, nMats)) or ""))
  M.Stop()
end

function M.Send()
  if job then return end
  if not M.CanSend() then return ns.Print("set your cook in Settings first.") end
  local _, _, nMeat, nMats = M.Goods()
  job = { to = (Stock.CookAddress()), mails = 0,
          what = (nMeat > 0 and nMats > 0) and "meat and mats" or (nMats > 0 and "mats" or "meat") }
  local ok, why = SendOne()
  if not ok then M.Stop(why) end
  M.Update()
end

function M.Stop(why)
  if why then ns.Print("mail: " .. why .. ".") end
  ns.Log("info", "mail: stopped (%s)", tostring(why or "done"))
  job = nil
  M.Update()
end

---------------------------------------------------------------------------
-- Any mail with meat: noted as in the mail once it's sent (the mats aren't counted anywhere)

if SendMail then
  hooksecurefunc("SendMail", ns.Wrap(function(recipient)
    if not ns.ready then return end
    local items = Attached()
    pending = { to = recipient, items = items }
  end))
end

ns.On("MAIL_SEND_SUCCESS", function()
  local p = pending
  pending = nil
  if p then
    Stock.LearnAddress(p.to)
    if next(p.items) then Stock.Mailed(p.to, p.items) end
  end
  if job then
    job.mails, job.waiting = job.mails + 1, nil
    if job.mails < MAX_MAILS then
      -- the bags show what's left a moment later
      ns.After(0.5, function()
        if not job then return end
        local _, _, nMeat, nMats = M.Goods()
        if nMeat + nMats == 0 then return Finish() end
        local ok, why = SendOne()
        if not ok then M.Stop(why) end
      end)
    else
      Finish()
    end
  end
end)

-- "No player named ..." and the like, while a mail of ours is on its way
ns.On("UI_ERROR_MESSAGE", function(_, _, msg)
  if job and job.waiting then
    ns.Log("warn", "mail: error while sending: %s", ns.Str(msg))
    M.Stop("the mail didn't go (" .. ns.Str(msg) .. "): check the name in Settings > Your cook")
  end
end)

ns.On("MAIL_FAILED", function()
  pending = nil
  if job then M.Stop("the mail didn't go (is " .. tostring(job.to) .. " on this ruleset and your faction?)") end
end)

---------------------------------------------------------------------------
-- The button, above the mailbox

local button

function M.Update()
  if not button then return end
  local show = ns.ready and M.CanSend() and MailFrame and MailFrame:IsShown()
  local stacks, totals, nMeat, nMats = M.Goods()
  button:SetActive(not job)
  if not show or (nMeat + nMats == 0 and not job) then button:Hide(); return end
  button:SetLabel(job and "Sending..." or string.format("Send %s to %s", What(nMeat, nMats), (Stock.CookAddress())))
  button.totals, button.stacks = totals, #stacks
  button:Show()
end

local function Setup()
  if button or not MailFrame then return end
  local b = UI.Button(MailFrame, "", 270, 24, "primary", "small")
  b:SetPoint("BOTTOMRIGHT", MailFrame, "TOPRIGHT", 0, 4)
  b:SetFrameLevel((MailFrame:GetFrameLevel() or 0) + 10)
  UI.OnClick(b, M.Send)
  UI.Tip(b, function(self)
    local to, sure = Stock.CookAddress()
    GameTooltip:SetText("Burger Flipper: mail the meat and mats to " .. tostring(to))
    if not sure and Surnames() then
      GameTooltip:AddLine("Last name not known yet: put the full name in Settings > Your cook.", 1, 0.6, 0.3, true)
    end
    local meat, mats = {}, {}
    for id, n in pairs(self.totals or {}) do
      local t = P.IsVendorItem(id) and mats or meat
      t[#t + 1] = { id = id, n = n, name = U.ItemName(id) }
    end
    for _, t in ipairs({ meat, mats }) do
      table.sort(t, function(a, b) return a.name < b.name end)
      for _, e in ipairs(t) do GameTooltip:AddDoubleLine(e.name, tostring(e.n), 1, 1, 1, 1, 1, 1) end
    end
    local mails = math.ceil((self.stacks or 0) / MaxAttach())
    GameTooltip:AddLine(string.format("%d %s, %d %s (30c postage each). What you paid for the meat stays with it. "
      .. "The mats are the vendor reagents of %s's recipes.", self.stacks or 0, U.Plural(self.stacks or 0, "stack"),
      mails, U.Plural(mails, "mail"), tostring(Stock.Cook())), 0.7, 0.7, 0.7, true)
  end)
  button = b
  ns.Log("info", "mail button made (SendMailFrame=%s, MailFrameTab2=%s, ClickSendMailItemButton=%s)",
    tostring(SendMailFrame ~= nil), tostring(_G.MailFrameTab2 ~= nil), tostring(ClickSendMailItemButton ~= nil))
end

ns.On("MAIL_SHOW", function() Setup(); M.Update() end)
ns.On("MAIL_CLOSED", function()
  if job then M.Stop("the mailbox closed") end
  if button then button:Hide() end
end)
ns.On("BAG_UPDATE_DELAYED", function()
  if button and MailFrame and MailFrame:IsShown() then ns.Soon("mailButton", 0.3, M.Update) end
end)
ns.Listen("COOK", function() M.Update() end)
