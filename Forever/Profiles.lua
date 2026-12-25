local _, G = ...
G.FDe = G.GetLanguage() == "deDE"
function G.FText(de,en) return G.FDe and de or en end

-- A Forever talent group identifies a loadout, not a unique combat role.
local profiles = {
    DRUID={{"feral-dps","Wildheit · Katze","Feral · Cat"},{"feral-tank","Wildheit · Bär","Feral · Bear"},{"balance","Gleichgewicht","Balance"},{"restoration","Wiederherstellung","Restoration"}},
    HUNTER={{"beast-mastery","Tierherrschaft","Beast Mastery"},{"marksmanship","Treffsicherheit","Marksmanship"},{"survival","Überleben","Survival"}},
    MAGE={{"frost","Frost","Frost"},{"arcane","Arkan","Arcane"},{"fire","Feuer","Fire"}},
    PALADIN={{"holy","Heilig","Holy"},{"protection","Schutz","Protection"},{"retribution","Vergeltung","Retribution"}},
    PRIEST={{"discipline","Disziplin","Discipline"},{"holy","Heilig","Holy"},{"shadow","Schatten","Shadow"}},
    ROGUE={{"combat","Kampf","Combat"},{"assassination","Meucheln","Assassination"},{"subtlety","Täuschung","Subtlety"}},
    SHAMAN={{"elemental","Elementar","Elemental"},{"enhancement","Verstärkung","Enhancement"},{"restoration","Wiederherstellung","Restoration"}},
    WARLOCK={{"affliction","Gebrechen","Affliction"},{"demonology","Dämonologie","Demonology"},{"destruction","Zerstörung","Destruction"}},
    WARRIOR={{"fury","Furor","Fury"},{"arms","Waffen","Arms"},{"protection","Schutz","Protection"}},
}
G.FClassOrder = {"DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"}
G.SPEC_KEYS = {}
local names = {}
for class, entries in pairs(profiles) do
    local keys = {}
    G.SPEC_KEYS[class] = keys
    for i, p in ipairs(entries) do
        keys[i] = p[1].."-"..class:lower()
        names[keys[i]] = G.FText(p[2],p[3])
    end
end
function G.GetClassDisplayName(class)
    return (LOCALIZED_CLASS_NAMES_MALE or {})[class] or class
end
function G.GetClassIconMarkup(class,size)
    return "|A:classicon-"..class:lower()..":"..size..":"..size.."|a "
end
function G.GetSpecInfo(_,key) return names[key] end
function G.GetSpecIconMarkup() return "" end
function G.FGroup()
    return C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup() or 1
end
function G.FSaveRole(class,key)
    if class == select(2,UnitClass("player")) and G.charDB and names[key] then
        G.charDB.roles = G.charDB.roles or {}
        G.charDB.roles[G.FGroup()] = key
    end
end
function G.GetOwnSpecKey()
    local _,class = UnitClass("player")
    local saved = G.charDB and G.charDB.roles and G.charDB.roles[G.FGroup()]
    for _,key in ipairs(G.SPEC_KEYS[class] or {}) do if saved == key then return key end end
    return (G.SPEC_KEYS[class] or G.SPEC_KEYS.WARRIOR)[1]
end
function G.FOptions(key)
    local configs = G.charDB.forever
    if not configs then configs = {}; G.charDB.forever = configs end
    if not configs[key] then configs[key] = {} end
    return configs[key]
end
function G.FList(key, opt)
    local subs = G.FGearVariants and G.FGearVariants[key]
    return (subs and subs[opt.variant]) or G.FGear[key] or {}
end
local slotNames = {
    head="HEAD",neck="NECK",shoulder="SHOULDER",back="CLOAK",chest="CHEST",wrist="WRIST",hands="HAND",
    waist="WAIST",legs="LEGS",feet="FEET",ring1="FINGER",ring2="FINGER",mainhand="WEAPONMAINHAND",
    offhand="WEAPONOFFHAND",ranged="RANGED",trinket1="TRINKET",trinket2="TRINKET",
}
function G.FSlot(key)
    return _G["INVTYPE_"..(slotNames[key] or "")] or key or ""
end
local paired = {ring1={11,12},ring2={12,11},trinket1={13,14},trinket2={14,13},mainhand={16,17},offhand={17,16}}
local slotID = {head=1,neck=2,shoulder=3,chest=5,waist=6,legs=7,feet=8,wrist=9,hands=10,back=15,ranged=18}
local function same(e,id) return id and (id == e.id or id == e.craft) end
function G.FEquipped(e)
    local slot=slotID[e.slot]
    if slot then
        if same(e,GetInventoryItemID("player",slot)) then return slot end
    elseif paired[e.slot] then
        for _,id in ipairs(paired[e.slot]) do
            if same(e,GetInventoryItemID("player",id)) then return id end
        end
    end
end
function G.FCount(id)
    if not id then return 0 end
    return C_Item.GetItemCount(id,false,false,false,false) or 0
end
function G.FHas(e)
    return G.FEquipped(e) or G.FCount(e.id)>0 or G.FCount(e.craft)>0
end
function G.FSet(class,key,tier,opt)
    local sets = (G.FSets[class] or {})[tier] or {}
    local role = key:match("(.+)%-[^%-]+$") or key
    local manual = opt["set"..tier]
    if manual and sets[manual] then return sets[manual],sets,manual end
    for i,s in ipairs(sets) do
        if s.role==role or s.role=='all' or ("-"..(s.role or "").."-"):find("-"..role.."-",1,true) then
            return s,sets,i
        end
    end
    return sets[1],sets,1
end
function G.FSource(e) return (G.FDe and e.sourceDE) or e.source or "" end
