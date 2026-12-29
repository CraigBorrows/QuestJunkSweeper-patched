local _, Q = ...
-- Button-local mouse-transparent marks with a small explicit-delete button.
-- No fields/attributes/original scripts on Blizzard bag buttons are replaced.
local marks = setmetatable({}, { __mode = "k" })
local observed, owned = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local readers, providers, anchors, identities, euiSlots = {}, {}, {}, {}, {}
local candidates = setmetatable({}, { __mode = "k" })
local nativeContainers = setmetatable({}, { __mode = "k" })
local nativeNames = setmetatable({}, { __mode = "k" })
local NativeContainer
local discoveryDirty, lastDiscovery = true, -math.huge
local discoveryTimer, discoveryBudget, forceDiscovery = nil, 0, false
local discoveryOpen, discoveryRoot = false, nil
local GenericNeeded
local genericAncestors = setmetatable({}, { __mode = "k" })
local genericVisible = setmetatable({}, { __mode = "k" })
local genericCombatShows = setmetatable({}, { __mode = "k" })
local ignored, released, installed = {}, {}, {}
local betterHooked = setmetatable({}, { __mode = "k" })
-- Native ancestry handles clipping, strata, scale, alpha and window visibility.
local shownMarks = {}
-- Shared grace/recovery timer queues; never attach a new per-button OnUpdate.
local hoverTasks, tooltipTasks = {}, {}
local HideTrashTooltip
local function ResetHover(mark)
    mark.hoverEpoch = (mark.hoverEpoch or 0) + 1
    mark.hovered, mark.hoverPending, mark.hoverState = false, nil, "outside"
    hoverTasks[mark], tooltipTasks[mark] = nil, nil
end
local function Untrack(mark) shownMarks[mark] = nil end
local function SetVerdictTargetActive(target, active)
    if not target or target.reportActive == active then return end
    target.reportActive = active
    if target.clickOnly then target:SetMouseClickEnabled(active)
    else target:EnableMouse(active) end
    if active then target:Show()
    else target:Hide() end
end
local function HideMark(mark)
    if not mark then return end
    Untrack(mark)
    mark.active = false
    ResetHover(mark)
    if HideTrashTooltip then HideTrashTooltip(mark) end
    if mark.report then mark.report:EnableMouse(false); mark.report:Hide() end
    SetVerdictTargetActive(mark.verdict, false)
    mark:Hide(); mark.trash:Hide()
    if mark.flash then mark.flash:Hide() end
end
local function Track(_, mark) shownMarks[mark] = true end
Q.bagMarks = marks
function Q.HideBags()
    if Q.CancelBagRefresh then Q.CancelBagRefresh() end
    for mark in pairs(shownMarks) do HideMark(mark) end
end
-- Reject restricted data before indexing, comparing or calling bag APIs.
local function IndexField(object, key) return object[key] end
local function Field(object, key)
    object = Q.Table(object)
    if not object then return nil, true end
    local ok, value = pcall(IndexField, object, key)
    if not ok or Q.IsSecret(value) then return nil, true end
    return value, false
end
local function Real(value)
    if not Q.IsSecret(value) and type(value) == "number" and value == value and value > -math.huge and value < math.huge then return value end
end
local function Has(object, key)
    local value, unreadable = Field(object, key)
    return unreadable or value ~= nil
end
local function FirstField(object, ...)
    for i = 1, select("#", ...) do
        local key = select(i, ...)
        if Has(object, key) then return Field(object, key) end
    end
end
local function Method(object, key, ...)
    local fn = Field(object, key)
    if type(fn) == "function" then return Q.Call(fn, object, ...) end
end
local function Allowed(object)
    if not Q.Table(object) then return false end
    return not Has(object, "IsForbidden") or Q.Bool(Method(object, "IsForbidden")) == false
end
-- Keep a valid root nil distinct from restricted or throwing ancestry APIs.
local function Parent(object)
    local fn, unreadable = Field(object, "GetParent")
    if unreadable then return nil, true end
    if fn == nil then return nil, false end
    if type(fn) ~= "function" then return nil, true end
    local ok, parent = pcall(fn, object)
    if not ok or Q.IsSecret(parent) or (parent ~= nil and not Allowed(parent)) then return nil, true end
    return parent, false
end
local function Visible(object)
    if type(Field(object, "IsVisible")) == "function" then
        return Q.Bool(Method(object, "IsVisible")) == true
    end
    return Q.Bool(Method(object, "IsShown")) == true
end
local nativeShown, nativeHiddenAt, nativeShownAt = false, nil, nil
local nativeWatched = setmetatable({}, { __mode = "k" })
local function WatchNative(container)
    if not Allowed(container) or nativeWatched[container] then return end
    local hook = Field(container, "HookScript")
    if type(hook) ~= "function" then return end
    local hideHook = pcall(hook, container, "OnHide", function()
        -- OnHide precedes the post-hook: retain the visible transition until
        -- that hook consumes it. Earlier ESC/close-button hides must not match.
        nativeHiddenAt = Real(Q.Call(GetTime))
    end)
    local showHook = pcall(hook, container, "OnShow", function()
        nativeShownAt = Real(Q.Call(GetTime))
    end)
    nativeWatched[container] = hideHook and showHook
end
local function NativeBagsVisible()
    if Visible(ContainerFrameCombinedBags) then nativeShown = true; return true end
    for i = 1, math.min(Q.Number(NUM_CONTAINER_FRAMES, true) or 13, 30) do
        if Visible(_G["ContainerFrame" .. i]) then nativeShown = true; return true end
    end
    nativeShown = false
    return false
end
function Q.HasVisibleBags()
    if NativeBagsVisible() then return true end
    for button in pairs(readers) do if Visible(button) then return true end end
    if next(genericVisible) then return true end
    return false
end
local function Validate(bag, slot)
    bag, slot = Q.Number(bag, true), Q.Number(slot)
    if not bag or bag > Q.LastBag() or not slot then return end
    local count = Q.Number(Q.Call(C_Container and C_Container.GetContainerNumSlots, bag), true)
    if not count or slot > count then return end
    return bag, slot
end
local function Pair(object, method, reversed)
    local fn = Field(object, method)
    if type(fn) ~= "function" then return end
    local ok, first, second = pcall(fn, object)
    if not ok then return end
    if reversed then return Validate(second, first) end
    return Validate(first, second)
end
local function ResolveSlot(button)
    if not Allowed(button) then return nil, nil, "source-unreadable" end
    if ignored[button] or released[button] then return nil, nil, "decoration-or-released" end
    local rawInfo, hiddenInfo = Field(button, "info")
    local info = Q.Table(rawInfo)
    if hiddenInfo or (rawInfo ~= nil and not info) then return end
    if info and Has(info, "cached") and Q.Bool(Field(info, "cached")) ~= false then return end
    if Has(button, "OnItemEntryButtonEnter") then
        if Q.Bool(Q.Call(Field(Sorted, "IsPlayingCharacterSelected"))) ~= true then return end
    end
    if Has(button, "IsCached") and Q.Bool(Method(button, "IsCached")) ~= false then return end
    if Has(button, "isCached") and Q.Bool(Field(button, "isCached")) ~= false then return end
    if Has(button, "isLive") and Q.Bool(Field(button, "isLive")) ~= true then return end
    if readers[button] then
        local ok, bag, slot, reason = pcall(readers[button], button)
        if ok then
            if bag == nil then return nil, nil, reason or "reader-location" end
            return Validate(bag, slot)
        end
        return nil, nil, "reader-error"
    end
    -- Explicit identities are authoritative, including unreadable results.
    if Has(button, "BagID") or Has(button, "SlotID") then return Validate(Field(button, "BagID"), Field(button, "SlotID")) end
    local bag, slot
    if Has(button, "slotID") or Has(button, "slot") then slot = FirstField(button, "slotID", "slot")
    elseif Has(button, "GetSlotID") then slot = Method(button, "GetSlotID")
    else slot = Method(button, "GetID") end
    if Has(button, "bagID") or Has(button, "bag") then return Validate(FirstField(button, "bagID", "bag"), slot) end
    local native = NativeContainer(button)
    if native then
        -- Classic's template getters can legitimately return nil. Only a
        -- proven native individual-container ancestor supplies that fallback.
        local getter, unreadable = Field(button, "GetBagID")
        if unreadable then return end
        local nativeBag
        if getter ~= nil then
            if type(getter) ~= "function" then return end
            local ok
            ok, nativeBag = pcall(getter, button)
            if not ok or Q.IsSecret(nativeBag) then return end
        end
        if nativeBag == nil and native ~= ContainerFrameCombinedBags then nativeBag = Method(native, "GetID") end
        return Validate(nativeBag, slot)
    end
    if Has(button, "GetSlotAndBagID") then return Pair(button, "GetSlotAndBagID", true) end
    if Has(button, "GetBagAndSlot") then return Pair(button, "GetBagAndSlot") end
    if Has(button, "GetBagID") then return Validate(Method(button, "GetBagID"), slot) end
    -- A parent must expose bag identity. Arbitrary parent GetID() values also
    -- occur in merchant/equipment UI and must never be guessed as bag IDs.
    local viaBag = Has(button, "GetBag")
    local parent = Method(button, viaBag and "GetBag" or "GetParent")
    if viaBag and Q.Number(parent, true) then return Validate(parent, slot) end
    if not Allowed(parent) then return end
    if Has(parent, "GetBagID") then bag = Method(parent, "GetBagID")
    elseif Has(parent, "bagID") or Has(parent, "bag") then bag = FirstField(parent, "bagID", "bag")
    elseif viaBag then bag = Method(parent, "GetID") end
    return Validate(bag, slot)
