local _, G = ...
local T, W = G.FText, G.PAGE_WIDTH
local book = CreateFrame("Frame", nil, G.content)
book:SetPoint("TOPLEFT")
book:SetWidth(W)
local rows, menus, asks = {}, {}, {}
local B = {pages={}}
G.FBook = B
local rowCount,menuCount,y
local tick = "|TInterface\\RaidFrame\\ReadyCheck-Ready:15:15|t "
local palette = {
    plain={.91,.89,.85}, dim={.74,.72,.69}, good={.59,.88,.77}, warn={1,.72,.41}, gold={.94,.80,.55},
}
local function color(font,key)
    font:SetTextColor(unpack(palette[key] or palette.plain))
end
local function label(parent,size,serif)
    local f=G.Label(parent,"GameFontHighlight",size,serif)
    f:SetJustifyH("LEFT")
    f:SetWordWrap(false)
    return f
end
local function entered(self)
    local e=self.entry
    if not self.note and not e then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    if e and e.kind=="spell" then
        GameTooltip:SetSpellByID(e.id)
    elseif e then
        local slot=G.FEquipped(e)
        if slot then GameTooltip:SetInventoryItem("player",slot)
        else GameTooltip:SetItemByID(e.id) end
    else GameTooltip:SetText(self.heading:GetText()) end
    if self.note then GameTooltip:AddLine(self.note, .93,.81,.62,true) end
    GameTooltip:Show()
end
local function newRow()
    local r=CreateFrame("Button",nil,book)
    r:SetWidth(W)
    r:RegisterForClicks("LeftButtonUp","RightButtonUp")
    local bg=r:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    r.bg=bg
    r.highlight=r:CreateTexture(nil,"BORDER")
    r.highlight:SetAllPoints()
    r.highlight:SetColorTexture(1,.76,.35)
    G.SoftHighlight(r,r.highlight,0,.088)
    r.bar=r:CreateTexture(nil,"ARTWORK")
    r.bar:SetPoint("BOTTOMLEFT",0,0)
    r.bar:SetHeight(2)
    r.icon=r:CreateTexture(nil,"ARTWORK")
    r.icon:SetPoint("LEFT",6,0)
    r.icon:SetSize(28,28)
    r.icon:SetTexCoord(.07,.93,.07,.93)
    r.heading=label(r,14)
    r.detail=label(r,12)
    r.indicator=label(r,12)
    r.indicator:SetJustifyH("RIGHT")
    r:HookScript("OnEnter",entered)
    r:HookScript("OnLeave",GameTooltip_Hide)
    r:SetScript("OnClick",function(self,button)
        local e=self.entry
        if e and e.kind~="spell" and IsModifiedClick("CHATLINK") then
            local link=select(2,C_Item.GetItemInfo(e.id))
            if link then HandleModifiedItemClick(link) end
        elseif self.action then
            GameTooltip:Hide()
            self.action(button)
        end
    end)
    return r
