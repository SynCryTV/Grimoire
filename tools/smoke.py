"""Offline Grimoire Forever UI smoke tests using Lupa's Lua 5.1 runtime.

Run python tools/smoke.py --strict from a checkout. An optional directory
argument tests a different checkout or an unpacked addon. Without --strict
unfinished tabs are reported and skipped. No client or network access.

Mocks execute the addon's own UI callbacks. They do not model WoW rendering,
secure execution, or the real client API and cannot replace in-game checks.
"""
from pathlib import Path
import argparse
from lupa.lua51 import LuaRuntime

parser=argparse.ArgumentParser()
default_root = Path(__file__).resolve().parent.parent
if not (default_root / "GrimoireForever.toc").is_file():
    default_root = Path.cwd()
parser.add_argument("worktree", nargs="?", type=Path, default=default_root)
parser.add_argument("--strict",action="store_true",help="Require all TOC files and populated pages.")
opt=parser.parse_args()
root=opt.worktree
toc=root/'GrimoireForever.toc'
files=[root/x.strip().replace('\\','/') for x in toc.read_text(encoding="utf-8-sig").splitlines() if x.strip().endswith(".lua")]
absent=[str(x.relative_to(root)) for x in files if not x.is_file()]
if absent: print("Pending modules:",', '.join(absent))
if absent and opt.strict: raise RuntimeError("Incomplete TOC")
parts=[(f.relative_to(root).as_posix(),f.read_bytes()) for f in files if f.is_file()]