end
-- Reject positively identified non-carried views even when their item happens
-- to equal an item in the player's carried slot.
local function NonCarried(button)
    local seen = {}
    local object = button
    for _ = 1, 16 do
        if not object then return false end
        if not Allowed(object) or seen[object] then return true end
        seen[object] = true
        local name = Q.String(Method(object, "GetName")) or ""
        local class = Q.String(Method(object, "GetClassName")) or ""
        name = (name .. class):lower()
        if name:find("guild", 1, true) or name:find("vault", 1, true)
            or name:find("voidstorage", 1, true) or name:find("bank", 1, true) then return true end
        for _, key in ipairs({ "isguild", "isGuild", "isGuildBank", "isVault", "isBank" }) do
            if Has(object, key) and Q.Bool(Field(object, key)) ~= false then return true end
        end
        local owner = Method(object, "GetOwner")
        if owner and (not Allowed(owner) or (Has(owner, "isguild") and Q.Bool(Field(owner, "isguild")) ~= false)) then return true end
        local pickup = Field(object, "PickupItem")
        if pickup and ((type(PickupGuildBankItem) == "function" and pickup == PickupGuildBankItem)
            or (type(ClickVoidStorageSlot) == "function" and pickup == ClickVoidStorageSlot)) then return true end
        local frame, unreadable = Field(object, "frame")
        if unreadable then return true end
        if frame ~= nil then object = frame
        else
            object, unreadable = Parent(object)
            if unreadable then return true end
        end
    end
    return true -- ancestry could not be inspected completely
end
-- Icon evidence is accepted only for native carried-container members with
-- their current physical ancestry intact, or source-backed template adapters.
-- A native Items list alone is insufficient: tdBag2 can reuse these frames.
NativeContainer = function(button)
    if providers[button] or Has(button, "meta") or Has(button, "frame") then return end
    local container = nativeContainers[button]
    if not Allowed(container) then return end
    local nativeName = nativeNames[container]
    if not nativeName or _G[nativeName] ~= container then return end
    local items = Q.Table(Field(container, "Items"))
    local member = false
    if items then
        for _, item in ipairs(items) do if item == button then member = true; break end end
    end
    if not member then
        local name = nativeNames[container]
        local size = Q.Number(Field(container, "size"), true)
        if name and _G[name] == container and size then
            for i = 1, math.min(size, 200) do
                if _G[name .. "Item" .. i] == button then member = true; break end
            end
        end
    end
    if not member then return end
    local parent, unreadable = Parent(button)
    local seen = {}
    for _ = 1, 32 do
        if unreadable or not parent or seen[parent] then return end
        if parent == container then return container end
        seen[parent] = true
        parent, unreadable = Parent(parent)
    end
end
local function TemplateButton(button)
    local provider = providers[button]
    if provider then return provider == "LiteBag" or provider == "BaudBag" or provider == "Baggins" end
    return NativeContainer(button) ~= nil
end
local function IconMatches(button, current)
    if not TemplateButton(button) then return false end
    local icon
    if Has(button, "Icon") then icon = Q.Table(Field(button, "Icon"))
    elseif Has(button, "icon") then icon = Q.Table(Field(button, "icon"))
    else
        local name = Q.String(Method(button, "GetName"))
        icon = name and Q.Table(_G[name .. "IconTexture"])
    end
    local texture = icon and Q.Number(Method(icon, "GetTexture"))
    local expected = Q.Number(Field(current, "iconFileID"))
    return texture ~= nil and expected ~= nil and texture == expected
end
local function DisplayMatches(button, bag, slot, source, authoritative)
    if authoritative then
        source = Q.Table(source)
        if not source then return false end
    else source = identities[button] and Q.Table(Q.Call(identities[button], button)) end
    if identities[button] and not source then return false end
    if not source then
        for _, key in ipairs({ "info", "BGR", "details" }) do
            if Has(button, key) then
                source = Q.Table(Field(button, key))
                if not source then return false end
                break
            end
        end
    end
    source = source or button
    local current = Q.Table(Q.Call(C_Container and C_Container.GetContainerItemInfo, bag, slot))
    local id = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
    local link = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
    local count = current and Q.Number(Field(current, "stackCount"))
    if not id or not link or not count or Q.Number(Field(current, "itemID")) ~= id or Q.ItemID(link) ~= id then return false, "inventory-unreadable" end
    local found = false
    for _, key in ipairs({ "itemID", "itemId", "id", "itemLink", "hyperlink", "link" }) do
        if Has(source, key) then
            local value = Field(source, key)
            if key == "itemID" or key == "itemId" or key == "id" then
                if Q.Number(value) ~= id then return false, "display-" .. key end
            elseif Q.String(value) ~= link then return false, "display-" .. key end
            found = true
        end
    end
    if not found then
        if identities[button] then return false end
        local getter, unreadable = Field(button, "GetItemID")
        if unreadable then return false end
        local value
        if getter ~= nil then
            if type(getter) ~= "function" then return false end
            local ok
            ok, value = pcall(getter, button)
            if not ok or Q.IsSecret(value) then return false end
        end
        if value ~= nil then
            if Q.Number(value) ~= id then return false end
        elseif not IconMatches(button, current) then return false end
    end
    local counted = false
    for _, key in ipairs({ "stackCount", "currentItemCount", "itemCount", "count" }) do
        if Has(source, key) then
            if Q.Number(Field(source, key)) ~= count then return false, "display-" .. key end
            counted = true
        end
    end
    if providers[button] ~= "EllesmereUIBags" then
        if Has(button, "count") then
            if Q.Number(Field(button, "count")) ~= count then return false, "button-count" end
            counted = true
        end
        local countRegion = Field(button, "Count")
        if not counted and countRegion then
            local text = Q.String(Method(countRegion, "GetText"))
            local shownCount = text == "" and 1 or (text and tonumber(text))
            if shownCount ~= count then return false, "button-Count" end
            counted = true
        end
    end
    return counted, not counted and "display-count-missing" or nil
end
local function ButtonSlot(button)
    -- Baggins can show an aggregate count while retaining the physical count
    -- in button.count. That display does not promise a single carried stack.
    if providers[button] == "Baggins" and Has(button, "countoverride")
        and Q.Bool(Field(button, "countoverride")) ~= false then return end
    local bag, slot
    if providers[button] == "EllesmereUIBags" then
        local location = euiSlots[button]
        if not location then return end
        bag, slot = Validate(location.bag, location.slot)
    else
        if NonCarried(button) then return nil, nil, "non-carried-or-ancestry" end
        local meta = Field(button, "meta")
        if meta then
            if not Allowed(meta) or Q.Bool(Method(meta, "IsBag")) ~= true
                or Q.Bool(Method(meta, "IsSelf")) ~= true then return end
        end
        local reason
        bag, slot, reason = ResolveSlot(button)
        if not bag then return nil, nil, reason or "location-or-lifecycle" end
    end
    if bag then
        local matches, reason = DisplayMatches(button, bag, slot)
        if matches then return bag, slot end
        return nil, nil, reason or "display-identity-or-count"
    end
    return nil, nil, "location-or-lifecycle"
end
Q.BagButtonSlot = ButtonSlot
-- Physical rectangles are diagnostics only; the client owns clipping.
local function PhysicalRect(frame)
    local fn = Field(frame, "GetRect")
    if type(fn) ~= "function" then return end
    local ok, x, y, w, h = pcall(fn, frame)
    local scale = Real(Method(frame, "GetEffectiveScale"))
    if not ok or not scale or scale <= 0 or not Real(x) or not Real(y)
        or not Real(w) or not Real(h) or w <= 0 or h <= 0 then return end
    return x*scale, y*scale, (x+w)*scale, (y+h)*scale
end
-- The client clips our children and hit rectangles along with the item button.
local function SourceVisible(button)
    return Allowed(button) and Visible(button)
end
local function CursorState()
    if Q.IsSecret(GetCursorInfo) or type(GetCursorInfo) ~= "function" then return end
    local ok, kind = pcall(GetCursorInfo)
    if not ok or Q.IsSecret(kind) then return end
    if kind == nil then return "empty" end
    if Q.String(kind) then return "occupied" end
end
local function MarkLevels(button, mark)
    if not mark then return end
    local width = Real(Method(button, "GetWidth")) or 32
    local size = math.max(12, width * 0.45)
    if mark.iconSize ~= size then
        mark.badge:SetSize(size, size)
        mark.trash:SetSize(size, size)
        mark.iconSize = size
    end
    local level = Q.Number(Method(button, "GetFrameLevel"), true)
    if providers[button] == "EllesmereUIBags" then
        local overlay = Q.Table(Field(button, "_textOverlay"))
        local overlayLevel = Q.Number(Method(overlay, "GetFrameLevel"), true)
        if overlayLevel then level = math.max(level or 0, overlayLevel) end
    end
    if level then
        if Method(mark, "GetFrameLevel") ~= level + 2 then mark:SetFrameLevel(level + 2) end
        if Method(mark.trash, "GetFrameLevel") ~= level + 3 then mark.trash:SetFrameLevel(level + 3) end
        if mark.verdict and Method(mark.verdict, "GetFrameLevel") ~= level + 2 then
            mark.verdict:SetFrameLevel(level + 2)
        end
    end
end
HideTrashTooltip = function(mark)
    local tooltip = Q.Table(GameTooltip)
    if tooltip and Q.Bool(Q.Call(tooltip.IsOwned, tooltip, mark.trash)) == true then
        Q.Call(tooltip.Hide, tooltip)
    end
end
local function HoverCurrent(button, mark)
    if not mark.active or not Q.options.mark or Q.InCombat() or not SourceVisible(button) then return false end
    local bag, slot = ButtonSlot(button)
    if bag ~= mark.bag or slot ~= mark.slot then return false end
    local id = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
    local link = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
    local result = id and Q.cache[id]
    return id == mark.itemID and link ~= nil and link == mark.itemLink
        and result and result.state == "obsolete"
