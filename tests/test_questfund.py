from pathlib import Path
import xml.etree.ElementTree as ET

from lupa.luajit21 import LuaRuntime


root = Path(__file__).resolve().parents[1] / "Questfund"
lua = LuaRuntime()
lua.execute(r"""
local frames={}
local animationGroups={}
local methods={}
local noop=function() end
for key in ([[
    SetAllPoints SetColorTexture SetFontString SetTextColor
    SetJustifyH SetNormalFontObject SetDisabledFontObject SetHighlightTexture SetFrameStrata
    SetClampedToScreen SetMovable EnableMouse RegisterForDrag SetFontObject SetTextInsets
    SetMaxLetters SetAutoFocus ClearFocus ClearAllPoints SetMaxLines SetTexture EnableMouseWheel SetScale
    SetMouseClickEnabled SetMouseMotionEnabled SetFrameLevel
    RegisterForClicks LockHighlight UnlockHighlight
    SetOrientation SetValueStep SetObeyStepOnDrag SetThumbTexture
    SetFromAlpha SetToAlpha SetDuration SetLooping SetOrder SetSmoothing SetDesaturated
    SetMultiLine SetScrollChild SetFocus SetCursorPosition SetVerticalScroll HighlightText Raise
]]):gmatch("%S+") do methods[key]=noop end
function CreateFrame(kind,name,parent)
    local frame=setmetatable({kind=kind,name=name,parent=parent,shown=true,enabled=true,events={},scripts={}}, {__index=methods})
    if kind=="GameTooltip" then frame.shown,frame.width,frame.height,frame.lines=false,260,100,{} end
    frames[#frames+1]=frame
    if name then _G[name]=frame end
    return frame
end
function methods:SetSize(w,h)
    self.width,self.height=w,h
    if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self,w,h) end
end
function methods:SetHeight(h) self.height=h end
function methods:SetWidth(w) self.width=w end
function methods:SetColorTexture(...) self.rgba={...} end
function methods:SetVertexColor(...) self.vertexColor={...} end
function methods:SetBlendMode(mode) self.blendMode=mode end
function methods:SetAlpha(alpha) self.alpha=alpha end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetMinMaxValues(minimum,maximum) self.minimum,self.maximum=minimum,maximum end
function methods:GetMinMaxValues() return self.minimum,self.maximum end
function methods:SetValue(value)
    value=math.min(self.maximum,math.max(self.minimum,value))
    if self.value==value then return end
    self.value=value
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value) end
end
function methods:GetValue() return self.value end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetParent() return self.parent end
function methods:SetParent(parent) self.parent=parent end
function methods:SetFrameLevel(level) self.frameLevel=level end
function methods:GetFrameLevel() return self.frameLevel or 2 end
function methods:SetFrameStrata(strata) self.strata=strata end
function methods:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function methods:SetScale(scale) self.scale=scale end
function methods:GetScale() return self.scale or 1 end
function methods:GetEffectiveScale() return self:GetScale()*(self.parent and self.parent:GetEffectiveScale() or 1) end
function methods:GetEffectiveAlpha() return self:GetAlpha()*(self.parent and self.parent:GetEffectiveAlpha() or 1) end
function methods:IsForbidden() return self.forbidden or false end
function methods:IsProtected() return self.protected or false end
function methods:GetChildren()
    local children={}
    for _, frame in ipairs(frames) do
        if frame.parent==self and frame.kind~="Texture" and frame.kind~="FontString" then
            children[#children+1]=frame
        end
    end
    return unpack(children)
end
function methods:SetPoint(...)
    local point=select(1,...)
    if self.anchor and self.anchor[1]~=point then self.otherAnchor=self.anchor end
    self.anchor={...}
end
function methods:ClearAllPoints() self.anchor,self.otherAnchor,self.allPoints=nil,nil,nil end
function methods:SetAllPoints(target) self.allPoints=target or self.parent end
local function anchorOffset(point,w,h)
    local x=point:find("LEFT") and 0 or point:find("RIGHT") and w or w/2
    local y=point:find("BOTTOM") and 0 or point:find("TOP") and h or h/2
    return x,y
end
local function anchorPosition(anchor,scale)
    local point,target,relative,x,y=unpack(anchor)
    if type(target)~="table" then return end
    local left,bottom,width,height=target:GetScaledRect()
    if not left then return end
    local rx,ry=anchorOffset(relative,width,height)
    return (left+rx)/scale+(x or 0),(bottom+ry)/scale+(y or 0),point
end
function methods:GetRect()
    if self.rect then return unpack(self.rect) end
    local scale=self:GetEffectiveScale()
    if self.allPoints then
        local x,y,w,h=self.allPoints:GetScaledRect()
        if x then return x/scale,y/scale,w/scale,h/scale end
        return
    end
    if not self.anchor then return end
    local x,y,point=anchorPosition(self.anchor,scale)
    if not x then return end
    local width,height=self.width,self.height
    if not (width and height) and self.otherAnchor then
        local otherX,otherY=anchorPosition(self.otherAnchor,scale)
        if otherX then width,height=width or math.abs(x-otherX),height or math.abs(y-otherY) end
    end
    if not (width and height) then return end
    local ownX,ownY=anchorOffset(point,width,height)
    return x-ownX,y-ownY,width,height
end
function methods:GetScaledRect()
    local x,y,w,h=self:GetRect()
    if not x then return end
    local scale=self:GetEffectiveScale()
    return x*scale,y*scale,w*scale,h*scale
end
function methods:IsRectValid()
    return self.rectValid~=false and self:GetRect()~=nil
end
function methods:GetLeft() local x=self:GetRect(); return x end
function methods:GetBottom() local _,y=self:GetRect(); return y end
function methods:GetRight() local x,_,w=self:GetRect(); return x and x+w end
function methods:GetTop() local _,y,_,h=self:GetRect(); return y and y+h end
function methods:GetCenter() local x,y,w,h=self:GetRect(); if x then return x+w/2,y+h/2 end end
function methods:SetTexture(asset) self.asset=asset end
function methods:SetTexCoord(...) self.crop={...} end
function methods:GetName() return self.name end
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
function methods:CreateTexture(_,layer)
    local texture=CreateFrame("Texture",nil,self)
    texture.layer=layer
    return texture
end
function methods:CreateAnimationGroup()
    local group=setmetatable({parent=self},{__index=methods})
    animationGroups[#animationGroups+1]=group
    return group
end
function methods:CreateAnimation(kind)
    assert(kind=="Alpha")
    return setmetatable({},{__index=methods})
end
function methods:IsPlaying() return self.playing or false end
function methods:Play() self.playing=true end
function methods:Stop() self.playing=false end
function methods:GetFontString() return self end
function methods:SetText(text)
    if self.kind=="GameTooltip" then self.title=text else self.text=text end
end
function methods:GetText() return self.text or "" end
function methods:SetScript(name,fn) self.scripts[name]=fn end
function methods:GetScript(name) return self.scripts[name] end
function methods:HookScript(name,hook)
    local original=self.scripts[name]
    self.scripts[name]=function(...)
        if original then original(...) end
        hook(...)
    end
end
function methods:RegisterEvent(name) self.events[name]=true end
function methods:UnregisterEvent(name) self.events[name]=nil end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetShown(shown)
    if self.shown==shown then return end
    self.shown=shown
    local script=self.scripts[shown and "OnShow" or "OnHide"]
    if script then script(self) end
end
function methods:Show() self:SetShown(true) end
function methods:Hide()
    self:SetShown(false)
    if self.kind=="GameTooltip" then self.owner=nil end
end
function methods:SetEnabled(value) self.enabled=value end
function fire(name,...)
    for _, frame in ipairs(frames) do
        if frame.events[name] then frame.scripts.OnEvent(frame,name,...) end
    end
end
local sessionTime=0
function GetTime() return sessionTime end
function tick(delta)
    delta=delta or 0.2
    sessionTime=sessionTime+delta
    for _,frame in ipairs(frames) do
        if frame:IsVisible() and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,delta) end
    end
end
function find(kind,text,parent,exact)
    for _,f in ipairs(frames) do
        if f.kind==kind and f:IsVisible() and (not parent or f.parent==parent)
            and (f:GetText()==text or not exact and f:GetText():find(text,1,true)) then return f end
    end
end
function click(text,parent,exact)
    local f=assert(find("Button",text,parent,exact),text)
    assert(f.enabled)
    f.scripts.OnClick(f)
end

function hooksecurefunc(object,name,hook)
    if type(object)=="string" then object,name,hook=_G,object,name end
    local original=assert(object[name],name)
    object[name]=function(...)
        original(...)
        hook(...)
    end
end

local slotRects=0
local testSlots={}
local usedItems={}
local function clickNativeSlot(button,mouseButton)
    usedItems[#usedItems+1]={button.bagID,button.slotID,mouseButton}
end
function makeSlot(container,bag,slot,bank)
    slotRects=slotRects+1
    local button=CreateFrame("Button",nil,container)
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon.rect={40+slotRects*54,240,32,32}
    button.rect={button.icon.rect[1]-2,238,36,36}
    button.protected=true
    button.bagID,button.slotID=bag,slot
    button:SetScript("OnClick",clickNativeSlot)
    testSlots[#testSlots+1]=button
    if bank then
        function button:GetBankTabID() return self.bagID end
        function button:GetContainerSlotID() return self.slotID end
    else
        function button:GetBagID() return self.bagID end
        function button:GetID() return self.slotID end
    end
    return button
end

local function isChild(frame,ancestor)
    local parent=frame.parent
    while parent and parent~=ancestor do parent=parent.parent end
    return parent==ancestor
end

local function layoutForSlot(region,button)
    if not QuestfundSlotOverlay or not isChild(region,QuestfundSlotOverlay) then return false end
    local holder=region
    while holder.parent~=QuestfundSlotOverlay do holder=holder.parent end
    local actualX,actualY,actualW,actualH=holder:GetScaledRect()
    local icon=button.icon
    local expected=icon:IsRectValid() and not icon.expectButtonGeometry and icon or button
    local expectedX,expectedY,expectedW,expectedH=expected:GetScaledRect()
    if actualX and math.abs(actualX-expectedX)<0.001 and math.abs(actualY-expectedY)<0.001
        and math.abs(actualW-expectedW)<0.001 and math.abs(actualH-expectedH)<0.001 then return holder end
end

local function isBorderEdge(texture,ancestor)
    if texture.kind~="Texture" or texture.layer~="OVERLAY" or not texture.rgba or texture.blendMode=="ADD"
        or not texture:IsVisible() then return false end
    local onBorder=ancestor.icon and layoutForSlot(texture,ancestor) or isChild(texture,ancestor)
    return onBorder
end

function border(button)
    local count, rgb=0
    for _,texture in ipairs(frames) do
        if isBorderEdge(texture,button) then
            count=count+1
            local color=table.concat(texture.rgba, ",")
            assert(not rgb or rgb==color,"Mixed colors in one item border")
            rgb=color
        end
    end
    return count,rgb
end

function overlayForSlot(button)
    for _,frame in ipairs(frames) do
        if frame.kind=="Frame" and frame.parent==QuestfundSlotOverlay and frame:IsVisible() then
            local holder=layoutForSlot(frame,button)
            if holder then return holder end
        end
    end
end

local strataOrder={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
function assertBorderPlacement(button,foreground,expectedStrata)
    local holder=assert(overlayForSlot(button))
    local x,y,w,h=holder:GetScaledRect()
    local scale=holder:GetEffectiveScale()
    local expected={
        {x+scale,y+h-3*scale,w-2*scale,2*scale},
        {x+scale,y+scale,w-2*scale,2*scale},
        {x+scale,y+3*scale,2*scale,h-6*scale},
        {x+w-3*scale,y+3*scale,2*scale,h-6*scale},
    }
    local count=0
    for _,edge in ipairs(frames) do
        if isBorderEdge(edge,button) then
            count=count+1
            local ex,ey,ew,eh=edge:GetScaledRect()
            local rect=assert(expected[count])
            assert(ex and math.abs(ex-rect[1])<0.001 and math.abs(ey-rect[2])<0.001
                and math.abs(ew-rect[3])<0.001 and math.abs(eh-rect[4])<0.001,"border edge is not inside the slot")
            local borderLayer=edge:GetParent()
            assert(borderLayer:GetFrameStrata()==expectedStrata and holder:GetFrameStrata()==expectedStrata)
            assert(strataOrder[expectedStrata]>strataOrder[foreground:GetFrameStrata()]
                or expectedStrata==foreground:GetFrameStrata() and borderLayer:GetFrameLevel()>foreground:GetFrameLevel(),
                "border was painted under the foreground")
            assert(edge:GetEffectiveAlpha()>0)
        end
    end
    assert(count==4)
end

function hasBorderColor(ancestor,color)
    for _,texture in ipairs(frames) do
        if isBorderEdge(texture,ancestor) and table.concat(texture.rgba,",")==color then return true end
    end
    return false
end

function glowOpacity(button)
    for _,texture in ipairs(frames) do
        if texture.kind=="Texture" and layoutForSlot(texture,button)
            and texture.blendMode=="ADD" and texture:IsVisible() then
            return texture:GetAlpha()
        end
    end
    return 0
end

function isBlinking(button)
    for _,group in ipairs(animationGroups) do
        if layoutForSlot(group,button) and group:IsPlaying() then return true end
    end
    return false
end

local active={}
function setActive(...) active={...} end
function UnitRace() return "Volk","Race",raceID or 8 end
function UnitClass() return "Schamane","SHAMAN",7 end
function UnitFactionGroup() return faction or "Horde" end
function UnitLevel() return 25 end
function GetLocale() return gameLocale or "deDE" end
function InCombatLockdown() return inCombat == true end
function ReloadUI() reloadCount = (reloadCount or 0)+1 end
function item(id,name,count,flag,questID,isActive)
    return {itemID=id,itemName=name,stackCount=count,iconFileID=134400,
        quest={isQuestItem=flag,questID=questID,isActive=isActive}}
end
bags={
    [0]={item(14047,"Runenstoff",10),item(16305,"Queststart",1)},
    [1]={item(999999,"Neue Questbeute",1,true,98989),item(999998,"Unbekannte Questbeute",1,true)},
    [5]={item(14047,"Runenstoff",4)},
}
bank={
    [-1]={item(14047,"Runenstoff",6)},
    [-3]={item(14047,"Runenstoff",12)},
    [6]={item(14047,"Runenstoff",20)},
}
function slots(id)
    return bags[id] or (bankAvailable and bank[id]) or {}
end
C_Container={
    GetContainerNumSlots=function(id) return #slots(id) end,
    GetContainerItemInfo=function(id,slot) return slots(id)[slot] end,
    GetContainerItemQuestInfo=function(id,slot) return slots(id)[slot].quest end,
}
C_Item={GetItemCount=function(itemID,includeBank,includeUses,includeReagentBank,includeAccountBank)
    if includeBank or includeUses or includeReagentBank or includeAccountBank then return 99 end
    local count=0
    for bag=0,5 do
        for _,entry in ipairs(bags[bag] or {}) do
            if entry.itemID==itemID then count=count+entry.stackCount end
        end
    end
    return count
end}
C_QuestLog={
    GetNumQuestLogEntries=function() return #active end,
    GetInfo=function(i) return {questID=active[i],isHeader=false,title=questTitles and questTitles[active[i]]} end,
    IsOnQuest=function(id) for _,i in ipairs(active) do if id==i then return true end end return false end,
    IsQuestFlaggedCompleted=function(id) return id==2 and doneStarter==true or false end,
    GetTitleForQuestID=function(id)
        if id==7837 then return "Zusätzlicher Runenstoff" end
        return questTitles and questTitles[id]
    end,
    GetQuestObjectives=function(id) if id==7837 then return liveObjectives end end,
    GetNextWaypoint=function(id) if id==98765 then return 1454,0.25,0.5 end end,
}
function CreateVector2D(x,y) return {GetXY=function() return x,y end} end
playerMap,playerX,playerY=1454,0.35,0.88
C_Map={
    GetMapInfo=function(id)
        local names={[1454]="Orgrimmar",[1440]="Eschental",[1429]="Wald von Elwynn"}
        if names[id] then return {name=names[id]} end
    end,
    GetBestMapForUnit=function() return playerMap end,
    GetPlayerMapPosition=function() return CreateVector2D(playerX,playerY) end,
    GetMapWorldSize=function() return 1000,2000 end,
    GetWorldPosFromMapPos=function(id,pos)
        local x,y=pos:GetXY()
        return id==1457 and 2 or 1,CreateVector2D(-y*2000,-x*1000)
    end,
    GetMapArtLayers=function(id)
        if id==1454 then return {{layerWidth=500,layerHeight=256,tileWidth=256,tileHeight=256}} end
    end,
    GetMapArtLayerTextures=function() return {101,102} end,
}
C_Minimap={GetViewRadius=function() return 100 end}
function GetCVarBool() return rotating end
function GetPlayerFacing() return math.pi/2 end
Enum={BagIndex={Bank=-1,Reagentbag=5,ReagentBag=5,Reagentbank=-3,BankBag_1=6},TooltipDataType={Item=0}}
UIParent=CreateFrame("Frame")
UIParent.GetWidth=function() return 1400 end
UIParent.GetHeight=function() return 900 end
UIParent.rect={0,0,1400,900}
ContainerFrame1=CreateFrame("Frame","ContainerFrame1",UIParent)
ContainerFrameContainer={ContainerFrames={ContainerFrame1}}
ContainerFrameCombinedBags=CreateFrame("Frame","ContainerFrameCombinedBags",UIParent)
ContainerFrameCombinedBags:Hide()
for _,container in ipairs({ContainerFrame1,ContainerFrameCombinedBags}) do
    container.Items={}
    container.EnumerateValidItems=function() error("Questfund called a lazy native slot iterator") end
    container.UpdateItems=noop
end
function ContainerFrameUtil_EnumerateContainerFrames()
    error("Questfund called a lazy native frame enumerator")
end
BankFrame=CreateFrame("Frame","BankFrame",UIParent)
BankFrame:Hide()
BankFrame.BankPanel=CreateFrame("Frame","BankPanel",BankFrame)
BankFrame.BankPanel.items={}
function BankFrame.BankPanel:EnumerateValidItems()
    local index=0
    return function()
        index=index+1
        return self.items[index]
    end
end
BankFrame.BankPanel.GenerateItemSlotsForSelectedTab=noop
BankFrame.BankPanel.RefreshAllItemsForSelectedTab=noop
Minimap=CreateFrame("Frame","Minimap",UIParent)
Minimap:SetSize(160,160)
function Minimap:GetCenter() return 400,300 end
function Minimap:GetEffectiveScale() return 0.75 end
cursorX,cursorY,minimapShape=300,225,"ROUND"
function GetCursorPosition() return cursorX,cursorY end
function GetMinimapShape() return minimapShape end
UISpecialFrames,SlashCmdList={},{}
function methods:IsOwned(owner) return self.owner==owner end
function methods:SetOwner(owner,anchor) self.owner,self.ownerAnchor=owner,anchor;self.lines={} end
function methods:GetOwner() return self.owner end
function methods:GetAnchorType() return self.ownerAnchor end
function methods:ClearLines() self.lines={} end
function methods:AddLine(line) self.lines[#self.lines+1]=line end
function methods:AddDoubleLine(left,right) self:AddLine(left.." "..right) end
function methods:NumLines() return #self.lines end
function methods:GetPrimaryTooltipInfo() return self.primaryInfo end
function methods:GetPrimaryTooltipData() return self.primaryInfo and self.primaryInfo.tooltipData end
function methods:GetProcessingTooltipInfo() return self.primaryInfo end
GameTooltip=CreateFrame("GameTooltip","GameTooltip",UIParent)
GameTooltip.rect={950,300,300,320}
ColorPickerFrame={}
function ColorPickerFrame:SetupColorPickerAndShow(info)
    self.info=info
    self.r,self.g,self.b=info.r,info.g,info.b
    self.shown=true
end
function ColorPickerFrame:GetExtraInfo() return self.info and self.info.extraInfo end
function ColorPickerFrame:IsShown() return self.shown end
function ColorPickerFrame:Hide() self.shown=false end
function ColorPickerFrame:GetColorRGB() return self.r,self.g,self.b end
function ColorPickerFrame:ChooseColor(r,g,b)
    self.r,self.g,self.b=r,g,b
    self.info.swatchFunc()
end
function ColorPickerFrame:Cancel()
    local info=self.info
    info.cancelFunc({r=info.r,g=info.g,b=info.b})
    self:Hide()
end
local itemTooltipPostCalls={}
TooltipDataProcessor={AddTooltipPostCall=function(kind,callback)
    assert(kind==Enum.TooltipDataType.Item)
    itemTooltipPostCalls[#itemTooltipPostCalls+1]=callback
end}
function hoverTooltip(tip,getter,args,append,shownItemID,owner)
    GameTooltip:Hide()
    if tip~=GameTooltip then tick(); return "Vorhandener WoW-Text" end
    if not owner then
        for _,button in ipairs(testSlots) do
            if button.bagID==args[1] and button.slotID==args[2] and button:IsVisible() then owner=button; break end
        end
    end
    local entry=getter=="GetBagItem" and slots(args[1])[args[2]]
    local data={type=Enum.TooltipDataType.Item,id=shownItemID or entry and entry.itemID}
    tip:SetOwner(owner or UIParent,"ANCHOR_RIGHT")
    tip.lines={"Vorhandener WoW-Text","Ein anderes Add-on"}
    tip.primaryInfo={getterName=getter,getterArgs=args,append=append,tooltipData=data}
    tip:Show()
    tick()
    assert(#itemTooltipPostCalls==0,"Questfund registered a native tooltip post-call")
    assert(tip.lines[1]=="Vorhandener WoW-Text" and tip.lines[2]=="Ein anderes Add-on" and #tip.lines==2)
    assert(tip:GetOwner()==(owner or UIParent))
    local companion=QuestfundSlotTooltip
    return companion and companion:IsShown() and table.concat(companion.lines,"\n") or "Vorhandener WoW-Text"
end
function trackTooltipChanges(tooltip)
    local calls={}
    for _,name in ipairs({"Show","Hide","SetOwner","ClearLines","ClearAllPoints","SetPoint"}) do
        local original=tooltip[name]
        calls[name]=0
        tooltip[name]=function(frame,...)
            calls[name]=calls[name]+1
            return original(frame,...)
        end
    end
    return calls
end
function assertNativeSlotsUnmodified()
    assert(ContainerFrame1.UpdateItems==noop and ContainerFrameCombinedBags.UpdateItems==noop)
    assert(BankFrame.BankPanel.GenerateItemSlotsForSelectedTab==noop)
    assert(BankFrame.BankPanel.RefreshAllItemsForSelectedTab==noop)
    for _,frame in ipairs({ContainerFrame1,ContainerFrameCombinedBags,BankFrame.BankPanel}) do
        assert(not frame:GetScript("OnShow"))
    end
    for _,button in ipairs(testSlots) do
        assert(select("#",button:GetChildren())==0 and button:IsProtected())
        assert(button:GetScript("OnClick")==clickNativeSlot and not button:GetScript("OnShow") and not button.anchor)
    end
end
function assertNativeSlotClick(button,bag,slot)
    local priorClicks=#usedItems
    button:GetScript("OnClick")(button,"RightButton")
    local click=usedItems[priorClicks+1]
    assert(#usedItems==priorClicks+1 and click[1]==bag and click[2]==slot and click[3]=="RightButton")
end
function Mixin(object,...)
    for i=1,select("#",...) do
        for key,value in pairs(select(i,...)) do object[key]=value end
    end
    return object
end
function CreateFromMixins(...) return Mixin({},...) end
local function loadWorldMap()
    MapCanvasPinMixin={
        UseFrameLevelType=noop,
        SetPosition=function(self,x,y) self.x,self.y=x,y end,
    }
    MapCanvasDataProviderMixin={
        OnAdded=function(self,map) self.map=map end,
        GetMap=function(self) return self.map end,
        OnMapChanged=function(self) self:RefreshAllData() end,
    }
    local map=CreateFrame("Frame","WorldMapFrame")
    map.pinPool,map.activePins={},{}
    map:Hide()
    function map:AddDataProvider(provider)
        assert(not self.provider)
        self.provider=provider
        provider:OnAdded(self)
    end
    function map:GetMapID() return self.mapID end
    function map:SetMapID(id)
        self.mapID=id
        if self.provider then self.provider:OnMapChanged() end
    end
    function map:AcquirePin(template,...)
        assert(template==testPinTemplate)
        local index=#self.activePins+1
        local pin=self.pinPool[index]
        if not pin then
            pin=CreateFrame("Frame",nil,self)
            self.pinPool[index]=pin
            Mixin(pin,_G[testPinMixin])
            pin[testPinInit](pin)
            pin:OnLoad()
        end
        self.activePin=pin
        self.activePins[index]=pin
        pin:OnAcquired(...)
        return pin
    end
    function map:RemoveAllPinsByTemplate(template)
        assert(template==testPinTemplate)
        for _,pin in ipairs(self.activePins) do pin:OnReleased() end
        self.activePins,self.activePin={},nil
    end
    function map:PanTo(x,y) self.panX,self.panY=x,y end
    map:SetScript("OnHide",function(self) if self.provider then self.provider:OnHide() end end)
    WorldMapFrame=map
    function OpenWorldMap(id)
        if blockedMap then return end
        map:Show()
        map:SetMapID(id)
    end
end
C_AddOns={LoadAddOn=function(name) assert(name=="Blizzard_WorldMap"); loadWorldMap() end}
UIErrorsFrame={AddMessage=function(self,message) self.message=message end}
local broker={NewDataObject=function(_,_,object) launcher=object end}
LibStub={GetLibrary=function() return broker end}
C_Timer={After=function(_,fn) fn() end}
function time() return clock or 100 end
function date() return "Testzeit" end
addon={}
""")
load = lua.eval('function(source,file) assert(loadstring(source,"@"..file))("Questfund",addon) end')
for file in (root / "Questfund.toc").read_text(encoding="utf-8").splitlines():
    if file.endswith(".lua"):
        load((root / file).read_text(encoding="utf-8"), file)
    if file.endswith(".xml"):
        ui = {"ui": "http://www.blizzard.com/wow/ui/"}
        frame = ET.parse(root / file).find("ui:Frame", ui)
        assert frame.attrib["virtual"] == "true"
        lua.globals().testPinTemplate = frame.attrib["name"]
        lua.globals().testPinMixin = frame.attrib["mixin"]
        lua.globals().testPinInit = frame.find("ui:Scripts/ui:OnLoad", ui).attrib["method"]

