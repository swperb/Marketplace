-- The shop: keeps a list of what people are selling in chat, so you can search it.
-- Nothing here sends a message by itself. A seller is only whispered on your click.
local _, ns = ...
local Parser = ns.Parser

local LIFETIME = 15 * 60     -- seconds a listing stays up after the last message
local MAX_LISTINGS = 300
local MAX_CHAT = 255

ns.sales = {}                -- list of listings, in no particular order

-- nil until the game has loaded the item, so a price is never guessed from it.
local function stackSize(itemID)
    local size = itemID and C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(itemID)
    return size and size > 0 and size or nil
end

-- Price for one, or nil when the seller did not say enough to work it out.
function ns.SaleEach(s)
    if not s.price then return nil end
    if s.unit == "each" then return s.price end
    local size = stackSize(s.itemID)
    if s.unit == "stack" then return size and s.price / size end
    if s.qty then return s.price / s.qty end
    if s.stacks then return size and s.price / (s.stacks * size) end
    return size == 1 and s.price or nil
end

local function prune()
    local now, kept = GetTime(), {}
    for _, s in ipairs(ns.sales) do
        if now - s.time <= LIFETIME then kept[#kept + 1] = s end
    end
    if #kept > MAX_LISTINGS then
        table.sort(kept, function(a, b) return a.time > b.time end)
        for i = #kept, MAX_LISTINGS + 1, -1 do kept[i] = nil end
    end
    ns.sales = kept
end
ns.PruneSales = prune

function ns.AddSales(text, seller, demo)
    local found = Parser.ParseSales(text)
    if #found == 0 then return end
    local listed, asked = {}, {}
    for _, s in ipairs(found) do listed[s.itemID or s.name] = true end
    -- A new message replaces what this seller said before about the same items.
    local kept = {}
    for _, old in ipairs(ns.sales) do
        local id = old.itemID or old.name
        if old.seller == seller and listed[id] then
            asked[id] = asked[id] or old.asked
        else
            kept[#kept + 1] = old
        end
    end
    for _, s in ipairs(found) do
        s.seller, s.text, s.time, s.demo = seller, text, GetTime(), demo
        s.asked = asked[s.itemID or s.name]
        s.words = s.words or Parser.NameWords(s.name)
        if s.itemID and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(s.itemID) end
        kept[#kept + 1] = s
    end
    ns.sales = kept
    prune()
end

-- Every word typed must start a word of the item's name: "cop o" finds Copper Ore.
local function matches(s, wanted)
    for _, want in ipairs(wanted) do
        local hit = false
        for word in s.name:lower():gsub("'", ""):gmatch("%S+") do
            if word:sub(1, #want) == want then hit = true break end
        end
        if not hit then return false end
    end
    return true
end

-- sort is "price" (cheapest for one first, unclear prices last) or "newest".
function ns.ShopList(search, sort)
    local wanted, list = {}, {}
    for word in (search or ""):lower():gsub("'", ""):gmatch("%S+") do wanted[#wanted + 1] = word end
    for i, s in ipairs(ns.sales) do
        if matches(s, wanted) then
            s.each, s.order = ns.SaleEach(s), i
            list[#list + 1] = s
        end
    end
    table.sort(list, function(a, b)
        if sort == "price" then
            if (a.each ~= nil) ~= (b.each ~= nil) then return a.each ~= nil end
            if a.each and a.each ~= b.each then return a.each < b.each end
            if (a.price ~= nil) ~= (b.price ~= nil) then return a.price ~= nil end
        end
        if a.time ~= b.time then return a.time > b.time end
        return a.order < b.order
    end)
    return list
end

-- "good" when at least 10% under the auction house, "high" when above it.
function ns.JudgeSale(s)
    local auction = s.itemID and ns.AuctionPrice(s.itemID)
    if not auction or not s.each then return nil, auction end
    return s.each <= auction * 0.9 and "good" or s.each > auction and "high" or nil, auction
end

local function askText(s)
    local price = ""
    if s.price then
        price = " for " .. ns.PlainMoney(s.price) .. (s.unit == "each" and " each" or s.unit == "stack" and " per stack" or "")
    end
    local function build(item)
        return ("Hi! Are you still selling %s%s?%s"):format(item, price,
            s.price and " I'd like to buy." or " How much?")
    end
    -- s.link is only the item code; the game supplies the clickable link once the item has loaded.
    local link = s.link and select(2, C_Item.GetItemInfo(s.link))
    local msg = build(link or s.name)
    return #msg <= MAX_CHAT and msg or build(s.name)
end

-- Only called by the button on a listing.
function ns.AskSeller(s)
    if s.demo then return ns.Say("Sample listing, nothing sent. The whisper would be: " .. askText(s)) end
    if ns.SendWhisper(askText(s), s.seller) then s.asked = true end
    ns.Refresh()
end