end
local function MouseOver(frame, slop)
    if Q.Bool(Q.Call(MouseIsOver, frame)) == true then return true end
    if not slop or Q.IsSecret(GetCursorPosition) or type(GetCursorPosition) ~= "function" then return false end
    -- Use physical coordinates for a 3px grace margin, without depending on
    -- client-specific MouseIsOver offset conventions. Never run this per frame.
    local ok, x, y = pcall(GetCursorPosition)
    if not ok or not Real(x) or not Real(y) then return false end
    local left, bottom, right, top = PhysicalRect(frame)
    return left ~= nil and x >= left - 3 and x <= right + 3 and y >= bottom - 3 and y <= top + 3
end
local function EnterMark(button, mark, state)
    if not mark or not mark.active or mark.reportMode then return end
    if Q.InCombat() or not SourceVisible(button) then HideMark(mark); return end
    hoverTasks[mark], mark.hoverPending = nil, nil
    mark.hovered, mark.hoverState = true, state
    mark.trash:Show()
end
local function OutsideMark(mark)
    ResetHover(mark)
    mark.trash:Hide()
    HideTrashTooltip(mark)
end
local hoverTimerPending = false
local ScheduleHoverTimer
local function FlushHover()
    hoverTimerPending = false
    local now = Real(Q.Call(GetTime)) or 0
    for mark, task in pairs(hoverTasks) do
        if task.due <= now then
            local button = owned[mark]
            if task.epoch ~= mark.hoverEpoch then
                hoverTasks[mark], mark.hoverPending = nil, nil
            elseif not HoverCurrent(button, mark) then HideMark(mark)
            elseif MouseOver(mark.trash) then EnterMark(button, mark, "trash")
            elseif MouseOver(button) then EnterMark(button, mark, "button")
            elseif CursorState() == "occupied" then
                -- Cursor payloads can suppress mouse focus during native drag.
                -- Retain the established target and recheck through one shared
                -- timer until release, validating source identity each time.
                task.due = now + 0.12
            elseif not task.slopRetried and (MouseOver(mark.trash, true) or MouseOver(button, true)) then
                -- A near miss earns ONE extra grace interval. Without this
                -- bound, a pointer just outside the real rect has no new leave
                -- event and could keep an unreachable corner visible forever.
                task.slopRetried, task.due = true, now + 0.12
            else OutsideMark(mark) end
        end
    end
    ScheduleHoverTimer()
end
ScheduleHoverTimer = function()
    if hoverTimerPending or not next(hoverTasks) then return end
    local now, due = Real(Q.Call(GetTime)) or 0, nil
    for _, task in pairs(hoverTasks) do due = math.min(due or task.due, task.due) end
    hoverTimerPending = true
    C_Timer.After(math.max(0, due - now), FlushHover)
end
local function LeaveMark(button, mark)
    if not mark or not mark.active or not mark.hovered or mark.hoverPending then return end
    if Q.InCombat() or not SourceVisible(button) then HideMark(mark); return end
    if not C_Timer or type(C_Timer.After) ~= "function" then OutsideMark(mark); return end
    mark.hoverState, mark.hoverPending = "grace", true
    hoverTasks[mark] = {epoch=mark.hoverEpoch, due=(Real(Q.Call(GetTime)) or 0) + 0.12}
    ScheduleHoverTimer()
end
local function RefreshHover(button, mark)
    if MouseOver(mark.trash) then EnterMark(button, mark, "trash")
    elseif MouseOver(button) then EnterMark(button, mark, "button")
    elseif providers[button] == "EllesmereUIBags" then LeaveMark(button, mark)
    elseif not mark.hovered then mark.trash:Hide() end
    -- A repaint cannot override an established enter or an unexpired grace.
    -- Ordinary sources leave through hooks; EUI alone needs its existing poll.
end
local function ShowTrashTooltip(button, mark)
    if not HoverCurrent(button, mark) or not Visible(mark.trash) then HideTrashTooltip(mark); return end
    local tooltip = Q.Table(GameTooltip)
    if not tooltip then return end
    Q.Call(tooltip.SetOwner, tooltip, mark.trash, "ANCHOR_RIGHT")
    local setter = Field(tooltip, "SetBagItem")
    if type(setter) ~= "function" or not pcall(setter, tooltip, mark.bag, mark.slot) then
        Q.Call(tooltip.Hide, tooltip)
        return
    end
    Q.Call(tooltip.AddLine, tooltip, Q.L.deleteHint, 0.35, 1, 0.35, true)
    Q.Call(tooltip.Show, tooltip)
end
local tooltipTimerPending = false
local function RecoverTrashTooltips()
    tooltipTimerPending = false
    local batch = tooltipTasks
    tooltipTasks = {}
    for mark, epoch in pairs(batch) do
        local button = owned[mark]
        if epoch == mark.hoverEpoch and mark.active and not Q.InCombat()
            and Visible(mark.trash) and MouseOver(mark.trash) then
            ShowTrashTooltip(button, mark)
        end
    end
end
local function QueueTooltipRecovery(mark)
    if not mark or not mark.active or not C_Timer or type(C_Timer.After) ~= "function" then return end
    tooltipTasks[mark] = mark.hoverEpoch
    if tooltipTimerPending then return end
    tooltipTimerPending = true
    C_Timer.After(0, RecoverTrashTooltips)
end
-- Only a visible, current carried-slot corner can advertise Shift-click.
function Q.HasReportCorner(itemID, bag, slot)
    itemID, bag, slot = Q.Number(itemID), Q.Number(bag, true), Q.Number(slot)
    if not itemID or not bag or not slot or not Q.options.mark or Q.InCombat() then return false end
    for mark in pairs(shownMarks) do
        if mark.active and mark.reportMode and mark.itemID == itemID and mark.bag == bag and mark.slot == slot
            and mark.report and Visible(mark.report) and SourceVisible(owned[mark]) then
            local currentBag, currentSlot = ButtonSlot(owned[mark])
            local currentID = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
            local currentLink = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
            if currentBag == bag and currentSlot == slot and currentID == itemID and currentLink and currentLink == mark.itemLink then
                return true
            end
        end
    end
    return false
end
local tooltipSlot
local slotTargets = setmetatable({}, { __mode = "k" })

local function NewVerdictTarget(parent, source, click, needsClickOnly)
    local target = CreateFrame("Button", nil, parent)
    target:EnableMouse(false)
    target.clickOnly = type(target.SetMouseClickEnabled) == "function"
        and type(target.SetMouseMotionEnabled) == "function"
    if needsClickOnly and not target.clickOnly then target:Hide(); return false end
    owned[target] = source
    target:RegisterForClicks("LeftButtonUp")
    Q.Call(target.SetPassThroughButtons, target, "RightButton", "MiddleButton", "Button4", "Button5")
    target:SetScript("OnClick", click)
    if target.clickOnly then
        -- The source still receives hover, keeping its native tooltip and
        -- QJS trash hover handling alive while this button receives clicks.
        target:SetMouseMotionEnabled(false)
    end
    SetVerdictTargetActive(target, false)
    return target
end

local function VerdictSlotID(button, context)
    if not SourceVisible(button) then return end
    local bag, slot = ButtonSlot(button)
    if bag ~= context.bag or slot ~= context.slot then return end
    local id = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
    local link = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
    if id == context.itemID and link and link == context.itemLink then return id end
end

local function ReportVerdict(button, context, expected)
    local id = VerdictSlotID(button, context)
    if not id then return end
    Q.Refresh(true, true)
    local result = Q.cache[id]
    if Q.VerdictReportKind(id, result) == expected then Q.OpenItemReport(id, result) end
end

function Q.ClearVerdictReportSlot(tooltip)
    if tooltipSlot and (not tooltip or tooltipSlot.tooltip == tooltip) then
        SetVerdictTargetActive(tooltipSlot.target, false)
        tooltipSlot = nil
    end
end

local function TooltipSlotCurrent(context)
    return Q.options.tooltip == true and not Q.InCombat() and Visible(context.tooltip)
        and Method(context.tooltip, "GetOwner") == context.button
end

function Q.UpdateVerdictReportSlot(tooltip)
    local context = tooltipSlot
    if not context or (tooltip and context.tooltip ~= tooltip) then return end
    local active = Q.VerdictReportModifiersDown() and TooltipSlotCurrent(context)
        and VerdictSlotID(context.button, context) ~= nil
    SetVerdictTargetActive(context.target, active)
end

function Q.SetVerdictReportSlot(tooltip, button, bag, slot, id, kind)
    if not SourceVisible(button) or Q.InCombat() then return false end
    local link = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
    if not link then return false end
    local target = slotTargets[button]
    if target == nil then
        target = NewVerdictTarget(button, button, function(self, mouseButton)
            local context = tooltipSlot
            if mouseButton ~= "LeftButton" or not context or context.target ~= self
                or not Q.VerdictReportModifiersDown() or not TooltipSlotCurrent(context) then return end
            ReportVerdict(button, context, context.kind)
        end, true)
        slotTargets[button] = target
        if target then target:SetAllPoints(button) end
    end
    if not target then return false end
    local level = Q.Number(Method(button, "GetFrameLevel"), true)
    if level then target:SetFrameLevel(level + 1) end
    Q.ClearVerdictReportSlot()
    tooltipSlot = {tooltip=tooltip, button=button, target=target, itemID=id, itemLink=link, bag=bag, slot=slot, kind=kind}
    Q.UpdateVerdictReportSlot(tooltip)
    return true
end

