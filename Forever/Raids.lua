local _,G=...
local B,T=G.FBook,G.FText
local raids={
    {"Barrow Deeps",T("Tiefengrabhügel","Barrow Deeps"),10,8,T("Hyjal, Winterquell oder Blackmaw Hold","Mount Hyjal, Winterspring or Blackmaw Hold")},
    {"Hyjal Summit",T("Hyjalgipfel","Hyjal Summit"),20,13,T("Hyjal · Nordrassil","Mount Hyjal · Nordrassil")},
    {"Onyxia",T("Onyxias Hort","Onyxia’s Lair"),40,1,T("Düstermarschen","Dustwallow Marsh")},
}
local damage=Enum and Enum.Damageclass or {}
local fire,nature=damage.Fire or 2,damage.Nature or 3
local schools={
    [fire]={label=T("Feuerwiderstand","Fire resistance"),short=T("Feuer","Fire"),
        buff=T("Aura des Feuerwiderstands oder Totem des Feuerwiderstands","Fire Resistance Aura or Fire Resistance Totem")},
    [nature]={label=T("Naturwiderstand","Nature resistance"),short=T("Natur","Nature"),
        buff=T("Aspekt der Wildnis oder Totem des Naturwiderstands","Aspect of the Wild or Nature Resistance Totem")},
}
-- The max-rank party buffs (19900/10538, 20190/10601) grant 60.
-- This comparison is a planning aid, not a gear check or an attunement.
local baseline=60
for _,s in pairs(schools) do
    s.options={}
    for _,v in ipairs({30,50,60,75,100,125,150,175,200,250,300,315}) do
        local text=s.short.."  ·  "..v..(v==baseline and " (Buff)" or "")
        s.options[#s.options+1]={v,text}
    end
end
local function resistances(raid,opt)
    if not UnitResistance then return end
    opt.resists=opt.resists or {}
    local goals=opt.resists[raid] or {}
    opt.resists[raid]=goals
    local first,second=fire,nature
    if raid~="Onyxia" then first,second=nature,fire end
    B.head(T("Deine Widerstände","Your resistances"),T("Ist / Ziel","Current / target"))
    for _,id in ipairs({first,second}) do
        local s=schools[id]
        -- Match the effective resistance displayed by the Forever character sheet.
        local _,_,actual=UnitResistance("player",id)
        if (issecretvalue and issecretvalue(actual)) or type(actual)~="number" then actual=nil end
        local note=s.buff..T(" gewährt auf höchstem Rang +60. "," adds 60 at maximum rank. ")
        B.target(s.label,goals[id] or baseline,actual,false,note)
    end
    B.pair(schools[first].options,goals[first] or baseline,function(v) goals[first]=v end,
           schools[second].options,goals[second] or baseline,function(v) goals[second]=v end)
    B.hint(T("60 entspricht einem Raidbuff auf höchstem Rang und dient als Orientierung. Du kannst beide Ziele je Raid und Rolle ändern.",
             "60 is the value of a max-rank raid buff. You can adjust both targets for each raid and role."))
end
local resists=CreateFrame("Frame")
resists:RegisterUnitEvent("UNIT_RESISTANCES","player")
resists:SetScript("OnEvent",function()
    if G.GetActiveTab()=="raids" then B.schedule() end
end)
local places={
    {"Blackrock Depths",T("Schwarzfelstiefen","Blackrock Depths")},
    {"Blackrock Spire",T("Schwarzfelsspitze","Blackrock Spire"),"UBRS","LBRS"},
    {"Stratholme","Stratholme"},{"Scholomance","Scholomance"},
    {"Dire Maul",T("Düsterbruch","Dire Maul")},{"Shaper's Terrace",T("Terrasse des Formers","Shaper's Terrace")},
    {"Blackmaw Hold","Blackmaw Hold"},{"Maraudon","Maraudon"},{"Sunken Temple",T("Versunkener Tempel","Sunken Temple")},
    {"Pix Xizzix","Pix Xizzix"},
}
local function location(s,p)
    if s:find(p[1],1,true) then return true end
    for i=3,#p do if s:find(p[i],1,true) then return true end end
end
local function plan(class,key,opt)
    B.build(key,opt)
    local destinations={{"all",T("Alle Ziele","All destinations")}}
    for _,p in ipairs(places) do destinations[#destinations+1]=p end
    B.choose(destinations,opt.place or "all",function(k) opt.place=k end)
    local tier=G.FSet(class,key,"t1",opt)
    local total=0
    for _,p in ipairs(places) do
        if not opt.place or opt.place=="all" or opt.place==p[1] then
            local goals,seen={},{}
            local function add(e,detail,alt)
                if not seen[e.id] then
                    seen[e.id]=true
                    goals[#goals+1]={e,detail,alt}
                end
            end
            for _,e in ipairs(tier.items) do
                local _,done,active=B.quest(e)
                if not done and not G.FHas(e) and (active or G.FCount(e.token)>0) and location(e.dungeon,p) then
                    add(e,"T1 · "..B.dungeon(e).." · "..e.questName,T("Quest","Quest"))
                end
            end
            for _,e in ipairs(G.FSets[class].t0[1].items) do
                if location(e.dungeon,p) and not G.FHas(e) then
                    local upgraded=false
                    for _,s in ipairs(G.FSets[class].t05) do
                        for _,up in ipairs(s.items) do
                            if up.base==e.id and (G.FHas(up) or select(2,B.quest(up))) then upgraded=true end
                        end
                    end
                    if not upgraded then add(e,G.FSource(e),"T0") end
                end
            end
            local list=G.FList(key,opt)
            for _,stage in ipairs({{"raid","Raid"},{"pre","Pre-Raid"},{"budget",T("Einstieg","Budget")}}) do
                for _,e in ipairs(list[stage[1]]) do
                    if location(e.source,p) and not G.FHas(e) and not e.source:find("T0.5 Upgrade",1,true) then
                        add(e,G.FSource(e),stage[2])
                    end
                end
            end
            if #goals>0 then
                total=total+#goals
                B.head(p[2],tostring(#goals))
                for _,g in ipairs(goals) do B.item(g[1],g[2],g[3],"gold") end
            end
        end
    end
    if total==0 then B.hint(T("Für diese Auswahl gibt es keine offenen Ziele.","No outstanding goals for this selection.")) end
    B.hint(T("Offene T0-Teile, Ausrüstung aus allen drei Listen und T1-Aufgaben mit Marke oder aktiver Quest. Die Bank bleibt außen vor.",
             "Missing T0 pieces, gear across all three lists and T1 goals with a token or active quest. Bank items are excluded."))
end
function B.pages.raids(class,key,opt)
    B.choose({{"raids",T("Schlachtzüge","Raids")},{"farm",T("Farmplan · Dungeons","Dungeon planner")}},
        opt.route or "raids",function(v) opt.route=v end)
    if opt.route=="farm" then plan(class,key,opt); return end
    B.choose(raids,opt.raid or raids[1][1],function(v) opt.raid=v end)
    local r=raids[1]
    for _,a in ipairs(raids) do if opt.raid==a[1] then r=a end end
    B.head(r[2],r[3]..T(" Spieler"," players").."  ·  "..r[4]..(r[4]==1 and " Boss" or T(" Bosse"," bosses")))
    B.row(r[5],nil,T("Stufe 60","Level 60"))
    if r[1]=="Onyxia" then
        local amulet={id=16309,slot="neck",name="Drakefire Amulet"}
        local status,tone=B.state(amulet)
        B.item(amulet,T("Zugang · Amulett mitführen","Attunement · carry the amulet"),status,tone)
    end
    resistances(r[1],opt)
    local tier=G.FSet(class,key,"t1",opt)
    B.head(T("T1 · Marken","T1 · Tokens"),tier.label)
    local tokens={}
    for _,e in ipairs(tier.items) do
        if location(e.source,r) then
            tokens[e.id]=true
            local status,tone=B.state(e)
            B.item(e,G.FSlot(e.slot).."  ·  "..B.dungeon(e),status,tone,function()
                opt.tier,opt.piece="t1",e.id
                G.SetActiveTab("sets")
            end,e.questName.." · "..B.dungeon(e))
            if not G.FHas(e) then B.token(e) end
        end
    end
    B.head(T("Weitere Raidempfehlungen","Other raid picks"),"Icy Veins")
    local count=0
    for _,e in ipairs(G.FList(key,opt).raid) do
        if location(e.source,r) and not tokens[e.id] then
            count=count+1
            local status,tone=B.state(e)
            B.item(e,G.FSlot(e.slot).."  ·  "..G.FSource(e),status,tone)
        end
    end
    if count==0 then B.hint(T("Keine weiteren Empfehlungen für diese Rolle.","No further picks for this role.")) end
    B.link(r[1]=="Onyxia" and "https://www.icy-veins.com/wow-forever/onyxia-attunement" or
        "https://www.method.gg/wow-forever/all-wow-forever-tier-one-raid-sets-sources-and-quests")
end