api=r"""
local objects,timers={},{}
function string.trim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
local F={}
F.__index=F
local function noop() end
for n in string.gmatch([[AddLine ClearFocus EnableMouse EnableMouseWheel HighlightText RegisterForClicks RegisterForDrag SetAtlas SetAutoFocus SetBackdrop SetBackdropBorderColor SetBackdropColor SetBlendMode SetClampRectInsets SetClampedToScreen SetColorTexture SetDesaturated SetFocus SetFontObject SetFrameStrata SetGradient SetHighlightTexture SetHitRectInsets SetInventoryItem SetItemByID SetJustifyH SetJustifyV SetMinMaxValues SetMovable SetNormalTexture SetObeyStepOnDrag SetOrientation SetOwner SetShadowColor SetShadowOffset SetSpellByID SetTexCoord SetTextColor SetValueStep SetVertexColor SetWordWrap StartMoving StopMovingOrSizing SetHyperlink SetAllPoints SetMaxLetters SetTextInsets SetMaxLines SetScriptEnabled SetAutoFocus]],"%S+") do F[n]=noop end
function F:SetScript(k,fn) self.scripts[k]=fn end
function F:GetScript(k) return self.scripts[k] end
function F:HookScript(k,fn)
 local before=self.scripts[k]
 if not before then self:SetScript(k,fn) else self:SetScript(k,function(...) before(...); fn(...) end) end
end
function F:fire(k,...) if self.scripts[k] then return self.scripts[k](self,...) end end
function F:RegisterEvent(e) self.events[e]=true end
function F:UnregisterEvent(e) self.events[e]=nil end
function F:IsShown() return self.shown end
function F:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function F:SetShown(v)
 v=not not v
 if v~=self.shown then self.shown=v; self:fire(v and "OnShow" or "OnHide") end
end
function F:Show() self:SetShown(true) end
function F:Hide() self:SetShown(false) end
function F:SetEnabled(e) if self.enabled~=e then self.enabled=e; self:fire(e and "OnEnable" or "OnDisable") end end
function F:SetChecked(v) self.checked=v end
function F:GetChecked() return self.checked end
function F:Click(button) self:fire("OnClick",button or "LeftButton") end
function F:GetParent() return self.parent end
function F:GetName() return self.name end
function F:SetText(v) self.txt=tostring(v or "") end
function F:SetWordWrap(v) self.wrap=v end
F.OverrideText=F.SetText
function F:GetText() return self.txt or "" end
function F:SetTexture(v) self.tex=v end
function F:GetTexture() return self.tex end
function F:SetFont(_,size,_) self.fontsize=size;return true end
function F:GetStringWidth() return #self:GetText()*(self.fontsize or 12)*.5 end
function F:GetStringHeight() return math.max(1,math.ceil(self:GetStringWidth()/math.max(1,self:GetWidth())))*(self.fontsize or 12) end
function F:GetCenter() return 400,400 end
function F:GetLeft() return 10 end
function F:GetRight() return 10+self.width end
function F:GetHeight() return self.height end
function F:GetWidth() return self.width end
function F:SetSize(w,h)
 assert(type(w)=="number" and type(h)=="number")
 if self.width~=w or self.height~=h then self.width=w; self.height=h; self:fire("OnSizeChanged",w,h) end
end
function F:SetWidth(w) self:SetSize(w,self.height) end
function F:SetHeight(h) self:SetSize(self.width,h) end
function F:GetAlpha() return self.alpha or 1 end
function F:SetAlpha(v) self.alpha=v end
function F:GetScale() return self.scale or 1 end
function F:SetScale(v) self.scale=v end
function F:GetEffectiveScale() return (self.parent and self.parent:GetEffectiveScale() or 1)*self:GetScale() end
function F:SetFrameLevel(v) self.level=v end
function F:GetFrameLevel() return self.level or 1 end
function F:SetPoint(...) self.anchor={...} end
function F:ClearAllPoints() self.anchor=nil end
function F:GetPoint() return unpack(self.anchor or {}) end
function F:SetScrollChild(c) self.child=c end
function F:SetVerticalScroll(v) if self.scroll~=v then self.scroll=v; self:fire("OnVerticalScroll",v) end end
function F:GetVerticalScroll() return self.scroll or 0 end
function F:SetValue(v) if self.value~=v then self.value=v;self:fire("OnValueChanged",v) end end
function F:GetValue() return self.value or 0 end
function F:SetThumbTexture(tex) self.thumb=self:CreateTexture();self.thumb:SetTexture(tex) end
function F:GetThumbTexture() return self.thumb end
function F:CreateTexture(name) return CreateFrame("Texture",name,self) end
function F:CreateFontString(name) return CreateFrame("FontString",name,self) end
function F:SetupMenu(callback)
 local root={}
 local list={}
 function root:CreateRadio(label,chosen,click)
  assert(type(label)=="string" and #label>0 and type(click)=="function")
  list[#list+1]={text=label,chosen=chosen,click=click}
  return list[#list]
 end
 callback(self,root)
 self.menu=list
end
function CreateFrame(kind,name,parent,template)
 local f=setmetatable({kind=kind,name=name,parent=parent,shown=true,scripts={},events={},width=400,height=kind=="ScrollFrame" and 448 or 20},F)
 if name then assert(not _G[name],"Duplicate frame "..name);_G[name]=f end
 objects[#objects+1]=f
 if kind=="DropdownButton" then f.Text=f:CreateFontString();f.Arrow=f:CreateTexture();f.Background=f:CreateTexture() end
 return f
end
function Event(e,...)
 for i=1,#objects do local f=objects[i];if f.events[e] then f:fire("OnEvent",e,...) end end
end
UIParent=CreateFrame("Frame"); UIParent:SetSize(1920,1080)
Minimap=CreateFrame("Frame",nil,UIParent)
GameTooltip=CreateFrame("Frame",nil,UIParent)
CharacterFrame=CreateFrame("Frame",nil,UIParent);CharacterFrame:Hide()
AuctionHouseFrame=CreateFrame("Frame",nil,UIParent);AuctionHouseFrame:Hide()
GameTooltip_Hide=function() GameTooltip:Hide() end
UISpecialFrames={};SlashCmdList={};ITEM_QUALITY_COLORS={[4]={r=.7,g=.2,b=1}}
function CreateColor(...) return {...} end
function GetLocale() return locale end
function UnitClass() return player,player,1 end
function UnitFactionGroup() return faction end
function UnitLevel() return 60 end
function UnitRace() return "Orc","Orc",2 end
function GetInventoryItemID(unit,slot) return equipped[slot] end
function UnitName() return "Tester" end
function GetUnitName() return "Tester-Testing" end
function UnitGUID() return "Player-1" end
messages={}
function print(m) messages[#messages+1]=m end
function GetInventoryItemLink(unit,slot) local id=equipped[slot];return id and ("item:"..id) end
function GetCursorPosition() return 90,120 end
function IsModifiedClick() return false end
function InCombatLockdown() return false end
function HandleModifiedItemClick() return false end
function GetTime() return 100 end
function IsInInstance() return false,"none" end
function IsInRaid() return false end
function UnitStat() return 10,20,5,0 end
function UnitResistance() return 50,50,5,0 end
function UnitDefenseSkill() return 300,4 end
function GetCombatRatingBonus() return 5.2 end
for k in string.gmatch("GetHitModifier GetSpellHitModifier GetRangedHitModifier GetDodgeChance GetSpellBonusHealing GetExpertise", "%S+") do _G[k]=function() return 5,4 end end
for i,k in ipairs({"MELEE","RANGED","SPELL"}) do _G["CR_HIT_"..k]=i; _G["CR_CRIT_"..k]=i+3 end
equipped={};bags={};completed={};active=1;player="DRUID"
C_SpecializationInfo={GetActiveSpecGroup=function() return active end}
C_Timer={After=function(t,fn) timers[#timers+1]=fn end}
function Pump()
 for loop=1,3 do
  local q=timers; timers={}
  for _,fn in ipairs(q)do fn() end
  for i=1,#objects do local f=objects[i];if f.scripts.OnUpdate and f:IsVisible() then f:fire("OnUpdate",.37) end end
 end
 assert(#timers<50,"Timer recursion")
end
function nameByID(id) assert(type(id)=="number" and id>0,"Invalid ID "..tostring(id)); if id%5~=0 then return "Item "..id end end
C_Item={
 GetItemCount=function(id) assert(type(id)=="number");return bags[id] or 0 end,
 GetItemNameByID=nameByID,GetItemIconByID=function() return 134400 end,GetItemQualityByID=function()return 4 end,
 GetItemInfo=function(id) return nameByID(id),"item:"..id,4,60 end,RequestLoadItemDataByID=noop,
}
C_QuestLog={IsQuestFlaggedCompleted=function(id)return completed[id] or false end,IsOnQuest=function(id) return false end,GetLogIndexForQuestID=function()return nil end,GetTitleForQuestID=function(id)return "Quest "..id end}
C_Spell={GetSpellInfo=function(id) return {name=nameByID(id),iconID=1234} end}
function widgets() return objects end
"""