lua.execute(r"""
QuestfundDB={minimapAngle=0}
fire("ADDON_LOADED","Questfund")
fire("PLAYER_LOGIN")
local minimapLauncher=assert(QuestfundMinimapButton)
local minimapLayer=assert(minimapLauncher.parent)
assert(minimapLayer.parent==Minimap and minimapLayer.kind=="Frame" and not minimapLayer.name)
assert(minimapLauncher:IsVisible() and minimapLauncher.anchor[2]==Minimap)
assert(minimapLauncher.anchor[4]>0 and math.abs(minimapLauncher.anchor[5])<1e-9)
minimapLauncher.scripts.OnClick(minimapLauncher,"LeftButton")
assert(QuestfundFenster:IsVisible())
minimapLauncher.scripts.OnClick(minimapLauncher,"LeftButton")
assert(not QuestfundFenster:IsVisible())

minimapLauncher.scripts.OnDragStart(minimapLauncher,"LeftButton")
cursorX,cursorY=240,225
tick()
assert(minimapLauncher.anchor[4]<0 and math.abs(minimapLauncher.anchor[5])<1e-9)
cursorX,cursorY=360,285
minimapLauncher.scripts.OnDragStop(minimapLauncher)
assert(math.abs(QuestfundDB.minimapAngle-math.pi/4)<1e-9)
assert(minimapLauncher.anchor[4]>0 and minimapLauncher.anchor[5]>0)
assert(not minimapLauncher.scripts.OnUpdate and not QuestfundFenster:IsVisible())
minimapLauncher.scripts.OnClick(minimapLauncher,"LeftButton") -- Drag-release must not toggle the window.
assert(not QuestfundFenster:IsVisible())
minimapLauncher.scripts.OnMouseDown(minimapLauncher,"LeftButton")
minimapLauncher.scripts.OnClick(minimapLauncher,"LeftButton")
assert(QuestfundFenster:IsVisible())
minimapLauncher.scripts.OnClick(minimapLauncher,"LeftButton")
local roundOffset=minimapLauncher.anchor[4]
minimapShape="SQUARE"
Minimap:SetSize(161,161)
assert(minimapLauncher.anchor[4]>roundOffset*1.3 and math.abs(minimapLauncher.anchor[4]-minimapLauncher.anchor[5])<1e-9)
minimapShape="ROUND"
Minimap:SetSize(180,180)
assert(minimapLauncher.anchor[4]>roundOffset)
Minimap:SetSize(160,160)
assert(math.abs(minimapLauncher.anchor[4]-roundOffset)<1e-9)

local function byID(id)
    for _,found in ipairs(addon.Inventory()) do if found.id==id then return found end end
end
local cloth=assert(byID(14047))
assert(cloth.status=="repeatable" and cloth.bags==14 and cloth.bank==0)
assert(cloth.quests[7837] and not cloth.quests[7802]) -- Troll sees Horde repeatable turn-ins
assert(#addon.TurnInTargets(7837)==1 and #addon.TurnInTargets(7801)==0)
assert(addon.turnIns[8518].side==3 and #addon.TurnInTargets(8518)==0)
assert(addon.turnIns[8543].side==3 and #addon.TurnInTargets(8543)==1)
assert(#addon.TurnInTargets(5508)==1) -- neutral Argent Dawn finisher
assert(addon.TurnInAmount(cloth,7837)==20)
assert(addon.turnIns[5402].targets[1][5]=="Argentumoffizier Pureheart")
assert(addon.turnIns[8242].amounts[4234]==10 and addon.turnIns[8242].amounts[18944]==2)
assert(addon.turnIns[9178].amounts[12643]==120 and addon.turnIns[9178].amounts[22600]==1)
for _, turn in pairs(addon.turnIns) do assert(next(turn.amounts)) end
assert(byID(16305).status=="starter")
doneStarter=true
assert(byID(16305).status=="inactive")
assert(byID(999999).status=="inactive" and byID(999998).status=="unknown")
setActive(98989,7837)
assert(byID(999999).status=="active" and byID(14047).status=="active" and #byID(14047).repeats>0)
liveObjectives={{type="item",numRequired=22}}
local amount, observed=addon.TurnInAmount(byID(14047),7837)
assert(amount==22 and observed)
liveObjectives[2]={type="item",numRequired=5}
assert(addon.TurnInAmount(byID(14047),7837)==20)
liveObjectives=nil
setActive()

launcher.OnClick()
click("Wiederholbar")
local panel=assert(find("FontString","Abgabe 1 / ")).parent
for _=1,#cloth.repeats do
    if find("FontString","NPC · Vehena") then break end
    click("›",panel)
end
assert(find("FontString","Orgrimmar") and find("Button","37,7 / 87,9 · Karte öffnen"))
assert(find("FontString","Benötigt pro Abgabe · 20"))
assert(find("FontString","14 Tasche · ? Bank"))
assert(find("FontString","In Taschen fehlen 6 · Bank unbekannt"))

blockedMap=true
click("37,7 / 87,9 · Karte öffnen",panel)
assert(not WorldMapFrame:IsShown() and UIErrorsFrame.message and panel:IsVisible())
blockedMap=false
click("37,7 / 87,9 · Karte öffnen",panel)
local map=WorldMapFrame
assert(map:IsShown() and map:GetMapID()==1454 and not panel:IsVisible())
local pin=assert(map.activePin)
assert(math.abs(pin.x-0.377)<1e-9 and math.abs(pin.y-0.879)<1e-9)
assert(map.panX==pin.x and map.panY==pin.y)
pin:OnMouseEnter()
assert(GameTooltip.title=="NPC · Vehena" and GameTooltip.lines[1]=="Zusätzlicher Runenstoff")
map:SetMapID(1422)
assert(not map.activePin and not GameTooltip:IsOwned(pin))
map:SetMapID(1454)
assert(map.activePin==pin)
map:Hide()
assert(not map.activePin and panel:IsVisible() and find("Button","37,7 / 87,9 · Karte öffnen"))
assert(QuestfundZielanzeige:IsShown() and QuestfundMinimapZiel:IsShown())
assert(QuestfundMinimapZiel.parent==minimapLayer and QuestfundMinimapZiel.anchor[2]==Minimap)
-- A collector reparenting direct minimap buttons must leave both Questfund controls in place.
local otherLauncher=CreateFrame("Button","OtherAddonMinimapButton",Minimap)
local collector=CreateFrame("Frame",nil,UIParent)
collector:Hide()
for _, child in ipairs({Minimap:GetChildren()}) do
    if child.kind=="Button" and child.name then child.parent=collector end
end
assert(not otherLauncher:IsVisible())
assert(minimapLauncher:IsVisible() and QuestfundMinimapZiel:IsVisible())
Minimap:Hide()
assert(not minimapLauncher:IsVisible() and not QuestfundMinimapZiel:IsVisible())
Minimap:Show()
assert(minimapLauncher:IsVisible() and QuestfundMinimapZiel:IsVisible())
assert(find("FontString","Ost · 27 yd"))
assert(math.abs(QuestfundMinimapZiel.anchor[4]-21.6)<1e-9)
rotating=true
tick()
assert(math.abs(QuestfundMinimapZiel.anchor[5]+21.6)<1e-9)
rotating=false
playerX,playerY=0.05,0.879
tick()
assert(find("FontString","Ost · 327 yd · Kartenrand"))
assert(math.abs(QuestfundMinimapZiel.anchor[4]-71)<1e-9)
QuestfundMinimapZiel.scripts.OnClick(QuestfundMinimapZiel)
local preview=QuestfundKartenvorschau
assert(preview:IsShown() and preview.mapID==1454 and preview.player:IsShown())
assert(#preview.tiles==2 and preview.tiles[2].asset==102 and preview.tiles[2].crop[2]==244/256)
assert(math.abs(preview.finish.anchor[4]-0.377*preview.width)<1e-9)
playerMap,playerX=1411,0.30
tick()
assert(QuestfundMinimapZiel:IsShown() and find("FontString","Ost · 77 yd") and not preview.player:IsShown())
playerMap=1457
tick()
assert(not QuestfundMinimapZiel:IsShown() and find("FontString","Anderer Kartenbereich · Orgrimmar"))
assert(preview:IsShown())
playerMap=1454
click("Stopp",QuestfundZielanzeige)
assert(not preview:IsShown() and not QuestfundMinimapZiel:IsShown() and not QuestfundZielanzeige:IsShown())
assert(minimapLauncher:IsVisible())
click("Verfolgen",panel)
assert(QuestfundZielanzeige:IsShown() and not panel:IsVisible() and not map:IsShown())
launcher.OnClick()
assert(panel:IsVisible())
local target=addon.turnIns[7837].targets[1]
local points=target[4]
target[4]={}
fire("QUEST_LOG_UPDATE")
assert(find("FontString","Ort unbekannt") and not find("Button","Karte öffnen") and not find("Button","Verfolgen"))
target[4]=points
fire("QUEST_LOG_UPDATE")

bankAvailable=true
fire("BANKFRAME_OPENED")
assert(byID(14047).bank==38 and addon.Place(5)=="Reagenzientasche" and addon.Place(6)=="Banktasche 1")
assert(find("FontString","Bank · Live") and find("FontString","Fehlen 0 · 6 aus Bank holen"))
bank[-1][1].stackCount=1
bank[-3][1].stackCount=1
bank[6][1]=nil
fire("BAG_UPDATE_DELAYED")
assert(find("FontString","Fehlen 4 · 2 aus Bank holen"))
bank[-1][1].stackCount=6
bank[-3][1].stackCount=12
clock=120
fire("BAG_UPDATE",6)
assert(byID(14047).bank==18)
bankAvailable=false
fire("BANKFRAME_CLOSED")
local _,live,stamp=addon.Inventory()
assert(not live and stamp==120 and byID(14047).bank==18)
fire("BANKFRAME_OPENED") -- unavailable bank must not look live or erase the old scan
assert(select(2,addon.Inventory())==false and byID(14047).bank==18)
fire("BANKFRAME_CLOSED")

assert(find("FontString","Bank · Testzeit"))
assert(find("FontString","Runenstoff") and find("FontString","14 Tasche · 18 Bank"))
assert(find("FontString","Fehlen 0 · 6 aus Bank holen (Bankstand)"))
click("Ohne aktive Quest")
assert(find("FontString","Neue Questbeute") and not find("FontString","Runenstoff"))
setActive(98989)
fire("QUEST_LOG_UPDATE")
assert(not find("FontString","Neue Questbeute"))
click("Aktiv")
assert(find("FontString","Neue Questbeute"))

bags[1][3]=item(1251,"Leinenverband",20)
bags[1][4]=item(3576,"Zinnbarren",20)
assert(not (byID(1251) and byID(1251).quests[8518]))
assert(byID(3576).quests[8543])
faction,raceID="Alliance",1
tick()
assert(not QuestfundZielanzeige:IsShown() and not QuestfundMinimapZiel:IsShown())
assert(byID(14047).quests[7801] and not byID(14047).quests[7837])
assert(byID(1251).quests[8518] and not (byID(3576) and byID(3576).quests[8543]))
assert(#addon.TurnInTargets(5508)==1)
assert(not addon.TrackTurnIn({questID=7837,target=target,point=points[1]}))

questTitles={[25]="Unruhe im Eschental",[7]="Koboldlager säubern",[98765]="Neue Quest"}
faction,raceID="Horde",8
setActive(25,7) -- questlog view is independent of items and still filters the opposite faction
fire("QUEST_LOG_UPDATE")
click("Questlog")
assert(find("FontString","Unruhe im Eschental") and not find("FontString","Koboldlager säubern"))
local questPanel=assert(find("FontString","Quest 1 / 1")).parent
local goals=addon.QuestStagePlaces(25,2)
local explored=false
for _,goal in ipairs(goals) do if goal.target[1]==4 and goal.point then explored=true end end
assert(explored and #goals>1)
assert(#addon.QuestStagePlaces(25,1)>0 and #addon.QuestStagePlaces(25,3)>0)
click("Karte öffnen",questPanel)
assert(map:IsShown() and not questPanel:IsVisible() and QuestfundZielanzeige:IsShown())
local stages={}
for _,pin in ipairs(map.activePins) do stages[pin.destination.stage]=true end
assert(stages[1] and stages[2] and stages[3] and map.activePin.destination.stage==2)
map:Hide()
assert(questPanel:IsVisible() and QuestfundZielanzeige:IsShown())
local stopButton=assert(find("Button","Stopp",QuestfundZielanzeige))
assert(stopButton.width>=60 and stopButton.height>=40)
assert(QuestfundZielanzeige.title.parent.width+stopButton.width<=QuestfundZielanzeige.width)
click("Stopp",QuestfundZielanzeige)
assert(not QuestfundZielanzeige:IsShown() and not preview:IsShown())
click("Questgeber",questPanel)
assert(find("FontString","Questgeber · "))
click("Abgabe",questPanel)
assert(find("FontString","Abgabe · "))
click("Verfolgen",questPanel)
assert(QuestfundZielanzeige:IsShown() and not map:IsShown())
SlashCmdList.QUESTFUND("stop")
assert(not QuestfundZielanzeige:IsShown())
launcher.OnClick()

faction,raceID="Alliance",1
fire("QUEST_LOG_UPDATE")
assert(find("FontString","Koboldlager säubern") and not find("FontString","Unruhe im Eschental"))
assert(addon.QuestStagePlaces(7,2)[1].target[2]==6)
local head=addon.QuestStagePlaces(6,2)[1]
assert(head.sourceItem==182 and head.target[2]==103 and head.point)
assert(not addon.TrackTurnIn(addon.Destination(goals[1],25,"Unruhe im Eschental")))
setActive(98765)
fire("QUEST_LOG_UPDATE")
assert(find("FontString","Quest-Wegpunkt aus dem Questlog") and find("Button","25,0 / 50,0 · Karte öffnen"))

setActive()
faction,raceID="Horde",8
doneStarter=false
click("Queststart")
assert(find("FontString","Queststart") and find("FontString","Questgeber · "))
assert(addon.QuestStagePlaces(2,1)[1].sourceItem==16305)

-- Native split-bag and pooled bank slots use live bag/slot identity.
bags[1][5]=item(900000,"Normales Testobjekt",1)
local repeatable=makeSlot(ContainerFrame1,0,1)
local starter=makeSlot(ContainerFrame1,0,2)
local questItem=makeSlot(ContainerFrame1,1,1)
local unknown=makeSlot(ContainerFrame1,1,2)
local ordinary=makeSlot(ContainerFrame1,1,5)
ContainerFrame1.Items={repeatable,starter,questItem,unknown,ordinary}
ContainerFrame1:UpdateItems()
tick()
local count,inactiveColor=border(questItem)
local repeatCount,repeatColor=border(repeatable)
local unknownCount,unknownColor=border(unknown)
assert(count==4 and repeatCount==4 and unknownCount==4)
assert(inactiveColor~=repeatColor and inactiveColor~=unknownColor and repeatColor~=unknownColor)
assert(border(starter)==4 and border(ordinary)==0)
assert(QuestfundSlotOverlay:GetParent()==UIParent)
assertNativeSlotsUnmodified()
local foreground=CreateFrame("Frame",nil,ContainerFrame1)
foreground:SetFrameLevel(400)
foreground:SetFrameStrata("MEDIUM")
foreground:SetAllPoints(questItem)
assertBorderPlacement(questItem,foreground,"HIGH")
UIParent.rect={19,11,1400,900}
UIParent:SetScale(0.85)
questItem.rect={349,258,36,36}
questItem.icon.rect={351,260,32,32}
questItem:SetScale(0.75)
tick()
assertBorderPlacement(questItem,foreground,"HIGH")
UIParent.rect={0,0,1400,900}
UIParent:SetScale(1)
tick()
assert(addon.GetSlotQuestInfo(1,1).status=="inactive")
assert(addon.GetSlotQuestInfo(1,5)==nil)
local info=hoverTooltip(GameTooltip,"GetBagItem",{1,1})
assert(info:find("Questfund · Ohne aktive Quest",1,true))
assert(info:find("|TInterface\\Icons\\",1,true))
assert(info:find("Quest #98989",1,true))
assert(hoverTooltip(GameTooltip,"GetBagItem",{1,2}):find("Questbezug unklar",1,true))
assert(hoverTooltip(GameTooltip,"GetBagItem",{0,2}):find("Queststart",1,true))
assert(hoverTooltip(GameTooltip,"GetBagItem",{0,1}):find("Wiederholbare Abgabe",1,true))

questTitles[98989]="Testquest in den Taschen"
setActive(98989,7837)
fire("QUEST_LOG_UPDATE")
local activeCount,activeColor=border(questItem)
assert(activeCount==4 and activeColor~=inactiveColor)
assert(addon.GetSlotQuestInfo(1,1).activeQuests[98989])
info=hoverTooltip(GameTooltip,"GetBagItem",{1,1})
assert(info:find("Questfund · Aktive Quest",1,true))
assert(info:find("Testquest in den Taschen",1,true))
assertNativeSlotClick(questItem,1,1)
info=hoverTooltip(GameTooltip,"GetBagItem",{0,1})
assert(info:find("Aktiv · Zusätzlicher Runenstoff",1,true))
assert(info:find("20 Stück pro Abgabe",1,true) and info:find("Vehena · Orgrimmar",1,true))
assert(info:find("14 / 20 in den Taschen · 6 fehlen",1,true))

ContainerFrame1:Hide()
ContainerFrameCombinedBags.Items={makeSlot(ContainerFrameCombinedBags,1,1)}
ContainerFrameCombinedBags:Show()
fire("USE_COMBINED_BAGS_CHANGED")
ContainerFrameCombinedBags:UpdateItems()
tick()
local combined=ContainerFrameCombinedBags.Items[1]
assert(border(questItem)==0 and border(combined)==4)
assert(select(2,border(combined))==activeColor)
foreground:SetParent(ContainerFrameCombinedBags)
foreground:SetAllPoints(combined)
assertBorderPlacement(combined,foreground,"HIGH")
ContainerFrameContainer.ContainerFrames[2]=ContainerFrameCombinedBags
tick()
assert(border(combined)==4,"duplicate combined frame painted twice")
ContainerFrameContainer.ContainerFrames[2]=nil
local iconRect=combined.icon.rect
combined.icon.rectValid=false
combined:SetFrameStrata("MEDIUM")
ContainerFrameCombinedBags:SetFrameStrata("HIGH")
combined:SetFrameLevel(12)
tick()
assert(border(combined)==4,"combined bag did not fall back to button geometry")
assertBorderPlacement(combined,ContainerFrameCombinedBags,"DIALOG")
local reportWithBorder=addon.GetDiagnosticReport()
assert(reportWithBorder:find("1 visible, 1 marked",1,true))
assert(reportWithBorder:find(" / HIGH -> DIALOG / alpha 1.0",1,true))
local slotSample,borderSample=reportWithBorder:match("Slot ([^/]-) / border ([^/]-) /")
assert(slotSample and slotSample==borderSample,"diagnostics do not report the aligned border")
combined.icon.rectValid=true
combined.icon.rect={100,100,32,32}
combined.icon.expectButtonGeometry=true
tick()
assertBorderPlacement(combined,ContainerFrameCombinedBags,"DIALOG")
combined.icon.expectButtonGeometry=nil
combined.icon.rect=iconRect
combined.rectValid=false
tick()
assert(not overlayForSlot(combined))
assert(addon.GetDiagnosticReport():find("1 visible, 0 marked (unavailable-slot-geometry)",1,true))
combined.rectValid=true
local buttonRect=combined.rect
combined.rect={-80,238,36,36}
combined.icon.expectButtonGeometry=true
tick()
assert(not overlayForSlot(combined))
assert(addon.GetDiagnosticReport():find("1 visible, 0 marked (slot-off-screen)",1,true))
combined.rect=buttonRect
combined.icon.expectButtonGeometry=nil
tick()
assertBorderPlacement(combined,ContainerFrameCombinedBags,"DIALOG")
assertNativeSlotClick(combined,1,1)
setActive()
fire("QUEST_LOG_UPDATE")
assert(select(2,border(combined))==inactiveColor)
bags[1][1]=item(900001,"Aufgeräumter Platz",1)
ContainerFrameCombinedBags:UpdateItems()
fire("BAG_UPDATE",1)
assert(border(combined)==0)

bank[6][1]=item(999997,"Aktive Beute in der Bank",1,true,98765,true)
bank[6][2]=item(900002,"Normales Bankobjekt",1)
local bankButton=makeSlot(BankFrame.BankPanel,6,1,true)
BankFrame.BankPanel.items={bankButton}
bankAvailable=true
BankFrame:Show()
fire("BANKFRAME_OPENED")
BankFrame.BankPanel:GenerateItemSlotsForSelectedTab()
assert(border(bankButton)==4 and select(2,border(bankButton))==activeColor)
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1}):find("Questfund · Aktive Quest",1,true))
bankButton.slotID=2
BankFrame.BankPanel:GenerateItemSlotsForSelectedTab()
tick()
assert(border(bankButton)==0)
bankButton.slotID=1
BankFrame.BankPanel:RefreshAllItemsForSelectedTab()
tick()
assert(border(bankButton)==4)
assertNativeSlotsUnmodified()

assert(hoverTooltip(GameTooltip,"GetBagItem",{6,2})=="Vorhandener WoW-Text")
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1},true)=="Vorhandener WoW-Text")
assert(hoverTooltip(GameTooltip,"GetHyperlink",{6,1})=="Vorhandener WoW-Text")
assert(hoverTooltip({},"GetBagItem",{6,1})=="Vorhandener WoW-Text")
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1},false,900002)=="Vorhandener WoW-Text")
assert(not QuestfundSlotTooltip:IsShown())
local unreadableArgs={6,1}
canaccesstable=function(value) return value~=unreadableArgs end
assert(hoverTooltip(GameTooltip,"GetBagItem",unreadableArgs)=="Vorhandener WoW-Text")
canaccesstable=nil
issecretvalue=function(value) return value=="GetBagItem" end
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1})=="Vorhandener WoW-Text")
issecretvalue=nil
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1}):find("Questfund",1,true))
GameTooltip:Hide()
tick()
assert(not QuestfundSlotTooltip:IsShown())

-- Blizzard can rebuild a standing tooltip and invalidate its rectangle before the next layout.
local companion=QuestfundSlotTooltip
local changes=trackTooltipChanges(companion)
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1},false,nil,bankButton):find("Questfund",1,true))
assert(changes.Show==1 and changes.Hide==0 and changes.SetOwner==1)
assert(changes.ClearLines==1 and changes.ClearAllPoints==1 and changes.SetPoint==1)

local originalRect=GameTooltip.rect
local originalInfo=GameTooltip.primaryInfo
GameTooltip.primaryInfo={getterName="GetBagItem",getterArgs={6,1},tooltipData=originalInfo.tooltipData}
tick(0.13)
fire("BAG_UPDATE",6)
fire("BAG_UPDATE_DELAYED")
tick(0.13)
GameTooltip.rectValid=false
for _=1,3 do tick(0.13) end
GameTooltip.rectValid=true
tick(0.13)
GameTooltip.rect={950.2,300,300,320}
tick(0.13)
assert(companion:IsShown() and changes.Show==1 and changes.Hide==0 and changes.SetOwner==1)
assert(changes.ClearLines==1 and changes.ClearAllPoints==1 and changes.SetPoint==1)

-- A real position or content change updates the visible card once, without toggling it.
GameTooltip.rect={974,300,300,320}
tick(0.13)
assert(changes.ClearAllPoints==2 and changes.SetPoint==2)
local title=questTitles[98765]
questTitles[98765]="Aktualisierter Name der Bankquest"
fire("QUEST_DATA_LOAD_RESULT",98765,true)
assert(table.concat(companion.lines,"\n"):find("Aktualisierter Name der Bankquest",1,true))
assert(companion:IsShown() and changes.ClearLines==2 and changes.Show==2 and changes.Hide==0 and changes.SetOwner==1,
    ("shown=%s / clear=%d / show=%d / hide=%d / owner=%d"):format(tostring(companion:IsShown()), changes.ClearLines,
        changes.Show, changes.Hide, changes.SetOwner))
assert(changes.ClearAllPoints==2 and changes.SetPoint==2)
questTitles[98765]=title
fire("QUEST_DATA_LOAD_RESULT",98765,true)

GameTooltip.primaryInfo=nil
tick(0.13)
assert(companion:IsShown() and changes.Hide==0)
GameTooltip.primaryInfo=originalInfo
tick(0.13)
assert(companion:IsShown() and changes.Show==3 and changes.SetOwner==1)

GameTooltip.primaryInfo=nil
tick(0.13)
assert(companion:IsShown())
tick(0.13)
assert(not companion:IsShown() and changes.Hide==1)
tick(0.13)
assert(changes.Hide==1)
GameTooltip.primaryInfo=originalInfo
tick(0.13)
assert(companion:IsShown() and changes.Show==4 and changes.SetOwner==2)

GameTooltip:SetOwner(UIParent,"ANCHOR_RIGHT")
GameTooltip.primaryInfo=nil
tick(0.13)
assert(not companion:IsShown() and changes.Hide==2,"hovering another owner must hide the old card promptly")
GameTooltip:Hide()
GameTooltip.rect=originalRect
tick(0.13)

local bagnon=CreateFrame("Frame","TestBagnon",UIParent)
local bagnonBank=CreateFrame("Frame","TestBagnonBank",UIParent)
local bagnonButton=makeSlot(bagnon,0,1)
local bagnonBankButton=makeSlot(bagnonBank,6,1)
local cachedButton=makeSlot(bagnonBank,13,1)
local wrongBagButton=makeSlot(bagnon,6,1)
local player, alt={},{}
Bagnon={player=player,NumBags=5,LastBankBag=12,Frames={}}
function Bagnon.Frames:Get(id)
    if id=="inventory" then return bagnon end
    if id=="bank" then return bagnonBank end
    error("Questfund tried to inspect an unrelated Bagnon window")
end
for _, frame in ipairs({bagnon,bagnonBank}) do
    frame.owner=player
    function frame:IsCached() return self.cached end
end
for _, button in ipairs({bagnonButton,bagnonBankButton,cachedButton,wrongBagButton}) do
    function button:GetSlot() return self:GetBagID(),self:GetID() end
end
bagnon.ItemGroup={buttons={bagnonButton,wrongBagButton}}
bagnonBank.ItemGroup={buttons={bagnonBankButton,cachedButton}}
bank[13]={[1]=item(14047,"Kontobank",5)}
assert(border(bagnonButton)==0)
tick()
assert(border(bagnonButton)==4 and border(bagnonBankButton)==4)
assert(border(cachedButton)==0 and border(wrongBagButton)==0)
assertNativeSlotClick(bagnonButton,0,1)
assertNativeSlotClick(bagnonBankButton,6,1)
bagnon.owner=alt
bagnonBank.cached=true
tick()
assert(border(bagnonButton)==0 and border(bagnonBankButton)==0)
bagnon.owner=player
bagnonBank.cached=nil
bagnonButton:Hide()
tick()
assert(border(bagnonButton)==0 and border(bagnonBankButton)==4)
bagnonButton:Show()
addon.SetFeatureEnabled("bagnonBankBorders",false)
assert(border(bagnonButton)==4 and border(bagnonBankButton)==0 and border(bankButton)==4)
addon.SetFeatureEnabled("bagnonBankBorders",true)
assert(border(bagnonBankButton)==4)
assert(hoverTooltip(GameTooltip,"GetBagItem",{0,1},false,nil,bagnonButton):find("Wiederholbare Abgabe",1,true))
assert(hoverTooltip(GameTooltip,"GetHyperlink",{"item:14047"},false,14047,bagnonButton)=="Vorhandener WoW-Text")

local report=addon.GetDiagnosticReport()
assert(report:find("Bagnon bags: on / 1 visible, 1 marked",1,true))
fire("ADDON_ACTION_FORBIDDEN","SomeOtherAddon","UNKNOWN()")
assert(addon.GetDiagnosticReport()==report)
fire("ADDON_ACTION_FORBIDDEN","Questfund","UNKNOWN()")
assert(addon.GetDiagnosticReport():find("unattributed] ADDON_ACTION_FORBIDDEN",1,true))
assert(addon.IsFeatureEnabled("blizzardBorders") and addon.IsFeatureEnabled("bagnonBorders"))
local getSlot=bagnonButton.GetSlot
function bagnonButton:GetSlot()
    error("Interface/AddOns/Questfund/BagnonAnzeige.lua:58: attempt to call private-character-value",0)
end
tick()
assert(not addon.IsFeatureEnabled("bagnonBorders") and addon.IsFeatureEnabled("bagnonBankBorders"))
assert(border(bagnonButton)==0 and border(bagnonBankButton)==4 and border(bankButton)==4)
assert(hoverTooltip(GameTooltip,"GetBagItem",{0,1},false,nil,bagnonButton):find("Wiederholbare Abgabe",1,true))
report=addon.GetDiagnosticReport()
assert(report:find("BagnonAnzeige.lua:58",1,true) and not report:find("private-character-value",1,true))
bagnonButton.GetSlot=getSlot
click("Diagnose",QuestfundFenster,true)
assert(QuestfundDiagnose:IsShown())
assert(find("FontString","Nach Fehler pausiert",QuestfundDiagnose,true))
click("Pausierte Funktionen neu starten",QuestfundDiagnose,true)
assert(border(bagnonButton)==4 and addon.IsFeatureEnabled("bagnonBorders"))
click("Fehlerbericht auswählen",QuestfundDiagnose,true)
local exported=assert(find("EditBox","Questfund ? diagnostics"))
assert(exported:GetText()==addon.GetDiagnosticReport())
click("Fehlerprotokoll · An",QuestfundDiagnose,true)
local reportCount=#QuestfundDB.diagnosticLog
fire("ADDON_ACTION_BLOCKED","Questfund","UseContainerItem")
assert(#QuestfundDB.diagnosticLog==reportCount)
click("Fehlerprotokoll · Aus",QuestfundDiagnose,true)
SlashCmdList.QUESTFUND("diagnose")
assert(not QuestfundDiagnose:IsShown())
assertNativeSlotsUnmodified()
click("Farbränder · An",QuestfundFenster)
assert(QuestfundDB.slotBorders==false and border(bankButton)==0)
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1}):find("Questfund",1,true))
click("Farbränder · Aus",QuestfundFenster)
click("Tooltips · An",QuestfundFenster)
assert(QuestfundDB.slotBorders==true and QuestfundDB.slotTooltips==false and border(bankButton)==4)
assert(hoverTooltip(GameTooltip,"GetBagItem",{6,1})=="Vorhandener WoW-Text")

-- The settings tab edits the live bag, bank, and preview borders independently of tooltips.
bags[1][1]=item(999999,"Aktive Beute in der Tasche",1,true,98989,true)
ContainerFrameCombinedBags:UpdateItems()
fire("BAG_UPDATE_DELAYED")
assert(select(2,border(combined))==activeColor)
local defaultGlow=addon.GetBorderGlow()
local defaultOpacity=glowOpacity(bankButton)
local savedAngle=QuestfundDB.minimapAngle
local savedBank=QuestfundDB.bank
local defaultColors={}
for _,status in ipairs({"active","inactive","starter","repeatable","unknown"}) do
    defaultColors[status]=table.concat({addon.GetBorderColor(status)},",")
end
assert(not addon.GetBorderBlink() and not isBlinking(bankButton))

click("Farbränder",QuestfundFenster,true)
assert(not find("Button","Wiederholbar"))
local slider=assert(find("Slider",""))
local minimum,maximum=slider:GetMinMaxValues()
assert(minimum==0 and maximum==100 and slider:GetValue()==defaultGlow)
slider:SetValue(0)
assert(addon.GetBorderGlow()==0 and border(bankButton)==4 and glowOpacity(bankButton)==0)
slider:SetValue(100)
assert(addon.GetBorderGlow()==100 and glowOpacity(bankButton)>defaultOpacity)
assert(glowOpacity(bankButton)==glowOpacity(combined))

click("Farbe wählen")
assert(ColorPickerFrame:IsShown() and not ColorPickerFrame.info.hasOpacity)
ColorPickerFrame:ChooseColor(0.125,0.75,0.25)
local customColor="0.125,0.75,0.25,1"
assert(select(2,border(combined))==customColor and select(2,border(bankButton))==customColor)
assert(hasBorderColor(QuestfundFenster,customColor))
assert(table.concat({addon.GetBorderColor("inactive")},",")==defaultColors.inactive)
ColorPickerFrame:Cancel()
assert(select(2,border(combined))==activeColor and select(2,border(bankButton))==activeColor)
assert(not hasBorderColor(QuestfundFenster,customColor))

click("Farbe wählen")
ColorPickerFrame:ChooseColor(0.125,0.75,0.25)
ColorPickerFrame:Hide() -- Confirms the currently previewed color.
addon.SetBorderColor("starter",0.25,0.5,0.75)
assert(table.concat({addon.GetBorderColor("starter")},",")=="0.25,0.5,0.75")
assert(table.concat({addon.GetBorderColor("inactive")},",")==defaultColors.inactive)
click("Blinken · Aus")
assert(addon.GetBorderBlink() and isBlinking(combined) and isBlinking(bankButton))
bankButton.slotID=2
BankFrame.BankPanel:GenerateItemSlotsForSelectedTab()
tick()
assert(border(bankButton)==0 and not isBlinking(bankButton) and glowOpacity(bankButton)==0)
bankButton.slotID=1
BankFrame.BankPanel:RefreshAllItemsForSelectedTab()
tick()
assert(select(2,border(bankButton))==customColor and isBlinking(bankButton))
click("Funde",QuestfundFenster,true)
assert(find("Button","Wiederholbar") and select(2,border(combined))==customColor)
click("Farbränder",QuestfundFenster,true)
assert(slider:GetValue()==100 and find("Button","Blinken · An"))

click("Standardwerte")
assert(slider:GetValue()==defaultGlow and addon.GetBorderGlow()==defaultGlow)
assert(not addon.GetBorderBlink() and not isBlinking(combined) and not isBlinking(bankButton))
for status,color in pairs(defaultColors) do assert(table.concat({addon.GetBorderColor(status)},",")==color) end
assert(select(2,border(combined))==activeColor and select(2,border(bankButton))==activeColor)
assert(QuestfundDB.minimapAngle==savedAngle and QuestfundDB.bank==savedBank)
assert(QuestfundDB.slotBorders==true and QuestfundDB.slotTooltips==false)

bankAvailable=false
BankFrame:Hide()
fire("BANKFRAME_CLOSED")
assert(border(bankButton)==0)
""")

