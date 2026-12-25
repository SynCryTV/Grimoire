local _,G=...
local B,T=G.FBook,G.FText
local tiers={{"t0",T("T0 · Dungeons","T0 · Dungeons")},{"t05",T("T0.5 · Aufwertung","T0.5 · Upgrade")},{"t1","T1 · Raid"}}
local links={
    t1="https://www.method.gg/wow-forever/all-wow-forever-tier-one-raid-sets-sources-and-quests",
    t0="https://www.method.gg/wow-forever/dungeon-tier-sets-and-full-tier-dungeon-set-quest-chain-guide-in-wow-forever",
}
local function roleName(class,set)
    if set.role=="all" then return T("Alle Rollen","All roles") end
    local names={}
    for _,key in ipairs(G.SPEC_KEYS[class]) do
        local role=key:match("(.+)%-[^%-]+$")
        if ("-"..set.role.."-"):find("-"..role.."-",1,true) then names[#names+1]=G.GetSpecInfo(class,key) end
    end
    return #names>0 and table.concat(names," / ") or set.role
end
function B.dungeon(e) return (G.FDe and e.dungeonDE) or e.dungeon or "" end
function B.quest(e)
    local f=UnitFactionGroup("player")
    local q=e.quest or (f=="Horde" and e.questH) or (f=="Alliance" and e.questA)
    if not q then return end
    local done=C_QuestLog.IsQuestFlaggedCompleted(q)
    local active=C_QuestLog.IsOnQuest(q)
    return q,done,active
end
function B.token(e)
    local _,done,active=B.quest(e)
    local n=G.FCount(e.token)
    local status,tone=T("Marke fehlt","Need token"),"warn"
    if done then status,tone=T("Quest erledigt","Quest complete"),"dim"
    elseif active then status,tone=T("Quest aktiv","On quest"),"gold"
    elseif n>0 then status,tone=T("Marke vorhanden","Have token"),"good" end
    B.item({id=e.token},G.FSource(e),status,tone,nil,G.FSource(e).."\n"..e.questName.." · "..B.dungeon(e))
end
local function details(e,tier,base)
    local q,done,active=B.quest(e)
    if tier=="t1" then B.token(e) end
    if tier=="t05" and base and not G.FHas(e) and not done then
        local status,tone=B.state(base)
        B.item(base,"T0  ·  "..G.FSource(base),status,tone)
    end
    if q then
        local state=done and T("Abgeschlossen","Completed") or active and T("Aktiv","Active") or T("Offen","Open")
        local place=tier=="t1" and B.dungeon(e) or G.FSource(e)
        local title=C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(q)
        B.row(title or e.questName or T("T0.5 abgeben","T0.5 hand-in"),place.."  ·  #"..q,state,done and "good" or "gold",
            nil,nil,(title or e.questName or "").."\n"..place)
    end
    if e.craft then
        local c={id=e.craft,slot=e.slot}
        local status,tone=B.state(c)
        B.item(c,T("Hergestellte Alternative","Crafted alternative"),status,tone)
    end
end
-- The passive bonus records use placeholder art and internal spell names.
-- Only the illustration changes. Tooltips and descriptions use the real bonus.
local effects={}
local function effect(iconSpell,de,en,...)
    local display={iconSpell,T(de,en)}
    for i=1,select("#",...) do effects[select(i,...)]=display end
end
effect(6673,"Angriffskraft","Attack power",9336,30771,30772,1335843)
effect(1459,"Zaubermacht","Spell power",9346,14047,1335846)
effect(19740,"Stärke","Strength",13198,14492)
effect(12051,"Manaregeneration","Mana regeneration",18378)
effect(1126,"Alle Widerstände","All resistances",18679)
effect(139,"Lebensregeneration","Health regeneration",21347)
effect(17,"Schutzschild","Protective shield",27778)
effect(5782,"Furcht","Fear",27780)
effect(13750,"Energiegewinn","Energy gain",27787)
effect(122,"Einfrieren","Freeze",27867)
effect(29166,"Managewinn","Mana gain",450527,450576,450577)
effect(2061,"Heilung beim Zaubern","Healing on cast",450585)
effect(2687,"Heilung und Wut","Healing and rage",450587)
effect(774,"Kraft der Wildnis","Wild energy",450608)
effect(20217,"Magie des Lichts","Divine magic",450625)
effect(403,"Kraft des Sturms","Storm power",450626)
effect(3045,"Tempo","Haste",1300934,1300945,1300951,1300957,1300968)
effect(1130,"Trefferchance","Hit chance",1300940,1300947,1300955,1300956,1300959,1300966)
effect(871,"Verteidigung","Defense",1300942,1300949,1300970)
effect(774,"Willenskraft","Spirit",1300943,1300948,1300954,1300960)
effect(19878,"Gegen Dämonen","Against demons",1301073,1301075,1301094)
effect(1495,"Waffenkunde","Expertise",1301076,1301083,1301096)
effect(2061,"Heilung und Schaden","Healing and damage",1301077,1301080,1301085,1301093)
effect(1494,"Gegen Wildtiere","Against beasts",1301078)
effect(19880,"Gegen Elementare","Against elementals",1301079,1301090,1301092)
effect(879,"Gegen Untote","Against undead",1301084,1301087)
effect(5225,"Gegen Humanoide","Against humanoids",1301088,1301095)
effect(5215,"Verlangsamung entfernen","Snare removal",1302698)
effect(2983,"Bewegungstempo","Movement speed",1302708)
effect(1044,"Bewegungsfreiheit","Root removal",1302712)
effect(72,"Stille","Silence",1302716)
effect(676,"Entwaffnen","Disarm",1302718)
effect(18499,"Entwaffnung aufheben","Disarm removal",1302721)

local abilities={
    [1300975]=16689,[1300999]=2637,[1301005]=5209,[1301006]=20484,[1301012]=1499,[1301013]=2139,
    [1301014]=1022,[1301015]=2878,[1301036]=853,[1301041]=6346,[1301045]=9484,[1301047]=408,
    [1301051]=8512,[1301053]=2484,[1301059]=5394,[1301068]=710,[1301069]=5246,[1301071]=1161,
    [1301242]=5570,[1301247]=1322605,[1301249]=22812,[1301250]=18562,[1301252]=19434,
    [1301488]=12042,[1301694]=20473,[1301697]=25771,[1301702]=20271,[1301703]=402174,
    [1301706]=1309636,[1301708]=2098,[1301709]=17364,[1301711]=16166,[1301713]=1239243,
    [1301715]=1454,[1301721]=2687,[1301722]=12975,
}
local function emblem(row)
    local f=CreateFrame("Frame",nil,row)
    f:SetPoint("LEFT",9,0)
    f:SetSize(38,38)
    local edge=f:CreateTexture(nil,"BACKGROUND")
    edge:SetAllPoints()
    edge:SetTexture("Interface\\Buttons\\WHITE8x8")
    edge:SetGradient("VERTICAL",CreateColor(.52,.32,.13),CreateColor(1,.85,.53))
    local inset=f:CreateTexture(nil,"BORDER")
    inset:SetPoint("TOPLEFT",1,-1)
    inset:SetPoint("BOTTOMRIGHT",-1,1)
    inset:SetColorTexture(.045,.033,.027)
    f.art=f:CreateTexture(nil,"ARTWORK")
    f.art:SetPoint("TOPLEFT",3,-3)
    f.art:SetPoint("BOTTOMRIGHT",-3,3)
    f.art:SetTexCoord(.07,.93,.07,.93)
    local gem=f:CreateTexture(nil,"OVERLAY")
    gem:SetTexture("Interface\\AddOns\\GrimoireForever\\Core\\UI\\Binding")
    gem:SetTexCoord(.006,.079,.006,.079)
    gem:SetSize(10,10)
    gem:SetPoint("CENTER",f,"TOP",0,-1)
    f.check=G.CreateEquippedMark(f)
    return f
end
local function showBonus(bonus,worn,key)
    local id,n=bonus.spell,bonus.count
    local active=worn>=n
    local effectInfo=effects[id]
    local iconSpell=effectInfo and effectInfo[1] or abilities[id]
    if id==1301488 then
        if key=="fire-mage" then iconSpell=11129 elseif key=="frost-mage" then iconSpell=400647 end
    elseif id==1301703 and key=="holy-priest" then iconSpell=401859 end
    local spell=iconSpell and C_Spell.GetSpellInfo(iconSpell)
    local title=effectInfo and effectInfo[2] or (spell and spell.name) or T("Setbonus","Set bonus")
    local needed=n-worn
    local status=active and T("Aktiv","Active") or T("Noch "..needed,needed.." more")
    local description=C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(id)
    if not description or description=="" then description=T("Details im Tooltip","Hover for details") end
    local heading=n..T(" Teile  ·  "," pieces  ·  ")..title
    local row=B.row(heading,description,status,active and "good" or "dim",nil,nil,heading,"bonus")
    row.entry={kind="spell",id=id}
    row.emblem=row.emblem or emblem(row)
    local f=row.emblem
    if spell and spell.iconID then
        f.art:SetTexture(spell.iconID)
        f.art:SetTexCoord(.07,.93,.07,.93)
    else
        G.SetSigil(f.art,9)
    end
    f:SetAlpha(active and 1 or .74)
    f.check:SetShown(active)
    if active then row.bg:SetColorTexture(.70,.47,.16,.13) end
    f:Show()
end
function B.pages.sets(class,key,opt)
    local tier=opt.tier or "t05"
    local set,sets,index=G.FSet(class,key,tier,opt)
    local roles={{0,T("Nach Rolle","By role")}}
    for i,s in ipairs(sets) do roles[#roles+1]={i,roleName(class,s)} end
    B.pair(tiers,tier,function(v) opt.tier=v; opt.piece=nil end,roles,opt["set"..tier] or 0,
        function(v) opt["set"..tier]=v~=0 and v or nil; opt.piece=nil end)
    local bases,slots={},{}
    local have,worn=0,0
    for _,e in ipairs(G.FSets[class].t0[1].items) do bases[e.id]=e end
    for _,variant in ipairs(sets) do
        if variant.setID==set.setID then
            for _,e in ipairs(variant.items) do
                local slot=G.FEquipped(e)
                if slot and not slots[slot] then slots[slot]=true; worn=worn+1 end
            end
        end
    end
    for _,e in ipairs(set.items) do if G.FHas(e) then have=have+1 end end
    B.head(set.label,have.." / "..#set.items.."  "..T("im Besitz","owned"),have,#set.items)
    B.row(roleName(class,sets[index]),nil,worn.."  "..T("angelegt","equipped"),"good")
    if tier=="t05" then
        B.hint(T("Klicke für das T0-Teil und die Abgabequest deiner Fraktion. Andere Rollen desselben Sets zählen für die Boni mit.",
                 "Click for the base piece and faction turn-in. Other roles sharing the same set count toward bonuses."))
    elseif tier=="t1" then
        B.hint(T("Klicke für Marke, Aufgabe und mögliche hergestellte Alternative.","Click for the token, quest and available crafted alternative."))
    end
    local last
    for _,e in ipairs(set.items) do
        if tier=="t05" and e.step~=last then
            last=e.step
            B.head(T("Schritt ","Stage ")..last.." / 4")
        end
        local status,tone=B.state(e)
        local source=G.FSource(e)
        local _,done,active=B.quest(e)
        if e.base then
            source=G.FSource(bases[e.base])
            if not G.FHas(e) and G.FCount(e.base)>0 then status,tone=T("T0 vorhanden","Have T0"),"gold" end
        elseif e.token and not G.FHas(e) and G.FCount(e.token)>0 then status,tone=T("Marke vorhanden","Have token"),"gold" end
        if not G.FHas(e) then
            if done then status,tone=T("Quest erledigt","Quest complete"),"dim"
            elseif active then status,tone=T("Quest aktiv","On quest"),"gold" end
        end
        local detail=G.FSlot(e.slot).."  ·  "..source
        if tier=="t0" then
            B.item(e,detail,status,tone)
        else
            local open=opt.piece==e.id
            B.item(e,detail,(open and "−  " or "+  ")..status,tone,function()
                opt.piece=not open and e.id or nil
                B.refresh()
            end)
            if open then details(e,tier,bases[e.base]) end
        end
    end
    B.head(T("Setboni","Set bonuses"),worn.." / "..#set.items,worn,#set.items)
    for _,bonus in ipairs(set.bonuses) do showBonus(bonus,worn,key) end
    B.link(links[tier] or links.t0)
end
