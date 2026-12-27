local ns = {}
now, out, sent, timers, events = 0, {}, {}, {}, nil
function print(s) out[#out+1]=s end
local function widget()
  local w={shown=true,scripts={}}
  return setmetatable(w,{__index=function(t,k)
    if k=="SetScript" then return function(s,e,f) s.scripts[e]=f end end
    if k=="SetText" then return function(s,x) s.text=x end end
    if k=="GetText" then return function(s) return s.text end end
    if k=="HookScript" then return function(s,e,f) s.scripts[e]=f end end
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
function CreateFrame(_,_,parent) local w=widget() w.up=parent frames[#frames+1]=w return w end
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
function UnitIsAFK() return false end function InCombatLockdown() return false end
local C=L(2589,"Linen Cloth")
local function sell(t) local r={} for _,e in ipairs(ns.Parser.ParseSales(t,true)) do
  r[#r+1]=table.concat({e.name,tostring(e.qty or e.stacks and e.stacks.."st" or "-"),tostring(e.price or "-"),e.unit or "-"},"/") end return table.concat(r,"; ") end
for _,c in ipairs{
 {"WTS "..A.." 2g each, "..B.." 50s each, "..C.." 10s each","Briarthorn/-/20000/each; Peacebloom/-/5000/each; Linen Cloth/-/1000/each"},
 {"WTS "..A.." 2g "..B.." 50s "..C.." 10s","Briarthorn/-/20000/-; Peacebloom/-/5000/-; Linen Cloth/-/1000/-"},
 {"WTS "..A..B..C.." 2g each pst","Briarthorn/-/20000/each; Peacebloom/-/20000/each; Linen Cloth/-/20000/each"},
 {"WTS "..A.."x20 "..B.."x10 2g ea","Briarthorn/20/20000/each; Peacebloom/10/20000/each"},
 {"WTS "..A.." pst offers "..B.." 2g each","Briarthorn/-/-/-; Peacebloom/-/20000/each"},
 {"WTS "..A.." "..B.." 2g","Briarthorn/-/-/-; Peacebloom/-/20000/-"},
 {"WTS 2g "..A..", 3g "..B,"Briarthorn/-/20000/-; Peacebloom/-/30000/-"},
 {"WTS 20x "..A.." 30g per stack","Briarthorn/20/300000/stack"},
 {"selling 3 stacks of "..A.." 30g/stack cheap","Briarthorn/3st/300000/stack"},
 {"WTS "..A.." 5g each 90g stack "..B.." 1g","Briarthorn/-/50000/each; Peacebloom/-/10000/-"},
 {"WTS "..A.." 25","Briarthorn/-/-/-"},{"WTS "..A.." x25","Briarthorn/25/-/-"},{"WTS 25 "..A,"Briarthorn/25/-/-"},
 {"WTS "..A.." 2g WTB "..B.." 1g","Briarthorn/-/20000/-"},{"WTB "..B.." 1g WTS "..A.." 2g","Briarthorn/-/20000/-"},
 {"WTS "..A.." 2g LF "..B,"Briarthorn/-/20000/-"},{"WTB "..A.." 2g",""},
 {"Anyone selling "..A.."?",""},{"who is selling "..A,""},
 {"WTS copper ore 5s each","copper ore/-/500/each"},{"WTS 20 copper ore 50s cheap","copper ore/20/5000/-"},
 {"S> "..A.." 2g","Briarthorn/-/20000/-"},{"WTS/WTT "..A.." 2g","Briarthorn/-/20000/-"},{"WTS or WTT "..A.." 2g","Briarthorn/-/20000/-"},
 {A.." 2g each","Briarthorn/-/20000/each"},{A.." "..B.." for sale pst","Briarthorn/-/-/-; Peacebloom/-/-/-"},{"FS "..A.." 3g","Briarthorn/-/30000/-"},
 {"WTS "..A.." 1g50","Briarthorn/-/15000/-"},{"WTS "..A.." 5s25 ea","Briarthorn/-/525/each"},{"WTS "..A.." 2gea","Briarthorn/-/20000/each"},{"WTS "..A.." 5gp","Briarthorn/-/50000/-"},
 {"WTS linen cloth pst","linen cloth/-/-/-"},{"WTS 20 linen cloth","linen cloth/20/-/-"},
 {A.." is 5g on the AH",""},{"need "..A.." 2g",""},{"is "..A.." worth 5g?",""},{"just got "..A.." 5g lol",""},{A.." dropped",""},{A.." lol",""},{"LF "..A.." paying 5g",""},{"B> "..A.." 2g",""},{"WTB "..A.." 1g50",""},
 {"WTS |cff71d5ff|Hspell:11418:0|h[Portal: Undercity]|h|r! Free, tips appreciated. /w me 'inv' :)",""},{"WTS |cffffd000|Htrade:x:1:2|h[Enchanting]|h|r your mats",""},
 {"WTS 45 level water and 35 level food 10s per stack","level 45 water/-/1000/stack; level 35 food/-/1000/stack"},{"WTS lvl 45 water 10s/stack","level 45 water/-/1000/stack"},
 {"WTS "..A.." and "..B.." 30g/stack","Briarthorn/-/300000/stack; Peacebloom/-/300000/stack"},
 {"WTS Portals out of Undercity: Orgrimmar, Thunder Bluff, 50s each. Whisper me the city and I'll invite you right away. Also selling level 55 water and level 45 food, 10s a stack.","level 55 water/-/1000/stack; level 45 food/-/1000/stack"},
 {"WTS "..L(11,"Arcanum of Rapidity").." 50g "..L(12,"Arcanum of Protection").." 40g","Arcanum of Rapidity/-/500000/-; Arcanum of Protection/-/400000/-"},
 {"WTB"..L(13,"Belt of the Archmage").." 400G",""},{"wtb port from uc -> ogr",""},{"WTB port from UC to ORG",""},
 {A.." WTS ASK PRICE","Briarthorn/-/-/-"},{A.." 2g WTS pst","Briarthorn/-/20000/-"},{"WTB "..A.." WTS 5g",""},
 {"WTS lots of stuff cheap pst",""},{"WTS boost ZF 5g",""},{"WTS port to Darnassus 1g",""},{"hello all",""},{"WTS",""},
 {"want to sell "..A.." 1k","Briarthorn/-/10000000/-"},
} do eq(c[1]:gsub("|","!"),sell(c[1]),c[2]) end

local function chat(t,who,guid) fire("CHAT_MSG_CHANNEL",t,who,"","2. Trade","","",2,2,"Trade",0,1,guid or "x") end
local function seen(f) while f do if not f.shown then return false end f=rawget(f,"up") end return true end
local function press(text) for i=#frames,1,-1 do local f=frames[i] if f.text==text and seen(f) and f.enabled~=false and f.scripts.OnClick then f.scripts.OnClick(f) return f end end return false end
local function names(...) local r={} for _,s in ipairs(ns.ShopList(...)) do r[#r+1]=s.name.."@"..s.seller end return table.concat(r," ") end
WamazonDB={auto=true,popups=false} fire("ADDON_LOADED","Wamazon") fire("PLAYER_ENTERING_WORLD") ns.Show("shop")
-- the roadmap's finish line: three linked items with prices make three correct listings
chat("WTS "..A.." 2g each, "..B.." 50s each, "..C.." 10s each","Ann")
eq("three listings",#ns.sales,3) eq("cheapest first",names("","price"),"Linen Cloth@Ann Peacebloom@Ann Briarthorn@Ann")
now=10 chat("WTS "..A.." 20g per stack","Ben") now=20 chat("WTS "..A.." 5g","Cyd") now=30 chat("WTS "..A,"Dee")
eq("stack price per one, unclear last",names("briar","price"),"Briarthorn@Ben Briarthorn@Ann Briarthorn@Cyd Briarthorn@Dee")
eq("newest",names("BRIAR","newest"),"Briarthorn@Dee Briarthorn@Cyd Briarthorn@Ben Briarthorn@Ann")
eq("word starts",names("cl li","price"),"Linen Cloth@Ann") eq("not mid word",names("thorn","price"),"") eq("odd input",names("%[(","price"),"")
chat("WTS "..A.." 1g each","Ann") eq("reposted, not doubled",#ns.sales,6) eq("new price",ns.ShopList("briar","price")[1].seller,"Ann") eq("same for one",ns.ShopList("briar","price")[2].each,10000)
chat("WTS "..A.." 9g","Me","me") eq("own skipped",#ns.sales,6) chat("WTB "..A.." 9g","Eve") eq("buyers stay out",#ns.sales,6)
fire("CHAT_MSG_CHANNEL",secret,secret) eq("secret skipped",#ns.sales,6)
-- unknown item: never guess what the price covers
local size=C_Item.GetItemMaxStackSizeByID C_Item.GetItemMaxStackSizeByID=function() end chat("WTS "..L(5,"Rare Sword").." 9g","Fay") eq("not loaded",ns.ShopList("rare","price")[1].each,nil)
C_Item.GetItemMaxStackSizeByID=function(id) return id==5 and 1 or 20 end eq("loaded",ns.ShopList("rare","price")[1].each,90000) C_Item.GetItemMaxStackSizeByID=size
-- auction comparison
auction[2450]=20000 local best=ns.ShopList("briar","price")[1] eq("deal",(ns.JudgeSale(best)),"good") auction[2450]=5000 eq("dear",(ns.JudgeSale(best)),"high")
-- nothing is sent without a click; one click sends one whisper
for i=1,5 do now=now+20 ns.AutoTick() tick() end eq("silent",#sent,0)
local box for _,f in ipairs(frames) do if f.scripts.OnTextChanged then box=f end end box.text="linen" box.scripts.OnTextChanged(box)
eq("click",press("Whisper seller")~=false,true) eq("one sent",#sent,1) eq("to seller",sent[1][3],"Ann") LOG("ask: "..sent[1][1]) eq("plain name until loaded",sent[1][1]:find("item:",1,true),nil)
eq("button cools",press("Whisper seller"),false) now=now+31 tick() eq("again",press("Ask again")~=false,true) eq("two sent",#sent,2)
inInstance=true now=now+31 tick() press("Ask again") eq("blocked in instance",#sent,2) inInstance=false
box.text="" box.scripts.OnTextChanged(box) eq("sort button",press("Cheapest first")~=false,true) eq("sorted",press("Newest first")~=false,true)
chat("WTS "..L(77,("Very Long Item Name "):rep(9)).." 2g each","Len") local info=C_Item.GetItemInfo C_Item.GetItemInfo=function() return "n",L(77,("Very Long Item Name "):rep(9)) end ns.AskSeller(ns.ShopList("very","price")[1]) C_Item.GetItemInfo=function() return "n",A end chat("WTS "..A.." 2g each","Lin") ns.AskSeller(ns.ShopList("briar","newest")[1]) C_Item.GetItemInfo=info eq("real link",sent[4][1]:find(A,1,true)~=nil,true) LOG("ask: "..sent[4][1]) eq("fits",#sent[3][1]<=255,true)
-- kept through a relog on the same realm only; missed messages can be listed
do local before=#ns.sales fire("PLAYER_LOGOUT") local saved,list=WamazonDB.sales,ns.sales
  ns.sales={} WamazonDB.sales=saved realm="Other" ns.LoadSales() eq("other realm",#ns.sales,0)
  realm=nil WamazonDB.sales=saved now=now+60 ns.LoadSales() eq("kept",#ns.sales,before) eq("still ages",now-ns.sales[1].time>=60,true) eq("not stored twice",WamazonDB.sales,nil) end
WamazonDB.missed={} chat("WTS boost ZF 5g","Mo") eq("services not collected",#WamazonDB.missed,0)
fire("CHAT_MSG_WHISPER","selling my stuff","Mo","","","","",0,0,"",0,2,"x") eq("whispers stay private",#WamazonDB.missed,0)
chat("WTS stuff pst","Mo") chat("WTS stuff pst","Mo") eq("collected once",#WamazonDB.missed,1) out={} SlashCmdList.WAMAZON("missed") eq("missed shown",out[2],"  WTS stuff pst")
WamazonDB.missed={}
do local n=#ns.sales fire("CHAT_MSG_GUILD",A.." 2g each","Gil","","","","",0,0,"",0,1,"x") eq("guild talk is no offer",#ns.sales,n) end
-- reporting hides one listing, keeps it hidden when reposted, and leaves the seller out
do ns.sales={} now=now+60 local m="WTS "..A.." 2g, "..B.." 1g" chat(m,"Zed") ns.Show("shop") eq("no reports button",press("Reports (0)"),false)
  local row for _,f in ipairs(frames) do if f.sale and seen(f) and f.sale.name=="Peacebloom" then row=f end end row.wrong.scripts.OnClick(row.wrong)
  eq("one hidden",names("","price"),"Briarthorn@Zed") chat(m,"Zed") eq("stays hidden",names("","price"),"Briarthorn@Zed")
  chat("WTS "..B.." 3g","Zed") eq("other message still lists",#ns.sales,2)
  eq("reports button",press("Reports (1)")~=false,true) local link,t,w,mi=ns.BuildReport() eq("counts",w.."/"..mi,"1/0") eq("link",link:find("^https://github.com/swperb/Wamazon/issues/new%?title=[%w%-_%.~%%]+&body=[%w%-_%.~%%]+$")~=nil,true) eq("decodes",(link:match("&body=(.*)"):gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)),t) eq("has message",t:find("[Peacebloom](item:2447) 1g",1,true)~=nil,true) eq("no seller",t:find("Zed",1,true),nil) eq("no codes",t:find("|",1,true),nil) LOG("ask: "..t)
  eq("sent button",press("Sent, clear it")~=false,true) eq("cleared",ns.ReportCount(),0) chat(m,"Zed") eq("still hidden once sent",#ns.sales,1)
  for i=1,60 do now=now+1 local x="WTS "..A.." "..i.."g "..("blah "):rep(35) chat(x,"Z"..i) ns.ReportSale(ns.ShopList("","newest")[1]) end
  local link,_,w=ns.BuildReport() eq("link not too long",#link<=6000 and w>0 and w<50,true) ns.ClearReport(w,0) eq("rest kept",ns.ReportCount(),50-w) WamazonDB.reports={} WamazonDB.handled={} end
-- paging, hover, other tabs, expiry
for i=1,40 do chat("WTS "..A.." "..i.."g each","P"..i) end ns.Refresh() eq("next",press("Next")~=false,true)
for _,f in ipairs(frames) do if f.sale and f.scripts.OnEnter then f.scripts.OnEnter(f) f.scripts.OnLeave(f) end end
for _,t in ipairs{"board","farm","earnings","settings"} do ns.Show(t) eq("rows hidden on "..t,press("Whisper seller"),false) end
for i=1,400 do now=now+0.1 chat("WTS "..A.." 1g","Q"..i) end eq("cap",#ns.sales,300)
now=now+3700 tick() eq("expired",#ns.sales,0) ns.Show("shop")
bag={{itemID=2450,itemName="Briarthorn",hyperlink=A,stackCount=20}} fire("BAG_UPDATE_DELAYED") SlashCmdList.WAMAZON("test") eq("sample",#ns.sales,1)
local n=#sent ns.AskSeller(ns.sales[1]) eq("sample never sends",#sent,n) SlashCmdList.WAMAZON("shop") SlashCmdList.WAMAZON("clear") eq("cleared",#ns.sales,0)
LOG(pass.." passed, "..fail.." failed")
FAILED=fail
