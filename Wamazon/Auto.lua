-- The automatic part: whispers buyers, spots replies, fills trades and COD
-- mail, and records what you were paid. The game requires you to press Accept
-- and Send yourself, so those two clicks are always yours.
local _, ns = ...

local AUTO_GAP = 15             -- seconds between two automatic whispers
local AUTO_FRESH = 180          -- only answer requests made in the last 3 minutes
local BUYER_REST = 600          -- never auto-whisper the same buyer more often
local STEP = 0.25               -- pause between moving two stacks
local MAX_WAITS = 12

local lastAuto = -math.huge
local autoTold = {}             -- buyer -> time of the last automatic whisper

-- Automatic whispers --------------------------------------------------------

local function worthAsking(b, now)
    return b.match and b.matchKind == "exact" and not b.asked and not b.paidAt
        and not b.hidden and not b.demo and b.verdict ~= "low"
        and not b.declined and not ns.TooSmall(b)
        and now - b.time <= AUTO_FRESH
        and not (autoTold[b.buyer] and now - autoTold[b.buyer] < BUYER_REST)
        and not ns.OnCooldown(b.buyer)
        -- Do not promise a full order you cannot fill.
        and (not b.wanted or b.give >= b.wanted or b.unit)
end

-- After a relog, buyers you already whispered are left alone for a while.
function ns.RestBuyer(buyer)
    autoTold[buyer] = GetTime()
end

function ns.AutoTick()
    if not WamazonDB.auto then return end
    local now = GetTime()
    -- Nothing is sent while you are away, fighting or in an instance.
    if now - lastAuto < AUTO_GAP or UnitIsAFK("player") or InCombatLockdown() or ns.ChatBlocked() then return end
    for _, b in ipairs(ns.List(true)) do
        if worthAsking(b, now) then
            lastAuto, autoTold[b.buyer] = now, now
            ns.Whisper(b, true)
            ns.Say("Whispered " .. ns.ShortName(b.buyer) .. " about " .. (b.match.link or b.match.name) .. ".")
            return
        end
    end
end

-- Only short, plain refusals; anything longer is left for you to read.
local REFUSALS = {}
for phrase in ("no,nope,nah,nvm,nevermind,never mind,no thanks,no thank you,no ty,no thx,got it already,already got it,already got some,got some already,found some,all set,im good"):gmatch("[^,]+") do
    REFUSALS[phrase] = true
end

local function isRefusal(text)
    text = text:lower():gsub("'", ""):gsub("[%p%s]+", " "):gsub("^ ", ""):gsub(" $", "")
    return REFUSALS[text] or false
end

function ns.OnWhisper(text, sender)
    if isRefusal(text) then
        for _, b in pairs(ns.bounties) do
            if b.buyer == sender and b.asked and not b.paidAt and not b.declined then
                b.declined = true
                ns.Say(ns.ShortName(sender) .. " no longer needs " .. b.name .. ".")
            end
        end
        return
    end
    for _, b in pairs(ns.bounties) do
        if b.buyer == sender and b.asked and not b.replied and not b.paidAt then
            b.replied = true
            ns.Say(ns.ShortName(sender) .. " replied about " .. b.name .. ". Open a trade and the items go in by themselves.")
            if WamazonDB.sound then PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120) end
        end
    end
end

-- Moving items --------------------------------------------------------------
-- Used for both trades and mail. Moves whole stacks, splitting one if needed.

local function eachSlot(fn)
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local stop = fn(bag, slot, C_Container.GetContainerItemInfo(bag, slot))
            if stop then return end
        end
    end
end

local function findStack(itemID, left)
    local fit, bigger, empty, locked
    eachSlot(function(bag, slot, info)
        if not info then
            if not empty and bag <= (NUM_BAG_SLOTS or 4) then empty = { bag, slot } end
        elseif info.itemID == itemID and not info.isBound then
            if info.isLocked then
                locked = true
            elseif info.stackCount <= left then
                if not fit or info.stackCount > fit[3] then fit = { bag, slot, info.stackCount } end
            else
                bigger = bigger or { bag, slot }
            end
        end
    end)
    return fit, bigger, empty, locked
end

