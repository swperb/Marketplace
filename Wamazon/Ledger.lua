-- Prices, demand history, earnings, ranks and the farm picker.
-- Everything here comes from your own game; no other player needs the add-on.
local _, ns = ...

local DEMAND_DAYS = 7
local MAX_DEMAND = 300

-- Prices --------------------------------------------------------------------

function ns.VendorPrice(itemID)
    return select(11, C_Item.GetItemInfo(itemID)) or 0
end

-- Uses Auctionator's last scan when that add-on is installed.
function ns.AuctionPrice(itemID)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not api.GetAuctionPriceByItemID then return nil end
    local ok, price = pcall(api.GetAuctionPriceByItemID, "Wamazon", itemID)
    return ok and price or nil
end

-- "low" when a vendor or the auction house would clearly pay more. The auction
-- house keeps 5% and costs a deposit, so an offer within 10% still counts as good.
function ns.Judge(itemID, each)
    if not each then return nil end
    if each < ns.VendorPrice(itemID) then return "low" end
    local auction = ns.AuctionPrice(itemID)
    if not auction then return nil end
    return each < auction * 0.9 and "low" or "good"
end

-- Demand --------------------------------------------------------------------

function ns.RecordDemand(itemID, name, each)
    local all = WamazonDB.demand
    local d = all[itemID]
    if not d or time() - d.last > DEMAND_DAYS * 86400 then
        d = { count = 0 }
        all[itemID] = d
    end
    d.name, d.last, d.count = name, time(), d.count + 1
    d.each = each or d.each
end

