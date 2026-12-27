-- Listens to chat, keeps the list of bounties and compares it with your bags.
local ADDON, ns = ...
local Parser = ns.Parser

local LIFETIME = 30 * 60     -- seconds a poster stays up after the last request
local MAX_BOUNTIES = 200
local WHISPER_COOLDOWN = 30  -- seconds before the same buyer can be whispered again

ns.bounties = {}             -- key -> bounty
ns.bags = {}                 -- itemID -> { itemID, name, link, count, words }
local alertQueue = {}
local whispered = {}         -- buyer -> time

local function say(msg)
    print("|cffd9a441Wamazon|r " .. msg)
end
ns.Say = say

function ns.IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

function ns.Money(copper)
    copper = math.floor(copper + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = "|cffffd700" .. g .. "g|r" end
    if s > 0 then parts[#parts + 1] = "|cffc7c7cf" .. s .. "s|r" end
    if c > 0 or #parts == 0 then parts[#parts + 1] = "|cffeda55f" .. c .. "c|r" end
    return table.concat(parts, " ")
end

function ns.PlainMoney(copper)
    return (ns.Money(copper):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function ns.ShortName(name)
    return Ambiguate and Ambiguate(name, "none") or name
end

-- Bags ----------------------------------------------------------------------

local function scanBags()
    local bags = {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isBound then
                local entry = bags[info.itemID]
                if entry then
                    entry.count = entry.count + (info.stackCount or 1)
                else
                    local name = info.itemName or (info.hyperlink and info.hyperlink:match("%[(.-)%]"))
                    if name then
                        bags[info.itemID] = {
                            itemID = info.itemID,
                            name = name,
                            link = info.hyperlink,
                            count = info.stackCount or 1,
                            words = Parser.NameWords(name),
                        }
                    end
                end
            end
        end
    end
    ns.bags = bags
end

local function stackSize(itemID)
    local size = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(itemID)
    return size and size > 0 and size or 1
end

-- Finds the bag item a bounty asks for. Returns the item and "exact" or "maybe".
local function findInBags(bounty)
    if bounty.itemID then
        local item = not WamazonDB.keep[bounty.itemID] and ns.bags[bounty.itemID] or nil
        return item, item and "exact"
    end
    local best, bestKind
    for _, item in pairs(ns.bags) do
        local kind = not WamazonDB.keep[item.itemID] and Parser.MatchWords(bounty.words, item.words)
        if kind == "exact" then return item, kind end
        if kind and (not best or #item.words > #best.words) then best, bestKind = item, kind end
    end
    return best, bestKind
end

-- Works out how many you could hand over and what the buyer's offer comes to.
local function appraise(bounty)
    local item = bounty.match
    bounty.give, bounty.payout, bounty.each, bounty.verdict = nil, nil, nil, nil
    local itemID = bounty.itemID or (item and item.itemID)
    if not itemID then return end
    local size = stackSize(itemID)
    local wanted = bounty.qty or (bounty.stacks and bounty.stacks * size)
    bounty.wanted = wanted
    if bounty.price then
        -- Price for one, when the buyer said enough to work it out.
        bounty.each = bounty.unit == "each" and bounty.price
            or bounty.unit == "stack" and bounty.price / size
            or wanted and bounty.price / wanted
            -- Something that does not stack is always priced for one.
            or C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(itemID) == 1 and bounty.price or nil
    end
    bounty.verdict = ns.Judge(itemID, bounty.each)
    if not item then return end
    bounty.give = wanted and math.min(item.count, wanted) or item.count
    if not bounty.price then return end
    if bounty.unit == "each" then
        bounty.payout = bounty.price * bounty.give
    elseif bounty.unit == "stack" then
        bounty.payout = math.floor(bounty.price * bounty.give / size)
    elseif not wanted or bounty.give >= wanted then
        -- Buyer did not say what the price covers: count it once, never multiply.
        bounty.payout = bounty.price
    end
end

-- Alerts --------------------------------------------------------------------

local function flushAlerts()
    local count, total, last = 0, 0, nil
    for key in pairs(alertQueue) do
        local b = ns.bounties[key]
        if b and b.match and not b.paidAt then
            count, total = count + 1, total + (b.payout or 0)
            if not last or (b.payout or 0) > (last.payout or 0) then last = b end
        end
    end
    alertQueue = {}
    if count == 0 then return end
    if WamazonDB.sound then PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120) end
    if WamazonDB.popups then return ns.ShowPopup(last, count) end
    local worth = total > 0 and (" Offers add up to about " .. ns.Money(total) .. ".") or ""
    if count == 1 then
        say(("%s wants %s, and you have %d.%s Type /wamazon to see it."):format(
            ns.ShortName(last.buyer), last.match.link or last.match.name, last.match.count, worth))
    else
        say(("You are carrying items for %d bounties.%s Type /wamazon to see them."):format(count, worth))
    end
end

local function queueAlert(key)
    if not next(alertQueue) then C_Timer.After(1, flushAlerts) end
    alertQueue[key] = true
end

-- True when the offer is known and under the minimum you set.
function ns.TooSmall(bounty)
    return bounty.payout ~= nil and bounty.payout < WamazonDB.minimum
end

local function rematch(key, bounty)
    bounty.match, bounty.matchKind = findInBags(bounty)
    appraise(bounty)
    if bounty.match and not bounty.alerted and not ns.TooSmall(bounty) then
        bounty.alerted = true
        queueAlert(key)
    end
end

-- Bounties ------------------------------------------------------------------

local function prune()
    local now, count, oldestKey = GetTime(), 0, nil
    for key, b in pairs(ns.bounties) do
        if now - b.time > LIFETIME then
            ns.bounties[key] = nil
        else
            count = count + 1
            if not oldestKey or b.time < ns.bounties[oldestKey].time then oldestKey = key end
        end
    end
    if count > MAX_BOUNTIES then ns.bounties[oldestKey] = nil end
end

local function refreshUI()
    if ns.Refresh then ns.Refresh() end
end

-- at is when an older, saved message was heard.
local function addRequests(text, buyer, demo, at)
    local found = Parser.Parse(text)
    for _, b in ipairs(found) do
        local key = buyer .. ":" .. (b.itemID or b.name)
        local old = ns.bounties[key]
        b.key, b.buyer, b.text, b.time, b.demo = key, buyer, text, at or GetTime(), demo
        if old and old.paidAt and GetTime() - old.paidAt > 300 then old = nil end  -- a fresh order
        b.alerted = old and old.alerted
        b.hidden = old and old.hidden
        if old then
            -- The same request repeated: keep how far we got with it.
            b.asked, b.replied, b.mailed, b.paidAt = old.asked, old.replied, old.mailed, old.paidAt
            b.declined = old.declined
        end
        ns.bounties[key] = b
        rematch(key, b)
        local itemID = b.itemID or (b.matchKind == "exact" and b.match.itemID)
        if not old and not demo and not at and itemID then ns.RecordDemand(itemID, b.name, b.each) end
        prune()
    end
    if #found > 0 then refreshUI() end
end

function ns.AddMessage(text, buyer, demo, public)
    addRequests(text, buyer, demo)
    ns.AddSales(text, buyer, demo, public)
end

-- Posters survive a /reload or relog, together with how far you got with each buyer.
local PROGRESS = { "alerted", "hidden", "asked", "replied", "mailed", "declined" }

local function saveBounties()
    prune()
    local saved = {}
    for _, b in pairs(ns.bounties) do
        if not b.demo then
            local m = { buyer = b.buyer, text = b.text, key = b.key, at = time() - (GetTime() - b.time) }
            for _, field in ipairs(PROGRESS) do m[field] = b[field] end
            if b.paidAt then m.paid = time() - (GetTime() - b.paidAt) end
            saved[#saved + 1] = m
        end
    end
    WamazonDB.requests, WamazonDB.requestsRealm = saved, GetRealmName()
end

local function loadBounties()
    local saved = WamazonDB.requestsRealm == GetRealmName() and WamazonDB.requests or {}
    WamazonDB.requests = nil
    table.sort(saved, function(a, b) return a.at < b.at end)
    for _, m in ipairs(saved) do
        addRequests(m.text, m.buyer, nil, GetTime() - math.max(0, time() - m.at))
    end
    for _, m in ipairs(saved) do
        local b = ns.bounties[m.key]
        if b then
            for _, field in ipairs(PROGRESS) do b[field] = m[field] end
            if m.paid then b.paidAt = GetTime() - math.max(0, time() - m.paid) end
            if m.asked then ns.RestBuyer(m.buyer) end
        end
    end
    prune()
end

local function rematchAll()
    for key, b in pairs(ns.bounties) do rematch(key, b) end
    refreshUI()
end

-- Kept items are never matched, offered or put into a trade.
function ns.Keep(itemID, name)
    WamazonDB.keep[itemID] = name
    say(("Keeping your %s. Undo this in the Settings tab."):format(name))
    rematchAll()
end

function ns.StopKeeping(itemID)
    WamazonDB.keep[itemID] = nil
    rematchAll()
end

function ns.Dismiss(bounty)
    -- Kept but hidden, so the buyer's next repeat does not bring it back.
    bounty.hidden = true
    refreshUI()
end

-- Unpaid matches first, rush orders on top, then best payout, then newest.
function ns.List(onlyMatches)
    local list = {}
    for _, b in pairs(ns.bounties) do
        if not b.hidden and (b.match or b.paidAt or not onlyMatches) then list[#list + 1] = b end
    end
    table.sort(list, function(a, b)
        if (a.paidAt ~= nil) ~= (b.paidAt ~= nil) then return b.paidAt ~= nil end
        if (a.match ~= nil) ~= (b.match ~= nil) then return a.match ~= nil end
        if (a.rush or false) ~= (b.rush or false) then return a.rush or false end
        local pa, pb = a.payout or 0, b.payout or 0
        if pa ~= pb then return pa > pb end
        if a.time ~= b.time then return a.time > b.time end
        return a.key < b.key
    end)
    return list
end

-- Whisper -------------------------------------------------------------------

function ns.OnCooldown(buyer)
    local last = whispered[buyer]
    return last and GetTime() - last < WHISPER_COOLDOWN
end

-- Added to the first automatic whisper each buyer gets. Settings can turn it off.
local PLUG = " (Sent with Wamazon, free on CurseForge, for an easier time selling!)"
local SHORT_PLUG = " (Sent with Wamazon)"
local MAX_CHAT = 255         -- the game's limit, item link included
local plugged = {}           -- buyer -> true

local function addPlug(msg)
    for _, plug in ipairs({ PLUG, SHORT_PLUG }) do
        if #msg + #plug <= MAX_CHAT then return msg .. plug end
    end
    return msg
end

local function whisperText(b)
    local item = b.match
    local msg = ("Hi! I have %dx %s for you."):format(b.give, item.link or item.name)
    if b.price then
        local unit = b.unit == "each" and " each" or b.unit == "stack" and " per stack" or ""
        -- Chat messages cannot carry colour codes of our own.
        local price = ns.PlainMoney(b.price)
        msg = msg .. " You offered " .. price .. unit .. "."
    end
    return msg .. (b.price and " Still need it?" or " What are you paying?")
end

function ns.ChatBlocked()
    return IsInInstance() or (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) or false
end

-- Shared by buyers and sellers. Returns true when the message went out.
function ns.SendWhisper(msg, name)
    if ns.OnCooldown(name) then return false end
    if ns.ChatBlocked() then
        say("The game blocks add-on whispers in here. Try again once you are outside.")
        return false
    end
    C_ChatInfo.SendChatMessage(msg, "WHISPER", nil, name)
    whispered[name] = GetTime()
    C_Timer.After(WHISPER_COOLDOWN + 0.1, refreshUI)
    return true
end

-- Called by the poster button, and by the automatic mode in Auto.lua.
function ns.Whisper(b, automatic)
    if not b.match or ns.OnCooldown(b.buyer) then return end
    if b.demo then
        say("Sample poster, nothing sent. The whisper would be: " .. whisperText(b))
        return
    end
    local msg = whisperText(b)
    local plug = automatic and WamazonDB.plug and not plugged[b.buyer]
    if plug then msg = addPlug(msg) end
    if not ns.SendWhisper(msg, b.buyer) then return end
    if plug then plugged[b.buyer] = true end
    b.asked = true
    refreshUI()
end

function ns.ToggleAuto()
    WamazonDB.auto = not WamazonDB.auto
    say(WamazonDB.auto and "Automatic mode is on. I whisper buyers and fill trades for you."
        or "Automatic mode is off. I only whisper when you click.")
    refreshUI()
end

-- Sample posters made from your own bags, to see the board without waiting.
local function demo()
    local n = 0
    for _, item in pairs(ns.bags) do
        if item.link and n < 3 then
            n = n + 1
            ns.AddMessage(("WTB %dx %s %ds each"):format(math.min(item.count, 20), item.link, n * 25),
                "Sample" .. ("abc"):sub(n, n), true)
            ns.AddMessage(("WTS %s %ds each"):format(item.link, n * 30), "Seller" .. ("abc"):sub(n, n), true)
        end
    end
    ns.AddMessage("WTB 2 stacks of moonberry pie 1g per stack", "Sampled", true)
    if n == 0 then say("No tradeable items in your bags, so the sample has no matches.") end
    ns.Show()
end

-- Events --------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("CHAT_MSG_CHANNEL")
frame:RegisterEvent("CHAT_MSG_SAY")
frame:RegisterEvent("CHAT_MSG_YELL")
frame:RegisterEvent("CHAT_MSG_GUILD")
frame:RegisterEvent("CHAT_MSG_WHISPER")

local PUBLIC = { CHAT_MSG_CHANNEL = true, CHAT_MSG_SAY = true, CHAT_MSG_YELL = true }

-- Events that go straight to one function in Auto.lua.
local ROUTES = {
    PLAYER_LOGOUT = function() saveBounties() ns.SaveSales() end,
    TRADE_SHOW = function() ns.OnTradeShow() end,
    TRADE_ACCEPT_UPDATE = function(...) ns.OnTradeAccept(...) end,
    TRADE_CLOSED = function() ns.OnTradeClosed() end,
    UI_INFO_MESSAGE = function(_, message) ns.OnInfoMessage(message) end,
    MAIL_SEND_SUCCESS = function() ns.OnMailSent() end,
    MAIL_SHOW = function() C_Timer.After(0.1, refreshUI) end,
    MAIL_CLOSED = function() ns.OnMailClosed() C_Timer.After(0.1, refreshUI) end,
    MERCHANT_SHOW = function() ns.OnMerchantShow() end,
}
for event in pairs(ROUTES) do frame:RegisterEvent(event) end

frame:SetScript("OnEvent", function(self, event, ...)
    if ROUTES[event] then
        ROUTES[event](...)
    elseif event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        -- Marketplace is the old name: take over its saved earnings and settings once.
        WamazonDB = WamazonDB or MarketplaceDB or {}
        if WamazonDB.sound == nil then WamazonDB.sound = true end
        if WamazonDB.popups == nil then WamazonDB.popups = true end
        if WamazonDB.plug == nil then WamazonDB.plug = true end
        WamazonDB.keep = WamazonDB.keep or {}
        WamazonDB.reports = WamazonDB.reports or {}
        WamazonDB.handled = WamazonDB.handled or {}
        WamazonDB.missed = WamazonDB.missed or {}
        WamazonDB.minimum = WamazonDB.minimum or 0
        ns.InitLedger()
        ns.InitAuto()
        loadBounties()
        ns.LoadSales()
        ns.CreateButton()
        if WamazonDB.auto then
            say("Automatic mode is on: I whisper buyers for you. Type /wamazon auto to turn it off.")
        end
        C_Timer.NewTicker(30, function() prune() ns.PruneSales() refreshUI() end)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" then
        scanBags()
        rematchAll()
        if event == "PLAYER_ENTERING_WORLD" and WamazonDB.auto == nil then ns.AskAuto() end
    else
        local text, sender = ...
        local guid = select(12, ...)
        -- Inside instances chat is hidden from add-ons and must not be touched.
        if ns.IsSecret(text) or ns.IsSecret(sender) or ns.IsSecret(guid) then return end
        if not text or not sender or sender == "" then return end
        if guid and guid == UnitGUID("player") then return end
        if event == "CHAT_MSG_WHISPER" then ns.OnWhisper(text, sender) end
        ns.AddMessage(text, sender, nil, PUBLIC[event])
        refreshUI()
    end
end)

SLASH_WAMAZON1 = "/wamazon"
SLASH_WAMAZON2 = "/market"  -- the command from when this was called Marketplace
SlashCmdList.WAMAZON = function(input)
    local cmd = (input or ""):lower():match("%S*")
    if cmd == "test" then
        demo()
    elseif cmd == "sound" then
        WamazonDB.sound = not WamazonDB.sound
        say("Sound is " .. (WamazonDB.sound and "on." or "off."))
    elseif cmd == "auto" then
        ns.ToggleAuto()
    elseif cmd == "sell" then
        ns.Show("board")
    elseif cmd == "shop" or cmd == "farm" or cmd == "earnings" or cmd == "settings" then
        ns.Show(cmd)
    elseif cmd == "reports" then
        ns.ShowReports()
    elseif cmd == "missed" then
        ns.PrintMissed()
    elseif cmd == "clear" then
        ns.bounties, ns.sales = {}, {}
        refreshUI()
        say("Sell and Shop tabs cleared.")
    elseif cmd == "" then
        ns.Toggle()
    else
        say("/wamazon opens the window. Also: /wamazon sell, shop, missed, reports, auto, farm, earnings, settings, test, sound, clear")
    end
end