local feeding
-- place() drops the held stack; active() says whether the window is still open.
local function feed(jobs, room, place, active, done)
    local run = {}
    feeding = run
    local function step()
        if feeding ~= run then return end
        if not active() then feeding = nil return end
        local job = jobs[1]
        if not job or room <= 0 then
            feeding = nil
            return done()
        end
        if CursorHasItem() then
            feeding = nil
            ns.Say("You are holding something, so I stopped adding items.")
            return done()
        end
        local fit, bigger, empty, locked = findStack(job.itemID, job.left)
        if job.left > 0 and fit then
            C_Container.PickupContainerItem(fit[1], fit[2])
            place()
            if CursorHasItem() then
                ClearCursor()
                feeding = nil
                ns.Say("The game did not take the item. Please add it by hand.")
                return done()
            end
            job.left = job.left - fit[3]
            job.bounty.placed = (job.bounty.placed or 0) + fit[3]
            room = room - 1
        elseif job.left > 0 and bigger and empty and not job.split then
            job.split = true
            C_Container.SplitContainerItem(bigger[1], bigger[2], job.left)
            C_Container.PickupContainerItem(empty[1], empty[2])
        elseif job.left > 0 and (job.split or locked) and (job.waits or 0) < MAX_WAITS then
            job.waits = (job.waits or 0) + 1      -- the server is still moving it
        else
            table.remove(jobs, 1)
        end
        C_Timer.After(STEP, step)
    end
    step()
end

-- A price is only acted on when it is clear what it pays for.
function ns.CanFill(b)
    return b.match and b.payout and (b.unit or b.wanted) and not b.demo and not b.paidAt and true or false
end

local function jobFor(b)
    b.placed = 0
    return { itemID = b.match.itemID, left = b.give, bounty = b }
end

-- What the buyer owes for the number actually handed over.
local function owed(b, count)
    if not b.each or count == 0 then return 0 end
    return b.unit and math.floor(b.each * count + 0.5) or (count >= b.wanted and b.price or 0)
end

-- Trades --------------------------------------------------------------------

local trade

local function freeTradeSlot()
    for i = 1, MAX_TRADABLE_ITEMS or 6 do
        if not GetTradePlayerItemInfo(i) then return i end
    end
end

