local _,G=...
local B,T=G.FBook,G.FText
local de={
    Agility="Beweglichkeit",Armor="Rüstung",["Attack Power"]="Angriffskraft",["Critical Strike"]="Kritischer Trefferwert",
    Defense="Verteidigung",Dodge="Ausweichen",Expertise="Waffenkunde",Haste="Tempo",["Healing Power"]="Heilkraft",
    Hit="Trefferchance",Intellect="Intelligenz",MP5="Mana je 5 Sek.",["Spell Pierce"]="Zauberdurchschlag",
    ["Spell Power"]="Zaubermacht",Spirit="Willenskraft",Stamina="Ausdauer",Strength="Stärke",
    ["Weapon DPS"]="Waffen-DPS",["Weapon Damage"]="Waffenschaden",["Weapon Skill"]="Waffenfertigkeit",
    ["1H Weapon"]="Einhandwaffe",["2H Weapon"]="Zweihandwaffe",Back="Rücken",Chest="Brust",Feet="Füße",Hands="Hände",
    Head="Kopf",Legs="Beine",["Main Hand"]="Waffenhand",Neck="Hals",["Off Hand"]="Schildhand",Shield="Schild",
    Shoulders="Schultern",Weapon="Waffe",Wrist="Handgelenke",Elixir="Elixier",Flask="Fläschchen",Food="Essen",
    Other="Sonstiges",Potion="Trank",["Weapon Buff"]="Waffenverstärkung",
}
local function label(s) return (G.FDe and de[s]) or s end
local function guide(key,opt)
    local builds=G.FGuideVariants and G.FGuideVariants[key]
    return (builds and builds[opt.variant]) or G.FGuide[key]
end
local function number(n)
    return (not issecretvalue or not issecretvalue(n)) and type(n)=="number"
end
local function readStat(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b=pcall(fn,...)
    if ok and number(a) then return a,number(b) and b or nil end
end
local hitNames={spell=T("Zaubertreffer","Spell hit"),ranged=T("Fernkampftreffer","Ranged hit"),melee=T("Nahkampftreffer","Melee hit")}
local function hit(kind)
    local id,fn
    if kind=="spell" then id,fn=CR_HIT_SPELL,GetSpellHitModifier
    elseif kind=="ranged" then id,fn=CR_HIT_RANGED,GetRangedHitModifier
    elseif kind=="melee" then id,fn=CR_HIT_MELEE,GetHitModifier end
    if not id then return end
    local base,bonus=readStat(GetCombatRatingBonus,id),readStat(fn)
    if base and bonus then return base+bonus end
end
local function fmt(n,percent)
    local text=string.format("%.2f",n):gsub("0+$",""):gsub("%.$","")
    return (G.FDe and text:gsub("%.",",") or text)..(percent and "%" or "")
end
local function target(name,goal,actual,percent)
    local right=fmt(goal,percent)
    if actual then right=fmt(actual,percent).." / "..right end
    B.head(name,right,actual,goal)
end
local indices={Strength=1,Agility=2,Stamina=3,Intellect=4,Spirit=5}
local function stat(s)
    if indices[s] then
        local _,n=readStat(UnitStat,"player",indices[s])
        return n and fmt(n)
    elseif s=="Healing Power" then
        local n=readStat(GetSpellBonusHealing)
        return n and fmt(n)
    elseif s=="Dodge" then
        local n=readStat(GetDodgeChance)
        return n and fmt(n,true)
    end
end
function B.pages.guide(class,key,opt)
    B.build(key,opt)
    local g=guide(key,opt)
    local own=G.IsOwnClassSelected()
    if own then
        B.hint(T("Wähle oben deine Rolle. Sie wird für diese Talentgruppe gespeichert.","Choose your role above. Grimoire remembers it for this talent group."))
    end
    B.head(T("Wertepriorität","Stat priority"),"Icy Veins")
    for i,s in ipairs(g.stats) do B.row(i.."    "..label(s),nil,own and stat(s) or nil,"good") end
    if g.hitCap or g.expertiseCap or g.defenseCap then
        local level=readStat(UnitLevel,"player")
        local live=own and level and level>=60
        B.head(T("Ziele gegen Raidbosse","Raid boss targets"),T("Stufe 60","Level 60"))
        if g.hitCap then target(hitNames[g.hitType],g.hitCap,live and hit(g.hitType),true) end
        if g.expertiseCap then target(label("Expertise"),g.expertiseCap,live and readStat(GetExpertise),true) end
        if g.defenseCap then
            local base,bonus=readStat(UnitDefenseSkill,"player")
            target(label("Defense"),g.defenseCap,live and base and bonus and base+bonus)
        end
        B.hint(T("Richtwerte für Bosskämpfe. Der Vergleich nutzt die Werte des Charakterfensters. Boni für einzelne Zauber können abweichen.",
                 "Boss targets use character sheet values. Bonuses limited to specific abilities may differ."))
    end
    B.head(T("Dein nächster Schritt","Next steps"))
    for _,p in ipairs({{"budget",T("Einstieg","Budget")},{"pre","Pre-Raid"},{"raid","Raid"}}) do
        local seen,owned,items={},0,G.FList(key,opt)[p[1]]
        for _,e in ipairs(items) do
            seen[e.id]=(seen[e.id] or 0)+1
            if not e.bonus and (G.FCount(e.id)>=seen[e.id] or (seen[e.id]==1 and G.FEquipped(e))) then owned=owned+1 end
        end
        B.row(p[2],nil,owned.." / "..#items.."   ›","gold",nil,function()
            opt.phase,opt.filter=p[1],"all"
            G.SetActiveTab("gear")
        end)
    end
    B.link(g.url)
end

function B.search(id)
    local name=C_Item.GetItemNameByID(id)
    local ok,msg=G.FSearch(name)
    if not ok then print("|cffe5bf79Grimoire Forever|r  "..G.L(msg)) end
end
local sections={{"all",T("Alles","All")},{"enchants",T("Verzauberungen","Enchants")},{"consumables",T("Verbrauchsgüter","Consumables")}}
function B.pages.prep(_,key,opt)
    B.build(key,opt)
    local g=guide(key,opt)
    B.pair(sections,opt.prep or "all",function(v) opt.prep=v end,
        {{"show",T("Alle Empfehlungen","All picks")},{"missing",T("Fehlender Vorrat","Out of stock")}},
        opt.stock or "show",function(v) opt.stock=v end)
    B.hint(T("Mit geöffnetem Auktionshaus startet ein Klick die Suche. Verzauberungszauber sind keine Taschengegenstände.",
             "Click an item with the Auction House open to search. Enchant spells have no bag count."))
    for i=2,3 do
        local id,title=unpack(sections[i])
        if not opt.prep or opt.prep=="all" or opt.prep==id then
            local items={}
            for _,e in ipairs(g[id]) do
                if opt.stock~="missing" or (e.kind~="spell" and G.FCount(e.id)==0) then items[#items+1]=e end
            end
            B.head(title,"Method")
            if #items==0 then B.hint(T("Keine passenden Gegenstände.","No matching items.")) end
            for _,e in ipairs(items) do
                if e.kind=="spell" then
                    B.item(e,label(e.slot),T("Zauber","Spell"),"dim")
                else
                    local n=G.FCount(e.id)
                    B.item(e,label(e.slot),G.db.showBagCounts and G.L("In Tasche: %d"):format(n) or "",n>0 and "good" or "warn",
                        function() B.search(e.id) end,label(e.slot).."  ·  "..T("Im Auktionshaus suchen","Search the Auction House"))
                end
            end
        end
    end
    B.link(g.upgradesUrl)
end