local function pruneDemand()
    local list = {}
    for id, d in pairs(WamazonDB.demand) do
        if time() - d.last > DEMAND_DAYS * 86400 then
            WamazonDB.demand[id] = nil
        else
            list[#list + 1] = id
        end
    end
    table.sort(list, function(a, b) return WamazonDB.demand[a].last > WamazonDB.demand[b].last end)
    for i = MAX_DEMAND + 1, #list do WamazonDB.demand[list[i]] = nil end
end

-- Live requests for an item: how many buyers, and the best price for one.
function ns.LiveDemand(itemID)
    local buyers, best = 0, nil
    for _, b in pairs(ns.bounties) do
        local id = b.itemID or (b.matchKind == "exact" and b.match and b.match.itemID)
        if id == itemID and not b.hidden and not b.paidAt and not b.demo then
            buyers = buyers + 1
            if b.each and (not best or b.each > best) then best = b.each end
        end
    end
    return buyers, best
end

-- Items people asked for in the last 7 days that nobody is asking for right now.
-- What you carry comes first, then the most recent.
function ns.RecentDemand(onlyCarried)
    local live, list = {}, {}
    for _, b in pairs(ns.bounties) do
        local id = b.itemID or (b.match and b.match.itemID)
        if id then live[id] = true end
    end
    for id, d in pairs(WamazonDB.demand) do
        local have = not WamazonDB.keep[id] and ns.bags[id] and ns.bags[id].count or 0
        if not live[id] and time() - d.last <= DEMAND_DAYS * 86400 and (have > 0 or not onlyCarried) then
            list[#list + 1] = { recent = true, itemID = id, name = d.name, count = d.count, each = d.each, last = d.last, have = have }
        end
    end
    table.sort(list, function(a, b)
        if (a.have > 0) ~= (b.have > 0) then return a.have > 0 end
        if a.last ~= b.last then return a.last > b.last end
        return a.itemID < b.itemID
    end)
    return list
end

local function addTooltipLines(tooltip, data)
    local id = data and data.id
    if not id or ns.IsSecret(id) or not WamazonDB or not WamazonDB.demand then return end
    local buyers, best = ns.LiveDemand(id)
    if buyers > 0 then
        tooltip:AddLine(("Wamazon: %d buying now%s"):format(buyers,
            best and (", up to " .. ns.Money(best) .. " each") or ""), 0.85, 0.64, 0.25)
        return
    end
    local d = WamazonDB.demand[id]
    if d and time() - d.last <= DEMAND_DAYS * 86400 then
        tooltip:AddLine(("Wamazon: asked for %dx recently%s"):format(d.count,
            d.each and (", last offer " .. ns.Money(d.each) .. " each") or ""), 0.85, 0.64, 0.25)
    end
end

-- Earnings and ranks --------------------------------------------------------

local RANKS = {
    { 0, "Errand Peon" }, { 10, "Coin Scrounger" }, { 50, "Street Peddler" },
    { 200, "Bounty Hunter" }, { 1000, "Goblin's Rival" }, { 5000, "Bounty Baron" },
}

-- Returns your rank, the next rank and the copper still needed for it.
function ns.Rank(total)
    local rank, nextRank, need = RANKS[1][2], nil, nil
    for i, r in ipairs(RANKS) do
        if total >= r[1] * 10000 then
            rank = r[2]
            local n = RANKS[i + 1]
            nextRank, need = n and n[2], n and n[1] * 10000 - total
        end
    end
    return rank, nextRank, need
end

local function today() return date("%Y-%m-%d") end

function ns.RecordSale(copper, buyer, items)
    local e = WamazonDB.earned
    local before = ns.Rank(e.total)
    e.total, e.sales = e.total + copper, e.sales + 1
    e.days[today()] = (e.days[today()] or 0) + copper
    e.buyers[buyer] = (e.buyers[buyer] or 0) + copper
    if #items == 1 then e.items[items[1]] = (e.items[items[1]] or 0) + copper end
    ns.Say(("PAID! %s from %s. Total earned: %s."):format(ns.Money(copper), buyer, ns.Money(e.total)))
    local after = ns.Rank(e.total)
    if after ~= before then ns.Say("Rank up! You are now a |cffffd700" .. after .. "|r.") end
    if WamazonDB.sound then PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120) end
end

-- Tells your guild about your rank. Only runs from the Share button.
local lastShare = -math.huge
function ns.Share()
    if not IsInGuild() then return ns.Say("You are not in a guild.") end
    if ns.ChatBlocked() then return ns.Say("The game blocks add-on messages in here.") end
    if GetTime() - lastShare < 60 then return ns.Say("You just shared. Give it a minute.") end
    lastShare = GetTime()
    local e = WamazonDB.earned
    C_ChatInfo.SendChatMessage(("My Wamazon rank is %s: %s earned in %d sales."):format(
        ns.Rank(e.total), ns.PlainMoney(e.total), e.sales), "GUILD")
end

local function top(tbl, n)
    local list = {}
    for name, copper in pairs(tbl) do list[#list + 1] = { name, copper } end
    table.sort(list, function(a, b)
        if a[2] ~= b[2] then return a[2] > b[2] end
        return a[1] < b[1]
    end)
    for i = #list, n + 1, -1 do list[i] = nil end
    return list
end

function ns.EarningsReport()
    local e = WamazonDB.earned
    local rank, nextRank, need = ns.Rank(e.total)
    return {
        rank = rank, nextRank = nextRank, need = need,
        total = e.total, sales = e.sales, today = e.days[today()] or 0,
        days = top(e.days, 5), buyers = top(e.buyers, 5), items = top(e.items, 5),
    }
end

-- Farm picker ---------------------------------------------------------------
-- { itemID, name, skill or level needed, rough number per hour, where }
-- Amounts per hour are rough guesses used only to rank the list.

local HERB, MINE, SKIN = 182, 186, 393
local FARMS = {
    [HERB] = {
        { 2447, "Peacebloom", 1, 120, "Elwynn, Durotar, Mulgore" },
        { 765, "Silverleaf", 1, 110, "Elwynn, Tirisfal, Teldrassil" },
        { 2449, "Earthroot", 15, 90, "Durotar, Dun Morogh, Mulgore" },
        { 785, "Mageroyal", 50, 90, "The Barrens, Westfall, Darkshore" },
        { 2450, "Briarthorn", 70, 90, "The Barrens, Silverpine, Loch Modan" },
        { 3820, "Stranglekelp", 85, 60, "Coasts of Westfall, Barrens" },
        { 2453, "Bruiseweed", 100, 80, "Hillsbrad, Stonetalon, Wetlands" },
        { 3355, "Wild Steelbloom", 115, 60, "Stranglethorn, Arathi, Stonetalon" },
        { 3356, "Kingsblood", 125, 70, "Arathi, Stranglethorn, Wetlands" },
        { 3357, "Liferoot", 150, 70, "Hillsbrad, Wetlands, Swamp of Sorrows" },
        { 3818, "Fadeleaf", 160, 70, "Swamp of Sorrows, Stranglethorn" },
        { 3821, "Goldthorn", 170, 70, "Arathi, Stranglethorn, Hinterlands" },
        { 3358, "Khadgar's Whisker", 185, 65, "Arathi, Stranglethorn, Hinterlands" },
        { 4625, "Firebloom", 205, 60, "Tanaris, Searing Gorge" },
        { 8831, "Purple Lotus", 210, 40, "Tanaris, Hinterlands, Azshara" },
        { 8838, "Sungrass", 230, 75, "Felwood, Feralas, Hinterlands" },
        { 8839, "Blindweed", 235, 55, "Swamp of Sorrows, Un'Goro" },
        { 8846, "Gromsblood", 250, 45, "Felwood, Blasted Lands" },
        { 13464, "Golden Sansam", 260, 65, "Un'Goro, Azshara, Felwood" },
        { 13463, "Dreamfoil", 270, 70, "Un'Goro, Felwood, Azshara" },
        { 13465, "Mountain Silversage", 280, 60, "Winterspring, Un'Goro, Azshara" },
        { 13466, "Plaguebloom", 285, 60, "Eastern and Western Plaguelands" },
        { 13467, "Icecap", 290, 55, "Winterspring" },
    },
    [MINE] = {
        { 2770, "Copper Ore", 1, 110, "Durotar, Dun Morogh, Darkshore" },
        { 2771, "Tin Ore", 65, 90, "Hillsbrad, Barrens, Ashenvale" },
        { 2772, "Iron Ore", 125, 90, "Arathi, Desolace, Thousand Needles" },
        { 3858, "Mithril Ore", 175, 90, "Badlands, Tanaris, Hinterlands" },
        { 10620, "Thorium Ore", 245, 90, "Un'Goro, Winterspring, Burning Steppes" },
    },
    [SKIN] = {
        { 2318, "Light Leather", 1, 150, "The Barrens, Westfall, Loch Modan" },
        { 2319, "Medium Leather", 100, 130, "Ashenvale, Hillsbrad, Wetlands" },
        { 4234, "Heavy Leather", 150, 130, "Stranglethorn, Arathi, Desolace" },
        { 4304, "Thick Leather", 200, 130, "Feralas, Tanaris, Hinterlands" },
        { 8170, "Rugged Leather", 250, 120, "Winterspring, Un'Goro, Azshara" },
    },
    cloth = {
        { 2589, "Linen Cloth", 5, 120, "Humanoids, level 5-18" },
        { 2592, "Wool Cloth", 16, 100, "Humanoids, level 15-28" },
        { 4306, "Silk Cloth", 27, 110, "Humanoids, level 26-40" },
        { 4338, "Mageweave Cloth", 41, 110, "Humanoids, level 40-52" },
        { 14047, "Runecloth", 51, 110, "Humanoids, level 50 and up" },
    },
}

local function skills()
    local found = {}
    if not GetProfessions then return found end
    local slots = { GetProfessions() }
    for i = 1, select("#", GetProfessions()) do
        if slots[i] then
            local _, _, rank, _, _, _, line = GetProfessionInfo(slots[i])
            if line and rank then found[line] = rank end
        end
    end
    return found
end

-- What you can farm right now, best estimated gold per hour first.
function ns.FarmList()
    local level, known, list = UnitLevel("player"), skills(), {}
    local function add(farm)
        local id = farm[1]
        local buyers, live = ns.LiveDemand(id)
        local seen = WamazonDB.demand[id]
        local each, source = ns.AuctionPrice(id), "auction"
        if not each and live then each, source = live, "buyer" end
        if not each and seen and seen.each then each, source = seen.each, "last offer" end
        if not each then each, source = ns.VendorPrice(id), "vendor" end
        list[#list + 1] = {
            itemID = id, name = farm[2], where = farm[5], buyers = buyers,
            each = each, source = source, perHour = each * farm[4],
        }
    end
    for line, rank in pairs(known) do
        for _, farm in ipairs(FARMS[line] or {}) do
            -- Skill 5 per level is where these grow; skip zones far above you.
            if rank >= farm[3] and farm[3] / 5 <= level + 5 then add(farm) end
        end
    end
    for _, farm in ipairs(FARMS.cloth) do
        if level >= farm[3] then add(farm) end
    end
    table.sort(list, function(a, b)
        if a.perHour ~= b.perHour then return a.perHour > b.perHour end
        return a.itemID < b.itemID
    end)
    return list
end

-- Start-up ------------------------------------------------------------------

function ns.InitLedger()
    local db = WamazonDB
    db.demand = db.demand or {}
    db.cod = db.cod or {}
    db.earned = db.earned or { total = 0, sales = 0, days = {}, buyers = {}, items = {} }
    pruneDemand()
    if TooltipDataProcessor and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addTooltipLines)
    end
    -- Ask for the farm items now, so their vendor prices are ready later.
    for _, group in pairs(FARMS) do
        for _, farm in ipairs(group) do C_Item.GetItemInfo(farm[1]) end
    end
end