local function UpdateVerdictCorner(button, mark)
    if not Q.VerdictReportModifiersDown or not Q.VerdictReportModifiersDown() or mark.reportMode or not Q.options.mark
        or not SourceVisible(button) or not Q.VerdictReportKind
        or Q.VerdictReportKind(mark.itemID, Q.cache[mark.itemID]) ~= "obsolete" then
        SetVerdictTargetActive(mark.verdict, false)
        return
    end
    if not mark.verdict then
        local target = NewVerdictTarget(mark, button, function(_, mouseButton)
            if mouseButton ~= "LeftButton" or Q.InCombat() or not Q.VerdictReportModifiersDown()
                or not Q.options.mark or not mark.active or mark.reportMode then return end
            ReportVerdict(button, mark, "obsolete")
        end)
        mark.verdict = target
        target:SetAllPoints(mark.badge)
        MarkLevels(button, mark)
    end
    SetVerdictTargetActive(mark.verdict, true)
end

-- Refresh owned report views on modifier changes.
function Q.UpdateReportInteraction()
    Q.UpdateVerdictReportSlot()
    for mark in pairs(shownMarks) do
        local button = owned[mark]
        if Q.InCombat() or not SourceVisible(button) then HideMark(mark)
        elseif mark.reportMode and mark.report then
            mark.report:EnableMouse(Q.ReportShiftDown and Q.ReportShiftDown() or false)
        else UpdateVerdictCorner(button, mark) end
    end
end
local function Mark(button, state, bag, slot, id, link)
    local mark = marks[button]
    if state ~= "obsolete" and state ~= "report" then HideMark(mark); return end
    if Q.InCombat() then return end
    if not mark then
        mark = CreateFrame("Frame", nil, button)
        mark:SetScript("OnHide", function() HideMark(mark) end)
        mark:EnableMouse(false)
        mark:SetAllPoints(button)
        mark.badge = mark:CreateTexture(nil, "OVERLAY", nil, 7)
        mark.badge:SetTexture("Interface\\AddOns\\QuestJunkSweeper\\media\\check")
        mark.badge:SetVertexColor(1, 1, 1, 1)
        mark.badge:SetPoint("BOTTOMLEFT", mark, "BOTTOMLEFT", 2, 2)
        local trash = CreateFrame("Button", nil, mark)
        owned[mark], owned[trash] = button, button
        mark.trash = trash
        trash:SetSize(16, 16)
        trash:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
        trash:RegisterForClicks("LeftButtonUp")
        -- Native routing avoids invoking an item-use handler from addon code.
        -- Older clients conservatively consume right-clicks on this corner.
        local passthrough = Field(trash, "SetPassThroughButtons")
        if type(passthrough) == "function" then Q.Call(passthrough, trash, "RightButton") end
        trash:RegisterForDrag("LeftButton")
        local icon = trash:CreateTexture(nil, "OVERLAY", nil, 7)
        icon:SetTexture("Interface\\AddOns\\QuestJunkSweeper\\media\\trash")
        icon:SetVertexColor(1, 1, 1, 1)
        icon:SetAllPoints(trash)
        -- Call the current original script synchronously with its real self and
        -- arguments. No synthetic :Click(), secure attributes or script changes.
        -- The guard prevents a third-party handler bouncing back into this icon.
        local forwarding, passLeftClick, dragged, clickArmed = false, false, false, false
        local function Forward(script, ...)
            if not Q.NoSpellTarget() or providers[button] == "EllesmereUIBags" or forwarding or not SourceVisible(button) or Q.Bool(Q.Call(InCombatLockdown)) ~= false or not ButtonSlot(button) then return end
            local fn = Method(button, "GetScript", script)
            if Q.IsSecret(fn) or type(fn) ~= "function" then return end
            forwarding = true
            pcall(fn, button, ...)
            forwarding = false
        end
        trash:SetScript("OnMouseDown", function(_, mouseButton, ...)
            dragged, clickArmed = false, mouseButton == "LeftButton" and Q.NoSpellTarget()
            passLeftClick = mouseButton == "LeftButton" and CursorState() == "occupied"
            if mouseButton == "LeftButton" and passLeftClick then Forward("OnMouseDown", mouseButton, ...) end
        end)
        trash:SetScript("OnMouseUp", function(_, mouseButton, ...)
            if mouseButton == "LeftButton" and passLeftClick then Forward("OnMouseUp", mouseButton, ...) end
        end)
        trash:SetScript("OnClick", function(_, mouseButton, ...)
            if forwarding or mouseButton ~= "LeftButton" or not Q.NoSpellTarget() then clickArmed = false; return end
            local armed = clickArmed
            clickArmed = false
            if not armed then return end
            if dragged then dragged, passLeftClick = false, false; return end
            local cursorState = CursorState()
            local forwardClick = passLeftClick or cursorState == "occupied"
            passLeftClick = false
            if forwardClick then Forward("OnClick", mouseButton, ...); return end
            if cursorState ~= "empty" then return end
            local bag, slot = ButtonSlot(button)
            local visible
            if providers[button] == "EllesmereUIBags" then visible = mark.active
            else visible = SourceVisible(button) end
            if not visible or not bag or bag ~= mark.bag or slot ~= mark.slot then Q.ScheduleBags(); return end
            local currentID = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
            local currentLink = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
            if currentID ~= mark.itemID or not currentLink or currentLink ~= mark.itemLink then Q.ScheduleBags(); return end
            Q.ConfirmDelete(bag, slot)
        end)
        trash:SetScript("OnDragStart", function(_, ...)
            dragged = true
            Forward("OnDragStart", ...)
        end)
        trash:SetScript("OnDragStop", function(_, ...)
            Forward("OnDragStop", ...)
        end)
        trash:SetScript("OnReceiveDrag", function(_, ...)
            dragged = true
            Forward("OnReceiveDrag", ...)
        end)
        trash:SetScript("OnEnter", function()
            EnterMark(button, mark, "trash")
            ShowTrashTooltip(button, mark)
            -- Foreign source OnLeave may hide GameTooltip after this enter.
            QueueTooltipRecovery(mark)
        end)
        trash:SetScript("OnLeave", function()
            HideTrashTooltip(mark)
            LeaveMark(button, mark)
        end)
        trash:SetScript("OnHide", function()
            passLeftClick, dragged, clickArmed = false, false, false
            ResetHover(mark)
            HideTrashTooltip(mark)
        end)
        marks[button] = mark
    end
    local anchor = button
    mark:SetAllPoints(anchor)
    Q.Call(mark.trash.ClearAllPoints, mark.trash)
    mark.trash:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -2, -2)
    MarkLevels(button, mark)
    if mark.bag ~= bag or mark.slot ~= slot or mark.itemID ~= id or mark.itemLink ~= link then
        HideMark(mark)
    end
    mark.bag, mark.slot, mark.itemID, mark.itemLink = bag, slot, id, link
    mark.reportMode = state == "report"
    mark.active = true
    mark:Show()
    Track(button, mark)
    if mark.reportMode then
        SetVerdictTargetActive(mark.verdict, false)
        if mark.euiHoverPoll then mark:SetScript("OnUpdate", nil); mark.euiHoverPoll = nil end
        ResetHover(mark)
        mark.trash:Hide(); Q.Call(mark.badge.Hide, mark.badge)
        if not mark.report then
            local report = CreateFrame("Button", nil, mark)
            mark.report, owned[report] = report, button
            report:SetSize(14, 14)
            report:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
            report:RegisterForClicks("LeftButtonUp")
            local icon = report:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints(report)
            icon:SetTexture("Interface\\AddOns\\QuestJunkSweeper\\media\\unknown")
            icon:SetVertexColor(1, 1, 1, 1)
            report:SetScript("OnClick", function(_, mouseButton)
                if mouseButton ~= "LeftButton" or Q.InCombat() or not Q.ReportShiftDown()
                    or not mark.active or not mark.reportMode or not SourceVisible(button) then return end
                local currentBag, currentSlot = ButtonSlot(button)
                if currentBag ~= mark.bag or currentSlot ~= mark.slot then return end
                local currentID = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, currentBag, currentSlot))
                local currentLink = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, currentBag, currentSlot))
                if currentID ~= mark.itemID or currentLink ~= mark.itemLink then return end
                Q.Refresh(true, true)
                if Q.CanReport(Q.cache[currentID]) then Q.OpenItemReport(currentID) end
            end)
        end
        mark.report:Show()
        mark.report:EnableMouse(Q.ReportShiftDown and Q.ReportShiftDown() or false)
    else
        if mark.report then mark.report:EnableMouse(false); mark.report:Hide() end
        Q.Call(mark.badge.Show, mark.badge)
        UpdateVerdictCorner(button, mark)
        if providers[button] == "EllesmereUIBags" and not mark.euiHoverPoll then
            mark.euiHoverPoll = true
            -- EUI forbids source hooks. Only visible active owned marks poll,
            -- at most ten times per second; hidden frames receive no updates.
            local elapsed = 0
            mark:SetScript("OnUpdate", function(_, delta)
                elapsed = elapsed + delta
                if elapsed < 0.1 then return end
                elapsed = 0
                if not mark.active or mark.reportMode then return end
                if Q.InCombat() or not SourceVisible(button) then HideMark(mark); return end
                RefreshHover(button, mark)
            end)
        end
        RefreshHover(button, mark)
    end
end
local function Hidden(target)
    if target and target == discoveryRoot then
        discoveryOpen, discoveryBudget, discoveryDirty = false, 0, true
    end
    if not target then
        for mark in pairs(shownMarks) do
            if not Visible(owned[mark]) then HideMark(mark) end
        end
    end
end
Q.BagWindowHidden = Hidden
local VisitButton, QueueButton
local painted = setmetatable({}, { __mode = "k" })
local pending = setmetatable({}, { __mode = "k" })
local retryScheduled = false
local function RetryButtons()
    retryScheduled = false
    if Q.InCombat() then
        for button in pairs(pending) do HideMark(marks[button]); pending[button] = nil end
        return
    end
    local batch = pending
    pending = setmetatable({}, { __mode = "k" })
    local budget = 8
    for button, attempts in pairs(batch) do
        batch[button] = nil
        if not VisitButton(button) and attempts < 3 and Visible(button) then pending[button] = attempts + 1 end
        budget = budget - 1
        if budget == 0 then break end
    end
    for button, attempts in pairs(batch) do pending[button] = attempts end
    if next(pending) and C_Timer and type(C_Timer.After) == "function" then
        retryScheduled = true
        C_Timer.After(0, RetryButtons)
    end