end
function B.row(title,detail,right,tone,texture,action,note,kind)
    rowCount=rowCount+1
    local r=rows[rowCount] or newRow()
    rows[rowCount]=r
    local head=kind=="head"
    if head and y>0 then y=y+6 end
    local meter,bonus=kind=="meter",kind=="bonus"
    local h=meter and 38 or (detail and detail~="") and 40 or 27
    if r.meter and not meter then r.meter.track:Hide() end
    if r.emblem and not bonus then r.emblem:Hide() end
    local x=bonus and 56 or texture and 42 or 9
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT",0,-y)
    r:SetHeight(h)
    r.bg:SetColorTexture(head and .58 or .62,head and .39 or .53,.33,head and .21 or rowCount%2==0 and .083 or .035)
    r.icon:SetShown(texture~=nil)
    if texture then r.icon:SetTexture(texture) end
    r.indicator:ClearAllPoints()
    if bonus then r.indicator:SetPoint("TOPRIGHT",-8,-7)
    else r.indicator:SetPoint("RIGHT",-8,meter and 7 or 0) end
    r.indicator:SetWidth(0)
    r.indicator:SetText(right or "")
    color(r.indicator,tone or "gold")
    local space=math.min(155,math.ceil(r.indicator:GetStringWidth())+2)
    r.indicator:SetWidth(math.max(1,space))
    r.heading:ClearAllPoints()
    if bonus then r.heading:SetPoint("TOPLEFT",x,-6)
    else r.heading:SetPoint("LEFT",r,"LEFT",x,h>27 and 7 or 0) end
    r.heading:SetWidth(W-x-space-18)
    G.Font(r.heading,head and 15 or 14,head)
    r.heading:SetText(title or "")
    color(r.heading,(head or bonus) and "gold" or "plain")
    r.detail:ClearAllPoints()
    if bonus then r.detail:SetPoint("TOPLEFT",x,-24)
    else r.detail:SetPoint("BOTTOMLEFT",x,4) end
    r.detail:SetWidth(bonus and W-x-10 or W-x-space-18)
    r.detail:SetWordWrap(bonus)
    r.detail:SetText(detail or "")
    color(r.detail,bonus and "plain" or "dim")
    if bonus then
        h=math.max(54,math.ceil(r.detail:GetStringHeight())+32)
        r:SetHeight(h)
    end
    r.action,r.note,r.entry=action,note,nil
    r:EnableMouse(action~=nil or note~=nil)
    r.bar:Hide()
    r:Show()
    y=y+h+1
    return r
