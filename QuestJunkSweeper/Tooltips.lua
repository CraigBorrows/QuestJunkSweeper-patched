local _, Q = ...
local adding = setmetatable({}, { __mode = "k" })
local tracked = setmetatable({}, { __mode = "k" })
local sequence = 0
local function GetItem(tooltip) return tooltip:GetItem() end
local function Shift()
    local down = Q.Call(IsShiftKeyDown)
    return down == true or down == 1
end
local function ClearTracked(tooltip)
    local state = tracked[tooltip]
    if state then state.itemID = nil end
    if Q.ClearVerdictReportSlot then Q.ClearVerdictReportSlot(tooltip) end
end
local function Track(tooltip, itemID, bag, slot)
    local state = tracked[tooltip]
    if not state then
        state = {}
        tracked[tooltip] = state
        Q.Call(tooltip.HookScript, tooltip, "OnTooltipCleared", ClearTracked)
        Q.Call(tooltip.HookScript, tooltip, "OnHide", ClearTracked)
        Q.Call(tooltip.HookScript, tooltip, "OnShow", function(shown)
            if Q.UpdateVerdictReportSlot then Q.UpdateVerdictReportSlot(shown) end
        end)
    end
    sequence = sequence + 1
    state.itemID, state.shift, state.sequence = itemID, Shift(), sequence
    state.bag, state.slot = bag, slot
end
local function AddLines(tooltip, result, reportHint, confirmedKeep, hint, verdictReport)
    local knownKeep = confirmedKeep and (result.state == "unknown" or result.state == "needed")
    local color = Q.colors[knownKeep and "needed" or result.state]
    local lines = Q.Number(Q.Call(tooltip.NumLines, tooltip), true)
    if lines and lines > 0 then tooltip:AddLine(" ") end
    tooltip:AddLine(Q.L.title, 0.45, 0.8, 1)
    if result.state == "unrelated" then
        tooltip:AddLine(hint, 0.75, 0.75, 0.75, true)
        return
    end
    if not Shift() then
        tooltip:AddLine(Q.Verdict(result, confirmedKeep), color[1], color[2], color[3], true)
        if hint then tooltip:AddLine(hint, 0.75, 0.75, 0.75, true) end
        if reportHint then tooltip:AddLine(Q.L.itemReportHint, 1, 0.25, 0.25, true) end
        if verdictReport then tooltip:AddLine(Q.L.verdictReportHint, 0.75, 0.75, 0.75, true) end
        return
    end
    local detail = knownKeep and Q.Verdict(result, confirmedKeep) or (result.state == "obsolete" and (result.obsoleteQuest or result.obsoleteAlways) and Q.L.obsoleteCondition or Q.L[result.state])
    tooltip:AddLine(detail, color[1], color[2], color[3], true)
    if hint then tooltip:AddLine(hint, 0.75, 0.75, 0.75, true) end
    if reportHint then tooltip:AddLine(Q.L.itemReportHint, 1, 0.25, 0.25, true) end
    if verdictReport then tooltip:AddLine(Q.L.verdictReportHint, 0.75, 0.75, 0.75, true) end
    if result.partial then tooltip:AddLine(Q.L.partial, 0.75, 0.75, 0.75, true) end
    if result.activeUnknown then tooltip:AddLine(Q.L.unknownActive, 0.75, 0.75, 0.75, true) end
    if #result.quests > 0 then
        tooltip:AddLine(Q.L.heading, 1, 1, 1)
        for _, questID in ipairs(result.quests) do
            local title, level, questColor = Q.QuestInfo(questID)
            local detail = (level and Q.L.level:format(level) or Q.L.levelUnknown)
                .. " — " .. Q.L[result.questStates[questID] or "pending"]
            tooltip:AddDoubleLine(title, detail,
                questColor[1], questColor[2], questColor[3], questColor[1], questColor[2], questColor[3])
        end
    end
end
function Q.AppendTooltip(tooltip, itemID, bag, slot, owner)
    itemID = Q.Number(itemID)
    if not Q.Table(tooltip) or not itemID or not Q.options.tooltip or Q.InCombat() or adding[tooltip] then return end
    local result = Q.GetResult(itemID, bag, slot)
    local confirmedKeep = Q.IsConfirmedKeep(itemID)
    local hints = Q.ItemTooltipHints and Q.ItemTooltipHints[itemID]
    local hint = hints and (hints[Q.L.tooltipHintLocale] or hints.en)
    if result.state == "unrelated" and not confirmedKeep and not hint then ClearTracked(tooltip); return end
    Track(tooltip, itemID, bag, slot)
    adding[tooltip] = true
    local reportHint = Q.options.mark == true and Q.CanReport(result)
        and Q.Call(Q.HasReportCorner, itemID, bag, slot) == true
    local verdictReport
    if Q.SetVerdictReportSlot and Q.VerdictReportModifiersDown then
        local kind = bag and slot and Q.VerdictReportKind(itemID, result)
        if kind then
            if not owner then
                local candidate = Q.Call(tooltip.GetOwner, tooltip)
                local ok, ownerBag, ownerSlot = pcall(Q.BagButtonSlot, candidate)
                if ok and ownerBag == bag and ownerSlot == slot then owner = candidate end
            end
            if owner then
                verdictReport = Q.Call(Q.SetVerdictReportSlot, tooltip, owner, bag, slot, itemID, kind) == true
            end
        end
        if not verdictReport then Q.ClearVerdictReportSlot(tooltip) end
    end
    local ok = pcall(AddLines, tooltip, result, reportHint, confirmedKeep, hint, verdictReport)
    if not ok and Q.ClearVerdictReportSlot then Q.ClearVerdictReportSlot(tooltip) end
    adding[tooltip] = nil
    return ok
