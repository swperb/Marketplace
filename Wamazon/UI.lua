-- The poster board and the small on-screen button that opens it.
local _, ns = ...

local COLS, ROWS = 3, 2
local CARD_W, CARD_H, GAP = 180, 222, 10
local PER_PAGE = COLS * ROWS
local INK = { 0.23, 0.13, 0.05 }

local board, badge
local cards = {}
local page = 1
local onlyMatches = false  -- items you carry come first either way
local tab = "board"
local TABS = { { "board", "Sell" }, { "shop", "Shop" }, { "farm", "Farm" }, { "earnings", "Earnings" }, { "settings", "Settings" } }
local KEEP_ROWS = 10
local MINIMUMS = { 0, 5000, 10000, 50000, 100000 }
local FARM_ROWS = 14
local SHOP_ROWS = 14
local shopSearch, shopSort = "", "price"

local function paint(frame, bg, border)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end

local function label(parent, font, y, height)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("TOPLEFT", 10, y)
    fs:SetPoint("TOPRIGHT", -10, y)
    if height then fs:SetHeight(height) end
    fs:SetTextColor(INK[1], INK[2], INK[3])
    fs:SetShadowOffset(0, 0)
    return fs
end

local function makeMovable(frame, dbKey)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        WamazonDB[dbKey] = { point, relPoint, x, y }
    end)
end

local function restore(frame, dbKey, point, x, y)
    local p = WamazonDB[dbKey]
    frame:ClearAllPoints()
    if p then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        frame:SetPoint(point, UIParent, point, x, y)
    end
end

local function age(seconds)
    if seconds < 60 then return "just now" end
    if seconds < 3600 then return math.floor(seconds / 60) .. " min ago" end
    local hours = math.floor(seconds / 3600)
    if hours < 24 then return hours == 1 and "1 hour ago" or hours .. " hours ago" end
    local days = math.floor(hours / 24)
    return days == 1 and "1 day ago" or days .. " days ago"
end

-- Money colours are too pale to read on parchment.
local plainMoney = ns.PlainMoney