end
QueueButton = function(button)
    if Q.InCombat() then HideMark(marks[button]); return end
    pending[button] = pending[button] or 1
    if not retryScheduled and C_Timer and type(C_Timer.After) == "function" then
        retryScheduled = true
        C_Timer.After(0, RetryButtons)
    end
end
-- Refresh on source lifecycle/paint work, never on an idle watcher.
local function GenericRoot(button)
    if readers[button] or nativeContainers[button] then return end
    local object, root, seen = button, nil, {}
    for _ = 1, 32 do
        if not object or object == UIParent then break end
        if seen[object] then root = nil; break end
        seen[object], root = true, object
        local unreadable
        object, unreadable = Parent(object)
        if unreadable then root = nil; break end
    end
    if object and object ~= UIParent then root = nil end
    genericAncestors[button] = root
    genericVisible[button] = root and Visible(button) or nil
    if discoveryOpen and not discoveryRoot then discoveryRoot = root end
    return root
end
local function Observe(button)
    GenericRoot(button)
    if observed[button] ~= nil then return observed[button] end
    if providers[button] == "EllesmereUIBags" then observed[button] = true; return true end
    local hook = Field(button, "HookScript")
    if type(hook) ~= "function" then observed[button] = false; return false end
    -- Only source-button hooks: a generic source detects its root opening;
    -- BetterBags sources enqueue themselves without any layout-wide pass.
    local showHook = pcall(hook, button, "OnShow", function()
        if Q.InCombat() then
            if genericAncestors[button] then genericCombatShows[button] = true end
            HideMark(marks[button]); return
        end
        if providers[button] == "BetterBags" then QueueButton(button)
        else
            local root = GenericRoot(button)
            if root and (not discoveryOpen or discoveryRoot ~= root) then Q.OpenBagDiscovery(root) end
            Q.ScheduleBags()
        end
    end)
    local hideHook = pcall(hook, button, "OnHide", function()
        local mark = marks[button]
        HideMark(mark)
        genericVisible[button], genericCombatShows[button] = nil, nil
        -- Combat may hide an entire window after its opening budget settled.
        -- Reset that session using the cached root without walking ancestry.
        local root
        if Q.InCombat() then root = genericAncestors[button]
        else root = GenericRoot(button) end
        if root and not Visible(root) then Hidden(root) end
    end)
    local enterHook = pcall(hook, button, "OnEnter", function()
        EnterMark(button, marks[button], "button")
    end)
    local leaveHook = pcall(hook, button, "OnLeave", function()
        LeaveMark(button, marks[button])
        -- Also queue after source leave: it can run after the trash's enter.
        QueueTooltipRecovery(marks[button])
    end)
    observed[button] = showHook and hideHook and enterHook and leaveHook
    return observed[button]
end
VisitButton = function(button, discovery)
    if Q.InCombat() then HideMark(marks[button]); return end
    if Q.stats then
        Q.stats.visited = Q.stats.visited + 1
        local counter = discovery and "discoveryVisits" or "paintVisits"
        Q.stats[counter] = (Q.stats[counter] or 0) + 1
    end
    if not Allowed(button) or owned[button] or ignored[button] then return true end
    if Has(button, "_textOverlay") and providers[button] ~= "EllesmereUIBags" then return true end
    local name = Q.String(Method(button, "GetName"))
    if name and name:match("^BetterBagsItemButton%d+Decoration$") then return true end
    if not Visible(button) then painted[button] = nil; Mark(button, nil); return true end
    local bag, slot, rejection = ButtonSlot(button)
    if not bag then
        painted[button] = nil; Mark(button, nil)
        -- Released/static/virtual/bank sources need a new provider draw, not
        -- repeated reads next frame. Missing display data can still settle.
        return rejection == "decoration-or-released" or rejection == "non-carried-or-ancestry"
            or (type(rejection) == "string" and rejection:match("^lifecycle%-") ~= nil)
    end
    candidates[button] = true
    if not Observe(button) then Mark(button, nil); return true end
    local id = Q.slots and Q.slots[bag .. ":" .. slot]
    local current = Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
    local result = id and current == id and Q.cache[id]
    local state = result and result.state
    local link = Q.String(Q.Call(C_Container and C_Container.GetContainerItemLink, bag, slot))
    local refresh = Q.stats and Q.stats.refreshes or 0
    local reportable = Q.CanReport(result)
    local wantsMark = Q.options.mark == true and (state == "obsolete" or reportable)
    local previous = painted[button]
    if providers[button] == "BetterBags" and previous and previous.link == link
        and previous.refresh == refresh and previous.result == result and previous.state == state
        and previous.enabled == Q.options.mark and previous.bag == bag and previous.slot == slot
        and (marks[button] and marks[button].active or false) == wantsMark then
        MarkLevels(button, marks[button])
        return true
    end
    if reportable then state = "report" end
    if not Q.options.mark or (state ~= "obsolete" and state ~= "report") then state = nil end
    local visible = SourceVisible(button) and (not anchors[button] or Visible(anchors[button]))
    Mark(button, visible and state or nil, bag, slot, current, link)
    if link and result then
        painted[button] = {link=link, refresh=refresh, result=result, state=result.state,
            enabled=Q.options.mark, bag=bag, slot=slot}
        return true
    end
    painted[button] = nil
    return false
end
local function Visit(container, nativeName)
    if not Allowed(container) then return end
    if not nativeName then
        local name = Q.String(Method(container, "GetName"))
        if name and name:match("^ContainerFrame%d+$") and _G[name] == container then nativeName = name end
    end
    if nativeName and _G[nativeName] == container then
        nativeNames[container] = nativeName
        WatchNative(container)
    end
    local function Item(button)
        if Allowed(button) then nativeContainers[button] = container end
        VisitButton(button)
    end
    local items = Q.Table(Field(container, "Items"))
    if items then for _, button in ipairs(items) do Item(button) end end
    -- Classic stores native item buttons in globals and the bag size on the
    -- container, rather than exposing the modern Items list.
    local name = nativeNames[container]
    local size = Q.Number(Field(container, "size"), true)
    if name and size then
        for i = 1, math.min(size, 200) do Item(_G[name .. "Item" .. i]) end
    end
end
local function IsButton(button)
    if not Allowed(button) or owned[button] then return false end
    local kind = Q.String(Method(button, "GetObjectType"))
    return kind == "Button" or kind == "CheckButton" or kind == "ItemButton"
        or Q.Bool(Method(button, "IsObjectType", "Button")) == true
end
local Discover
local function DiscoveryAfter(delay)
    if discoveryTimer then return end
    local after = Q.Table(C_Timer) and Field(C_Timer, "After")
    if type(after) ~= "function" then return end
    local token = {}
    discoveryTimer = token
    local ok = pcall(after, delay, function()
        if discoveryTimer ~= token then return end
        discoveryTimer = nil
        if discoveryDirty then Discover() end
    end)
    if not ok then discoveryTimer = nil end
end
function Q.RequestBagDiscovery()
    -- Inventory/combat/option notifications retain demand, never replenish the
    -- opening budget. Closed bags cannot start walks or polling timers.
    discoveryDirty = true
    if not Q.InCombat() then
        -- Only combat-time show notifications need replay. Stable closed bags
        -- never inspect remembered sources on inventory/quest notifications.
        for button in pairs(genericCombatShows) do
            genericCombatShows[button] = nil
            local root = GenericRoot(button)
            if root and genericVisible[button] then Q.OpenBagDiscovery(root) end
        end
    end
    if discoveryOpen and discoveryBudget > 0 and Q.HasVisibleBags() then Discover() end
    Q.ScheduleBags()
end
function Q.OpenBagDiscovery(target)
    if target and not Visible(target) then return end
    if not target then
        local wasNativeShown = nativeShown
        local nativeVisible = NativeBagsVisible()
        local now = Real(Q.Call(GetTime))
        -- Decide once for this post-hook, never during a delayed discovery.
        -- A close hides bags shown in an earlier frame. A same-frame show
        -- and hide may instead be an addon opening its replacement window.
        if wasNativeShown and not nativeVisible and now and nativeHiddenAt == now and nativeShownAt ~= now then
            discoveryOpen, discoveryBudget, discoveryTimer = false, 0, nil
            Q.ScheduleBags()
            return
        end
    end
    -- A no-target hook can open a different window which has never been
    -- observed. A hidden prior root is not evidence that this opening closed.
    local uncertain = not target and discoveryRoot and not Visible(discoveryRoot)
    if uncertain then discoveryOpen, discoveryRoot = false, nil end
    if not discoveryOpen or (target and target ~= discoveryRoot) then
        -- An ambiguous no-target hook after a close gets main's single walk;
        -- known visible openings retain the one late retry.
        discoveryOpen, discoveryRoot, discoveryBudget = true, target, uncertain and 1 or 2
    elseif target and not discoveryRoot then discoveryRoot = target end
    discoveryDirty = true
    Discover()
    Q.ScheduleBags()