lua.execute(r"""
assert(addon.GetLanguage()=="deDE" and not QuestfundDB.language)
inCombat=true
click("English · Reload",QuestfundFenster,true)
assert(not reloadCount and not QuestfundDB.language and UIErrorsFrame.message=="Sprache nach dem Kampf wechseln.")
inCombat=false
click("English · Reload",QuestfundFenster,true)
assert(reloadCount==1 and QuestfundDB.language=="enUS" and addon.GetLanguage()=="enUS")
assert(addon.Place(0)=="Backpack" and addon.GetStatusLabel("active")=="Active quest")
QuestfundFenster:Hide()
""")

# Recreate the window as on reload, with a German game client and a saved English preference.
load((root / "Fenster.lua").read_text(encoding="utf-8"), "Fenster.lua")
lua.execute(r"""
addon.ToggleWindow()
assert(find("Button","Items",QuestfundFenster,true) and find("Button","No Active Quest"))
assert(find("Button","Deutsch · Neu laden",QuestfundFenster,true))
click("Borders",QuestfundFenster,true)
assert(find("FontString","Preview") and find("FontString","Glow Intensity") and find("Button","Choose Color"))
QuestfundMinimapButton:GetScript("OnEnter")(QuestfundMinimapButton)
assert(table.concat(GameTooltip.lines," "):find("Left-click",1,true))
QuestfundDB.slotTooltips=true
assert(hoverTooltip(GameTooltip,"GetBagItem",{0,1}):find("Repeatable turn-in",1,true))
SlashCmdList.QUESTFUND("lang de")
assert(reloadCount==2 and QuestfundDB.language=="deDE")
SlashCmdList.QUESTFUND("lang auto")
assert(reloadCount==2 and not QuestfundDB.language and addon.GetLanguage()=="deDE")
gameLocale="frFR"
assert(addon.GetLanguage()=="enUS")
""")
print("PASS: inventory, native and Bagnon borders, companion tooltip, diagnostics, localization, appearance, and navigation.")
