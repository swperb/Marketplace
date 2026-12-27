-- Turns a chat line into a list of things somebody wants to buy or sell.
-- No game API is used here, so this file can be tested outside the game.
local _, ns = ...
local Parser = {}
ns.Parser = Parser

local function set(list)
    local t = {}
    for word in list:gmatch("%S+") do t[word] = true end
    return t
end

local BUY = set("wtb buying")
local STOP = set("wts wtt selling trading lfm lfg lfw")
-- Requests for a service, not for an item you could be carrying.
local SERVICE = set("nonitemlink boost boosts boosting port ports portal portals summon summons run runs carry tank healer heals dps guild enchant enchants enchanter crafter lockpick lockpicking gdkp")
local FILLER = set("a all also any at bulk buy can cod each ea apiece for have i in lots mail max me more my need now of offer offering on or pay paying pc per please pls plz pm price pst some stack stacks stk stks the to up w want whisper will with x you your")
-- Words that mean the buyer is in a hurry.
local RUSH = set("asap urgent urgently rush hurry quickly fast rn")
for word in pairs(RUSH) do FILLER[word] = true end
local STACK = set("stack stacks stk stks")
local EACH = set("each ea apiece pc")
local COIN = { g = 10000, gold = 10000, s = 100, silver = 100, c = 1, copper = 1 }
-- "20 copper ore" is a quantity, not a price.
local METAL_NOUN = set("ore ores bar bars rod rods tube tubes modulator bolt bolts")
local MAX_WORDS = 6
local MAX_UNPRICED_WORDS = 4
local SELL = set("wts selling")
-- "WTS x LF y": y is not for sale.
local SELL_STOP = set("wtb wtt buying trading lf lfm lfg lfw")
-- Chatter around a sale, on top of FILLER.
local SELL_FILLER = set("best bid bids cheap deliver delivery fast few firm free fresh have huge left lot many mats nice nonitemlink ask asking price prices appreciated inv invite lmk msg obo offers items item things stuff gear greens blues mine ono only open plenty priced quick still stock tips trade")
local SELL_SERVICE = set("escort farm farming leveling levelling powerlevel powerleveling quest quests rush service services tanking")

-- "1,000" is a thousand; "1,5" is one and a half.
local function toNumber(s)
    if s:find(",%d%d%d$") or s:find(",%d%d%d[,%.]") then
        s = s:gsub(",", "")
    else
        s = s:gsub(",", ".")
    end
    return tonumber(s)
end