local function createCard(index)
    local card = CreateFrame("Frame", nil, board, "BackdropTemplate")
    card:SetSize(CARD_W, CARD_H)
    local col, row = (index - 1) % COLS, math.floor((index - 1) / COLS)
    card:SetPoint("TOPLEFT", 15 + col * (CARD_W + GAP), -94 - row * (CARD_H + GAP))
    paint(card, { 0.87, 0.77, 0.56 }, { 0.36, 0.22, 0.10 })
    card:EnableMouse(true)

    card.title = label(card, "GameFontNormalLarge", -10)
    card.title:SetText("WANTED")
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(40, 40)
    card.icon:SetPoint("TOP", 0, -32)
    card.name = label(card, "GameFontNormal", -78, 28)
    card.offer = label(card, "GameFontNormal", -108, 14)
    card.have = label(card, "GameFontNormalSmall", -126, 26)
    card.buyer = label(card, "GameFontNormalSmall", -156, 24)

    card.stamp = card:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    card.stamp:SetPoint("CENTER", card.icon, "CENTER")
    card.stamp:SetText("** PAID **")
    card.stamp:SetTextColor(0.75, 0.05, 0.05)

    card.whisper = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    card.whisper:SetSize(108, 24)
    card.whisper:SetPoint("BOTTOMLEFT", 8, 10)
    card.keep = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    card.keep:SetSize(54, 24)
    card.keep:SetPoint("BOTTOMRIGHT", -8, 10)
    card.keep:SetText("Keep")
    card.keep:SetScript("OnClick", function()
        local match = card.bounty.match
        if match then ns.Keep(match.itemID, match.name) end
    end)
    card.whisper:SetScript("OnClick", function()
        if card.mail then ns.FillMail(card.bounty) else ns.Whisper(card.bounty) end
    end)

    card.close = CreateFrame("Button", nil, card, "UIPanelCloseButton")
    card.close:SetSize(20, 20)
    card.close:SetPoint("TOPRIGHT", -3, -3)
    card.close:SetScript("OnClick", function() ns.Dismiss(card.bounty) end)

    card:SetScript("OnEnter", function(self)
        local b = self.bounty
        if b.recent then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. b.itemID)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Nobody is asking for this right now.", 1, 1, 1)
            GameTooltip:Show()
            return
        end
        local link = b.link or (b.match and b.match.link)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if link then
            GameTooltip:SetHyperlink(link)
            GameTooltip:AddLine(" ")
        else
            GameTooltip:SetText("Wamazon")
        end
        GameTooltip:AddLine(ns.ShortName(b.buyer) .. " wrote:", 1, 0.82, 0)
        GameTooltip:AddLine(b.text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return card
end

local function fillCard(card, b)
    card.bounty = b
    card:SetAlpha(1)
    card.whisper:Show()
    card.keep:Show()
    card.close:Show()
    card.title:SetText(b.rush and "WANTED - RUSH" or "WANTED")
    card.stamp:SetShown(b.paidAt ~= nil)
    card.icon:SetAlpha(b.paidAt and 0.3 or 1)
    local itemID = b.itemID or (b.match and b.match.itemID)
    card.icon:SetTexture(itemID and C_Item.GetItemIconByID(itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")

    local amount = b.qty and (b.qty .. "x ")
        or b.stacks and (b.stacks .. (b.stacks == 1 and " stack: " or " stacks: ")) or ""
    card.name:SetText(amount .. b.name)

    if b.price then
        local unit = b.unit == "each" and " each" or b.unit == "stack" and " per stack" or " offered"
        card.offer:SetText(plainMoney(b.price) .. unit .. (b.verdict == "low" and " (low)" or b.verdict == "good" and " (good)" or ""))
    else
        card.offer:SetText("No price given")
    end

    if not b.match then
        card.have:SetText("Not in your bags")
    elseif b.matchKind == "maybe" then
        card.have:SetText(("Possible match: %dx %s"):format(b.match.count, b.match.name))
    elseif b.payout and b.unit then
        card.have:SetText(("You have %d\nWorth %s"):format(b.match.count, plainMoney(b.payout)))
    else
        card.have:SetText(("You have %d"):format(b.match.count))
    end
    local progress = b.paidAt and "paid" or b.declined and "said no" or b.mailed and "COD sent" or b.replied and "replied!" or b.asked and "whispered"
    card.buyer:SetText(ns.ShortName(b.buyer) .. (progress and " - " .. progress or "") .. "\n" .. age(GetTime() - b.time))

    card.keep:SetEnabled(b.match ~= nil and not b.paidAt)
    local cooling = ns.OnCooldown(b.buyer)
    card.mail = b.asked and not b.mailed and ns.MailOpen() and ns.CanFill(b)
    if b.paidAt then
        card.whisper:SetText("Paid")
    elseif card.mail then
        card.whisper:SetText("Fill COD mail")
    elseif cooling then
        card.whisper:SetText("Whispered")
    else
        card.whisper:SetText(not b.match and "Not in bags" or b.asked and "Whisper again" or "Whisper buyer")
    end
    card.whisper:SetEnabled(not b.paidAt and (card.mail or (b.match ~= nil and not cooling)))
    card:Show()
end

-- A plain card for something that was wanted lately: nobody to whisper, so no buttons.
local function fillRecent(card, d)
    card.bounty, card.mail = d, nil
    card:SetAlpha(0.75)
    card.title:SetText("RECENTLY WANTED")
    card.stamp:Hide()
    card.icon:SetAlpha(1)
    card.icon:SetTexture(C_Item.GetItemIconByID(d.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    card.name:SetText(d.name)
    card.offer:SetText(d.each and "Last offer " .. plainMoney(d.each) .. " each" or "No price given")
    card.have:SetText(d.have > 0 and ("You have %d"):format(d.have) or "Not in your bags")
    card.buyer:SetText(("Asked for %s\n%s"):format(d.count == 1 and "once" or d.count .. " times", age(math.max(0, time() - d.last))))
    card.whisper:Hide()
    card.keep:Hide()
    card.close:Hide()
    card:Show()
end

local createSettings, createShop  -- defined further down

local function createBoard()
    board = CreateFrame("Frame", "WamazonBoardFrame", UIParent, "BackdropTemplate")
    board:Hide()
    board:SetSize(30 + COLS * CARD_W + (COLS - 1) * GAP, 134 + ROWS * CARD_H + (ROWS - 1) * GAP)
    board:SetFrameStrata("HIGH")
    board:EnableMouse(true)
    paint(board, { 0.20, 0.12, 0.06, 0.97 }, { 0.10, 0.06, 0.03 })
    makeMovable(board, "boardPos")
    restore(board, "boardPos", "CENTER", 0, 0)
    tinsert(UISpecialFrames, "WamazonBoardFrame")  -- Escape closes it

    local title = board:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("Wamazon")

    CreateFrame("Button", nil, board, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -4, -4)

    board.filter = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    board.filter:SetSize(170, 24)
    board.filter:SetPoint("TOPRIGHT", -15, -44)
    board.filter:SetScript("OnClick", function()
        onlyMatches = not onlyMatches
        page = 1
        ns.Refresh()
    end)

    board.auto = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    board.auto:SetSize(130, 24)
    board.auto:SetPoint("TOPRIGHT", -40, -12)
    board.auto:SetScript("OnClick", ns.ToggleAuto)

    board.tabs = {}
    for i, t in ipairs(TABS) do
        local button = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
        button:SetSize(74, 24)
        button:SetPoint("TOPLEFT", 15 + (i - 1) * 76, -44)
        button:SetText(t[2])
        button:SetScript("OnClick", function() ns.Show(t[1]) end)
        board.tabs[t[1]] = button
    end

    board.summary = board:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    board.summary:SetPoint("TOPLEFT", 16, -75)

    board.empty = board:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    board.empty:SetPoint("CENTER")
    board.empty:SetWidth(380)

    board.prev = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    board.prev:SetSize(80, 22)
    board.prev:SetPoint("BOTTOMLEFT", 15, 10)
    board.prev:SetText("Previous")
    board.prev:SetScript("OnClick", function() page = page - 1 ns.Refresh() end)

    board.next = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    board.next:SetSize(80, 22)
    board.next:SetPoint("BOTTOMRIGHT", -15, 10)
    board.next:SetText("Next")
    board.next:SetScript("OnClick", function() page = page + 1 ns.Refresh() end)

    board.pageText = board:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    board.pageText:SetPoint("BOTTOM", 0, 15)

    for i = 1, PER_PAGE do cards[i] = createCard(i) end

    -- Farm tab: one line of text per column, row by row.
    board.farm = {}
    for row = 0, FARM_ROWS do
        local cells = {}
        for col, spec in ipairs({ { 16, 140 }, { 160, 220 }, { 384, 100 }, { 488, 90 } }) do
            local fs = board:CreateFontString(nil, "OVERLAY", row == 0 and "GameFontNormal" or "GameFontHighlightSmall")
            fs:SetPoint("TOPLEFT", spec[1], -100 - row * 28)
            fs:SetWidth(spec[2])
            fs:SetJustifyH("LEFT")
            cells[col] = fs
        end
        board.farm[row] = cells
    end

    board.earn = {}
    for i = 1, 4 do
        local fs = board:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetSpacing(6)
        fs:SetWidth(i == 1 and 540 or 178)
        fs:SetPoint("TOPLEFT", i == 1 and 16 or 16 + (i - 2) * 188, i == 1 and -104 or -250)
        board.earn[i] = fs
    end
    board.share = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    board.share:SetSize(150, 24)
    board.share:SetPoint("TOPRIGHT", -15, -104)
    board.share:SetText("Share with guild")
    board.share:SetScript("OnClick", function() ns.Share() end)
    createSettings()
    createShop()
end

-- Shop tab --------------------------------------------------------------------

function createShop()
    local shop = { rows = {}, header = {} }
    board.shop = shop
    shop.search = CreateFrame("EditBox", nil, board, "SearchBoxTemplate")
    shop.search:SetSize(160, 24)
    shop.search:SetPoint("TOPRIGHT", -17, -44)
    shop.search:SetAutoFocus(false)
    shop.search:HookScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        if text == shopSearch then return end
        shopSearch, page = text, 1
        ns.Refresh()
    end)
    shop.sort = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    shop.sort:SetSize(140, 22)
    shop.sort:SetPoint("TOPRIGHT", -15, -71)
    shop.sort:SetScript("OnClick", function()
        shopSort = shopSort == "price" and "newest" or "price"
        page = 1
        ns.Refresh()
    end)
    for i, column in ipairs({ { 44, "Item" }, { 222, "Price" }, { 352, "Seller" } }) do
        local fs = board:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("TOPLEFT", column[1], -100)
        fs:SetText(column[2])
        shop.header[i] = fs
    end
    shop.reports = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
    shop.reports:SetSize(100, 20)
    shop.reports:SetPoint("TOPRIGHT", -37, -96)
    shop.reports:SetScript("OnClick", function() ns.ShowReports() end)
    for i = 1, SHOP_ROWS do
        local row = CreateFrame("Frame", nil, board)
        row:SetSize(560, 30)
        row:SetPoint("TOPLEFT", 15, -118 - (i - 1) * 30)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT")
        local function cell(x, width)
            local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetPoint("LEFT", x, 0)
            fs:SetSize(width, 28)
            fs:SetJustifyH("LEFT")
            return fs
        end
        row.name, row.price, row.seller = cell(29, 172), cell(207, 126), cell(337, 98)
        row.ask = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.ask:SetSize(100, 22)
        row.ask:SetPoint("RIGHT", -22, 0)
        row.ask:SetScript("OnClick", function() ns.AskSeller(row.sale) end)
        row.wrong = CreateFrame("Button", nil, row, "UIPanelCloseButton")
        row.wrong:SetSize(20, 20)
        row.wrong:SetPoint("RIGHT")
        row.wrong:SetScript("OnClick", function() GameTooltip:Hide() ns.ReportSale(row.sale) end)
        row.wrong:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Wrong listing?")
            GameTooltip:AddLine("Hides it and saves it to your reports.", 1, 1, 1)
            GameTooltip:Show()
        end)
        row.wrong:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnEnter", function(self)
            local s = self.sale
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if s.link then
                GameTooltip:SetHyperlink(s.link)
                GameTooltip:AddLine(" ")
            else
                GameTooltip:SetText(s.name)
            end
            GameTooltip:AddLine(ns.ShortName(s.seller) .. " wrote:", 1, 0.82, 0)
            GameTooltip:AddLine(s.text, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        shop.rows[i] = row
    end
end

local function salePrice(s)
    if not s.price then return "Ask for price" end
    local text = ns.Money(s.price) .. (s.unit == "each" and " each" or s.unit == "stack" and " per stack" or "")
    local verdict, auction = ns.JudgeSale(s)
    local note
    if not s.each and not s.unit and not s.stacks then
        note = "|cff999999for one or a stack?|r"
    elseif s.each and auction then
        note = (verdict == "good" and "|cff40ff40" or verdict == "high" and "|cffff6060" or "|cff999999")
            .. "Auction " .. ns.PlainMoney(auction) .. " each|r"
    elseif s.each and s.unit ~= "each" and s.each ~= s.price then
        note = "|cff999999" .. ns.PlainMoney(s.each) .. " each|r"
    end
    return text .. (note and "\n" .. note or "")
end

local function fillShopRow(row, s)
    row.sale = s
    row.icon:SetTexture(s.itemID and C_Item.GetItemIconByID(s.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.name:SetText((s.qty and s.qty .. "x " or s.stacks and s.stacks .. (s.stacks == 1 and " stack: " or " stacks: ") or "") .. s.name)
    row.price:SetText(salePrice(s))
    row.seller:SetText(ns.ShortName(s.seller) .. "\n|cff999999" .. age(GetTime() - s.time) .. "|r")
    local cooling = ns.OnCooldown(s.seller)
    row.ask:SetText(cooling and "Whispered" or s.asked and "Ask again" or "Whisper seller")
    row.ask:SetEnabled(not cooling)
    row:Show()
end

-- Returns how many pages there are.
local function showShop(shown)
    local shop = board.shop
    shop.search:SetShown(shown)
    shop.sort:SetShown(shown)
    shop.reports:SetShown(shown and ns.ReportCount() > 0)
    shop.reports:SetText(("Reports (%d)"):format(ns.ReportCount()))
    for _, fs in ipairs(shop.header) do fs:SetShown(shown) end
    if not shown then
        for _, row in ipairs(shop.rows) do row:Hide() end
        return 1
    end
    local list = ns.ShopList(shopSearch, shopSort)
    local pages = math.max(1, math.ceil(#list / SHOP_ROWS))
    page = math.max(1, math.min(page, pages))
    for i, row in ipairs(shop.rows) do
        local s = list[(page - 1) * SHOP_ROWS + i]
        if s then fillShopRow(row, s) else row:Hide() end
    end
    shop.sort:SetText(shopSort == "price" and "Cheapest first" or "Newest first")
    board.summary:SetText(shopSearch ~= "" and ("%d of %d for sale match"):format(#list, #ns.sales)
        or ("%d for sale (WTS). %d wanted (WTB) are in the Sell tab."):format(#ns.sales, #ns.List(false)))
    board.empty:SetShown(#list == 0)
    board.empty:SetText(#ns.sales > 0 and "Nobody is selling that right now."
        or "Nothing for sale heard yet. Listings go up as people sell in chat. Trade chat is busiest in a city.")
    return pages
end

local function showPager(pages)
    board.prev:SetShown(pages > 1)
    board.next:SetShown(pages > 1)
    board.prev:SetEnabled(page > 1)
    board.next:SetEnabled(page < pages)
    board.pageText:SetText(pages > 1 and ("Page %d of %d"):format(page, pages) or "")
end

-- Settings tab ----------------------------------------------------------------

function createSettings()
    local s = { toggles = {}, keep = {} }
    board.settings = s
    local function row(y, onClick)
        local button = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
        button:SetSize(230, 26)
        button:SetPoint("TOPLEFT", 16, y)
        button:SetScript("OnClick", function() onClick() ns.Refresh() end)
        s.toggles[#s.toggles + 1] = button
        return button
    end
    s.auto = row(-104, ns.ToggleAuto)
    s.popups = row(-136, function() WamazonDB.popups = not WamazonDB.popups end)
    s.sound = row(-168, function() WamazonDB.sound = not WamazonDB.sound end)
    s.minimum = row(-200, function()
        local nextIndex = 1
        for i, value in ipairs(MINIMUMS) do if value == WamazonDB.minimum then nextIndex = i % #MINIMUMS + 1 end end
        WamazonDB.minimum = MINIMUMS[nextIndex]
    end)
    s.plug = row(-232, function() WamazonDB.plug = not WamazonDB.plug end)
    s.keepTitle = board:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    s.keepTitle:SetPoint("TOPLEFT", 280, -104)
    for i = 1, KEEP_ROWS do
        local button = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
        button:SetSize(280, 24)
        button:SetPoint("TOPLEFT", 280, -100 - i * 28)
        button:SetScript("OnClick", function(self) ns.StopKeeping(self.itemID) end)
        s.keep[i] = button
    end
end

local function showSettings(shown)
    local s = board.settings
    for _, button in ipairs(s.toggles) do button:SetShown(shown) end
    local kept = {}
    for id, name in pairs(WamazonDB.keep) do kept[#kept + 1] = { id, name } end
    table.sort(kept, function(a, b) return a[2] < b[2] end)
    for i, button in ipairs(s.keep) do
        local k = shown and kept[i]
        button:SetShown(k and true or false)
        if k then
            button.itemID = k[1]
            button:SetText("Stop keeping " .. k[2])
        end
    end
    if not shown then s.keepTitle:SetText("") return end
    local function onOff(value) return value and "ON" or "OFF" end
    board.summary:SetText("Kept items are never offered to anyone. Use the Keep button on a poster to add one.")
    s.auto:SetText("Automatic whispers and trades: " .. onOff(WamazonDB.auto))
    s.popups:SetText("Pop-up posters: " .. onOff(WamazonDB.popups))
    s.plug:SetText("Mention Wamazon to buyers: " .. onOff(WamazonDB.plug))
    s.sound:SetText("Coin sound: " .. onOff(WamazonDB.sound))
    s.minimum:SetText("Ignore offers under: " .. (WamazonDB.minimum > 0 and plainMoney(WamazonDB.minimum) or "no limit"))
    s.keepTitle:SetText(#kept == 0 and "Items you keep: none"
        or #kept > KEEP_ROWS and ("Items you keep (first %d of %d)"):format(KEEP_ROWS, #kept) or "Items you keep")
end

local function showFarm(shown)
    local list = shown and ns.FarmList() or {}
    local header = { "Item", "Where", "Each", "Est. per hour" }
    for row = 0, FARM_ROWS do
        local f = list[row]
        local text = row == 0 and shown and header or f and {
            f.name .. (f.buyers > 0 and (" |cffffd700(" .. f.buyers .. " buying)|r") or ""),
            f.where, ns.Money(f.each) .. "\n|cff999999" .. f.source .. "|r", ns.Money(f.perHour),
        } or {}
        for col = 1, 4 do board.farm[row][col]:SetText(text[col] or "") end
    end
    if shown then
        board.summary:SetText("Best farms for your level and skills. Per-hour figures are rough guesses based on Classic.")
    end
end

local function showEarnings(shown)
    if not shown then
        for i = 1, 4 do board.earn[i]:SetText("") end
        return
    end
    local r = ns.EarningsReport()
    board.summary:SetText("Your sales through Wamazon, by trade and COD mail.")
    board.earn[1]:SetText(("|cffffd700%s|r\nEarned: %s in %d sales\nToday: %s\n%s"):format(
        r.rank, ns.Money(r.total), r.sales, ns.Money(r.today),
        r.nextRank and (ns.Money(r.need) .. " to go until " .. r.nextRank) or "Top rank reached!"))
    for i, column in ipairs({ { "Best days", r.days }, { "Best customers", r.buyers }, { "Best sellers", r.items } }) do
        local lines = { "|cffffd700" .. column[1] .. "|r" }
        for n, entry in ipairs(column[2]) do lines[#lines + 1] = n .. ". " .. entry[1] .. "  " .. ns.Money(entry[2]) end
        if #lines == 1 then lines[2] = "Nothing yet" end
        board.earn[i + 1]:SetText(table.concat(lines, "\n"))
    end
end

function ns.Refresh()
    local matches = ns.List(true)
    local open = 0
    for _, b in ipairs(matches) do if not b.paidAt then open = open + 1 end end
    if badge then badge.count:SetText(open > 0 and open or "") end
    if not board or not board:IsShown() then return end

    board.auto:SetText(WamazonDB.auto and "Automatic: ON" or "Automatic: OFF")
    for name, button in pairs(board.tabs) do button:SetEnabled(name ~= tab) end
    showFarm(tab == "farm")
    showEarnings(tab == "earnings")
    showSettings(tab == "settings")
    local shopPages = showShop(tab == "shop")
    board.share:SetShown(tab == "earnings")
    board.filter:SetShown(tab == "board")
    if tab ~= "board" then
        for i = 1, PER_PAGE do cards[i]:Hide() end
        if tab ~= "shop" then board.empty:Hide() end
        showPager(shopPages)
        return
    end

    local all = ns.List(false)
    local list = onlyMatches and matches or all
    local wantedNow, carried = #all, #matches  -- counted before recent demand joins the list
    local recent = ns.RecentDemand(onlyMatches)
    for _, d in ipairs(recent) do list[#list + 1] = d end
    local pages = math.max(1, math.ceil(#list / PER_PAGE))
    page = math.max(1, math.min(page, pages))

    for i = 1, PER_PAGE do
        local b = list[(page - 1) * PER_PAGE + i]
        if b and b.recent then fillRecent(cards[i], b) elseif b then fillCard(cards[i], b) else cards[i]:Hide() end
    end

    board.summary:SetText(("%d wanted now (WTB), %d in your bags. %d more wanted in the last 7 days."):format(wantedNow, carried, #recent))
    board.filter:SetText(onlyMatches and "Show all requests" or "Show my matches")
    board.empty:SetShown(#list == 0)
    board.empty:SetText(wantedNow > 0 and "Nobody wants what you are carrying right now. Show all requests to see what is in demand."
        or "No buyers heard yet. Posters go up as people ask in chat (WTB). Things for sale (WTS) are in the Shop tab.")
    showPager(pages)
end

function ns.Show(name)
    if name and name ~= tab then tab, page = name, 1 end
    if not board then createBoard() end
    board:Show()
    ns.Refresh()
end

function ns.Toggle()
    if board and board:IsShown() then board:Hide() else ns.Show() end
end

function ns.CreateButton()
    badge = CreateFrame("Button", "WamazonOpenButton", UIParent, "BackdropTemplate")
    badge:SetSize(36, 36)
    paint(badge, { 0.87, 0.77, 0.56 }, { 0.36, 0.22, 0.10 })
    makeMovable(badge, "buttonPos")
    restore(badge, "buttonPos", "RIGHT", -220, 120)

    local icon = badge:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    badge.count = badge:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
    badge.count:SetPoint("BOTTOMRIGHT", -2, 2)

    badge:SetScript("OnClick", function() ns.Toggle() end)
    badge:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Wamazon")
        GameTooltip:AddLine("Click to open Wamazon. Drag to move.", 1, 1, 1)
        GameTooltip:Show()
    end)
    badge:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Pop-up poster ---------------------------------------------------------------

local popup

local function popupButton(text, x, onClick)
    local button = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
    button:SetSize(90, 24)
    button:SetPoint("BOTTOMLEFT", x, 10)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function createPopup()
    popup = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    popup:Hide()
    popup:SetSize(304, 112)
    popup:SetFrameStrata("HIGH")
    popup:EnableMouse(true)
    paint(popup, { 0.87, 0.77, 0.56 }, { 0.36, 0.22, 0.10 })
    makeMovable(popup, "popupPos")
    restore(popup, "popupPos", "TOP", 0, -140)
    popup.icon = popup:CreateTexture(nil, "ARTWORK")
    popup.icon:SetSize(44, 44)
    popup.icon:SetPoint("TOPLEFT", 12, -14)
    popup.text = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    popup.text:SetPoint("TOPLEFT", 66, -12)
    popup.text:SetSize(226, 56)
    popup.text:SetJustifyH("LEFT")
    popup.text:SetTextColor(INK[1], INK[2], INK[3])
    popup.text:SetShadowOffset(0, 0)
    popup.left = popupButton("Whisper", 10, function() popup:Hide() popup.onLeft() end)
    popup.middle = popupButton("See all", 107, function() popup:Hide() ns.Show("board") end)
    popup.right = popupButton("Close", 204, function() popup:Hide() popup.onRight() end)
end

local function present(icon, text, left, right, onLeft, onRight, showBoard)
    if not popup then createPopup() end
    popup.icon:SetTexture(icon)
    popup.text:SetText(text)
    popup.left:SetText(left)
    popup.right:SetText(right)
    popup.onLeft, popup.onRight = onLeft, onRight
    popup.middle:SetShown(showBoard)
    popup.token = (popup.token or 0) + 1
    popup:Show()
    return popup.token
end

function ns.ShowPopup(b, count)
    if popup and popup:IsShown() and popup.asking then return end  -- never cover the first-run question
    local text = ("%sWANTED: %s\n%s%s"):format(b.rush and "RUSH! " or "", b.match.name, ns.ShortName(b.buyer),
        b.price and " offers " .. plainMoney(b.price) .. (b.unit == "each" and " each" or b.unit == "stack" and " per stack" or "") or " is buying")
    if count > 1 then text = text .. ("\nand %d more for your bags"):format(count - 1) end
    local token = present(C_Item.GetItemIconByID(b.match.itemID), text, "Whisper", "Close",
        function() ns.Whisper(ns.bounties[b.key] or b) end, function() end, true)
    C_Timer.After(12, function() if popup.token == token then popup:Hide() end end)
end

-- Asked once, the first time the add-on runs: nothing is sent without a yes.
function ns.AskAuto()
    present("Interface\\Icons\\INV_Misc_Coin_01",
        "Whisper buyers for you automatically? Messages go out under your name and mention Wamazon.",
        "Yes, do it", "No thanks",
        function() popup.asking = nil WamazonDB.auto = true ns.Say("Automatic mode is on.") ns.Refresh() end,
        function() popup.asking = nil WamazonDB.auto = false ns.Say("Automatic mode is off. Turn it on with /wamazon auto.") ns.Refresh() end,
        false)
    popup.asking = true
end

-- Report window -----------------------------------------------------------------

local reports

-- Shows text that can be selected and copied but not changed.
local function copyBox(box, text)
    box.copy = text
    box:SetText(text)
    box:SetCursorPosition(0)
end

local function setUpCopyBox(box)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    box:SetScript("OnEscapePressed", function() reports:Hide() end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnTextChanged", function(self, byUser)
        if byUser then self:SetText(self.copy) self:HighlightText() end
    end)
end

local function createReports()
    reports = CreateFrame("Frame", "WamazonReportFrame", UIParent, "BackdropTemplate")
    reports:Hide()
    reports:SetSize(500, 400)
    reports:SetPoint("CENTER")
    reports:SetFrameStrata("DIALOG")
    reports:EnableMouse(true)
    paint(reports, { 0.20, 0.12, 0.06, 1 }, { 0.10, 0.06, 0.03 })
    tinsert(UISpecialFrames, "WamazonReportFrame")
    CreateFrame("Button", nil, reports, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -4, -4)
    local function line(font, y, text)
        local fs = reports:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("TOPLEFT", 16, y)
        fs:SetText(text)
    end
    line("GameFontNormalLarge", -14, "Send a report")
    line("GameFontHighlightSmall", -40, "Press Ctrl+C, paste it into your browser and submit. Needs a GitHub account.")
    line("GameFontHighlightSmall", -84, "What it says. Seller names are only included if they are in the message itself.")

    reports.url = CreateFrame("EditBox", nil, reports, "InputBoxTemplate")
    reports.url:SetSize(440, 20)
    reports.url:SetPoint("TOPLEFT", 22, -56)
    setUpCopyBox(reports.url)

    local scroll = CreateFrame("ScrollFrame", nil, reports, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -104)
    scroll:SetPoint("BOTTOMRIGHT", -36, 44)
    reports.text = CreateFrame("EditBox", nil, scroll)
    reports.text:SetMultiLine(true)
    reports.text:SetSize(440, 250)
    setUpCopyBox(reports.text)
    scroll:SetScrollChild(reports.text)

    local clear = CreateFrame("Button", nil, reports, "UIPanelButtonTemplate")
    clear:SetSize(130, 24)
    clear:SetPoint("BOTTOMLEFT", 16, 12)
    clear:SetText("Sent, clear it")
    clear:SetScript("OnClick", function()
        ns.ClearReport(reports.wrong, reports.missed)
        reports:Hide()
        ns.Refresh()
    end)
end

function ns.ShowReports()
    if ns.ReportCount() == 0 then return ns.Say("No reports yet. Click the X beside a wrong listing in the Shop tab. Missed sale messages are added by themselves.") end
    if not reports then createReports() end
    local link, text
    link, text, reports.wrong, reports.missed = ns.BuildReport()
    copyBox(reports.url, link)
    copyBox(reports.text, text)
    reports:Show()
    reports.url:SetFocus()  -- selected and ready for Ctrl+C
    reports.url:HighlightText()
end
