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
    for _,bonus in ipairs(set.bonuses) do
        local goal=bonus.count
        local on=worn>=goal
        local text=C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(bonus.spell)
        local title=goal..T(" Teile"," pieces")
        B.item({id=bonus.spell,kind="spell",name=title},text and text~="" and text or title,
            on and T("Aktiv","Active") or T("Ab ","At ")..goal,on and "good" or "dim",nil,title)
    end
    B.link(links[tier] or links.t0)
end
