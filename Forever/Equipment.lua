local _, G = ...
local B,T=G.FBook,G.FText
local phases={{"budget",T("Günstiger Einstieg","Budget")},{"pre","Pre-Raid"},{"raid","Raid · Phase 1"}}
local filters={{"all",T("Alle Plätze","All slots")},{"need",T("Fehlende Teile","Missing pieces")},{"owned",T("Im Besitz","Owned")}}
local builds={
    ["feral-tank-druid"]=T("Schutz","Mitigation"), ["protection-warrior"]=T("Ausgewogen","Balanced"),
    ["retribution-paladin"]="Unsealed Wrath",["survival-hunter"]="Weaving",
    threat=T("Bedrohung","Threat"),mitigation=T("Schutz","Mitigation"),melee=T("Nahkampf","Melee"),shockadin="Shockadin",
}
local function phase(opt) return opt.phase or "pre" end
function B.build(key,opt)
    local variants=G.FGearVariants[key]
    if variants then
        local items={{"standard",builds[key]}}
        for _,id in ipairs({"threat","mitigation","shockadin","melee"}) do
            if variants[id] then items[#items+1]={id,builds[id]} end
        end
        B.choose(items,opt.variant or "standard",function(v) opt.variant=v end)
    end
end
local function present(row,used)
    used[row.id]=(used[row.id] or 0)+1
    return G.FCount(row.id)>=used[row.id] or (used[row.id]==1 and G.FEquipped(row))
end
local function show(key,opt,trinket)
    B.pair(phases,phase(opt),function(k) opt.phase=k end, filters,opt.filter or "all",function(k) opt.filter=k end)
    B.build(key,opt)
    local entries=G.FList(key,opt)[phase(opt)] or {}
    local used,found,owned,display={},0,0,{}
    opt.star=opt.star or {}
    for _,e in ipairs(entries) do
        if not trinket or e.slot:match("^trinket") then
            local have=present(e,used)
            found=found+1
            if have and not e.bonus then owned=owned+1 end
            if opt.filter=="owned" and have or opt.filter=="need" and (not have or e.bonus)
                    or opt.filter~="need" and opt.filter~="owned" then
                display[#display+1]={item=e,have=have}
            end
        end
    end
    B.head(trinket and T("Schmuckstücke","Trinkets") or T("Ausrüstung","Equipment"),
        owned.." / "..found.."  ·  Icy Veins",owned,found)
    if #display==0 then B.hint(T("Keine weiteren Treffer für diesen Filter.","No more items match this filter.")) end
    local suffix
    for _,result in ipairs(display) do
        local e=result.item
        local status,tone=B.state(e)
        if not result.have then status,tone=T("Fehlt","Missing"),"warn" end
        if e.bonus then
            suffix=true
            if result.have then status,tone=T("Zusatz prüfen","Check suffix"),"warn" end
        end
        local detail=G.FSlot(e.slot).."  ·  "..G.FSource(e)
        local extra=e.bonus and ("\n"..e.name) or ""
        if opt.star[e.id] then status="S+  "..status end
        local slot=G.FEquipped(e)
        local note=detail..extra
        if slot and not e.bonus then note=note.."\n"..T("Angelegt","Equipped") end
        B.item(e,detail,status,tone,trinket and function()
            opt.star[e.id]=not opt.star[e.id] or nil
            B.refresh()
        end or nil,note)
    end
    if suffix then B.hint(T("Bei zufälligen Zusätzen steht die benötigte Variante im Tooltip. Das Basisitem allein zählt nicht.","For random suffixes the tooltip shows the required variant. Base items alone do not count.")) end
    if trinket then
        B.hint(T("Klicke auf ein Schmuckstück für eine persönliche S+-Markierung. Die Liste zeigt Empfehlungen für die gewählte Phase.","Click a trinket to toggle your personal S+ mark. Picks follow your selected phase."))
        local seen,alternatives={},{}
        for _,e in ipairs(entries) do seen[e.id]=true end
        for _,p in ipairs(phases) do
            for _,e in ipairs(G.FList(key,opt)[p[1]] or {}) do
                if e.slot:match("^trinket") and not seen[e.id] then
                    seen[e.id]=true
                    alternatives[#alternatives+1]={e,p[2]}
                end
            end
        end
        if #alternatives>0 then B.head(T("Andere Ausrüstungsstufen","Other gear stages")) end
        for _,data in ipairs(alternatives) do
            local e=data[1]
            local status,tone=B.state(e)
            B.item(e,data[2].."  ·  "..G.FSource(e),(opt.star[e.id] and "S+  " or "")..status,tone,
                function() opt.star[e.id]=not opt.star[e.id] or nil; B.refresh() end)
        end
    end
    if G.FGearUrls[key] then B.link(G.FGearUrls[key]) end
end
function B.pages.gear(_,key,opt) show(key,opt,false) end
function B.pages.trinkets(_,key,opt) show(key,opt,true) end

-- Only personal loot. Browsing another class must never change this watch.
local events=CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_LOOT")
events:SetScript("OnEvent",function(_,_,msg,author,_,_,_,_,_,_,_,_,_,guid)
    if not G.charDB or not G.db.showDropAlerts or type(msg)~="string" then return end
    if issecretvalue and (issecretvalue(msg) or issecretvalue(guid) or issecretvalue(author)) then return end
    if guid and guid~="" then
        if guid~=UnitGUID("player") then return end
    elseif not author or author=="" or (author~=UnitName("player") and author~=GetUnitName("player",true)) then return end
    local id=tonumber(msg:match("|Hitem:(%d+)"))
    if not id then return end
    local _,class=UnitClass("player")
    local key=G.GetOwnSpecKey()
    local opt=G.FOptions(key)
    local match
    for _,e in ipairs(G.FList(key,opt)[phase(opt)] or {}) do
        if id==e.id then match=e.bonus and e.name or "BiS · "..G.FSlot(e.slot); break end
    end
    local tier=G.FSet(class,key,"t1",opt)
    for _,e in ipairs(tier and tier.items or {}) do
        if id==e.token then match="T1 · "..G.FSlot(e.slot).." · "..((G.FDe and e.dungeonDE) or e.dungeon); break end
    end
    if match then print("|cffe5bf79Grimoire Forever|r  "..match.."  "..B.itemName(id)) end
end)
