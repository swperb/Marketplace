-- The shop: keeps a list of what people are selling in chat, so you can search it.
-- Nothing here sends a message by itself. A seller is only whispered on your click.
local _, ns = ...
local Parser = ns.Parser

local LIFETIME = 60 * 60     -- seconds a listing stays up after the last message
local MAX_MISSED = 10
local MAX_REPORTS = 50
local MAX_LINK = 6000        -- characters; browsers and GitHub refuse very long addresses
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

-- Listings are kept through a /reload or relog. The messages are saved, not the
-- listings, so a better parser also corrects old ones. GetTime restarts with the
-- computer, so the saved copy uses the real clock.
function ns.SaveSales()
    prune()
    local saved, seen = {}, {}
    for _, s in ipairs(ns.sales) do
        local key = s.seller .. "\n" .. s.text
        if not s.demo then
            local m = seen[key]
            if not m then
                m = { seller = s.seller, text = s.text, public = s.public, asked = {}, at = time() - (GetTime() - s.time) }
                seen[key] = m
                saved[#saved + 1] = m
            end
            if s.asked then m.asked[s.name] = true end
        end
    end
    WamazonDB.sales, WamazonDB.salesRealm = saved, GetRealmName()
end

function ns.LoadSales()
    -- Another realm's sellers cannot be whispered from here.
    local saved = WamazonDB.salesRealm == GetRealmName() and WamazonDB.sales or {}
    WamazonDB.sales = nil
    table.sort(saved, function(a, b) return a.at < b.at end)
    for _, m in ipairs(saved) do
        ns.AddSales(m.text, m.seller, nil, m.public, GetTime() - math.max(0, time() - m.at))
        for _, s in ipairs(ns.sales) do
            if s.seller == m.seller and type(m.asked) == "table" and m.asked[s.name] then s.asked = true end
        end
    end
    prune()
end

-- Reports -------------------------------------------------------------------
-- An add-on cannot send anything out of the game, so wrong listings are hidden,
-- saved, and turned into one link that opens a filled-in bug report.

local function reported(s)
    for _, list in ipairs({ WamazonDB.reports, WamazonDB.handled }) do
        for _, report in ipairs(list) do
            if report.text == s.text and report.name == s.name then return true end
        end
    end
    return false
end

function ns.ReportSale(s)
    if not s.demo and not reported(s) then
        table.insert(WamazonDB.reports, 1, {
            text = s.text, name = s.name, qty = s.qty, stacks = s.stacks, price = s.price, unit = s.unit,
        })
        WamazonDB.reports[MAX_REPORTS + 1] = nil
        ns.Say("Listing hidden and saved. Click Reports in the Shop tab to send it.")
    end
    for i = #ns.sales, 1, -1 do
        if ns.sales[i] == s then table.remove(ns.sales, i) end
    end
    ns.Refresh()
end

-- Item links become "[Name](item:123)". Seller names are left out on purpose.
local function readable(text)
    text = text:gsub("|H([^:|]+:%d+)[^|]*|h(%[.-%])|h", "%2(%1)"):gsub("|H.-|h(.-)|h", "%1")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    return (text:gsub("|", "/"))
end

local function reportLine(report)
    local amount = report.qty and report.qty .. "x " or report.stacks and report.stacks .. " stacks of " or ""
    local price = report.price and ns.PlainMoney(report.price) .. (report.unit == "each" and " each" or report.unit == "stack" and " per stack" or "") or "no price"
    return ("- WRONG: %s\n  Listed as: %s%s, %s"):format(readable(report.text), amount, report.name, price)
end

function ns.ReportCount()
    return #WamazonDB.reports + #WamazonDB.missed
end

local function encode(text)
    return (text:gsub("[^%w%-_%.~]", function(ch) return ("%%%02X"):format(ch:byte()) end))
end

-- Returns a web address that opens a filled-in bug report, the same report as
-- plain text, and how many wrong and missed messages fitted into it.
function ns.BuildReport()
    local version = C_AddOns.GetAddOnMetadata("Wamazon", "Version") or "?"
    local text = "Wamazon " .. version .. "\n"
    local link = "https://github.com/swperb/Wamazon/issues/new?title=" .. encode("Shop listings (" .. version .. ")") .. "&body="
    local wrong, missed = 0, 0
    local function add(line)
        if #link + #encode(text .. "\n" .. line) > MAX_LINK then return false end
        text = text .. "\n" .. line
        return true
    end
    for _, report in ipairs(WamazonDB.reports) do
        if not add(reportLine(report)) then break end
        wrong = wrong + 1
    end
    if wrong == #WamazonDB.reports then
        for _, message in ipairs(WamazonDB.missed) do
            if not add("- MISSED: " .. readable(message)) then break end
            missed = missed + 1
        end
    end
    return link .. encode(text), text, wrong, missed
end

-- Removes what the last report covered; anything that did not fit stays for the next.
function ns.ClearReport(wrong, missed)
    for _ = 1, missed do table.remove(WamazonDB.missed, 1) end
    -- Kept as handled, so a reported listing stays hidden when it is posted again.
    for _ = 1, wrong do
        local report = table.remove(WamazonDB.reports, 1)
        table.insert(WamazonDB.handled, 1, { text = report.text, name = report.name })
        WamazonDB.handled[MAX_REPORTS + 1] = nil
    end
end

-- Remembers public sale messages that gave no listing, so they can be reported.
local function noteMissed(text)
    local lower = text:lower()
    if not (lower:find("wts", 1, true) or lower:find("selling", 1, true) or lower:find("for sale", 1, true))
        or lower:find("?", 1, true) or Parser.IsService(text) then return end
    for _, old in ipairs(WamazonDB.missed) do if old == text then return end end
    table.insert(WamazonDB.missed, 1, text)
    WamazonDB.missed[MAX_MISSED + 1] = nil
end

-- public is true for Trade, say and yell; at is when an older message was heard.
function ns.AddSales(text, seller, demo, public, at)
    local found = Parser.ParseSales(text, public)
    if #found == 0 then
        if public then noteMissed(text) end
        return
    end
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
        s.seller, s.text, s.time, s.demo, s.public = seller, text, at or GetTime(), demo, public
        s.asked = asked[s.itemID or s.name]
        if s.itemID and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(s.itemID) end
        if not reported(s) then kept[#kept + 1] = s end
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

-- /wamazon missed: shows what the shop could not read.
function ns.PrintMissed()
    if #WamazonDB.missed == 0 then return ns.Say("No missed sale messages.") end
    ns.Say("Recent sale messages the shop did not list:")
    for _, text in ipairs(WamazonDB.missed) do print("  " .. text) end
end