end
Discover = function()
    if not discoveryDirty or discoveryBudget <= 0 or Q.InCombat() or not Q.options.mark then return end
    if discoveryRoot and not Visible(discoveryRoot) and not forceDiscovery then
        discoveryOpen, discoveryBudget = false, 0
        return
    end
    if not forceDiscovery and GenericNeeded and not GenericNeeded() then
        discoveryDirty, discoveryBudget = false, 0
        if not discoveryRoot then discoveryOpen = false end
        return
    end
    local now = Real(Q.Call(GetTime))
    if now and now - lastDiscovery < 1 then
        DiscoveryAfter(math.max(0.01, 1 - (now - lastDiscovery)))
        return
    end
    discoveryDirty, lastDiscovery = false, now or -math.huge
    forceDiscovery = false
    discoveryBudget = discoveryBudget - 1
    if Q.IsSecret(EnumerateFrames) or type(EnumerateFrames) ~= "function" then return end
    if Q.stats then Q.stats.discoveries = Q.stats.discoveries + 1 end
    local frame, seen = nil, {}
    Q.bagDiscoveryTruncated = true
    for _ = 1, 50000 do
        local ok, nextFrame = pcall(EnumerateFrames, frame)
        if not ok or Q.IsSecret(nextFrame) or type(nextFrame) ~= "table" or seen[nextFrame] then Q.bagDiscoveryTruncated = false; break end
        frame = nextFrame
        if Q.stats then Q.stats.discoveryFrames = (Q.stats.discoveryFrames or 0) + 1 end
        seen[frame] = true
        if IsButton(frame) and ResolveSlot(frame) then candidates[frame] = true; VisitButton(frame, true) end
    end
    if discoveryBudget > 0 then
        discoveryDirty = true
        DiscoveryAfter(1)
    elseif not discoveryRoot then
        -- No readable source existed in this window. A later explicit opening
        -- still gets its own finite attempt, without an idle close watcher.
        discoveryOpen = false
    end
end
-- Source-backed optional integrations. Register callbacks through the addon API;
-- retain live readers, or copy the scalars from EUI's pooled painter data.
local function ParentSlot(button)
    return Method(Method(button, "GetParent"), "GetID"), Method(button, "GetID")
end
local deferredProviders = setmetatable({}, { __mode = "k" })
local deferredProviderTimer = false
local function Bind(button, provider, reader, isReleased)
    if not Q.Table(button) then return end
    if Q.InCombat() then
        -- Retain only the supplied source and reader, never inspect a foreign
        -- frame, install hooks, schedule work or allocate frames in combat.
        deferredProviders[button] = {provider=provider, reader=reader, released=isReleased}
        HideMark(marks[button])
        return
    end
    deferredProviders[button] = nil
    if not Allowed(button) then return end
    if provider == "AdiBags" then
        released[button] = isReleased or nil
        if isReleased then HideMark(marks[button]) end
    end
    providers[button], readers[button] = provider, reader
    -- BetterBags sends item/Updated before FinishItemDraw shows the holder.
    -- Observe the supplied source now so its later OnShow cannot be missed.
    Observe(button)
    if provider ~= "BetterBags" then Q.ScheduleBags() end
end
local function RecoverProviderBindings()
    deferredProviderTimer = false
    if Q.InCombat() then return end
    local count = 0
    for button, source in pairs(deferredProviders) do
        deferredProviders[button] = nil
        Bind(button, source.provider, source.reader, source.released)
        count = count + 1
        if count == 8 then break end
    end
    if next(deferredProviders) and C_Timer and type(C_Timer.After) == "function" then
        deferredProviderTimer = true
        C_Timer.After(0, RecoverProviderBindings)
    end
end
local function Library(name)
    return Q.Table(Method(LibStub, "GetLibrary", name, true))
end
function Q.InstallBagIntegrations()
    if Q.InCombat() then return end
    if not deferredProviderTimer then RecoverProviderBindings() end
    local ace = Library("AceAddon-3.0")
    local better = Q.Table(Method(ace, "GetAddon", "BetterBags", true))
    local events = Q.Table(Method(better, "GetModule", "Events", true))
    if events and not installed.better then
        local function Item(_, item, decoration)
            if Q.InCombat() then return end
            item = Q.Table(item)
            local button = item and Q.Table(Field(item, "button"))
            if not button then return end
            if Allowed(decoration) and decoration ~= button then
                ignored[decoration] = true
                local mark = marks[decoration]
                HideMark(mark)
            end
            Bind(button, "BetterBags", function()
                for _, flag in ipairs({ "staticData", "isVirtual", "released", "blank" }) do
                    local value, unreadable = Field(item, flag)
                    if unreadable or value then return nil, nil, "lifecycle-" .. flag end
                end
                local data = Q.Table(Method(item, "GetItemData"))
                if not data then return end
                return Field(data, "bagid"), Field(data, "slotid")
            end)
            -- v0.9.2 SetItemFromData finishes after holder/button Show, also
            -- when DrawInputChanged skips item/Updated. Hook the addon method.
            if not betterHooked[item] and type(Field(item, "SetItemFromData")) == "function"
                and type(hooksecurefunc) == "function" then
                betterHooked[item] = pcall(hooksecurefunc, item, "SetItemFromData", function()
                    if Q.InCombat() then HideMark(marks[button]); return end
                    QueueButton(button)
                end)
            end
            QueueButton(button)
            identities[button] = function()
                local data = Q.Table(Method(item, "GetItemData"))
                local info = data and Q.Table(Field(data, "itemInfo"))
                if not info then return end
                -- BetterBags may display an aggregate stack count. A control
                -- promising the carried stack must decline a different total.
                local count
                if Has(data, "stackedCount") then count = Field(data, "stackedCount")
                else count = Field(info, "currentItemCount") end
                return { itemID = Field(info, "itemID") or false, itemLink = Field(info, "itemLink") or false,
                    currentItemCount = Field(info, "currentItemCount") or false, count = count or false }
            end
        end
        local register = Field(events, "RegisterMessage")
        if type(register) == "function" then
            for _, event in ipairs({ "item/NewButton", "item/Updated" }) do
                local key = "better:" .. event
                if not installed[key] then
                    installed[key] = pcall(register, events, event, Item)
                end
            end
            installed.better = installed["better:item/NewButton"] and installed["better:item/Updated"]
            local items = Q.Table(Method(better, "GetModule", "ItemFrame", true))
            local buttons = items and Q.Table(Field(items, "buttonsBySlotkey"))
            if buttons then
                local count = 0
                for _, item in pairs(buttons) do
                    Item(nil, item, Q.Table(Field(item, "_decoration")))
                    count = count + 1; if count >= 2000 then break end
                end
            end
        end
    end
    local eui = Q.Table(EUI_Bags)
    if eui and not installed.eui and type(Field(eui, "RegisterItemOverlayIcon")) == "function" then
        installed.eui = pcall(eui.RegisterItemOverlayIcon, "QuestJunkSweeper", function(button, data)
            -- EUI's public callback supplies the painted physical slot. No
            -- foreign hooks, fields or scripts are written on its secure button.
            if Q.InCombat() then HideMark(marks[button]); return end
            data = Q.Table(data)
            local info = data and Q.Table(Field(data, "info"))
            -- Copy only readable scalars: EUI recycles its callback table.
            euiSlots[button] = { bag = data and Field(data, "bag"), slot = data and Field(data, "slot") }
            local identity = { itemID = (info and Field(info, "itemID")) or false,
                itemLink = (data and Field(data, "itemLink")) or false,
                stackCount = (info and Field(info, "stackCount")) or false }
            identities[button] = function() return identity end
            Bind(button, "EllesmereUIBags", ParentSlot)
        end)
    end
    local ab = Library("ABEvent-1.0")
    if ab and not installed.adi and type(Field(ab, "RegisterMessage")) == "function" then
        installed.adiReceiver = installed.adiReceiver or {}
        local receiver = installed.adiReceiver
        local ok = true
        for _, event in ipairs({ "AdiBags_AcquireButton", "AdiBags_UpdateButton", "AdiBags_ReleaseButton" }) do
            local success = installed[event] or pcall(ab.RegisterMessage, receiver, event, function(name, button)
                Bind(button, "AdiBags", function(b) return Field(b, "bag"), Field(b, "slot") end,
                    name == "AdiBags_ReleaseButton")
            end)
            installed[event] = success
            ok = ok and success
        end
        if ok then installed.adi = receiver end
    end
    if not installed.lite and not Q.IsSecret(LiteBag_RegisterHook) and type(LiteBag_RegisterHook) == "function" then
        installed.lite = pcall(LiteBag_RegisterHook, "LiteBagItemButton_Update", function(button)
            Bind(button, "LiteBag", ParentSlot)
        end)
    end
    -- LOCAL PATCH (bagnon-lag): bind Bagnon's own item buttons instead of
    -- walking every UI frame (EnumerateFrames) each time the bags open.
    local bagnonItem = Q.Table(Field(Q.Table(Bagnon), "ContainerItem"))
    if bagnonItem and not installed.bagnon and type(Field(bagnonItem, "Update")) == "function" then
        installed.bagnon = pcall(hooksecurefunc, bagnonItem, "Update", function(button)
            if readers[button] then Q.ScheduleBags(); return end
            local bag = Q.Number(Field(button, "bag"), true)
            if not bag or bag > Q.LastBag() then return end
            Bind(button, "Bagnon", function(b) return Field(b, "bag"), Method(b, "GetID") end)
        end)
    end
    local td = Q.Table(tdBag2)
    if td and not installed.td and type(Field(td, "RegisterPlugin")) == "function" then
        local function Item(button)
            Bind(button, "tdBag2", function(b) return Field(b, "bag"), Field(b, "slot") end)
        end
        installed.td = pcall(td.RegisterPlugin, td, {
            key = "QuestJunkSweeper", text = "QuestJunkSweeper", type = "Item", init = Item, update = Item,
        })
    end
    local baud = Q.Table(BaudBag)
    if baud and not installed.baud and type(Field(baud, "ItemSlot_Updated")) == "function" then
        installed.baud = pcall(hooksecurefunc, baud, "ItemSlot_Updated", function(_, _, _, _, _, button)
            Bind(button, "BaudBag", ParentSlot)
        end)
    end
    local baggins = Q.Table(Baggins)
    if baggins and not installed.baggins and type(Field(baggins, "RegisterSignal")) == "function" then
        installed.baggins = pcall(baggins.RegisterSignal, baggins, "Baggins_ItemButtonUpdated",
            function(_, _, button) Bind(button, "Baggins", ParentSlot) end, Q)
    end
    local bgr = Q.Table(Baganator)
    local api = bgr and Q.Table(Field(bgr, "API"))
    if api and not installed.bgr and type(Field(api, "RegisterCornerWidget")) == "function" then
        installed.bgr = pcall(api.RegisterCornerWidget, "QuestJunkSweeper", "questjunksweeper",
            function(widget, details)
                local button = owned[widget]
                if button then VisitButton(button) end
                local bag, slot
                if button then bag, slot = ButtonSlot(button) end
                if bag and not DisplayMatches(button, bag, slot, details, true) then
                    Mark(button, nil); return false
                end
                local id = bag and slot and Q.slots and Q.slots[bag .. ":" .. slot]
                local result = id and Q.cache[id]
                return Q.options.mark and result and (result.state == "obsolete" or Q.CanReport(result)) or false
            end,
            function(button)
                if Q.InCombat() or not Allowed(button) then return end
                -- This mixin method exists on live container buttons, never on
                -- Baganator's cached-character or guild-bank button mixins.
                if type(Field(button, "BGRUpdateCooldown")) ~= "function" then
                    ignored[button] = true; return
                end
                local widget = CreateFrame("Frame", nil, button)
                widget:SetSize(28, 14)
                widget:EnableMouse(false)
                widget:HookScript("OnShow", Q.ScheduleBags)
                widget:HookScript("OnHide", function()
                    local mark = marks[button]
                    HideMark(mark)
                end)
                owned[widget], anchors[button] = button, widget
                Bind(button, "Baganator", ParentSlot)
                return widget
            end,
            { corner = "top_right", priority = 1 })
    end