end
-- Guide rows share the book's row pool. Ranks have discrete steps, measured
-- stats have a continuous scale with 30% headroom past the gold target.
local meterWidth=W-20
local headroom=1.30
local meterInk={
    rank={.87,.66,.36}, below={.91,.47,.33}, met={.39,.82,.68}, over={.36,.66,.93},
}
local function newMeter(row)
    local track=CreateFrame("Frame",nil,row)
    track:SetPoint("BOTTOMLEFT",9,6)
    track:SetSize(meterWidth+2,9)
    local edge=track:CreateTexture(nil,"BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(.54,.42,.26,.80)
    local well=track:CreateTexture(nil,"BORDER")
    well:SetPoint("TOPLEFT",1,-1)
    well:SetPoint("BOTTOMRIGHT",-1,1)
    well:SetColorTexture(.034,.028,.042)
    local fill=track:CreateTexture(nil,"ARTWORK")
    fill:SetPoint("LEFT",1,0)
    fill:SetSize(1,7)
    fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    local shine=track:CreateTexture(nil,"OVERLAY")
    shine:SetPoint("TOPLEFT",fill)
    shine:SetPoint("TOPRIGHT",fill)
    shine:SetHeight(1)
    shine:SetColorTexture(1,.94,.82,.36)
    local marker=CreateFrame("Frame",nil,track)
    marker:SetSize(2,13)
    marker:SetPoint("CENTER",track,"LEFT",1+meterWidth/headroom,0)
    local shade=marker:CreateTexture(nil,"BACKGROUND")
    shade:SetPoint("TOPLEFT",-1,0)
    shade:SetPoint("BOTTOMRIGHT",1,0)
    shade:SetColorTexture(.04,.025,.01,.9)
    local line=marker:CreateTexture(nil,"ARTWORK")
    line:SetAllPoints()
    line:SetColorTexture(1,.84,.51)
    for _,anchor in ipairs({"TOP","BOTTOM"}) do
        local cap=marker:CreateTexture(nil,"OVERLAY")
        cap:SetSize(6,1)
        cap:SetPoint(anchor)
        cap:SetColorTexture(1,.84,.51)
    end
    local m={track=track,fill=fill,marker=marker,dividers={}}
    function m.resize(width)
        fill:SetWidth(math.max(1,width))
        fill:SetShown(width>0)
        shine:SetShown(width>0)
    end
    return m
end
function B.meter(title,value,fraction,style,note,steps)
    local r=B.row(title,nil,value,"gold",nil,nil,note,"meter")
    local m=r.meter or newMeter(r)
    r.meter=m
    local rank=style=="rank"
    local width=meterWidth*math.max(0,math.min(1,fraction/(rank and 1 or headroom)))
    local c=meterInk[style]
    m.fill:SetVertexColor(unpack(c))
    if not rank then r.indicator:SetTextColor(unpack(c)) end
    m.marker:SetShown(not rank)
    for i=1,(steps or 1)-1 do
        local notch=m.dividers[i] or m.track:CreateTexture(nil,"OVERLAY",nil,1)
        m.dividers[i]=notch
        notch:SetSize(2,7)
        notch:ClearAllPoints()
        notch:SetPoint("CENTER",m.track,"LEFT",1+i*meterWidth/steps,0)
        notch:SetColorTexture(.055,.04,.035,.87)
    end
    for i,notch in ipairs(m.dividers) do notch:SetShown(i<(steps or 1)) end
    local reset=not m.track:IsVisible() or (m.style=="rank")~=rank
    m.track:Show()
    if reset or width~=m.width then
        local start=reset and 0 or (m.fill:IsShown() and m.fill:GetWidth() or 0)
        m.resize(start)
        G.Fold(m.track,start,width,m.resize)
    end
    m.width,m.style=width,style
end
function B.head(text,value,now,goal)
    local row=B.row(text,nil,value,"gold",nil,nil,nil,"head")
    if now and goal and goal>0 and now>0 then
        row.bar:SetWidth(W*math.min(1,now/goal))
        row.bar:SetColorTexture(.91,.70,.37,.9)
        row.bar:Show()
    end
end
function B.hint(text)
    local r=B.row("",nil,nil)
    r.heading:SetText("")
    r.detail:SetText(text)
    r.detail:SetWordWrap(true)
    local h=math.max(26,math.ceil(r.detail:GetStringHeight())+12)
    r:SetHeight(h)
    y=y+h-27
end
function B.itemName(id,fallback)
    local name=C_Item.GetItemNameByID(id)
    if not name and asks[id]==nil then
        asks[id]=true
        C_Item.RequestLoadItemDataByID(id)
    end
    return name or fallback or ("#"..id)
end
function B.item(e,detail,right,tone,action,note)
    local spell=e.kind=="spell"
    local title,icon
    if spell then
        local s=C_Spell.GetSpellInfo(e.id)
        title,icon=s and s.name or e.name,s and s.iconID
    else
        title=B.itemName(e.id,e.name)
        icon=C_Item.GetItemIconByID(e.id)
    end
    local r=B.row(title,detail,right,tone,icon or 134400,action,note or detail)
    r.entry=e
    r:EnableMouse(true)
    if not spell then
        local q=C_Item.GetItemQualityByID(e.id)
        local tint=q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        if tint then G.ItemInk(r.heading,tint.r,tint.g,tint.b) end
    end
    return r
end
function B.state(e)
    if G.FEquipped(e) then return tick..T("Angelegt","Equipped"),"good" end
    if G.FHas(e) then return T("In Tasche","In bags"),"good" end
    return T("Fehlt","Missing"),"warn"
end
function B.choose(options,selected,onPick,x,width,paired)
    menuCount=menuCount+1
    local d=menus[menuCount]
    if not d then
        d=CreateFrame("DropdownButton",nil,book,"WowStyle1DropdownTemplate")
        menus[menuCount]=d
        G.Dropdown(d)
    end
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT",x or 0,-y)
    d:SetSize(width or W,26)
    local name=options[1][2]
    for _,v in ipairs(options) do if v[1]==selected then name=v[2] end end
    d:SetupMenu(function(_,root)
        for _,v in ipairs(options) do
            root:CreateRadio(v[2],function() return v[1]==selected end,function()
                onPick(v[1])
                G.ResetPageScroll()
                B.refresh()
            end)
        end
    end)
    G.SetDropdownText(d,name)
    d:Show()
    if not paired then y=y+31 end
end
function B.pair(a,b,c,d,e,f)
    B.choose(a,b,c,0,G.FIELD_WIDTH,true)
    B.choose(d,e,f,G.FIELD_RIGHT,G.FIELD_WIDTH)
end
-- The book and Auction House share this panel. The URL bar inherits the
-- panel's scale and alpha but lives outside the scrolling page.
local dock,activeURL,pageURL
local gap=4
local function closeSource()
    if not activeURL then return end
    activeURL=nil
    B.copy:ClearFocus()
    dock:Hide()
    G.ReserveSourceDock(0)
end
local function createSourceDock()
    dock=CreateFrame("Frame",nil,G.panel,"BackdropTemplate")
    dock:Hide()
    dock:SetSize(G.panel:GetWidth(),50)
    dock:SetPoint("TOP",G.panel,"BOTTOM",0,-gap)
    dock:EnableMouse(true)
    G.Skin(dock,"card")
    local hint=label(dock,13)
    hint:SetPoint("LEFT",12,0)
    hint:SetText(T("Strg+C","Ctrl+C"))
    color(hint,"gold")
    local box=CreateFrame("EditBox",nil,dock,"InputBoxTemplate")
    box:SetAutoFocus(false)
    box:SetPoint("LEFT",hint,"RIGHT",15,0)
    box:SetPoint("RIGHT",dock,"RIGHT",-48,0)
    box:SetHeight(26)
    G.Font(box,13)
    box:SetScript("OnEscapePressed",closeSource)
    box:SetScript("OnEnterPressed",closeSource)
    box:SetScript("OnEditFocusLost",closeSource)
    G.BookClose(dock,closeSource)
    B.copy=box
end
function B.link(url)
    pageURL=url
    B.row(T("Quelle öffnen","Source link"),url,T("Strg+C","Ctrl+C"),"gold",nil,function()
        if not dock then createSourceDock() end
        activeURL=url
        G.ReserveSourceDock(dock:GetHeight()+gap)
        dock:Show()
        B.copy:SetText(url)
        B.copy:SetFocus()
        B.copy:HighlightText()
    end,T("Klicken, Strg+C drücken und im Browser einfügen.","Click, press Ctrl+C and paste in your browser."))
end
function B.refresh()
    if not G.charDB then return end
    local render=B.pages[G.GetActiveTab()]
    book:SetShown(render~=nil)
    if not render or not G.panel:IsVisible() then return end
    local class,key=G.GetSelectedClass(),G.GetSelectedSpec()
    if not class or not key then return end
    rowCount,menuCount,y=0,0,0
    pageURL=nil
    render(class,key,G.FOptions(key))
    if activeURL and activeURL~=pageURL then closeSource() end
    for i=rowCount+1,#rows do rows[i]:Hide() end
    for i=menuCount+1,#menus do menus[i]:Hide() end
    book:SetHeight(y)
    G.SetPanelContentHeight(y)
end
-- Batch cache responses and inventory notifications. Never poll a closed book.
local scheduled
function B.schedule()
    if scheduled or not G.panel:IsVisible() then return end
    scheduled=true
    C_Timer.After(.12,function() scheduled=false; B.refresh() end)
end
local events=CreateFrame("Frame")
for _,event in ipairs({"BAG_UPDATE_DELAYED","PLAYER_EQUIPMENT_CHANGED","QUEST_LOG_UPDATE","ITEM_DATA_LOAD_RESULT","UPDATE_INSTANCE_INFO","AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","PLAYER_LEVEL_UP"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent",function(_,event,id)
    if event=="ITEM_DATA_LOAD_RESULT" then
        if not asks[id] then return end
        asks[id]=false
    elseif event=="AUCTION_HOUSE_SHOW" then
        G.AttachToggle(AuctionHouseFrame,true)
    elseif event=="AUCTION_HOUSE_CLOSED" then
        closeSource()
    end
    B.schedule()
end)
G.RegisterOnDatabaseReady(function()
    G.AttachToggle(AuctionHouseFrame,true)
    G.SetActiveTab("guide")
end)
G.panel:HookScript("OnShow",B.refresh)
G.panel:HookScript("OnHide",closeSource)
G.RegisterOnSelectionChanged(closeSource)
G.RegisterOnActiveTabChanged(closeSource)
G.RegisterOnSelectionChanged(B.refresh)
G.RegisterOnActiveTabChanged(B.refresh)
G.UI.RefreshBagCounts=B.schedule