end
local function Install()
    if Q.tooltipHooked then return end
    if TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall) == "function"
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            data = Q.Table(data)
            local id = data and Q.Number(data.id)
            if id then
                local bag, slot, owner
                local cached = Q.cache[id] or Q.tooltipCache[id]
                if Q.BagButtonSlot and (not cached or (Q.options.mark == true and Q.CanReport(cached))
                    or (Q.VerdictReportModifiersDown and Q.VerdictReportKind(id, cached))) then
                    owner = Q.Call(tooltip.GetOwner, tooltip)
                    local ok, ownerBag, ownerSlot = pcall(Q.BagButtonSlot, owner)
                    if ok then bag, slot = Q.Number(ownerBag, true), Q.Number(ownerSlot) end
                    if not bag or not slot or Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot)) ~= id then bag, slot = nil, nil end
                end
                Q.AppendTooltip(tooltip, id, bag, slot, owner)
            elseif Q.ClearVerdictReportSlot then Q.ClearVerdictReportSlot(tooltip) end
        end)
        Q.tooltipHooked = true
    elseif GameTooltip and type(GameTooltip.SetBagItem) == "function" then
        hooksecurefunc(GameTooltip, "SetBagItem", function(tooltip, bag, slot)
            bag, slot = Q.Number(bag, true), Q.Number(slot)
            if bag and slot then
                Q.AppendTooltip(tooltip, Q.Call(C_Container and C_Container.GetContainerItemID, bag, slot), bag, slot)
            end
        end)
        Q.tooltipHooked = true
    end
end
Install()
-- Tooltip/bag UI can be load-on-demand in a compatible client.
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("MODIFIER_STATE_CHANGED")
local modifierTargets, rebuilding = {}, false
local function RebuildTooltip(tooltip, shift)
    local state = tracked[tooltip]
    local id = state and state.itemID
    if id and state.shift ~= shift and Q.Bool(Q.Call(tooltip.IsShown, tooltip)) == true then
        -- Rebuild the owning tooltip before appending, never duplicate QJS
        -- lines or truncate someone else's lines. Prefer its native data.
        local ok, _, link = pcall(GetItem, tooltip)
        if ok and Q.ItemID(link) == id then
            local prior = state.sequence
            local refreshed
            if type(tooltip.RefreshData) == "function" then refreshed = pcall(tooltip.RefreshData, tooltip)
            elseif state.bag and state.slot and type(tooltip.SetBagItem) == "function"
                and Q.Number(Q.Call(C_Container and C_Container.GetContainerItemID, state.bag, state.slot)) == id then
                refreshed = pcall(tooltip.SetBagItem, tooltip, state.bag, state.slot)
            elseif type(tooltip.SetHyperlink) == "function" then refreshed = pcall(tooltip.SetHyperlink, tooltip, link) end
            -- A modern item post-call or legacy SetBagItem hook may already
            -- have appended during rebuilding. Legacy hyperlinks need it here.
            if refreshed and state.sequence == prior then Q.AppendTooltip(tooltip, id, state.bag, state.slot) end
        end
    end
end
loader:SetScript("OnEvent", function(_, event, key)
    if event ~= "MODIFIER_STATE_CHANGED" then Install(); return end
    key = Q.String(key)
    if (key ~= "LSHIFT" and key ~= "RSHIFT") or not Q.options.tooltip or Q.InCombat() or rebuilding then return end
    local shift = Shift()
    -- Snapshot keys before native rebuilds can add comparison tooltips. Reuse
    -- the array and clear all entries after rebuilding so hidden frames are not retained.
    local count = 0
    for tooltip in pairs(tracked) do count = count + 1; modifierTargets[count] = tooltip end
    rebuilding = true
    for index = 1, count do
        local tooltip = modifierTargets[index]
        modifierTargets[index] = nil
        local ok, err = pcall(RebuildTooltip, tooltip, shift)
        -- Isolate faulty tooltips and expose unexpected errors through the
        -- client's error handler, without allowing that handler to latch us.
        if not ok then Q.Call(Q.Call(geterrorhandler), err) end
    end
    rebuilding = false
end)