function ns.OnTradeShow()
    local partner = UnitName("NPC")
    if not partner or ns.IsSecret(partner) then trade = nil return end
    trade = { open = true, partner = partner, bounties = {}, money = 0, gave = {} }
    local jobs = {}
    for _, b in pairs(ns.bounties) do
        if ns.ShortName(b.buyer) == partner and b.asked and not b.paidAt and not b.declined then
            trade.bounties[#trade.bounties + 1] = b
            if ns.CanFill(b) then jobs[#jobs + 1] = jobFor(b) end
        end
    end
    if #trade.bounties == 0 or not WamazonDB.auto then return end
    if #jobs == 0 then
        ns.Say("No clear price from " .. partner .. ", so please add the items yourself.")
        return
    end
    local mine = trade
    feed(jobs, MAX_TRADABLE_ITEMS or 6, function()
        local slot = freeTradeSlot()
        if slot then ClickTradeButton(slot) end
    end, function() return trade == mine and mine.open end, function()
        mine.expect = 0
        for _, b in ipairs(mine.bounties) do mine.expect = mine.expect + owed(b, b.placed or 0) end
        if mine.expect > 0 then
            ns.Say(("Items added. %s should pay %s. Check it before you press Trade."):format(partner, ns.Money(mine.expect)))
        end
    end)
end

function ns.OnTradeAccept(mineAccepted, theirsAccepted)
    if not trade then return end
    trade.money, trade.gave = GetTargetTradeMoney() or 0, {}
    for i = 1, MAX_TRADABLE_ITEMS or 6 do
        local itemID = select(8, GetTradePlayerItemInfo(i))
        if itemID then trade.gave[itemID] = true end
    end
    if theirsAccepted == 1 and trade.expect and trade.money < trade.expect and trade.warned ~= trade.money then
        trade.warned = trade.money
        ns.Say(("|cffff4040Careful:|r %s put in %s, but the offer comes to %s."):format(
            trade.partner, ns.Money(trade.money), ns.Money(trade.expect)))
    end
end

function ns.OnTradeClosed()
    if trade then trade.open = false end
end

-- The game says "Trade complete." only after the trade really went through.
function ns.OnInfoMessage(message)
    if not trade or message ~= ERR_TRADE_COMPLETE then return end
    local names = {}
    for _, b in ipairs(trade.bounties) do
        local id = b.itemID or (b.match and b.match.itemID)
        if trade.money > 0 and id and trade.gave[id] then
            b = ns.bounties[b.key] or b   -- the buyer may have repeated the request meanwhile
            b.paidAt = GetTime()
            names[#names + 1] = b.name
        end
    end
    if #names > 0 then ns.RecordSale(trade.money, trade.partner, names) end
    trade = nil
    ns.Refresh()
end

-- COD mail ------------------------------------------------------------------

local mail      -- the COD letter that is filled in and waiting for you to send

function ns.MailOpen()
    return MailFrame and MailFrame:IsShown() and true or false
end

function ns.FillMail(b)
    if not ns.MailOpen() or not ns.CanFill(b) then return end
    for i = 1, ATTACHMENTS_MAX_SEND or 12 do
        if HasSendMailItem(i) then
            ns.Say("There are already items in your letter. Send or remove them first.")
            return
        end
    end
    MailFrameTab_OnClick(nil, 2)
    SendMailFrame_Reset()
    SendMailNameEditBox:SetText(b.buyer)
    mail = nil
    feed({ jobFor(b) }, ATTACHMENTS_MAX_SEND or 12, function() ClickSendMailItemButton() end, ns.MailOpen, function()
        local cod = owed(b, b.placed)
        if cod > 0 then
            SendMailSubjectEditBox:SetText(b.name .. " x" .. b.placed)
            SendMailRadioButton_OnClick(2)
            MoneyInputFrame_SetCopper(SendMailMoney, cod)
        end
        if cod == 0 or not SendMailCODButton:GetChecked() or MoneyInputFrame_GetCopper(SendMailMoney) ~= cod then
            -- Clearing the name stops the letter from being sent for free.
            SendMailNameEditBox:SetText("")
            ns.Say("I could not set the COD price, so I cleared the name. Take the items back out or fill it in by hand.")
            return
        end
        mail = { bounty = b, cod = cod }
        ns.Say(("Letter ready: %dx %s to %s for %s COD. Check it, then press Send."):format(
            b.placed, b.name, ns.ShortName(b.buyer), ns.Money(cod)))
    end)
end

function ns.OnMailSent()
    if not mail then return end
    local b = ns.bounties[mail.bounty.key] or mail.bounty
    b.mailed = true
    table.insert(WamazonDB.cod, { buyer = ns.ShortName(b.buyer), copper = mail.cod, item = b.name, time = time() })
    mail = nil
    ns.Refresh()
end

function ns.OnMailClosed()
    mail = nil
end

-- Runs when you take money out of a letter: is it one of our COD payments?
local function onTakeMoney(index)
    local _, _, sender, _, money = GetInboxHeaderInfo(index)
    if not sender or ns.IsSecret(sender) or not money or money <= 0 then return end
    for i, c in ipairs(WamazonDB.cod) do
        if c.buyer == ns.ShortName(sender) and c.copper == money then
            table.remove(WamazonDB.cod, i)
            for _, b in pairs(ns.bounties) do
                if ns.ShortName(b.buyer) == c.buyer and b.mailed and b.name == c.item then b.paidAt = GetTime() end
            end
            ns.RecordSale(money, c.buyer, { c.item })
            ns.Refresh()
            return
        end
    end
end

-- Vendor saver --------------------------------------------------------------

function ns.OnMerchantShow()
    local names, seen = {}, {}
    for _, b in ipairs(ns.List(true)) do
        local id = b.match and b.match.itemID
        if id and b.matchKind == "exact" and b.verdict ~= "low" and not b.paidAt and not b.demo and not seen[id] then
            seen[id] = true
            names[#names + 1] = b.match.link or b.match.name
        end
    end
    if #names > 0 then ns.Say("Do not vendor these, somebody is buying: " .. table.concat(names, ", ")) end
end

function ns.InitAuto()
    -- Forget COD letters older than the game keeps them.
    for i = #WamazonDB.cod, 1, -1 do
        if time() - WamazonDB.cod[i].time > 31 * 86400 then table.remove(WamazonDB.cod, i) end
    end
    hooksecurefunc("TakeInboxMoney", onTakeMoney)
    hooksecurefunc("AutoLootMailItem", onTakeMoney)
    C_Timer.NewTicker(3, ns.AutoTick)
end