end
function Q.RefreshBagIntegrations()
    -- Baganator retains refreshContent on hidden layouts and consumes it in
    -- its synchronous opening redraw. Do not defer to a second opening pass.
    local api = Q.Table(Baganator) and Q.Table(Field(Baganator, "API"))
    if installed.bgr and api then Q.Call(Field(api, "RequestItemButtonsRefresh")) end
end
-- Reporting catalog identifies installed versions, not guessed ownership.
-- Unknown layouts still use generic identity discovery and can submit a report.
local bagAddons = { "BetterBags", "EllesmereUIBags", "Bagnon", "Combuctor", "AdiBags", "Baganator",
    "ElvUI", "ArkInventory", "Inventorian", "TBag", "TBagClassic", "LiteBag", "Sorted", "NDui", "Tukui",
    "OneBag3", "Baggins", "BaudBag", "tdBag2", "GW2_UI", "ShestakUI" }
function Q.IsBagAddon(name)
    for _, addon in ipairs(bagAddons) do if name == addon then return true end end
    return false
end
local function SafeText(value)
    value = Q.String(value)
    return value and value:gsub("[\r\n|]", ""):sub(1, 100) or "?"
end
local function Metadata(addon, field)
    local api = Q.Table(C_AddOns)
    return SafeText(Q.Call(api and Field(api, "GetAddOnMetadata") or GetAddOnMetadata, addon, field))
end
local function Loaded(addon)
    local api = Q.Table(C_AddOns)
    return Q.Bool(Q.Call(api and Field(api, "IsAddOnLoaded") or IsAddOnLoaded, addon)) == true
end
GenericNeeded = function()
    -- Native containers need no generic enumeration. A loaded generic provider,
    -- failed API registration or discovered generic source enables fallback.
    local apiOnly = {BetterBags=installed.better, AdiBags=installed.adi,
        Baganator=installed.bgr, EllesmereUIBags=installed.eui, Bagnon=installed.bagnon}
    for _, addon in ipairs(bagAddons) do
        if not apiOnly[addon] and Loaded(addon) then return true end
    end
    for button in pairs(candidates) do
        if not readers[button] and not nativeContainers[button] then return true end
    end
    if installed.better or installed.adi or installed.bgr or installed.eui or installed.bagnon then return false end
    -- The catalog is not an allowlist. With no registered API provider and
    -- no visible native container, an unknown replacement needs discovery.
    return not NativeBagsVisible()
end
local function MouseFrame()
    local focuses = Q.Table(Q.Call(GetMouseFoci))
    return focuses and Q.Table(Field(focuses, 1)) or Q.Table(Q.Call(GetMouseFocus))
end
local function NumberText(value)
    value = Real(value)
    return value and ("%.3f"):format(value) or "?"
end
local function Hovered(button, focus)
    local seen = {}
    for _ = 1, 32 do
        if not Allowed(focus) or seen[focus] then return false end
        if focus == button or owned[focus] == button then return true end
        seen[focus] = true
        focus = Parent(focus)
    end
    return false
end
local function DrawingReport(button, focus)
    local bag, slot, rejection = ButtonSlot(button)
    local sourceVisible = SourceVisible(button)
    local id = bag and Q.slots and Q.slots[bag .. ":" .. slot]
    local current = bag and Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot))
    local result = id and Q.cache[id]
    local state = result and Q.String(result.state) or "uncached"
    -- Mirror GetResult's cache precedence without doing classification, starting
    -- an index or promoting a single-slot hover into destructive bag evidence.
    local tooltipResult = current and (Q.cache[current] or Q.tooltipCache[current])
    local tooltipState = tooltipResult and Q.String(tooltipResult.state) or "uncached"
    local reason = rejection
    if not reason then
        if not Q.options.mark then reason = "marks-off"
        elseif Q.InCombat() then reason = "combat"
        elseif observed[button] == false then reason = "hook-failed"
        elseif not id or id ~= current then reason = "inventory-stale"
        elseif state ~= "obsolete" and not Q.CanReport(result) then reason = "state-" .. state
        elseif not sourceVisible then reason = "source-hidden"
        elseif anchors[button] and not Visible(anchors[button]) then reason = "anchor-hidden"
        else reason = "accepted" end
    end
    local mark = marks[button]
    local function layer(frame)
        return SafeText(Method(frame, "GetFrameStrata")) .. "/" .. NumberText(Method(frame, "GetFrameLevel"))
    end
    local function rect(frame)
        local l, b, r, t = PhysicalRect(frame)
        return table.concat({NumberText(l), NumberText(b), NumberText(r), NumberText(t)}, ",")
    end
    local window, fallback, object, seen = nil, nil, button, {}
    for _ = 1, 32 do
        if not Allowed(object) or object == UIParent or seen[object] then break end
        seen[object] = true
        -- Prefer a declared Toplevel, with a named BetterBags window fallback
        -- on clients which cannot expose IsToplevel. Do not guess its level.
        local name = Q.String(Method(object, "GetName"))
        if Q.Bool(Method(object, "IsToplevel")) == true then
            if not window then window = object end
        elseif name and name:match("^BetterBags") and object ~= button then fallback = object end
        object = Parent(object)
    end
    window = window or fallback
    local markLevel = Real(Method(mark, "GetFrameLevel"))
    local windowLevel = Real(Method(window, "GetFrameLevel"))
    local toplevel = Q.Bool(Method(window, "IsToplevel"))
    return "reason=" .. reason .. "; state=" .. state
        .. "; item=" .. (current or "?") .. "; cached-item=" .. (id or "?")
        .. "; state-tooltip=" .. tooltipState .. "; state-bag=" .. state
        .. "; hover=" .. (Hovered(button, focus or MouseFrame()) and "yes" or "no")
        .. "; markable=" .. ((state == "obsolete" or Q.CanReport(result)) and "yes" or "no")
        .. "; visible=" .. (Visible(button) and "yes" or "no")
        .. "; clip=native" .. "; physical-lbrt=" .. rect(button)
        .. "; scale=" .. NumberText(Method(button, "GetEffectiveScale"))
        .. "; alpha=" .. NumberText(Method(button, "GetAlpha"))
        .. "; effectiveAlpha=" .. NumberText(Method(button, "GetEffectiveAlpha"))
        .. "; size=" .. NumberText(Method(button, "GetWidth")) .. "," .. NumberText(Method(button, "GetHeight"))
        .. "; source-layer=" .. layer(button) .. "; mark=" .. (mark and Visible(mark) and "shown" or "hidden")
        .. "@" .. layer(mark)
        .. "; button-IsShown=" .. tostring(Q.Bool(Method(button, "IsShown")))
        .. "; button-IsVisible=" .. tostring(Q.Bool(Method(button, "IsVisible")))
        .. "; mark-parent=" .. SafeText(Method(Parent(mark), "GetName"))
        .. "; badge-IsShown=" .. tostring(Q.Bool(Method(mark and mark.badge, "IsShown")))
        .. "; badge-width=" .. NumberText(Method(mark and mark.badge, "GetWidth"))
        .. "; badge-vertex=" .. (function()
            local _,r,g,b,a = pcall(function() return mark.badge:GetVertexColor() end)
            return table.concat({NumberText(r),NumberText(g),NumberText(b),NumberText(a)}, ",")
        end)()
        .. "; badge-layer=" .. (function()
            local _,layer,sub = pcall(function() return mark.badge:GetDrawLayer() end)
            return SafeText(layer) .. "/" .. NumberText(sub)
        end)()
        .. "; mark-IsVisible=" .. tostring(Q.Bool(Method(mark, "IsVisible")))
        .. "; mark-alpha=" .. NumberText(Method(mark, "GetAlpha"))
        .. "; mark-effectiveAlpha=" .. NumberText(Method(mark, "GetEffectiveAlpha"))
        .. "; mark-size=" .. NumberText(Method(mark, "GetWidth")) .. "," .. NumberText(Method(mark, "GetHeight"))
        .. "; mark-effectiveScale=" .. NumberText(Method(mark, "GetEffectiveScale"))
        .. "; mark-physical-lbrt=" .. rect(mark)
        .. "; window=" .. SafeText(Method(window, "GetName")) .. "@" .. layer(window)
        .. "; window-toplevel=" .. (toplevel == nil and "?" or (toplevel and "yes" or "no"))
        .. "; mark-window-level=" .. NumberText(markLevel and windowLevel and markLevel - windowLevel)
        .. "; hover-active=" .. (mark and mark.hovered and "yes" or "no")
        .. "; hover-state=" .. (mark and mark.hoverState or "outside")
        .. "; hover-pending=" .. (mark and mark.hoverPending and "yes" or "no")
        .. "; hover-mode=" .. (providers[button] == "EllesmereUIBags" and "visible-poll" or "source-hooks")
        .. "; trash=" .. (mark and Visible(mark.trash) and "shown" or "hidden")
