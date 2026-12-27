local ns = {}
now, out, sent, timers, events = 0, {}, {}, {}, nil
function print(s) out[#out+1]=s end
local function widget()
  local w={shown=true,scripts={}}
  return setmetatable(w,{__index=function(t,k)
    if k=="SetScript" then return function(s,e,f) s.scripts[e]=f end end
    if k=="SetText" then return function(s,x) s.text=x end end
    if k=="SetEnabled" then return function(s,x) assert(type(x)=="boolean") s.enabled=x end end
    if k=="Show" then return function(s) s.shown=true end end
    if k=="Hide" then return function(s) s.shown=false end end
    if k=="SetShown" then return function(s,x) s.shown=x end end
    if k=="IsShown" then return function(s) return s.shown end end
    if k=="CreateFontString" or k=="CreateTexture" then return function() return widget() end end
    if k=="GetPoint" then return function() return "CENTER",nil,"CENTER",0,0 end end
    if type(k)=="string" and k:match("^%u") then return function() end end
  end})
end
frames={}
function CreateFrame() local w=widget() frames[#frames+1]=w return w end
UIParent=widget() GameTooltip=widget() UISpecialFrames={} tinsert=table.insert SlashCmdList={}
function GetTime() return now end
function IsInGuild() return true end
function PlaySound() end
function UnitGUID() return "me" end
inInstance=false
function IsInInstance() return inInstance end
function Ambiguate(n) return n:match("^[^-]+") end
secret={} function issecretvalue(v) return v==secret end
C_Timer={After=function(d,f) timers[#timers+1]=f end,NewTicker=function(_,f) tick=f end}
function runTimers() local t=timers timers={} for _,f in ipairs(t) do f() end end
bag={}
C_Container={GetContainerNumSlots=function(b) return b==0 and 16 or 0 end,GetContainerItemInfo=function(b,s) return bag[s] end}
ERR_TRADE_COMPLETE="Trade complete." Enum={TooltipDataType={Item=0}} TooltipDataProcessor={AddTooltipPostCall=function(_,f) tipHook=f end} hooks={} function hooksecurefunc(n,f) hooks[n]=f end
vendor,auction,level,profs={}, {},60,{}
function time() return 1000000+now end function date() return "2026-12-27" end
C_AddOns={GetAddOnMetadata=function() return "test" end}
function GetRealmName() return realm or "R" end
function UnitLevel() return level end function GetProfessions() return 1,2,nil,nil,nil end function GetProfessionInfo(i) return "P","",profs[i] and profs[i][2] or 0,300,0,0,profs[i] and profs[i][1] or 0 end
Auctionator={API={v1={GetAuctionPriceByItemID=function(_,id) return auction[id] end}}}
C_Item={GetItemInfo=function(id) if vendor[id] then return "n","l",1,1,1,"","",20,"",1,vendor[id] end end,GetItemMaxStackSizeByID=function() return 20 end,GetItemIconByID=function() return 1 end}
C_ChatInfo={SendChatMessage=function(t,c,l,p) assert(#t<=255) sent[#sent+1]={t,c,p} end}
for _,f in ipairs({"Parser","Core","Ledger","Shop","Auto","UI"}) do assert(load(SRC[f],f))("Wamazon",ns) end
local core=frames[1]
local function fire(...) core.scripts.OnEvent(core,...) end
local pass,fail=0,0
local function eq(what,a,b) if a==b then pass=pass+1 else fail=fail+1 LOG("FAIL "..what..": got "..tostring(a).." want "..tostring(b)) end end
function L(id,n) return "|cffffffff|Hitem:"..id.."::::::::60|h["..n.."]|h|r" end
local function LQ(id,n) return "|cnIQ2:|Hitem:"..id.."::::|h["..n.."]|h|r" end
local function sum(t) local r={} for _,e in ipairs(ns.Parser.Parse(t)) do
  r[#r+1]=table.concat({e.name,tostring(e.qty or e.stacks and e.stacks.."st" or "-"),tostring(e.price or "-"),e.unit or "-"},"/") end return table.concat(r,"; ") end
local A,B=L(2450,"Briarthorn"),L(2447,"Peacebloom")
afk,combat=false,false function UnitIsAFK() return afk end function InCombatLockdown() return combat end
-- a small inventory with cursor, trade window and letter
NUM_BAG_SLOTS=4 cursor=nil tradeItems={} letter={} money=0 partner="Bob"
local function stack(id,n,name,bound) return {itemID=id,itemName=name,hyperlink=L(id,name),stackCount=n,isBound=bound or false,isLocked=false} end
function CursorHasItem() return cursor~=nil end function ClearCursor() if cursor and cursor.slot then bag[cursor.slot].isLocked=false end cursor=nil end
C_Container.PickupContainerItem=function(b,s)
  if cursor then assert(not bag[s],"dropped on a full slot") bag[s]=cursor.new cursor=nil
  else assert(not bag[s].isLocked) bag[s].isLocked=true cursor={slot=s,item=bag[s]} end end
C_Container.SplitContainerItem=function(b,s,n) assert(n<bag[s].stackCount) bag[s].stackCount=bag[s].stackCount-n cursor={new=stack(bag[s].itemID,n,bag[s].itemName)} end
function GetTradePlayerItemInfo(i) local t=tradeItems[i] if t then return "n",1,t.stackCount,1,nil,nil,false,t.itemID end end
function ClickTradeButton(i) assert(cursor and not tradeItems[i]) tradeItems[i]=cursor.item cursor=nil end
function GetTargetTradeMoney() return money end function UnitName() return partner end
MailFrame=widget() MailFrame.shown=false
function HasSendMailItem(i) return letter[i]~=nil end function ClickSendMailItemButton() letter[#letter+1]=cursor.item cursor=nil end
local mailtab function MailFrameTab_OnClick(_,n) mailtab=n end function SendMailFrame_Reset() end
SendMailNameEditBox=widget() SendMailSubjectEditBox=widget() SendMailMoney={}
local cod=false function SendMailRadioButton_OnClick(i) cod=(i==2) end SendMailCODButton={GetChecked=function() return cod end}
moneyWorks=true function MoneyInputFrame_SetCopper(f,c) if moneyWorks then f.c=c end end function MoneyInputFrame_GetCopper(f) return f.c or 0 end
local function drain() for i=1,80 do if #timers==0 then return end runTimers() end error("timers never stop") end
local function total(t) local n=0 for _,x in pairs(t) do n=n+x.stackCount end return n end
local function chat(t,who) fire("CHAT_MSG_CHANNEL",t,who,"","2. Trade","","",2,2,"Trade",0,1,"x") end
local function said(p) for _,o in ipairs(out) do if o:find(p,1,true) then return true end end return false end
local function find(who) for _,b in pairs(ns.bounties) do if b.buyer==who then return b end end end
WamazonDB={boardPos={"CENTER","CENTER",0,0},popups=false,auto=true}
vendor[2450]=100 auction[2450]=20000
bag={stack(2450,20,"Briarthorn"),stack(2450,20,"Briarthorn"),stack(2447,5,"Peacebloom")}
fire("ADDON_LOADED","Wamazon") fire("PLAYER_ENTERING_WORLD") ns.Show()
eq("auto on",WamazonDB.auto,true) eq("announced",said("Automatic mode is on"),true)
now=100
-- low offers are never auto-whispered
chat("WTB 20x "..A.." 50s each","Low") eq("low",find("Low").verdict,"low") ns.AutoTick() eq("low not whispered",#sent,0)
chat("WTB 100x "..A.." 5g total","Big") ns.AutoTick() eq("cannot fill",#sent,0)
chat("WTB nice old briarthorn 9g each","May") ns.AutoTick() eq("maybe not whispered",#sent,0)
chat("WTB 25x "..A.." 2g each asap","Bob")
eq("rush",find("Bob").rush,true) eq("good",find("Bob").verdict,"good") eq("rush first",ns.List(true)[1].buyer,"Bob")
afk=true ns.AutoTick() afk=false combat=true ns.AutoTick() combat=false inInstance=true ns.AutoTick() inInstance=false eq("paused",#sent,0)
ns.AutoTick() eq("auto sent",#sent,1) eq("to",sent[1][3],"Bob") LOG("auto whisper: "..sent[1][1])
now=101 ns.AutoTick() now=200 chat("WTB 25x "..A.." 2g each asap","Bob") ns.AutoTick() eq("no repeat",#sent,1) eq("status kept",find("Bob").asked,true)
chat("WTB "..B,"Pat") now=220 ns.AutoTick() eq("priceless ask",sent[2][1]:find("What are you paying?",1,true)~=nil,true)
fire("CHAT_MSG_WHISPER","yes please","Bob","","","","",0,0,"",0,2,"x") eq("reply",find("Bob").replied,true)
-- strangers get nothing
partner="Eve" fire("TRADE_SHOW") drain() eq("stranger",next(tradeItems),nil) fire("TRADE_CLOSED")
-- trade: 25 = one stack of 20 plus a split of 5
partner="Bob" fire("TRADE_SHOW") drain() eq("trade amount",total(tradeItems),25) eq("expects",said("should pay |cffffd70050g|r"),true)
money=10000 fire("TRADE_ACCEPT_UPDATE",0,1) eq("underpaid warning",said("Careful"),true)
money=500000 fire("TRADE_ACCEPT_UPDATE",1,0) fire("TRADE_ACCEPT_UPDATE",0,1)
chat("WTB 25x "..A.." 2g each","Bob")  -- repeats mid-trade
fire("TRADE_CLOSED") fire("UI_INFO_MESSAGE",1,"Trade complete.")
eq("paid",find("Bob").paidAt~=nil,true) eq("earned",WamazonDB.earned.total,500000) eq("rank",(ns.Rank(500000)),"Street Peddler") eq("rank up",said("Rank up"),true)
fire("UI_INFO_MESSAGE",1,"Trade complete.") eq("no double",WamazonDB.earned.total,500000)
bag={stack(2450,15,"Briarthorn"),stack(2447,5,"Peacebloom")} fire("BAG_UPDATE_DELAYED")
-- cancelled trade earns nothing; unclear price fills nothing
tradeItems={} chat("WTB "..A.." 3g","Una") ns.Whisper(find("Una")) partner="Una" fire("TRADE_SHOW") drain() eq("unclear price",next(tradeItems),nil)
money=30000 fire("TRADE_ACCEPT_UPDATE",0,1) fire("TRADE_CLOSED") eq("cancel",WamazonDB.earned.total,500000)
-- closing the trade while items are going in
chat("WTB 15x "..A.." 2g each","Kim") ns.Whisper(find("Kim")) partner="Kim" fire("TRADE_SHOW") fire("TRADE_CLOSED") drain() ClearCursor() tradeItems={} for _,s in pairs(bag) do s.isLocked=false end
-- COD
ns.FillMail(find("Kim")) eq("needs mailbox",#letter,0) MailFrame.shown=true fire("MAIL_SHOW") drain()
moneyWorks=false ns.FillMail(find("Kim")) drain() eq("no free mail",SendMailNameEditBox.text,"") letter={} for _,s in pairs(bag) do s.isLocked=false end moneyWorks=true
ns.FillMail(find("Kim")) drain() eq("letter",total(letter),15) eq("cod",SendMailMoney.c,300000) eq("tab",mailtab,2) eq("name",SendMailNameEditBox.text,"Kim")
fire("MAIL_SEND_SUCCESS") eq("cod kept",#WamazonDB.cod,1)
function GetInboxHeaderInfo() return 1,1,"Kim","COD Payment",hdr end
hdr=5 hooks.TakeInboxMoney(1) eq("other money ignored",#WamazonDB.cod,1) hdr=300000 hooks.TakeInboxMoney(1) hooks.AutoLootMailItem(1)
eq("cod paid",WamazonDB.earned.total,800000) eq("cod done",#WamazonDB.cod,0)
-- vendor saver, tooltip, tabs
bag={stack(2450,15,"Briarthorn")} fire("BAG_UPDATE_DELAYED") chat("WTB "..A.." 2g each","Vic") out={} fire("MERCHANT_SHOW") eq("vendor saver",said("Do not vendor"),true)
tipHook(GameTooltip,{id=2450}) tipHook(GameTooltip,{id=secret}) tipHook(GameTooltip,{}) eq("demand",WamazonDB.demand[2450].count>=5,true)
profs={{182,300},{186,130}} local f=ns.FarmList() eq("farm top",f[1].name,"Briarthorn") eq("farm source",f[1].source,"auction")
for _,x in ipairs(f) do assert(x.name~="Mithril Ore" and x.name~="Light Leather",x.name) end
level,profs=8,{} f=ns.FarmList() eq("low level",#f,1)
for _,c in ipairs{"farm","earnings","settings","auto","","","clear","test"} do SlashCmdList.WAMAZON(c) end eq("auto off",WamazonDB.auto,false)
now=5000 local n=#sent chat("WTB 5x "..A.." 9g each","Zed") ns.AutoTick() eq("off means off",#sent,n)
LOG(pass.." passed, "..fail.." failed")
FAILED=fail
