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
WamazonDB=nil MarketplaceDB={boardPos={"CENTER","CENTER",0,0},earned={total=5000,sales=1,days={},buyers={Old=5000},items={}}}
vendor[2450]=100 auction[2450]=20000
bag={stack(2450,20,"Briarthorn"),stack(2450,20,"Briarthorn"),stack(2447,5,"Peacebloom")}
fire("ADDON_LOADED","Wamazon") fire("PLAYER_ENTERING_WORLD") ns.Show()
now=100
local function press(text) for i=#frames,1,-1 do local f=frames[i] if f.text==text and f.shown and f.scripts.OnClick then f.scripts.OnClick(f) return true end end return false end
eq("old earnings kept",WamazonDB.earned.total,5000) eq("old sales kept",WamazonDB.earned.sales,1)
-- first run: nothing automatic until the player says yes
eq("undecided",WamazonDB.auto,nil)
chat("WTB 20x "..A.." 2g each","Bob") ns.AutoTick() eq("silent before yes",#sent,0)
runTimers() eq("question stays up",press("Yes, do it"),true) eq("yes",WamazonDB.auto,true)
ns.AutoTick() eq("sends after yes",#sent,1)
-- plug: once per buyer, automatic only, within the chat limit, can be turned off
eq("plug",sent[1][1]:find("Sent with Wamazon, free on CurseForge",1,true)~=nil,true) LOG("auto: "..sent[1][1])
now=130 local bob=find("Bob") ns.Whisper(bob,true) eq("plug once",sent[2][1]:find("Wamazon",1,true),nil)
bag[4]=stack(77,20,("Very Long Item Name "):rep(5)) fire("BAG_UPDATE_DELAYED")
chat("WTB 20x "..L(77,("Very Long Item Name "):rep(5)).." 2g50s each","Len") ns.Whisper(find("Len"),true) eq("fits",#sent[3][1]<=255,true) eq("short plug",sent[3][1]:find("(Sent with Wamazon)",1,true)~=nil,true)
chat("WTB 5x "..B.." 5g each","Man") ns.Whisper(find("Man")) eq("click has no plug",sent[4][1]:find("Wamazon",1,true),nil)
ns.Show("settings") eq("plug switch",press("Mention Wamazon to buyers: ON"),true)
chat("WTB 5x "..B.." 5g each","Off") ns.Whisper(find("Off"),true) eq("plug off",sent[5][1]:find("Wamazon",1,true),nil)
for _,w in ipairs{"Bob","Len","Man","Off"} do ns.bounties[find(w).key]=nil end bag[4]=nil fire("BAG_UPDATE_DELAYED") sent={sent[1]}
chat("WTB 20x "..A.." 2g each","Bob") ns.Whisper(bob) sent={sent[1]} now=100
-- keep list
chat("WTB 10x "..A.." 3g each","Cat") eq("matched",find("Cat").match~=nil,true)
ns.Keep(2450,"Briarthorn") eq("kept",find("Cat").match,nil) now=200 ns.AutoTick() eq("kept not offered",#sent,1)
chat("WTB briarthorn","Dot") eq("kept by name",find("Dot").match,nil)
partner="Bob" fire("TRADE_SHOW") drain() eq("kept stays out of trade",next(tradeItems),nil) fire("TRADE_CLOSED")
ns.Show("settings") eq("listed",press("Stop keeping Briarthorn"),true) eq("back",find("Cat").match~=nil,true)
-- minimum offer
runTimers() eq("min button",press("Ignore offers under: no limit"),true) eq("min",WamazonDB.minimum,5000)
vendor[2447]=1 chat("WTB 5x "..B.." 5s each","Tim") eq("too small",ns.TooSmall(find("Tim")),true) eq("no alert",find("Tim").alerted,nil)
now=300 chat("WTB 5x "..B.." 5s each","Tim") for _,w in ipairs{"Cat","Dot","Bob"} do find(w).hidden=true end ns.AutoTick() eq("no whisper",#sent,1)
-- popup poster
chat("WTB 5x "..B.." 5g each asap","Uma") runTimers() eq("popup whisper",press("Whisper"),true) eq("popup sent",sent[#sent][3],"Uma")
-- refusals
fire("CHAT_MSG_WHISPER","No problem, come to the bank","Uma","","","","",0,0,"",0,2,"x") eq("not a refusal",find("Uma").declined,nil) eq("reply",find("Uma").replied,true)
fire("CHAT_MSG_WHISPER","No, thanks!","Uma","","","","",0,0,"",0,2,"x") eq("refusal",find("Uma").declined,true)
partner="Uma" fire("TRADE_SHOW") drain() eq("declined not filled",next(tradeItems),nil)
-- share only on click, not repeatedly
local n=#sent ns.Show("earnings") eq("no share yet",#sent,n) press("Share with guild") press("Share with guild") eq("shared once",#sent,n+1) eq("guild",sent[#sent][2],"GUILD") LOG("share: "..sent[#sent][1])
-- recent demand follows the live buyers, without buttons, and leaves after 7 days
do local function shown() local r={} for _,f in ipairs(frames) do if f.bounty and f.shown then r[#r+1]=f end end return r end
  now=5000 ns.bounties={} WamazonDB.demand={[2450]={name="Briarthorn",count=3,last=time()-7200,each=20000},[9]={name="Old",count=1,last=time()-8*86400},[2447]={name="Peacebloom",count=1,last=time()-60},[77]={name="Far",count=1,last=time()-90000}}
  bag={stack(2450,5,"Briarthorn")} fire("BAG_UPDATE_DELAYED") ns.Show("sell") ns.Show("board") local c=shown()
  eq("three recent",#c,3) eq("carried first",c[1].name.text,"Briarthorn") eq("offer",c[1].offer.text,"Last offer 2g each") eq("asked",c[1].buyer.text,"Asked for 3 times\n2 hours ago") eq("no price",c[2].offer.text,"No price given") eq("a day",c[3].buyer.text,"Asked for once\n1 day ago")
  eq("no button",c[1].whisper.shown,false) for _,f in ipairs(c) do f.scripts.OnEnter(f) end
  chat("WTB 5x "..A.." 2g each","Liv") c=shown() eq("live first",c[1].bounty.buyer,"Liv") eq("button back",c[1].whisper.shown,true) eq("not listed twice",#c,3)
  local size=C_Item.GetItemMaxStackSizeByID C_Item.GetItemMaxStackSizeByID=function(id) return id==14 and 1 or id~=15 and 20 or nil end
  chat("WTB "..L(14,"Harnessing Shadows").." 70g","Sit") eq("single item offer kept",WamazonDB.demand[14].each,700000) chat("WTB "..L(15,"Unloaded").." 70g","Sit") eq("unknown stays unknown",WamazonDB.demand[15].each,nil)
  chat("WTB "..B.." 2g","Sit") eq("stackable stays unclear",WamazonDB.demand[2447].each,nil) C_Item.GetItemMaxStackSizeByID=size
  local n=#sent for i=1,5 do now=now+300 tick() end for i=n+1,#sent do eq("only live buyers whispered",sent[i][3]=="Liv" or sent[i][3]=="Sit",true) end end
SlashCmdList.WAMAZON("sell") eq("sell tab",press("Shop")~=false,true) eq("sell command",press("Sell")~=false,true)
LOG(pass.." passed, "..fail.." failed")
FAILED=fail