end
function Q.FlashBags()
    if Q.InCombat() then Q.HideBags(); return end
    if not C_Timer or type(C_Timer.After) ~= "function" then
        Q.flashReport = "QJS flash unavailable: timer API missing"
        Q.OpenDebug("all")
        return
    end
    Q.BagDebug() -- explicit diagnostics may discover generic buttons once
    Q.UpdateBags()
    local lines = {"QJS flash: 8 seconds"}
    for button, mark in pairs(marks) do
        local bag, slot = ButtonSlot(button)
        local id = bag and Q.slots and Q.slots[bag .. ":" .. slot]
        local result = id and Q.cache[id]
        if mark.active and Visible(button) and result and result.state == "obsolete" then
            local flash = mark.flash
            if not flash then
                flash = CreateFrame("Frame", nil, button)
                mark.flash = flash
                flash:EnableMouse(false)
                flash:SetAllPoints(button)
                for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
                    local texture = flash:CreateTexture(nil, "OVERLAY", nil, 7)
                    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
                    texture:SetVertexColor(1, 0, 1, 1)
                    if edge == "TOP" or edge == "BOTTOM" then
                        texture:SetHeight(5)
                        texture:SetPoint(edge .. "LEFT", flash, edge .. "LEFT")
                        texture:SetPoint(edge .. "RIGHT", flash, edge .. "RIGHT")
                    else
                        texture:SetWidth(5)
                        texture:SetPoint("TOP" .. edge, flash, "TOP" .. edge)
                        texture:SetPoint("BOTTOM" .. edge, flash, "BOTTOM" .. edge)
                    end
                end
                local text = flash:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
                Q.Call(text.SetDrawLayer, text, "OVERLAY", 7)
                Q.Call(text.SetFont, text, "Fonts\\FRIZQT__.TTF", 24, "OUTLINE")
                text:SetPoint("CENTER", flash, "CENTER")
                text:SetTextColor(1, 0, 1)
                text:SetText("QJS")
            end
            local level = Q.Number(Method(button, "GetFrameLevel"), true)
            if level then flash:SetFrameLevel(level + 4) end
            local token = {}
            flash.token = token
            flash:Show()
            C_Timer.After(8, function() if flash.token == token then flash:Hide() end end)
            lines[#lines + 1] = "flashed=" .. SafeText(Method(button, "GetName")) .. "; " .. DrawingReport(button)
        end
    end
    Q.flashReport = table.concat(lines, "\n")
    Q.OpenDebug("all")
end
function Q.BagDebug()
    -- API-backed providers already supply their buttons. Reporting them must
    -- not scan every UI frame or schedule a new painting pass.
    if GenericNeeded and GenericNeeded() then
        lastDiscovery, forceDiscovery, discoveryBudget = -math.huge, true, 1
        discoveryDirty = true
        Discover()
        Q.ScheduleBags()
    end
    local lines, listed = { "QJS BetterBags@" .. Metadata("BetterBags", "Version"), Q.flashReport or "" }, {}
    local focus = MouseFrame()
    local function add(button)
        if listed[button] or not Visible(button) then return end
        local name = Q.String(Method(button, "GetName"))
        if providers[button] ~= "BetterBags" and not (name and name:match("^BetterBagsItemButton%d+")) then return end
        listed[button] = true
        local bag, slot = ButtonSlot(button)
        lines[#lines + 1] = SafeText(name) .. "; bag=" .. (bag or "?") .. "; slot=" .. (slot or "?") .. "; " .. DrawingReport(button, focus)
    end
    for button in pairs(readers) do add(button) end
    for button in pairs(candidates) do add(button) end
    for button in pairs(ignored) do add(button) end
    table.sort(lines, function(a, b) return a < b end)
    return table.concat(lines, "\n")
end
function Q.BagReport()
    local focus, button, addon = MouseFrame()
    local visited = {}
    local frame = focus
    for _ = 1, 12 do
        if not Allowed(frame) or visited[frame] then break end
        visited[frame] = true
        if owned[frame] then frame = owned[frame] end
        if IsButton(frame) then
            if not button then button = frame end
            if ButtonSlot(frame) then button = frame end
        end
        addon = addon or providers[frame]
        local name = Q.String(Method(frame, "GetName"))
        if name and not addon then
            for _, candidate in ipairs(bagAddons) do
                if name:sub(1, #candidate):lower() == candidate:lower() then addon = candidate; break end
            end
        end
        frame = Method(frame, "GetParent")
    end
    local bag, slot
    if button then bag, slot = ButtonSlot(button) end
    local installedAddons = {}
    for _, candidate in ipairs(bagAddons) do
        if Loaded(candidate) then installedAddons[#installedAddons + 1] = candidate .. "@" .. Metadata(candidate, "Version") end
    end
    local supported = button and bag and observed[button] ~= false
    local report = "QJS " .. Metadata("QuestJunkSweeper", "Version") .. "; addon=" .. SafeText(addon)
        .. "@" .. (addon and Metadata(addon, "Version") or "?")
        .. "; button=" .. SafeText(Method(button or focus, "GetName"))
        .. "; type=" .. SafeText(Method(button or focus, "GetObjectType"))
        .. "; bag=" .. (bag or "?") .. "; slot=" .. (slot or "?")
        .. "; supported=" .. (supported and "yes" or "no")
        .. "; path=" .. (button and providers[button] or "generic")
        .. "; discovery=" .. (Q.bagDiscoveryTruncated and "limited" or "complete")
        .. "; loaded=" .. (#installedAddons > 0 and table.concat(installedAddons, ",") or "?")
        .. "; " .. DrawingReport(button or focus)
    return report
end
-- Read-only diagnostic; print sanitized scalars, never tostring(secret/frame).
function Q.InspectBags()
    local focus = MouseFrame()
    if not focus then Q.Print(Q.L.inspectNone); return end
    Q.Print(Q.BagReport())
    Q.Print(Q.L.inspectHeader)
    local seen = {}
    for depth = 0, 11 do
        if not Allowed(focus) or seen[focus] then break end
        seen[focus] = true
        local methods = {}
        for _, key in ipairs({ "GetBagID", "GetID", "GetSlotID", "GetSlotAndBagID", "GetBagAndSlot", "GetBag" }) do
            if type(Field(focus, key)) == "function" then methods[#methods + 1] = key end
        end
        local bag, slot = ButtonSlot(focus)
        local mark = marks[focus]
        local id = bag and slot and Q.slots and Q.slots[bag .. ":" .. slot]
        local result = id and Q.cache[id]
        Q.Print(Q.L.inspectFrame:format(depth, Q.String(Method(focus, "GetName")) or "?",
            Q.String(Method(focus, "GetObjectType")) or "?", table.concat(methods, ","),
            bag and (bag .. ":" .. slot) or "?", observed[focus] and Q.L.yes or Q.L.no,
            Visible(focus) and Q.L.yes or Q.L.no, Q.String(Method(focus, "GetFrameStrata")) or "?",
            Q.Number(Method(focus, "GetFrameLevel"), true) or -1,
            result and Q.String(result.state) or "?",
            mark and Visible(mark.trash) and Q.L.yes or Q.L.no))
        focus = owned[focus] or Q.Table(Method(focus, "GetParent"))
        if not focus then break end
    end
end
function Q.UpdateBags()
    if not Q.options.mark then Q.HideBags(); return end
    if Q.InCombat() then Q.HideBags(); Q.dirty = true; return end
    if not Q.HasVisibleBags() then Q.HideBags(); return end
    if Q.stats then Q.stats.visuals = Q.stats.visuals + 1 end
    -- Mainline and Forever use this for both individual and combined bags.
    if type(ContainerFrameUtil_EnumerateContainerFrames) == "function" then
        pcall(function()
            for _, container in ContainerFrameUtil_EnumerateContainerFrames() do Visit(container) end
        end)
    end
    Visit(ContainerFrameCombinedBags, "ContainerFrameCombinedBags")
    local count = math.min(Q.Number(NUM_CONTAINER_FRAMES, true) or 13, 30)
    for i = 1, count do Visit(_G["ContainerFrame" .. i], "ContainerFrame" .. i) end
    for button in pairs(candidates) do if not readers[button] then VisitButton(button) end end
    for button in pairs(readers) do VisitButton(button) end
end
-- No protected APIs or original-handler replacements; install lazy bag discovery
-- after Blizzard creates/shows a frame, then coalesce our inspection.
WatchNative(ContainerFrameCombinedBags)
for i = 1, math.min(Q.Number(NUM_CONTAINER_FRAMES, true) or 13, 30) do
    WatchNative(_G["ContainerFrame" .. i])
end
for _, name in ipairs({ "OpenAllBags", "OpenBackpack", "ToggleAllBags", "ToggleBackpack", "ToggleBag" }) do
    if type(_G[name]) == "function" then hooksecurefunc(name, function() Q.OpenBagDiscovery() end) end
end

Q.InstallBagIntegrations()
