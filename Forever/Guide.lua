local _,G=...
local B,T=G.FBook,G.FText
local de={
    Agility="Beweglichkeit",Armor="Rüstung",["Attack Power"]="Angriffskraft",["Critical Strike"]="Kritischer Trefferwert",
    Defense="Verteidigung",Dodge="Ausweichen",Avoidance="Vermeidung",Expertise="Waffenkunde",Haste="Tempo",["Healing Power"]="Heilkraft",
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
function B.target(name,goal,actual,percent,explanation)
    if not actual then
        B.row(name,nil,T("Ziel  ","Target  ")..fmt(goal,percent),"gold")
        return
    end
    local delta=actual-goal
    local style=delta<0 and "below" or delta>0 and "over" or "met"
    local difference=style=="met" and T("Erreicht","Met") or (delta>0 and "+" or "−")..fmt(math.abs(delta))
    local right=fmt(actual).." / "..fmt(goal,percent).."    "..difference
    local note=explanation or T("Der goldene Strich markiert das Raid-Ziel. ","The gold line marks the raid target. ")
    if style=="met" then
        note=note..T("Ziel erreicht.","Target reached.")
    else
        local amount=fmt(math.abs(delta))..(percent and T(" Prozentpunkte"," percentage points") or "")
        note=note..amount..(delta<0 and T(" unter dem Ziel."," below target.") or T(" über dem Ziel."," above target."))
    end
    B.meter(name,right,actual/goal,style,note)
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
    B.head(T("Wertepriorität","Stat priority"),g.url:find("method.gg",1,true) and "Method" or "Icy Veins")
    local count=#g.stats
    for i,s in ipairs(g.stats) do
        local note=T("Rang ","Rank ")..i..T(" von "," of ")..count..". "..
            T("Je länger der Balken, desto höher die Priorität. Die Länge zeigt keinen Sollwert.",
              "Longer bars indicate higher priority. Length represents rank, not a stat target.")
        B.meter("|cffe5bf79#"..i.."|r   "..label(s),own and stat(s) or nil,(count-i+1)/count,"rank",note,count)
    end
    if g.hitCap or g.expertiseCap or g.defenseCap then
        local level=readStat(UnitLevel,"player")
        local live=own and level and level>=60
        B.head(T("Ziele gegen Raidbosse","Raid boss targets"),T("Stufe 60","Level 60"))
        if g.hitCap then B.target(hitNames[g.hitType],g.hitCap,live and hit(g.hitType),true) end
        if g.expertiseCap then B.target(label("Expertise"),g.expertiseCap,live and readStat(GetExpertise),true) end
        if g.defenseCap then
            local base,bonus=readStat(UnitDefenseSkill,"player")
            B.target(label("Defense"),g.defenseCap,live and base and bonus and base+bonus)
        end
        if live then
            B.hint(T("Ist / Ziel und Abweichung laut Charakterfenster. Der Goldstrich zeigt das Ziel. Boni für einzelne Zauber können abweichen.",
                     "Current / target and difference from your character sheet. Gold marks the target. Spell-specific bonuses may differ."))
        else
            B.hint(T("Der Live-Vergleich erscheint für deine Klasse ab Stufe 60.",
                     "Live comparisons appear for your own class at level 60."))
        end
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

local stats=CreateFrame("Frame")
for _,name in ipairs({"COMBAT_RATING_UPDATE","PLAYER_DAMAGE_DONE_MODS","PLAYER_TALENT_UPDATE","UPDATE_SHAPESHIFT_FORM","SKILL_LINES_CHANGED"}) do
    stats:RegisterEvent(name)
end
stats:RegisterUnitEvent("UNIT_STATS","player")
stats:SetScript("OnEvent",function()
    if G.GetActiveTab()=="guide" and G.IsOwnClassSelected() then B.schedule() end
end)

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