local function tokenize(text)
    local links = {}
    -- Pull item links out first, so words inside item names are never read as chat.
    text = text:gsub("|Hitem:(%d+)([^|]*)|h%[(.-)%]|h", function(id, rest, name)
        -- Drop any quality icon embedded in the displayed name.
        name = name:gsub("|A.-|a", ""):gsub("|T.-|t", ""):gsub("%s+$", "")
        links[#links + 1] = { itemID = tonumber(id), name = name, link = "item:" .. id .. rest }
        return "\1" .. #links .. "\1"
    end)
    text = text:gsub("|H.-|h(.-)|h", " nonitemlink ")  -- spells, professions, quests
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    text = text:gsub("{.-}", " "):lower()          -- raid icons such as {star}
    text = text:gsub("want%s+to%s+buy", "wtb"):gsub("looking%s+to%s+buy", "wtb")
    text = text:gsub("want%s+to%s+sell", "wts"):gsub("looking%s+to%s+sell", "wts")
    text = text:gsub("%f[%w]s>", " wts "):gsub("%f[%w]b>", " wtb ")
    -- "WTS/WTT x" offers x either way; only the sale matters here.
    text = text:gsub("wts%s*[/&,]%s*wtt", "wts"):gsub("wts%s+or%s+wtt", "wts")
    text = text:gsub("wtb%s*[/&,]%s*wtt", "wtb"):gsub("wtb%s+or%s+wtt", "wtb")
    -- Clear requests when an item link follows directly. "LF crafter [x]" is not one.
    if not text:find("craft", 1, true) then
        text = text:gsub("%f[%w]lf:?%s*(\1)", "wtb %1"):gsub("%f[%w]iso:?%s*(\1)", "wtb %1")
            :gsub("looking%s+for:?%s*(\1)", "wtb %1"):gsub("any%s?one%s+selling%s*(\1)", "wtb %1")
            :gsub("anybody%s+selling%s*(\1)", "wtb %1")
    end
    text = text:gsub("(%d)gp%f[%W]", "%1g"):gsub("(%d%s?[gsc])ea%f[%W]", "%1 ea")
    -- "1g50" is 1g 50s, and "5s50" is 5s 50c.
    text = text:gsub("(%d)g(%d%d?)%f[%W]", "%1g %2s"):gsub("(%d)s(%d%d?)%f[%W]", "%1s %2c")

    local tokens, pos = {}, 1
    while pos <= #text do
        local link = text:match("^\1(%d+)\1", pos)
        local num = not link and text:match("^%d[%d%.,]*", pos)
        local word = not link and not num and text:match("^[%a\128-\255'][%a\128-\255']*", pos)
        if link then
            tokens[#tokens + 1] = { kind = "link", item = links[tonumber(link)] }
            pos = pos + #link + 2
        elseif num then
            num = num:gsub("[%.,]+$", "")
            tokens[#tokens + 1] = { kind = "num", value = toNumber(num) or 0 }
            pos = pos + #num
        elseif word then
            pos = pos + #word
            word = word:gsub("'", "")
            if word ~= "" then tokens[#tokens + 1] = { kind = "word", value = word } end
        else
            local ch = text:sub(pos, pos)
            if ch == "," or ch == ";" then tokens[#tokens + 1] = { kind = "sep" } end
            pos = pos + 1
        end
    end

    -- "45 level water" and "lvl 45 water" name the item; 45 is not an amount.
    local joined, i = {}, 1
    local function isLevel(t) return t and t.kind == "word" and (t.value == "level" or t.value == "lvl") end
    while tokens[i] do
        local a, b = tokens[i], tokens[i + 1]
        local num = b and (a.kind == "num" and isLevel(b) and a or isLevel(a) and b.kind == "num" and b)
        if num then
            joined[#joined + 1] = { kind = "word", value = ("level %d"):format(num.value) }
            i = i + 2
        else
            joined[#joined + 1] = a
            i = i + 1
        end
    end
    return joined
end

local function wordAt(tokens, i)
    local t = tokens[i]
    return t and t.kind == "word" and t.value or nil
end

-- Reads "2g 50s", "1.5g" or "1k" starting at a number. Returns copper, next index.
local function readPrice(tokens, i)
    local total, lastUnit = 0, math.huge
    while tokens[i] and tokens[i].kind == "num" do
        local unitWord = wordAt(tokens, i + 1)
        local unit, width = COIN[unitWord or ""], 2
        if unitWord == "k" or unitWord == "kg" then
            unit = 10000000
            local after = wordAt(tokens, i + 2)
            if after == "g" or after == "gold" then width = 3 end
        elseif unit and #unitWord > 1 and METAL_NOUN[wordAt(tokens, i + 2) or ""] then
            unit = nil
        end
        if not unit or unit >= lastUnit then break end
        total = total + tokens[i].value * unit
        lastUnit = unit
        i = i + width
    end
    if total > 0 then return math.floor(total + 0.5), i end
end

-- Reads what a price is for: "each", "per stack" or nothing stated.
local function readUnit(tokens, i)
    local w = wordAt(tokens, i)
    if w == "per" or w == "a" then
        local after = wordAt(tokens, i + 1)
        if STACK[after or ""] then return "stack", i + 2 end
        if w == "per" then return "each", i + 1 end
    elseif STACK[w or ""] then
        return "stack", i + 1
    elseif EACH[w or ""] then
        return "each", i + 1
    end
    return nil, i
end

-- Reads "20", "20x" or "2 stacks of". Returns amount, isStacks, next index.
local function readQty(tokens, i)
    local value, isStacks = tokens[i].value, false
    i = i + 1
    if wordAt(tokens, i) == "x" then i = i + 1 end
    if STACK[wordAt(tokens, i) or ""] then isStacks, i = true, i + 1 end
    if wordAt(tokens, i) == "of" then i = i + 1 end
    return value, isStacks, i
end

local function setQty(entry, value, isStacks)
    value = math.floor(value)
    if value < 1 then return end
    if isStacks then entry.stacks = value else entry.qty = value end
end

-- In public chat "[A] 2g" and "[A] for sale" are sales too, unless one of these
-- shows it is a question, a request or just talk.
local NOT_SALE = set("ah any anybody anyone auction bought buy cost did does dropped free got grats gz help how if is just looking lost need needed needs paid pay paying price sold someone thanks vendor vendors was what whats where who why won worth would")
for _, words in ipairs({ BUY, SELL_STOP }) do
    for word in pairs(words) do NOT_SALE[word] = true end
end

-- "[A] [B] [C] 2g each" is one price for all three, and so is "per stack".
local function shareEach(entries)
    for i = #entries - 1, 1, -1 do
        local e, after = entries[i], entries[i + 1]
        if not e.price and not e.gap and after.price and after.unit then
            e.price, e.unit = after.price, after.unit
        end
    end
end

local function parseSegment(tokens, out, selling)
    local hasLink, rush = false, nil
    for _, t in ipairs(tokens) do
        if t.kind == "link" then hasLink = true end
        if t.kind == "word" and RUSH[t.value] then rush = true end
    end
    if not hasLink then
        for _, t in ipairs(tokens) do
            if t.kind == "word" and (SERVICE[t.value] or selling and SELL_SERVICE[t.value]) then return end
        end
    end

    local entries, current = {}, nil
    local pending = {}  -- quantity or price seen before the item it belongs to
    local priceFirst = false  -- a seller writing "2g [A], 3g [B]"
    local function open(entry)
        entry.qty, entry.stacks = pending.qty, pending.stacks
        entry.price, entry.unit, entry.bareQty = pending.price, pending.unit, pending.bareQty
        pending = {}
        entries[#entries + 1] = entry
        current = entry
    end

    local i = 1
    while tokens[i] do
        local t = tokens[i]
        if t.kind == "link" then
            open({ itemID = t.item.itemID, name = t.item.name, link = t.item.link })
            i = i + 1
        elseif t.kind == "sep" then
            if not hasLink and current then current.closed = true end
            i = i + 1
        elseif t.kind == "num" then
            local price, nextIndex = readPrice(tokens, i)
            if price then
                local unit
                unit, i = readUnit(tokens, nextIndex)
                if selling and hasLink and not current then priceFirst = true end
                local target = not priceFirst and current or pending
                if not target.price then target.price, target.unit = price, unit end
            else
                local value, isStacks
                local afterX = wordAt(tokens, i - 1) == "x"  -- "[A] x20 [B]": the 20 is for A
                local bare = not afterX and wordAt(tokens, i + 1) ~= "x"
                value, isStacks, i = readQty(tokens, i)
                local following = tokens[i]
                local startsNext = following and not (afterX and current) and (following.kind == "link"
                    or (not hasLink and current and current.closed
                        and following.kind == "word" and not FILLER[following.value]))
                local target = (startsNext or not current) and pending or current
                setQty(target, value, isStacks)
                target.bareQty = bare and target == current
            end
        else
            if hasLink and current and t.value ~= "x" and t.value ~= "and" and not STACK[t.value] then current.gap = true end
            if selling and not hasLink and t.value == "and" then
                if current then current.closed = true end  -- "water and food" is two items
            elseif not hasLink and not FILLER[t.value] and not (selling and SELL_FILLER[t.value]) then
                if not current or current.closed then open({ words = {} }) end
                current.words[#current.words + 1] = t.value
            elseif current and current.price and not current.unit then
                -- "2g for each", "2g the stack"
                current.unit = EACH[t.value] and "each" or STACK[t.value] and "stack" or nil
            end
            i = i + 1
        end
    end

    if selling then shareEach(entries) end
    for _, e in ipairs(entries) do
        -- "WTS [Sword] 25": the number could be a price or an amount, so claim neither.
        if selling and e.bareQty and not e.price then e.qty = nil end
        e.closed, e.gap, e.bareQty, e.rush = nil, nil, nil, rush
        if selling and e.words and not e.price and #e.words > MAX_UNPRICED_WORDS then
            -- A long line without a link or a price is usually just talk.
        elseif e.words and #e.words <= MAX_WORDS then
            e.name = table.concat(e.words, " ")
            out[#out + 1] = e
        elseif e.itemID then
            out[#out + 1] = e
        end
    end
end

-- Returns a list of { name, itemID?, link?, words?, qty?, stacks?, price?, unit?, rush? }.
-- price is in copper; unit is "each", "stack" or nil when nobody said.
local function parse(text, start, stop, selling)
    local out, segment = {}, nil
    local tokens = tokenize(text)
    do
        -- "[Boots] WTS ask price": every link comes before the keyword, so move it to the front.
        local keyword, linkBefore, linkAfter, otherWords
        for i, t in ipairs(tokens) do
            if t.kind == "word" and stop[t.value] then keyword = nil break end
            if t.kind == "word" and start[t.value] then
                keyword = keyword or i
            elseif t.kind == "word" and keyword and not FILLER[t.value] and not COIN[t.value] then
                otherWords = true
            end
            if t.kind == "link" then
                if keyword then linkAfter = true else linkBefore = true end
            end
        end
        -- "[Boots] WTB boost" asks for the boost, so a buyer may add nothing but a price.
        if keyword and linkBefore and not linkAfter and (selling or not otherWords) then table.insert(tokens, 1, table.remove(tokens, keyword)) end
    end
    for _, t in ipairs(tokens) do
        if t.kind == "word" and start[t.value] then
            if segment then parseSegment(segment, out, selling) end
            segment = {}
        elseif t.kind == "word" and stop[t.value] then
            if segment then parseSegment(segment, out, selling) end
            segment = nil
        elseif segment then
            segment[#segment + 1] = t
        end
    end
    if segment then parseSegment(segment, out, selling) end
    return out
end

function Parser.Parse(text)
    return parse(text, BUY, STOP, false)
end

-- True for a public line with no "WTS" that still offers linked items.
local function impliedSale(text, lower)
    if lower:find("?", 1, true) then return false end
    local hasLink, hasPrice, forSale = false, false, false
    local tokens = tokenize(text)
    for i, t in ipairs(tokens) do
        if t.kind == "link" then hasLink = true end
        if t.kind == "num" and readPrice(tokens, i) then hasPrice = true end
        if t.kind == "word" then
            if NOT_SALE[t.value] or SELL[t.value] then return false end
            if t.value == "fs" or t.value == "sale" then forSale = true end
        end
    end
    return hasLink and (hasPrice or forSale)
end

-- The same list, for things somebody is selling. public is true for Trade,
-- say and yell, where a linked item with a price is an offer without "WTS".
function Parser.ParseSales(text, public)
    local lower = text:lower()
    -- "Anyone selling [x]?" is a question from a buyer.
    if lower:find("any%s?one%s+selling") or lower:find("anybody%s+selling") or lower:find("who%S*%s+selling")
        or lower:find("who%s+is%s+selling") then return {} end
    if public and impliedSale(text, lower) then text = "wts " .. text end
    return parse(text, SELL, SELL_STOP, true)
end

-- True for boosts, portals, enchanting and the like, which are left out on purpose.
function Parser.IsService(text)
    for _, t in ipairs(tokenize(text)) do
        if t.kind == "word" and (SERVICE[t.value] or SELL_SERVICE[t.value]) then return true end
    end
    return false
end

-- Splits an item name the same way chat text is split.
function Parser.NameWords(name)
    local words = {}
    for word in name:lower():gsub("'", ""):gmatch("[%a\128-\255]+") do
        if not FILLER[word] then words[#words + 1] = word end
    end
    return words
end

local function sameWord(a, b)
    return a == b or a == b .. "s" or a == b .. "es" or a .. "s" == b
end

-- "exact" when the request is just this item's name, "maybe" when the name
-- appears among other words, nil when it is not there.
function Parser.MatchWords(request, item)
    if #item == 0 or #item > #request then return nil end
    for start = 0, #request - #item do
        local ok = true
        for i = 1, #item do
            if not sameWord(request[start + i], item[i]) then ok = false break end
        end
        if ok then return #item == #request and "exact" or "maybe" end
    end
end
