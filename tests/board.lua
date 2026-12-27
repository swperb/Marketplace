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
WamazonDB={auto=true,popups=false}
local core=frames[1]
local function fire(...) core.scripts.OnEvent(core,...) end
local pass,fail=0,0
local function eq(what,a,b) if a==b then pass=pass+1 else fail=fail+1 LOG("FAIL "..what..": got "..tostring(a).." want "..tostring(b)) end end
function L(id,n) return "|cffffffff|Hitem:"..id.."::::::::60|h["..n.."]|h|r" end
local function LQ(id,n) return "|cnIQ2:|Hitem:"..id.."::::|h["..n.."]|h|r" end
local function sum(t) local r={} for _,e in ipairs(ns.Parser.Parse(t)) do
  r[#r+1]=table.concat({e.name,tostring(e.qty or e.stacks and e.stacks.."st" or "-"),tostring(e.price or "-"),e.unit or "-"},"/") end return table.concat(r,"; ") end
function UnitIsAFK() return false end function InCombatLockdown() return false end
local A,B=L(2450,"Briarthorn"),L(2447,"Peacebloom")
for _,c in ipairs{
 {"WTB 20 briarthorn 2g","briarthorn/20/20000/-"},
 {"WTB 20x "..A.." 2g each","Briarthorn/20/20000/each"},
 {"wtb "..A.." x20 2g50s ea pst","Briarthorn/20/25000/each"},
 {"WTB "..LQ(2450,"Briarthorn").."x5 1.5g/stack","Briarthorn/5/15000/stack"},
 {"WTB 2 stacks of "..A.." 3g per stack","Briarthorn/2st/30000/stack"},
 {"WTB 20 "..A.." 2g, 10 "..B.." 50s","Briarthorn/20/20000/-; Peacebloom/10/5000/-"},
 {"WTB "..A.." x20, "..B.." x10","Briarthorn/20/-/-; Peacebloom/10/-/-"},
 {"WTB "..A.." x20 "..B.." x10","Briarthorn/20/-/-; Peacebloom/10/-/-"},
 {"WTB "..A.." 1g50 ea","Briarthorn/-/15000/each"},{"B> "..A.." 2g","Briarthorn/-/20000/-"},{"WTB x5 "..A.." 2g","Briarthorn/5/20000/-"},{A.." 2g each",""},
 {"WTB"..L(13,"Belt of the Archmage").." 400G","Belt of the Archmage/-/4000000/-"},{"WTB "..L(14,"Harnessing Shadows").." 70g","Harnessing Shadows/-/700000/-"},{"wtb port from uc -> ogr",""},{"WTB port from UC to ORG",""},
 {A.." WTB","Briarthorn/-/-/-"},{A.." WTB 5g pst","Briarthorn/-/50000/-"},{A.." WTB boost 5g",""},{"WTB/WTT "..A,"Briarthorn/-/-/-"},{"WTB or WTT "..A,"Briarthorn/-/-/-"},
 {"LF "..A.." pst","Briarthorn/-/-/-"},{"looking for "..A.." 5g","Briarthorn/-/50000/-"},{"ISO "..A,"Briarthorn/-/-/-"},{"Anyone selling "..A.."?","Briarthorn/-/-/-"},
 {"LF crafter "..A,""},{"LF "..A.." crafter",""},{"LF1M tank",""},{"LF tank for "..A,""},{"WTS "..A.." LF "..B,"Peacebloom/-/-/-"},{"WTS "..A.." 2g","" },
 {"WTS "..A.." 2g WTB "..B.." 1g","Peacebloom/-/10000/-"},
 {"WTB "..B.." 1g WTS "..A.." 2g","Peacebloom/-/10000/-"},
 {"want to buy 20 copper ore 50 silver","copper ore/20/5000/-"},
 {"WTB 5 gromsblood","gromsblood/5/-/-"},
 {"WTB linen cloth, wool cloth 10s each","linen cloth/-/-/-; wool cloth/-/1000/each"},
 {"WTB 20 linen cloth, 40 wool cloth","linen cloth/20/-/-; wool cloth/40/-/-"},
 {"WTB port to Darnassus 1g",""},{"LFM tank ZF",""},{"hello all",""},{"WTB",""},{"WTB 20",""},
 {"wtb "..L(1,"Epic Sword").." paying 1k","Epic Sword/-/10000000/-"},
 {"wtb "..L(1,"Epic Sword").." 1,200g","Epic Sword/-/12000000/-"},
 {"wtb arcane crystals 30g each","arcane crystals/-/300000/each"},
 {"{star} WTB "..A.." {star} 5 gold","Briarthorn/-/50000/-"},
 {"WTB "..A.." 1g for each","Briarthorn/-/10000/each"},
 {"WTB "..L(2,"Selling Blade"),"Selling Blade/-/-/-"},
 {"wtb "..A.." 2g, "..B.." 1g","Briarthorn/-/20000/-; Peacebloom/-/10000/-"},
} do eq(c[1]:gsub("|","!"),sum(c[1]),c[2]) end

bag={{itemID=2450,itemName="Briarthorn",hyperlink=A,stackCount=20},{itemID=2450,itemName="Briarthorn",hyperlink=A,stackCount=10},
 {itemID=9,itemName="Bound Thing",hyperlink=L(9,"Bound Thing"),stackCount=1,isBound=true},
 {itemID=2589,itemName="Linen Cloth",hyperlink=L(2589,"Linen Cloth"),stackCount=7}}
fire("ADDON_LOADED","Other") fire("ADDON_LOADED","Wamazon") fire("PLAYER_ENTERING_WORLD")
local function chat(t,who,guid) fire("CHAT_MSG_CHANNEL",t,who,"","2. Trade","","",2,2,"Trade",0,1,guid or "x") end
out={} ns.Toggle()
chat("WTB 20x "..A.." 2g each","Bob-Realm") chat("WTB 20x "..A.." 2g each","Bob-Realm")
runTimers()
eq("one alert",#out,1) LOG("alert: "..out[1])
local l=ns.List(true) eq("one bounty",#l,1) eq("have",l[1].match.count,30) eq("give",l[1].give,20) eq("payout",l[1].payout,400000)
chat("WTB "..L(9,"Bound Thing"),"Al") eq("soulbound skipped",#ns.List(true),1) eq("all",#ns.List(false),2)
chat("WTB linens cloth","Cy") chat("WTB nice linen cloth plz","Di")
local kinds={} for _,b in ipairs(ns.List(true)) do kinds[b.buyer]=b.matchKind end
eq("maybe",kinds.Di,"maybe")
chat("WTB "..A,"Me","me") eq("own skipped",#ns.List(false),4)
fire("CHAT_MSG_SAY",secret,secret) fire("CHAT_MSG_CHANNEL","WTB x","Z","","","","",0,0,"",0,1,secret) eq("secret skipped",#ns.List(false),4)
eq("no whispers unasked",#sent,0)
inInstance=true ns.Whisper(l[1]) eq("blocked in instance",#sent,0) inInstance=false
-- click the real button on the first card
local clicked for _,f in ipairs(frames) do if f.text=="Whisper buyer" and not clicked then clicked=f end end
clicked.scripts.OnClick(clicked) eq("sent",#sent,1) eq("target",sent[1][3],"Bob-Realm") LOG("whisper: "..sent[1][1])
ns.Whisper(l[1]) eq("cooldown",#sent,1) now=31 ns.Whisper(l[1]) eq("after cooldown",#sent,2)
eq("button text",clicked.text,"Whispered")
-- all requests are visible from the start, and posters survive a relog with their progress
do local vis=0 for _,f in ipairs(frames) do if f.bounty and f.shown and not f.bounty.recent then vis=vis+1 end end eq("all shown at first",vis,#ns.List(false))
  local all=ns.bounties fire("PLAYER_LOGOUT") ns.bounties={} realm="Other" fire("ADDON_LOADED","Wamazon") eq("other realm",#ns.List(false),0) ns.bounties=all
end
do realm=nil chat("WTB 20x "..A.." 2g each","Bob-Realm") ns.Whisper(ns.List(true)[1]) ns.bounties["Bob-Realm:2450"].asked=true chat("WTB linen cloth","Cy") fire("PLAYER_LOGOUT") local saved,realmWas=WamazonDB.requests,WamazonDB.requestsRealm
  ns.bounties={} now=now+60 local d=WamazonDB.demand[2450].count WamazonDB.requests=saved
  -- re-run the loader the way a fresh login does
  core.scripts.OnEvent(core,"ADDON_LOADED","Wamazon") local b=ns.bounties["Bob-Realm:2450"]
  eq("poster kept",b~=nil,true) eq("still whispered",b and b.asked,true) eq("still ages",b and now-b.time>=60,true) eq("demand not counted twice",WamazonDB.demand[2450].count,d) fire("BAG_UPDATE_DELAYED") eq("still matched",b.match~=nil,true)
  local n=#sent now=now+31 for i=1,5 do now=now+16 ns.AutoTick() end for i=n+1,#sent do eq("Bob not whispered again",sent[i][3]~="Bob-Realm",true) end eq("others still are",#sent>n,true) l=ns.List(true) end
ns.Dismiss(ns.bounties["Bob-Realm:2450"]) chat("WTB 20x "..A.." 2g each","Bob-Realm")
local still=false for _,b in ipairs(ns.List(true)) do if b.buyer=="Bob-Realm" then still=true end end eq("dismissed stays gone",still,false)
bag={} fire("BAG_UPDATE_DELAYED") eq("sold out",#ns.List(true),0)
bag={{itemID=9,itemName="Bound Thing",hyperlink=L(9,"Bound Thing"),stackCount=1}} out={} fire("BAG_UPDATE_DELAYED") runTimers() eq("late loot alerts",#out,1)
for i=1,130 do now=now+1 chat("WTB "..A.." 1g","P"..i) end
eq("cap",#ns.List(false)<=200,true)
for _,f in ipairs(frames) do if f.text=="Show my matches" then f.scripts.OnClick(f) elseif f.text=="Next" then f.scripts.OnClick(f) end end
for _,f in ipairs(frames) do if f.scripts.OnEnter and (f.bounty or not f.shown==false) then if f.bounty or f.count then f.scripts.OnEnter(f) end end end
now=now+1900 tick() eq("expired",#ns.List(false),0)
bag={{itemID=2450,itemName="Briarthorn",hyperlink=A,stackCount=20}} fire("BAG_UPDATE_DELAYED")
SlashCmdList.WAMAZON("test") eq("demo",#ns.List(false),2) local n=#sent ns.Whisper(ns.List(true)[1]) eq("demo never sends",#sent,n)
for _,c in ipairs{"","sound","clear","huh"} do SlashCmdList.WAMAZON(c) end
LOG(pass.." passed, "..fail.." failed")
FAILED=fail