tests=r"""
local G=...
Event("ADDON_LOADED","OtherAddon");assert(not G.db)
Event("ADDON_LOADED","GrimoireForever"); assert(G.db and G.charDB)
assert(G.FDe==(locale=="deDE"), "wrong locale")
assert(#G.FClassOrder==9 and G.db==GrimoireForeverDB and G.charDB==GrimoireForeverCharDB)
assert(G.FText("deDE","enUS")==locale)
assert(G.db.showDropAlerts and G.db.showBagCounts)
Event("PLAYER_ENTERING_WORLD"); G.OpenPanel();Pump();assert(G.panel:IsVisible())
SlashCmdList.GRIMOIRE(" help ");Pump();assert(G.panel:IsVisible())
SlashCmdList.GRIMOIRE("");Pump();assert(not G.panel:IsVisible())
SlashCmdList.GRIMOIRE("");Pump();assert(G.panel:IsVisible())
if locale=="enUS" then for _,m in ipairs(messages) do if m:find("geladen") or m:find("Befehle") then localeWarning=true end end end
local tests,profiles,selects=0,0,0
local branch,hover,loot,details=0,0,0,0
local function fireLoot(id,who,expect)
 local old=#messages
 Event("CHAT_MSG_LOOT","|Hitem:"..id.."::::::::|h[test]|h","Tester",nil,nil,nil,nil,nil,nil,nil,nil,nil,who)
 assert(#messages==old+expect,"loot mismatch "..current)
 loot=loot+1
end
for i,class in ipairs(G.FClassOrder) do
 player=class; G.charDB.roles={}; active=1; Event("PLAYER_ENTERING_WORLD")
 G.SetActiveTab("guide")
 G.classDropdown.menu[i].click(); assert(G.GetSelectedClass()==class)
 for j,key in ipairs(G.SPEC_KEYS[class]) do
   profiles=profiles+1;current=key
   G.SetActiveTab("guide")
   if G.FBook.pages.guide then assert(G.specDropdown:IsVisible() and G.classDropdown:IsVisible()) end
   G.specDropdown.menu[j].click();assert(G.GetOwnSpecKey()==key and G.GetSelectedSpec()==key)
   assert(G.IsOwnSpecSelected(),"stale role")
   local opt=G.FOptions(key)
   local sample=G.FList(key,opt).pre
   Event("UPDATE_INSTANCE_INFO")
   local id=sample[1].id
   bags={[id]=1}
   if G.FGuide then
    local guide=G.FGuide[key]
    assert(guide and #guide.stats>0 and #guide.enchants>0 and #guide.consumables>0)
    bags[guide.consumables[1].id]=3
   end
   equipped={}
   for _,e in ipairs(sample) do
     if e.slot=="ring1" then equipped[12]=e.id; assert(G.FEquipped(e)==12) end
     if e.slot=="trinket2" then equipped[13]=e.id; assert(G.FEquipped(e)==13) end
   end
   assert(G.FCount(id)==1)
   if G.FSets then
    local t0=G.FSet(class,key,"t0",opt)
    local t05=G.FSet(class,key,"t05",opt)
    local t1=G.FSet(class,key,"t1",opt)
    assert(#t0.items>=6 and #t05.items>=6 and #t1.items>=6)
    bags[t0.items[1].id]=1
    bags[t05.items[2].id]=1
    completed={[t1.items[1].quest]=true}
    if t1.items[2].craft then bags[t1.items[2].craft]=1 end
    bags[t1.items[3].token]=1
    fireLoot(t1.items[3].token,"Player-1",1);fireLoot(t1.items[3].token,"Player-2",0)
   end
   fireLoot(id,"Player-2",0);fireLoot(id,"Player-1",1)
   G.db.showDropAlerts=false;fireLoot(id,"Player-1",0);G.db.showDropAlerts=true
   Event("BAG_UPDATE_DELAYED");Event("PLAYER_EQUIPMENT_CHANGED",12);Event("ITEM_DATA_LOAD_RESULT",id,true);Pump()
   for _,tab in ipairs({"guide","gear","sets","trinkets","prep","raids","settings"}) do
    current=key.." "..tab
    local btn=assert(_G["GrimoireTab"..tab]);btn:Click();Pump();assert(G.GetActiveTab()==tab)
    assert(btn.gem:IsVisible() and G.selectorBar:IsVisible()==(tab~="settings"),current.." header")
    if tab=="guide" then assert(btn.caption:GetText()==G.FText("Ratgeber","Guide"),"wrong guide title") end
    local ready=tab=="settings" or G.FBook.pages[tab]
    if ready then
     tests=tests+1
     assert(G.content:GetHeight()>1)
     local sc=GrimoirePageScroll
     if G.content:GetHeight()>sc:GetHeight() then
      sc:fire("OnMouseWheel",-1);Pump();assert(sc:GetVerticalScroll()>0)
      sc:fire("OnMouseWheel",100);Pump();assert(sc:GetVerticalScroll()==0)
     end
     local n,shown,selectedTrinket=0,0
     for _,w in ipairs(widgets()) do
      if w:IsVisible() then
       if w.heading and w.indicator then
        n=n+1
        assert(w.heading:GetText()~="" or w.detail:GetText()~="",current.." blank row")
        if w.entry then
         assert(not w.detail.wrap,"stale wrap "..current)
         w:fire("OnEnter"); assert(GameTooltip:IsShown()); w:fire("OnLeave");assert(not GameTooltip:IsShown())
         hover=hover+1
         if tab=="gear" or tab=="trinkets" then shown=shown+1 end
         if tab=="trinkets" then selectedTrinket=w end
        elseif w.indicator:GetText()=="Ctrl+C" then
         w:Click();assert(G.FBook.copy:GetText():match("^https://")); G.FBook.copy:fire("OnEscapePressed")
        end
       end
       if w.kind=="DropdownButton" and w.menu and #w.menu>0 and w~=G.classDropdown and w~=G.specDropdown then
        local menu=w.menu; local selected
        for i,v in ipairs(menu) do if v.chosen() then assert(not selected);selected=i end end
        assert(selected,"no selection for "..current.." / "..menu[1].text)
        for pos=1,#menu do
         w.menu[pos].click();Pump();branch=branch+1
         assert(w.menu[pos].chosen(),"selection failed "..current.." / "..menu[pos].text)
        end
        w.menu[selected].click();Pump();selects=selects+1
       end
      end
     end
     if tab~="settings" then assert(n>0,"empty page "..current) end
     if tab=="gear" then assert(shown==#sample,"gear count "..shown) end
     if tab=="raids" then
      local function pageMenus()
       local menus={}
       for _,w in ipairs(widgets()) do
        if w:IsVisible() and w.kind=="DropdownButton" and w.menu and w~=G.classDropdown and w~=G.specDropdown then menus[#menus+1]=w end
       end
       return menus
      end
      local menus=pageMenus()
      local linked={}
      for i=1,#menus[2].menu do
       menus[2].menu[i].click()
       for _,w in ipairs(widgets()) do
        if w:IsVisible() and w.entry and w.entry.token and w.action then
         local id=w.entry.id
         linked[id]=true
         w:Click();assert(G.GetActiveTab()=="sets" and opt.tier=="t1" and opt.piece==id)
         btn:Click()
        end
       end
      end
      local tier=G.FSet(class,key,"t1",opt)
      for _,e in ipairs(tier.items) do assert(linked[e.id],"unlinked T1 "..e.id) end
      menus[1].menu[2].click(); assert(opt.route=="farm")
      local farm=pageMenus()
      local choices=farm[#farm]
      assert(#choices.menu>3)
      for i=1,#choices.menu do
       choices.menu[i].click()
       assert(choices.menu[i].chosen())
       branch=branch+1
      end
      choices.menu[1].click();menus[1].menu[1].click();menus[2].menu[1].click();Pump()
     end
     if tab=="sets" then
      local menus={}
      for _,w in ipairs(widgets()) do
       if w:IsVisible() and w.kind=="DropdownButton" and w.menu and w~=G.classDropdown and w~=G.specDropdown then menus[#menus+1]=w end
      end
      assert(#menus==2)
      for tierNo,tier in ipairs({"t0","t05","t1"}) do
       menus[1].menu[tierNo].click()
       assert(opt.tier==tier and #menus[2].menu==#G.FSets[class][tier]+1)
       for idx,set in ipairs(G.FSets[class][tier]) do
        menus[2].menu[idx+1].click()
        assert(G.FSet(class,key,tier,opt)==set)
        if tier~="t0" then
         local buttons={}
         for _,w in ipairs(widgets()) do
          if w:IsVisible() and w.entry and w.action then buttons[w.entry.id]=w end
         end
         for _,e in ipairs(set.items) do
          local w=assert(buttons[e.id])
          local q=e.quest or (faction=="Horde" and e.questH or faction=="Alliance" and e.questA or nil)
          assert(G.FBook.quest(e)==q)
          w:Click();assert(opt.piece==e.id and w.entry.id==e.id)
          local quest,token,craft=false,false,false
          for _,r in ipairs(widgets()) do
           if r:IsVisible() and r.heading then
            if q and r.detail:GetText():find("#"..q,1,true) then quest=true end
            if r.entry and r.entry.id==e.token then token=true end
            if r.entry and r.entry.id==e.craft then craft=true end
           end
          end
          assert(not q or quest); assert(not e.token or token);assert(not e.craft or craft)
          w:Click();assert(not opt.piece)
          details=details+1
         end
        end
       end
       menus[2].menu[1].click()
      end
      menus[1].menu[2].click()
      Pump()
     end
     if tab=="guide" then
      local seen=0
      for _,w in ipairs(widgets()) do
       if w:IsVisible() and w.heading and w.indicator and w.action and w.heading:GetText()=="Pre-Raid" then
        seen=seen+1
        w:Click();Pump();assert(G.GetActiveTab()=="gear" and opt.phase=="pre")
        btn:Click();Pump()
       end
      end
      assert(seen==1)
     end
     if tab=="prep" then
      local count,stock=0,0
      for _,w in ipairs(widgets()) do
       if w.entry and w:IsVisible() then
        count=count+1
        if w.entry.kind~="spell" and bags[w.entry.id]==3 then
         assert(w.indicator:GetText():match("3$"),"count missing")
         stock=stock+1
        end
       end
      end
      assert(stock>=1 and count>5)
     end
     if tab=="trinkets" then
      assert(shown>=2 and selectedTrinket)
      local tid=selectedTrinket.entry.id
      selectedTrinket:Click();assert(opt.star[tid]); selectedTrinket:Click();assert(not opt.star[tid])
     end
    elseif strict then error("missing render "..tab) end
   end
   Event("BAG_UPDATE_DELAYED");Event("QUEST_LOG_UPDATE");Pump()
   G.ClosePanel();Pump();assert(not G.panel:IsShown())
   G.OpenPanel();Pump();assert(G.GetSelectedSpec()==key)
   active=2;Event("PLAYER_TALENT_UPDATE");Pump();assert(G.GetOwnSpecKey()==G.SPEC_KEYS[class][1])
   active=1;Event("PLAYER_TALENT_UPDATE");Pump();assert(G.GetOwnSpecKey()==key)
 end
end
assert(profiles==28)
if strict then assert(tests==28*7) end
current="settings"
for name,key in pairs({GrimoireBagCountsSetting="showBagCounts",GrimoireForeverLootSetting="showDropAlerts",GrimoireHighlightButtonsSetting="highlightToggleButtons",GrimoireMinimapButtonSetting="showMinimapButton"}) do
 local w=assert(_G[name])
 assert(w:IsVisible() and w:GetChecked())
 w:GetParent():Click();Pump();assert(G.db[key]==false)
 w:GetParent():Click();Pump();assert(G.db[key]==true)
end
GrimoireMinimapButton:fire("OnDragStart"); Pump();GrimoireMinimapButton:fire("OnDragStop")
GrimoireMinimapButton:Click();Pump();assert(G.panel:IsVisible())
GrimoireMinimapButton:Click();Pump();assert(not G.panel:IsVisible())
GrimoireMinimapButton:Click();Pump();assert(G.panel:IsVisible())
current="AH"
G.ClosePanel();Pump();AuctionHouseFrame:Show()
AuctionHouseFrame.SearchBar={SetSearchText=function(self,text) self.value=text end,StartSearch=function(self) self.ran=true end}
Event("AUCTION_HOUSE_SHOW");Pump()
for _,w in ipairs(widgets()) do
 if w.parent==AuctionHouseFrame and w.kind=="Button" and w:IsVisible() then w:Click(); Pump() end
end
assert(G.GetActiveTab()=="prep" and G.panel:IsVisible())
assert(G.FSearch("test") and AuctionHouseFrame.SearchBar.ran and AuctionHouseFrame.SearchBar.value=="test")
AuctionHouseFrame:Hide();Event("AUCTION_HOUSE_CLOSED");Pump();assert(not G.FSearch("test"))
G.OpenPanel();Pump()
current="roles"
local own=G.GetOwnSpecKey()
G.classDropdown.menu[1].click();G.specDropdown.menu[2].click()
assert(G.GetSelectedSpec()=="feral-tank-druid" and G.GetOwnSpecKey()==own)
G.ResetSelectionToOwnSpec();assert(G.GetSelectedSpec()==own)
current="scaling"
for _,wh in ipairs({{1280,720},{1600,900},{2560,1440},{3840,2160}}) do
 UIParent:SetSize(unpack(wh))
 for _,scale in ipairs({.75,1,1.4}) do
  G.SetUIScale(scale); G.SetActiveTab("gear"); G.RefreshViewport(); Pump()
  assert(G.panel:GetHeight()*G.panel:GetScale()<=wh[2],"too tall")
  assert(G.panel:GetWidth()*G.panel:GetScale()<=wh[1],"too wide")
 end
end
G.SetThemeMode("neutral");G.SetThemeMode("alliance");G.SetThemeMode("horde")
G.SetThemeMode("auto");assert(G.GetActiveTheme()==faction:lower(),"wrong theme")
for _,v in ipairs({20,75,0}) do G.SetUITransparency(v); Pump(); assert(G.panel:GetAlpha()==1-v/100) end
G.SetUIScale(.75);G.SetUIScale(1.4);G.SetUIScale(1);Pump()
return profiles,tests,selects,branch,hover,loot,details
"""
for loc in ('deDE','enUS'):
 vm=LuaRuntime(unpack_returned_tuples=True)
 g=vm.globals();g.locale=loc;g.faction='Alliance' if loc=='deDE' else 'Horde';g.strict=opt.strict
 vm.execute(api); G=vm.table()
 for name,src in parts:
  vm.execute(src,'GrimoireForever',G,name='@'+name)
 try:n,tests_run,choices,branch,hover,loot,details=vm.execute(tests,G)
 except:print(loc,g.current);raise
 print(loc,len(parts),'modules',n,'roles',tests_run,'pages',choices,'menus',branch,'options',hover,'tooltips',loot,'loot events',details,'piece/quest toggles')
 if g.localeWarning: print("Warning: German slash/login string(s) on enUS.")
