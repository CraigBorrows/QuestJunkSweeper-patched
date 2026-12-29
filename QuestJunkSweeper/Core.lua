local addonName, Q = ...
Q.cache, Q.names, Q.tooltipCache = {}, {}, {}
Q.itemTooltipEvidence, Q.bagTooltipEvidence = {}, {}
Q.active, Q.activeItems, Q.unresolvedObjectives = {}, {}, {}
Q.loadFailures = { item = {}, quest = {} }
-- If negative history overflows, forgetting an old failure must never authorize
-- deletion. Latch conservative uncertainty until /reload instead.
Q.loadFailureOverflow = { item = false, quest = false }
local loadSucceeded = { item = {}, quest = {} }
Q.options = { mark = true, tooltip = true }
local requested = { item = {}, quest = {} }
-- FIFO history may churn before a late response arrives. Pin only requests
-- belonging to current carried evidence, and prune them on each bag scan.
local carriedRequested, carriedQuests = { item = {}, quest = {} }, {}
local queue, queued, pumping = {}, {}, false
local checkQueue, checkQueued = {}, {}
local checkRequested = { item = {}, quest = {} }
Q.stats = { refreshes = 0, visuals = 0, discoveries = 0, visited = 0, refreshMS = 0 }
-- Fixed FIFO slots evict one entry instead of flushing the entire working set.
-- 512 accommodates the 300-item hover workload without increasing with all IDs seen.
Q.CACHE_LIMIT = 512
local cacheSlots = setmetatable({}, { __mode = "k" })
function Q.Wipe(cache)
    for key in pairs(cache) do cache[key] = nil end
    local slots = cacheSlots[cache]
    if slots then
        for key in pairs(slots.keys) do slots.keys[key] = nil end
        for key in pairs(slots.positions) do slots.positions[key] = nil end
        slots.cursor = 1
    end
    return cache
end
function Q.CachePut(cache, key, value)
    local evictedKey, evictedValue
    local slots = cacheSlots[cache]
    if not slots then
        slots = { keys = {}, positions = {}, cursor = 1 }
        cacheSlots[cache] = slots
    end
    if not slots.positions[key] then
        local cursor = slots.cursor
        local old = slots.keys[cursor]
        if old ~= nil then
            evictedKey, evictedValue = old, cache[old]
            cache[old], slots.positions[old] = nil, nil
        end
        slots.keys[cursor], slots.positions[key] = key, cursor
        slots.cursor = cursor % Q.CACHE_LIMIT + 1
    end
    cache[key] = value
    return value, evictedKey, evictedValue
end
local frame = CreateFrame("Frame")
Q.eventFrame = frame

function Q.InCombat()
    -- An unreadable combat state is treated as lockdown.
    if type(InCombatLockdown) ~= "function" then return false end
    return Q.Bool(Q.Call(InCombatLockdown)) ~= false
end
local function After(delay, fn)
    if C_Timer and type(C_Timer.NewTimer) == "function" then return C_Timer.NewTimer(delay, fn) end
    if C_Timer and type(C_Timer.After) == "function" then C_Timer.After(delay, fn) end
end
function Q.Enabled() return Q.options.mark or Q.options.tooltip end
local function Pump()
    pumping = false
    if Q.InCombat() then return end
    for _ = 1, 4 do
        local diagnostic = #queue == 0
        local entry = table.remove(diagnostic and checkQueue or queue, 1)
        if not entry then break end
        (diagnostic and checkQueued or queued)[entry.kind .. entry.id] = nil
        if not Q.loadFailures[entry.kind][entry.id] then
            Q.Call(entry.kind == "item" and C_Item and C_Item.RequestLoadItemDataByID
                or entry.kind == "quest" and C_QuestLog and C_QuestLog.RequestLoadQuestByID, entry.id)
        end
    end
    if #queue > 0 or #checkQueue > 0 then pumping = true; After(0.25, Pump) end
end
function Q.Request(kind, id, displayOnly)
    if not Q.Number(id) or not requested[kind] then return end
    local key = kind .. id
    -- Diagnostics have separate history and capacity; they cannot consume bag
    -- retries or occupy bag queue slots, even during combat.
    local history = displayOnly and checkRequested or requested
    local pending = displayOnly and checkQueued or queued
    local target = displayOnly and checkQueue or queue
    local prior = history[kind][id]
    if pending[key] then return true end
    local now = Q.Call(GetTime) or 0
    if Q.IsSecret(now) or type(now) ~= "number" then return end
    if Q.loadFailures[kind][id] or (prior and (prior.count >= 2 or now < prior.after)) then return end
    if #target >= (displayOnly and 32 or 128) then return end
    Q.CachePut(history[kind], id, {
        count = prior and prior.count + 1 or 1, after = now + 5,
    })
    if not displayOnly then
        if Q.refreshing then carriedRequested[kind][id] = true end
        loadSucceeded[kind][id] = nil
    end
    pending[key] = true
    target[#target + 1] = { kind = kind, id = id }
    if not pumping then pumping = true; After(0.25, Pump) end
    return true
end
function Q.ItemName(id, noRequest)
    if Q.names[id] then return Q.names[id] end
    local name = Q.String(Q.Call(C_Item and C_Item.GetItemNameByID, id))
        or Q.String(Q.Call(GetItemInfo, id))
    if name and name ~= "" then Q.CachePut(Q.names, id, name); return name end
    if not noRequest then Q.Request("item", id) end
    return nil
end
Q.questInfo = {}
function Q.QuestInfo(id, request, displayOnly)
    local cached = Q.questInfo[id]
    if cached then return cached.title, cached.level, cached.color end
    local title = Q.String(Q.Call(C_QuestLog and C_QuestLog.GetTitleForQuestID, id))
    local level = Q.Number(Q.Call(C_QuestLog and C_QuestLog.GetQuestDifficultyLevel, id), true)
    local known = title and title ~= ""
    if not known then
        if request then Q.Request("quest", id, displayOnly) end
        title = Q.L.quest:format(id)
    end
    local color = Q.QuestColor(id, level)
    if known and level then Q.CachePut(Q.questInfo, id, {title=title, level=level, color=color}) end
    return title, level, color
end

local function AddLink(evidence, value)
    local id = Q.Number(value)
    if id then evidence.quests[id] = true end
end
-- Missing optional discovery APIs are different from unreadable returned data.
local function OptionalRead(fn, ...)
    if Q.IsSecret(fn) then return nil, true end
    if fn == nil then return nil, false end
    if type(fn) ~= "function" then return nil, true end
    local ok, value = pcall(fn, ...)
    if not ok or Q.IsSecret(value) then return nil, true end
    return value, false
end
function Q.TooltipEvidence(id, bag, slot, reuse)
    local result = reuse or { quests = {} }
    Q.Wipe(result.quests)
    result.questItem, result.unknown, result.hintsUnknown = false, false, nil
    result.active, result.uncertainObjectives = nil, nil
    local data, unreadable
    if bag ~= nil and slot ~= nil then
        data, unreadable = OptionalRead(C_TooltipInfo and C_TooltipInfo.GetBagItem, bag, slot)
    end
    local unknown = unreadable == true or (data ~= nil and not Q.Table(data))
    data = Q.Table(data)
    local generic = not data
    if generic and not unknown and Q.itemTooltipEvidence[id] ~= nil then
        local cached = Q.itemTooltipEvidence[id]
        result.questItem, result.hintsUnknown = cached.questItem, cached.hintsUnknown
        return result
    end
    if generic then
        data, unreadable = OptionalRead(C_TooltipInfo and C_TooltipInfo.GetItemByID, id)
        unknown = unknown or unreadable or (data ~= nil and not Q.Table(data))
        data = Q.Table(data)
    end
    result.unknown = unknown
    local lines = data and Q.Array(data.lines)
    if not lines then
        result.unknown = result.unknown or (data and (Q.IsSecret(data.lines) or data.lines ~= nil)) or false
        result.hintsUnknown = true
        return result
    end
    for _, line in ipairs(lines) do
        line = Q.Table(line)
        local text = line and Q.String(line.leftText)
        if not line or Q.IsSecret(line.leftText) or Q.IsSecret(line.rightText)
            or (line.leftText ~= nil and not text)
            or (line.rightText ~= nil and not Q.String(line.rightText)) then result.unknown = true end
        if text then
            -- Text is a detection hint, never an item->quest association.
            text = text:match("^%s*(.-)%s*$")
            local binding, starts = Q.String(ITEM_BIND_QUEST), Q.String(ITEM_STARTS_QUEST)
            if (binding and text == binding) or (starts and text == starts)
                or text == "Quest Item" or text == "This Item Begins a Quest"
                or text == "Questgegenstand" or text == "Dieser Gegenstand startet eine Quest"
                or text == "Dieser Gegenstand beginnt eine Quest" then result.questItem = true end
        end
    end
    -- Cache only readable generic text; transient failures must be re-evaluated.
    if generic and not result.unknown then Q.CachePut(Q.itemTooltipEvidence, id, {questItem=result.questItem}) end
    return result
end
local freshBagEvidence = {}
function Q.BagEvidence(id, bag, slot, reuse, fresh)
    local evidence = reuse or { quests = {} }
    Q.Wipe(evidence.quests)
    evidence.questItem, evidence.unknown, evidence.hintsUnknown = false, false, nil
    evidence.active, evidence.uncertainObjectives = nil, nil
    local info, unreadable = OptionalRead(C_Container and C_Container.GetContainerItemQuestInfo, bag, slot)
    evidence.unknown = unreadable or (info ~= nil and not Q.Table(info))
    info = Q.Table(info)
    if info then
        local isQuest, isActive = Q.Bool(info.isQuestItem), Q.Bool(info.isActive)
        if Q.IsSecret(info.questID) or Q.IsSecret(info.isQuestItem) or Q.IsSecret(info.isActive)
            or (info.isQuestItem ~= nil and isQuest == nil) or (info.isActive ~= nil and isActive == nil)
            or (info.questID ~= nil and not Q.Number(info.questID, true)) then evidence.unknown = true end
        AddLink(evidence, info.questID)
        evidence.questItem, evidence.active = isQuest == true, isActive == true
    else evidence.hintsUnknown = true end
    -- Slot flags do not prove optional tooltip text is readable. Always merge
    -- its uncertainty, even for positive flags; only readable static evidence
    -- may bypass the API on warm ordinary refreshes. Full checks read afresh.
    local textCache = fresh and freshBagEvidence or Q.bagTooltipEvidence
    local baseline = textCache[id]
    if not baseline then
        baseline = Q.TooltipEvidence(id, bag, slot)
        if fresh then textCache[id] = baseline
        elseif not baseline.unknown and not baseline.hintsUnknown then
            Q.CachePut(textCache, id, baseline)
        elseif C_TooltipInfo then Q.Request("item", id) end
    end
    evidence.questItem = evidence.questItem or baseline.questItem
    evidence.unknown = evidence.unknown or baseline.unknown
    evidence.hintsUnknown = evidence.hintsUnknown or baseline.hintsUnknown
    return evidence
end

-- The legacy required-item link may be unavailable outside quest turn-in.
-- Keep readable unresolved text for per-item matching instead of disabling
-- every partial candidate. A completed shipped index supplies its own coverage.
local function ScanActive(active, items, unresolved, objectiveTexts)
    local reliable = true
    local count = Q.Number(Q.Call(C_QuestLog and C_QuestLog.GetNumQuestLogEntries), true)
    if not count or count > 1000 then return false end
    for index = 1, count do
        local info = Q.Table(Q.Call(C_QuestLog and C_QuestLog.GetInfo, index))
        if not info then reliable = false
        elseif Q.Bool(info.isHeader) ~= true then
            local questID = Q.Number(info.questID) or Q.Number(Q.Call(C_QuestLog and C_QuestLog.GetQuestIDForLogIndex, index))
            if not questID then reliable = false
            else
                active[questID] = true
                if type(GetQuestLogSpecialItemInfo) ~= "function" then reliable = false end
                local special = Q.ItemID(Q.Call(GetQuestLogSpecialItemInfo, index))
                if special then items[special] = items[special] or {}; items[special][questID] = true end
                local objectives = Q.Table(Q.Call(C_QuestLog and C_QuestLog.GetQuestObjectives, questID))
                if not objectives then reliable = false
                else
                    local ordinal = 0
                    for _, objective in ipairs(objectives) do
                        objective = Q.Table(objective)
                        if not objective then reliable = false
                        else
                            local kind, code = Q.String(objective.type), Q.Number(objective.objectiveType, true)
                            local readable = Q.String(objective.text)
                            if readable and readable:find("%S") then
                                objectiveTexts[#objectiveTexts + 1] = { questID = questID, text = readable }
                            end
                            if kind == "item" or code == 1 then
                                ordinal = ordinal + 1
                                local text = Q.String(objective.text)
                                local item = Q.Number(objective.objectID) or Q.ItemID(text)
                                    or Q.ItemID(Q.Call(GetQuestLogItemLink, "required", ordinal, questID))
                                if item then items[item] = items[item] or {}; items[item][questID] = true
                                elseif text and text:find("%S") then
                                    unresolved[#unresolved + 1] = { questID = questID, text = text }
                                else reliable = false end
                            else
                                local text = Q.String(objective.text)
                                if not Q.IsSecret(objective.type) and not Q.IsSecret(objective.objectiveType)
                                    and text and text:find("%S") then
                                    unresolved[#unresolved + 1] = { questID = questID, text = text }
                                end
                                if Q.IsSecret(objective.type) or Q.IsSecret(objective.objectiveType)
                                    or Q.IsSecret(objective.text) or (not kind and not code) then reliable = false end
                            end
                        end
                    end
                end
            end
        end
    end
    return reliable
end
function Q.ScanActive()
    Q.activeObjectiveTexts = Q.Wipe(Q.activeObjectiveTexts or {})
    return ScanActive(Q.Wipe(Q.active), Q.Wipe(Q.activeItems), Q.Wipe(Q.unresolvedObjectives), Q.activeObjectiveTexts)
end
-- Literal matching uses the client's localized item name, never a Lua pattern.
-- An unmatched readable name permits only partial manual-review candidates;
-- custom objective wording remains uncertain without an exhaustive shipped index.
local function ApplyActiveEvidence(id, evidence, items, unresolved, noRequest)
    if Q.loadFailures.item[id] or Q.loadFailureOverflow.item then evidence.unknown = true end
    if items[id] then
        evidence.active = true
        for questID in pairs(items[id]) do evidence.quests[questID] = true end
    end
    if #unresolved > 0 then
        evidence.uncertainObjectives = true
        local name = Q.ItemName(id, noRequest)
        if not name then evidence.hintsUnknown = true
        else
            for _, objective in ipairs(unresolved) do
                if objective.text:find(name, 1, true) then
                    evidence.active = true
                    evidence.quests[objective.questID] = true
                end
            end
        end
    end
end
function Q.ApplyActiveEvidence(id, evidence, noRequest)
    ApplyActiveEvidence(id, evidence, Q.activeItems, Q.unresolvedObjectives, noRequest)
end
local function ItemClass(id)
    local fn = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if Q.IsSecret(fn) or type(fn) ~= "function" then return nil end
    local ok, itemID, label, _, _, _, classID = pcall(fn, id)
    if ok and Q.Number(itemID) == id then return Q.Number(classID, true), Q.String(label) end
end
-- Explicit owner decisions also pass this gate so ordinary tools/items are classified.
-- Otherwise gate on Blizzard evidence / known active uses, before consulting the shipped index.
-- Normal items that merely appear in Questie objectives are intentionally excluded.
function Q.IsQuestItem(id, evidence)
    if Q.IsConfirmedKeep(id) then return true end
    local _, when = Q.ObsoleteCondition(id)
    if when == "always" then
        local class = ItemClass(id)
        -- Owner-confirmed always ignores class alone; independent flags/text still protect.
        evidence.unknown = evidence.unknown or class == nil
        return true
    end
    if evidence.questItem or evidence.active or next(evidence.quests) then return true end
    return ItemClass(id) == 12
end
local unrelatedResult = {state="unrelated",quests={},incomplete={},questStates={},partial=true,activeUnknown=false}
local uncertainResult = {state="unknown",quests={},incomplete={},questStates={},partial=true,activeUnknown=true}
local function Merge(a, b)
    for id in pairs(b.quests) do a.quests[id] = true end
    a.active = a.active or b.active
    a.questItem = a.questItem or b.questItem
    a.unknown = a.unknown or b.unknown
    a.hintsUnknown = a.hintsUnknown or b.hintsUnknown
end
function Q.LastBag()
    local count = Q.Number(NUM_TOTAL_EQUIPPED_BAG_SLOTS, true) or Q.Number(NUM_BAG_SLOTS, true) or 4
    local reagent = Enum and Enum.BagIndex and Q.Number(Enum.BagIndex.ReagentBag, true)
    if reagent and reagent > count then count = reagent end
    return math.min(count, 12)
end
local scanEvidence, slotEvidence, dirtyBags = {}, {}, {}
local questsDirty, bagsKnown, questReliable = true, false, false
-- No slot revision API: BAG_UPDATE identifies the bag to read. Preserve raw
-- evidence for every other bag, including duplicate stacks' independent links.
local function ScanBag(bag, fresh)
    local entries = slotEvidence[bag]
    if not entries then entries = {}; slotEvidence[bag] = entries end
    local size = Q.Number(Q.Call(C_Container and C_Container.GetContainerNumSlots, bag), true)
    entries.reliable = size ~= nil
    local count = math.min(size or 0, 200)
    for slot = 1, count do
        local info = Q.Table(Q.Call(C_Container and C_Container.GetContainerItemInfo, bag, slot))
        local id = info and Q.Number(info.itemID)
        local entry = entries[slot]
        if id then
            if not entry then entry = { quests = {} }; entries[slot] = entry end
            Q.BagEvidence(id, bag, slot, entry, fresh)
            entry.id = id
        else
            entries[slot] = nil
            if info then entries.reliable = false end
        end
    end
    for slot = count + 1, entries.count or 0 do entries[slot] = nil end
    entries.count = count
end
function Q.Refresh(force, suppressVisuals)
    if not force and not Q.Enabled() then Q.dirty = true; if Q.HideBags then Q.HideBags() end; return end
    if Q.InCombat() then Q.dirty = true; return end
    Q.refreshing = true
    local started = Q.Call(debugprofilestop)
    Q.stats.refreshes = Q.stats.refreshes + 1
    Q.dirty = false
    local scanQuests = force or questsDirty
    if scanQuests then
        questReliable = Q.ScanActive()
        questsDirty = false
        Q.Wipe(Q.tooltipCache)
    end
    -- Deletion and explicit full checks see changes even without an event.
    if force then Q.Wipe(freshBagEvidence) end
    local changed = next(dirtyBags) ~= nil
    local last = Q.LastBag()
    for bag = 0, last do
        if scanQuests or not bagsKnown or not changed or dirtyBags[bag] then ScanBag(bag, force) end
    end
    for bag in pairs(slotEvidence) do if bag > last then slotEvidence[bag] = nil end end
    bagsKnown = true
    Q.Wipe(dirtyBags)
    local reliable = questReliable
    local slots = Q.Wipe(Q.slots or {})
    for _, current in pairs(scanEvidence) do
        Q.Wipe(current.quests)
        current.active, current.questItem, current.unknown, current.hintsUnknown = nil, nil, nil, nil
        current.uncertainObjectives, current.present = nil, false
    end
    for bag, entries in pairs(slotEvidence) do
        if not entries.reliable then reliable = false end
        for slot = 1, entries.count do
            local entry = entries[slot]
            if entry then
                local id = entry.id
                slots[bag .. ":" .. slot] = id
                local current = scanEvidence[id]
                if not current then current = { quests = {} }; scanEvidence[id] = current end
                current.present = true
                Merge(current, entry)
            end
        end
    end
    local cache = Q.cache
    for id in pairs(cache) do if not scanEvidence[id] or not scanEvidence[id].present then cache[id] = nil end end
    for id, current in pairs(scanEvidence) do
        if not current.present then scanEvidence[id] = nil
        else
            Q.tooltipCache[id] = nil
            Q.ApplyActiveEvidence(id, current)
            if Q.IsQuestItem(id, current) then
                local _, when = Q.ObsoleteCondition(id)
                if when ~= "always" then current.questItem = true end
                Q.ItemName(id)
                local record, unknown = Q.QuestieRecord(id)
                current.unknown = current.unknown or unknown
                local reuse = cache[id]
                if reuse == unrelatedResult or reuse == uncertainResult then reuse = nil end
                cache[id] = Q.Resolve(record, current, Q.Completed, Q.active, reliable,
                    Q.OngoingQuest, Q.RepeatableQuest, reuse, id)
            elseif current.unknown then cache[id] = uncertainResult
            else cache[id] = unrelatedResult end
        end
    end
    Q.Wipe(carriedQuests)
    for id, result in pairs(cache) do
        if requested.item[id] and not requested.item[id].displayOnly then carriedRequested.item[id] = true end
        for _, questID in ipairs(result.quests) do
            carriedQuests[questID] = true
            if requested.quest[questID] and not requested.quest[questID].displayOnly then carriedRequested.quest[questID] = true end
        end
    end
    for id in pairs(carriedRequested.item) do if not cache[id] then carriedRequested.item[id] = nil end end
    for id in pairs(carriedRequested.quest) do if not carriedQuests[id] then carriedRequested.quest[id] = nil end end
    if force then Q.Wipe(freshBagEvidence) end
    Q.slots, Q.activeReliable = slots, reliable
    local finished = Q.Call(debugprofilestop)
    if type(started) == "number" and type(finished) == "number" then
        Q.stats.refreshMS = Q.stats.refreshMS + math.max(0, finished - started)
    end
    Q.refreshing = false
    if not suppressVisuals then
        if Q.UpdateBags then Q.UpdateBags() end
        if Q.RefreshBagIntegrations then Q.RefreshBagIntegrations() end
    end
end

function Q.Schedule()
    Q.dirty = true
    if not Q.Enabled() then if Q.HideBags then Q.HideBags() end; return end
    if Q.scheduled then return end
    Q.scheduled = true
    After(0.1, function()
        Q.scheduled = false
        if Q.dirty and Q.Enabled() then Q.Refresh() end
    end)
end
-- Bag layout/raising changes need only decoration refresh, not bag/quest scans.
local visualTimer, visualRevision = nil, 0
function Q.CancelBagRefresh()
    visualRevision = visualRevision + 1
    if visualTimer then Q.Call(visualTimer.Cancel, visualTimer) end
    visualTimer, Q.visualScheduled = nil, false
end
function Q.ScheduleBags(visibleHint)
    if not Q.options.mark then if Q.HideBags then Q.HideBags() end; return end
    if Q.visualScheduled then return end
    if visibleHint ~= true and Q.HasVisibleBags and not Q.HasVisibleBags() then return end
    Q.visualScheduled = true
    local revision = visualRevision
    visualTimer = After(0.05, function()
        if revision ~= visualRevision then return end
        visualTimer = nil
        Q.visualScheduled = false
        if Q.HasVisibleBags and not Q.HasVisibleBags() then return end
        if Q.dirty or not Q.slots then Q.Schedule()
        elseif Q.UpdateBags then Q.UpdateBags() end
    end)
end
local hoverEvidence = { quests = {} }
function Q.GetResult(id, bag, slot)
    if Q.cache[id] then return Q.cache[id] end
    if not Q.tooltipCache[id] then
        local evidence
        if bag ~= nil and slot ~= nil then evidence = Q.BagEvidence(id, bag, slot)
        else evidence = Q.TooltipEvidence(id, nil, nil, hoverEvidence) end
        Q.ApplyActiveEvidence(id, evidence, true)
        if not Q.IsQuestItem(id, evidence) then
            return Q.CachePut(Q.tooltipCache, id, evidence.unknown and uncertainResult or unrelatedResult)
        end
        local _, when = Q.ObsoleteCondition(id)
        if when ~= "always" then evidence.questItem = true end
        local record, unknown = Q.QuestieRecord(id)
        evidence.unknown = evidence.unknown or unknown
        Q.CachePut(Q.tooltipCache, id, Q.Resolve(record, evidence, Q.Completed, Q.active, Q.activeReliable,
            Q.HoverOngoingQuest, Q.RepeatableQuest, nil, id))
    end
    return Q.tooltipCache[id]
end
-- Destructive actions use strict reads: nil (empty) is distinct from an API
-- exception or a secret value. Q.Call intentionally collapses those for hints.
local function DeleteRead(fn, ...)
    if Q.IsSecret(fn) or type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, ...)
    if not ok or Q.IsSecret(value) then return false end
    return true, value
end
function Q.NoSpellTarget()
    local ok, targeting = DeleteRead(SpellIsTargeting)
    return ok and Q.Bool(targeting) == false
end
local function DeleteAllowed()
    local ok, combat = DeleteRead(InCombatLockdown)
    return ok and Q.Bool(combat) == false and Q.options.mark and Q.NoSpellTarget()
end
local function EmptyCursor()
    local ok, kind = DeleteRead(GetCursorInfo)
    return ok and kind == nil
end
local function SlotIdentity(bag, slot, locked)
    local ok, info = DeleteRead(C_Container and C_Container.GetContainerItemInfo, bag, slot)
    info = ok and Q.Table(info)
    if not info then return end
    local id, link, count = Q.Number(info.itemID), Q.String(info.hyperlink), Q.Number(info.stackCount)
    if not id or not link or link == "" or Q.ItemID(link) ~= id or not count
        or Q.Bool(info.isLocked) ~= (locked == true) then return end
    local idOK, liveID = DeleteRead(C_Container.GetContainerItemID, bag, slot)
    local linkOK, liveLink = DeleteRead(C_Container.GetContainerItemLink, bag, slot)
    if idOK and linkOK and Q.Number(liveID) == id and Q.String(liveLink) == link then
        return { bag = bag, slot = slot, id = id, link = link, count = count }
    end
end
local function SameSlot(request, locked)
    local current = SlotIdentity(request.bag, request.slot, locked)
    return current and current.id == request.id and current.link == request.link and current.count == request.count
end
local function SameCursorLocation(request)
    -- Older clients may omit this optional API. A present but unreadable API
    -- or location must never be treated as that supported absence.
    if Q.IsSecret(C_Cursor) then return false end
    if C_Cursor == nil then return true end
    local api = Q.Table(C_Cursor)
    if not api then return false end
    if Q.IsSecret(api.GetCursorItem) then return false end
    if api.GetCursorItem == nil then return true end
    local ok, location = DeleteRead(api.GetCursorItem)
    location = ok and Q.Table(location)
    if not location or Q.IsSecret(location.GetBagAndSlot)
        or type(location.GetBagAndSlot) ~= "function" then return false end
    local read, bag, slot = pcall(location.GetBagAndSlot, location)
    return read and Q.Number(bag, true) == request.bag and Q.Number(slot) == request.slot
end
local function SameCursor(request)
    if Q.IsSecret(GetCursorInfo) or type(GetCursorInfo) ~= "function" then return false end
    local ok, kind, id, link = pcall(GetCursorInfo)
    if not ok or Q.String(kind) ~= "item" then return false end
    return Q.Number(id) == request.id and Q.String(link) == request.link and SameCursorLocation(request)
end
local function FreshObsolete(id, request)
    if not DeleteAllowed() then return false end
    -- Do not trust display caches, even when no bag/quest event has fired. After
    -- pickup the item remains in its source slot, locked. Refresh must inspect
    -- it as well as all other stacks and resolve current quest evidence again.
    Q.itemTooltipEvidence[id] = nil
    Q.Refresh(true, true)
    local result = Q.GetResult(id)
    if request and request.quests then
        -- Retain previously observed slot-only links even if a transient bag
        -- getter stops reporting them; re-read their completion/acceptance.
        local evidence = Q.TooltipEvidence(id)
        for _, questID in ipairs(request.quests) do evidence.quests[questID] = true end
        Q.ApplyActiveEvidence(id, evidence)
        local record, unknown = Q.QuestieRecord(id)
        evidence.unknown = evidence.unknown or unknown
        local cursorResult = Q.Resolve(record, evidence, Q.Completed, Q.active, Q.activeReliable,
            Q.OngoingQuest, Q.RepeatableQuest, nil, id)
        if cursorResult.state ~= "obsolete" then return false end
        request.quests = {}
        for questID in pairs(cursorResult.links) do request.quests[#request.quests + 1] = questID end
    elseif request and result then
        request.quests = {}
        for questID in pairs(result.links) do request.quests[#request.quests + 1] = questID end
    end
    -- Deletion is stricter than a hint: an unreadable active log also vetoes it.
    return Q.activeReliable == true and result and result.state == "obsolete" and DeleteAllowed()
end
local pendingDelete
local function DeleteConfirmed(request)
    local pickedUp = false
    local ok = pcall(function()
        if not EmptyCursor() or not SameSlot(request) or not FreshObsolete(request.id, request)
            or not SameSlot(request) or not EmptyCursor() or not DeleteAllowed() then return end
        -- Missing cleanup/destruction APIs must never leave an item picked up.
        for _, fn in ipairs({ "ClearCursor", "DeleteCursorItem" }) do
            if Q.IsSecret(_G[fn]) or type(_G[fn]) ~= "function" then return end
        end
        if not C_Container or Q.IsSecret(C_Container.PickupContainerItem)
            or type(C_Container.PickupContainerItem) ~= "function" then return end
        pickedUp = true -- cleanup also covers a pickup API that mutates then throws
        C_Container.PickupContainerItem(request.bag, request.slot)
        if not SameCursor(request) or not SameSlot(request, true) or not FreshObsolete(request.id, request)
            or not SameSlot(request, true) or not SameCursor(request) or not DeleteAllowed() then return end
        -- No timers, popup or cached classification between this check and delete.
        DeleteCursorItem()
    end)
    -- The cursor was readably empty immediately before our synchronous pickup.
    -- Return its payload on every abort, even if identity/location reads failed.
    -- ClearCursor cannot delete it. Successful deletion leaves an empty cursor.
    if pickedUp and not EmptyCursor() then Q.Call(ClearCursor) end
    Q.Schedule()
    return ok
end
function Q.CancelDelete()
    pendingDelete = nil
    Q.Call(StaticPopup_Hide, "QJS_DELETE_ITEM")
end
function Q.ConfirmDelete(bag, slot)
    bag, slot = Q.Number(bag, true), Q.Number(slot)
    if not bag or bag > Q.LastBag() or not slot or not DeleteAllowed() then return end
    local ok, request = pcall(function()
        if not EmptyCursor() then return end
        local current = SlotIdentity(bag, slot)
        if not current or not FreshObsolete(current.id, current) or not SameSlot(current) or not EmptyCursor()
            or not DeleteAllowed() then return end
        current.name = Q.String(Q.ItemName(current.id))
        if not current.name or current.name == "" then return end
        return current
    end)
    Q.ScheduleBags()
    if not ok or not request or type(StaticPopup_Show) ~= "function" then return end
    Q.CancelDelete()
    pendingDelete = request
    local dialog = Q.Call(StaticPopup_Show, "QJS_DELETE_ITEM", request.name, request.count, request)
    if not dialog then pendingDelete = nil end
end
if type(StaticPopupDialogs) == "table" then
    StaticPopupDialogs["QJS_DELETE_ITEM"] = {
        text = Q.L.deleteConfirm, button1 = Q.L.yes, button2 = Q.L.no,
        timeout = 0, whileDead = false, hideOnEscape = true, preferredIndex = 3,
        OnAccept = function(_, request)
            if request and request == pendingDelete then
                pendingDelete = nil
                DeleteConfirmed(request)
            end
        end,
        OnCancel = function(_, request)
            if request == pendingDelete then pendingDelete = nil end
        end,
        OnHide = function() pendingDelete = nil end,
    }
end
function Q.Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff70c5ffQJS:|r " .. message)
    end
end
local pendingChecks = {}
local CHECK_QUEST_LIMIT = 20
local function CheckItem(id, name)
    local active, items, unresolved, objectiveTexts = {}, {}, {}, {}
    local reliable = ScanActive(active, items, unresolved, objectiveTexts)
    local evidence = { quests = {} }
    ApplyActiveEvidence(id, evidence, items, unresolved, true)
    local classID, className = ItemClass(id)
    local confirmedKeep = Q.IsConfirmedKeep(id)
    local conditions, when
    if not confirmedKeep then conditions, when = Q.ObsoleteCondition(id) end
    local sources = { index = {}, override = {} }
    local record, mappingUnknown
    if not confirmedKeep then record, mappingUnknown = Q.QuestieRecord(id, sources) end
    if when == "always" then
        evidence = Q.TooltipEvidence(id)
        ApplyActiveEvidence(id, evidence, items, unresolved, true)
        evidence.unknown = evidence.unknown or classID == nil
    end
    evidence.questItem = evidence.questItem or confirmedKeep or (classID == 12 and when ~= "always") or (conditions ~= nil and when ~= "always")
        or next(sources.override) ~= nil or evidence.active == true
    local result
    if evidence.questItem or when == "always" then
        evidence.unknown = evidence.unknown or mappingUnknown
        result = Q.Resolve(record, evidence, Q.Completed, active, reliable, Q.HoverOngoingQuest, Q.RepeatableQuest, nil, id)
    else
        result = evidence.unknown and uncertainResult or unrelatedResult
    end

    local L = Q.L
    local reportable = Q.CanReport(result)
    local verdict = result.state == "unrelated" and L.checkNonQuest
        or reportable and L.checkUnknown or Q.Verdict(result, confirmedKeep)
    local class = classID and (className and ("%s (%d)"):format(className, classID) or tostring(classID))
        or L.checkUnavailable
    Q.Print(L.checkHeader:format(name or L.checkNamePending, id, class, verdict))
    if confirmedKeep then Q.Print(L.checkOwnerKeep) end
    if conditions then
        Q.Print(L.checkOwnerObsolete:format(L[when == "completed" and "checkWhenCompleted"
            or when == "accepted" and "checkWhenAccepted" or when == "always" and "checkWhenAlways" or "checkUnavailable"]))
    end

    local questIDs, seen, conditionIDs = {}, {}, {}
    for _, questID in ipairs(result.quests) do seen[questID] = true end
    for _, questID in ipairs(conditions or {}) do seen[questID], conditionIDs[questID] = true, true end
    -- A Keep override short-circuits the resolver. Live links still explain
    -- what the log contains for this item.
    for questID in pairs(evidence.quests) do seen[questID] = true end
    for questID in pairs(seen) do questIDs[#questIDs + 1] = questID end
    table.sort(questIDs)
    for index = 1, math.min(#questIDs, CHECK_QUEST_LIMIT) do
        local questID = questIDs[index]
        local labels = {}
        if sources.index[questID] then labels[#labels + 1] = L.checkIndex end
        if sources.override[questID] then labels[#labels + 1] = "ItemQuestOverrides" end
        if conditionIDs[questID] then labels[#labels + 1] = L.checkCondition end
        if evidence.quests[questID] then labels[#labels + 1] = L.checkLive end
        local title = Q.QuestInfo(questID, true, true)
        local status = result.questStates[questID]
            or Q.QuestStatus(questID, active, Q.Completed, Q.HoverOngoingQuest)
        if status == "pending" then Q.Request("quest", questID, true) end
        local repeatable = Q.RepeatableQuest(questID)
        Q.Print(L.checkQuest:format(title, questID, L[status],
            L[repeatable == nil and "checkUnavailable" or repeatable and "yes" or "no"],
            table.concat(labels, ", ")))
    end
    if #questIDs > CHECK_QUEST_LIMIT then Q.Print(L.checkOmitted:format(#questIDs - CHECK_QUEST_LIMIT)) end
    Q.Print(L.checkNoBag)
    local link
    if reportable and Q.ReportLink then link = Q.ReportLink(id, active, objectiveTexts)
    elseif Q.VerdictReportLink then link = Q.VerdictReportLink(id, result, active, objectiveTexts) end
    if link then Q.Print(L.checkReport:format(link)) end
end

local function CheckItemID(argument)
    local link = argument:match("^|c%x%x%x%x%x%x%x%x(.*)|r$")
        or argument:match("^|cn[%w_]+:(.*)|r$") or argument
    local digits = link:match("^(%d+)$") or link:match("^|Hitem:(%d+)|h%[[^|]*%]|h$")
        or link:match("^|Hitem:(%d+):[^|]*|h%[[^|]*%]|h$")
    local id = Q.Number(tonumber(digits))
    if id and id <= 4294967295 then return id end
end

local function FinishItemCheck(id)
    if not pendingChecks[id] then return end
    local name = Q.ItemName(id, true)
    if name then
        pendingChecks[id] = nil
        CheckItem(id, name)
    end
end

-- StaticPopup edit boxes are shared with Blizzard and other addons. Keep the
-- original state across report/debug transitions as well as ordinary hides.
local popupMultiline = setmetatable({}, { __mode = "k" })
local function RestoreReportEdit(dialog)
    local edit = Q.Table(dialog.EditBox) or Q.Table(dialog.editBox)
    if edit and popupMultiline[edit] ~= nil then
        Q.Call(edit.SetMultiLine, edit, popupMultiline[edit])
        popupMultiline[edit] = nil
    end
end
local function Command(input)
    input = Q.String(input) or ""
    local first, rest = input:match("^%s*(%S+)%s*(.-)%s*$")
    if first and first:lower() == "check" then
        local id = CheckItemID(rest)
        if not id then Q.Print(Q.L.help); return end
        local name = Q.ItemName(id, true)
        if name then pendingChecks[id] = nil
        else
            if Q.Request("item", id, true) then Q.CachePut(pendingChecks, id, true) end
        end
        CheckItem(id, name)
        return
    end
    local command, argument = input:lower():match("^%s*(%S*)%s*(%S*)%s*$")
    if command == "mark" or command == "tooltip" then
        if argument ~= "" and argument ~= "on" and argument ~= "off" then Q.Print(Q.L.help); return end
        if argument == "on" then Q.options[command] = true
        elseif argument == "off" then Q.options[command] = false
        else Q.options[command] = not Q.options[command] end
        if command == "tooltip" and not Q.options.tooltip and Q.ClearVerdictReportSlot then Q.ClearVerdictReportSlot() end
        Q.Print(Q.L[command] .. ": " .. (Q.options[command] and Q.L.on or Q.L.off))
        if Q.options[command] then
            if command == "mark" and Q.RequestBagDiscovery then Q.RequestBagDiscovery() end
            Q.cache, Q.tooltipCache, Q.itemTooltipEvidence = {}, {}, {}
            questsDirty, bagsKnown = true, false
            if (#queue > 0 or #checkQueue > 0) and not pumping then pumping = true; After(0.25, Pump) end
            Q.Schedule()
        else Q.ScheduleBags() end
    elseif command == "debug" or command == "cpu" or command == "mem" or command == "ram" then
        local section = command == "debug" and argument or command
        if section == "flash" then if Q.FlashBags then Q.FlashBags() end; return end
        if section == "" then section = "all" elseif section == "ram" then section = "mem" end
        if section ~= "all" and section ~= "cpu" and section ~= "mem" then Q.Print(Q.L.help); return end
        Q.OpenDebug(section)
    elseif command == "link" then
        local id = Q.Number(tonumber(argument))
        if id and Q.ReportLink then Q.Print((Q.ReportLink(id))) else Q.Print(Q.L.help) end
    elseif command == "report" then
        local report = Q.BagReport and Q.BagReport() or Q.L.inspectNone
        Q.Print(report)
        if Q.InCombat() then return end
        if Q.Table(StaticPopupDialogs) and type(StaticPopup_Show) == "function" then
            StaticPopupDialogs.QJS_BAG_REPORT = {
                text = Q.L.reportCopy, button1 = Q.L.reportClose, hasEditBox = true,
                editBoxWidth = 350, timeout = 0, whileDead = true, hideOnEscape = true,
                OnShow = function(dialog)
                    local edit = Q.Table(dialog.EditBox) or Q.Table(dialog.editBox)
                    if not edit then return end
                    RestoreReportEdit(dialog)
                    local prior = Q.Bool(Q.Call(edit.IsMultiLine, edit))
                    if prior ~= nil then
                        popupMultiline[edit] = prior
                        Q.Call(edit.SetMultiLine, edit, command == "debug")
                    end
                    Q.Call(edit.SetMaxLetters, edit, 0)
                    Q.Call(edit.SetText, edit, report)
                    Q.Call(edit.HighlightText, edit)
                    Q.Call(edit.SetFocus, edit)
                end,
                OnHide = RestoreReportEdit,
                EditBoxOnEscapePressed = function(edit) Q.Call(edit.ClearFocus, edit) end,
            }
            Q.Call(StaticPopup_Show, "QJS_BAG_REPORT")
        end
    elseif command == "inspect" then
        if Q.InspectBags then Q.InspectBags() end
    elseif command == "list" then
        if not Q.InCombat() then Q.Refresh(true) end
        Q.Print(Q.L.database); Q.Print(Q.L.warning)
        local ids = {}
        for id, result in pairs(Q.cache) do if result.state ~= "unrelated" then ids[#ids + 1] = id end end
        table.sort(ids)
        if #ids == 0 then Q.Print(Q.L.empty) else Q.Print(Q.L.count:format(#ids)) end
        for _, id in ipairs(ids) do
            local result = Q.cache[id]
            local description = Q.IsConfirmedKeep(id) and Q.L.keep or Q.L[result.state]
            Q.Print((Q.ItemName(id) or ("item:" .. id)) .. " — " .. description)
            for _, questID in ipairs(result.incomplete) do
                local title, level = Q.QuestInfo(questID, true)
                Q.Print("  " .. title .. " (" .. (level and Q.L.level:format(level) or Q.L.levelUnknown) .. ")")
            end
        end
    else Q.Print(Q.L.help) end
end
SlashCmdList["QUESTJUNKSWEEPER"] = Command
SLASH_QUESTJUNKSWEEPER1 = "/qjs"
Q.Command = Command

frame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName and not (Q.IsBagAddon and Q.IsBagAddon(arg1)) then return end
        if Q.InstallBagIntegrations then Q.InstallBagIntegrations() end
        if Q.RequestBagDiscovery then Q.RequestBagDiscovery() end
        if arg1 == addonName then
            if type(QJSOptions) ~= "table" then QJSOptions = {} end
            for _, key in ipairs({ "mark", "tooltip" }) do
                if type(QJSOptions[key]) ~= "boolean" then QJSOptions[key] = true end
            end
            Q.options = QJSOptions
            -- The generated reverse index needs no startup scan.
        end
        Q.Schedule()
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        if Q.InstallBagIntegrations then Q.InstallBagIntegrations() end
        if Q.RequestBagDiscovery then Q.RequestBagDiscovery() end
        questsDirty, bagsKnown = true, false
        Q.Schedule()
    elseif event == "BAG_CLOSED" then
        if Q.BagWindowHidden then Q.BagWindowHidden() end
    elseif event == "MODIFIER_STATE_CHANGED" then
        if Q.UpdateReportInteraction then Q.UpdateReportInteraction() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if Q.reportWindow then Q.reportWindow:Hide() end
        if Q.ClearVerdictReportSlot then Q.ClearVerdictReportSlot() end
        if Q.HideBags then Q.HideBags() end
        Q.CancelDelete()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if Q.InstallBagIntegrations then Q.InstallBagIntegrations() end
        if Q.RequestBagDiscovery then Q.RequestBagDiscovery() end
        if (#queue > 0 or #checkQueue > 0) and not pumping then pumping = true; After(0.25, Pump) end
        Q.Schedule()
    elseif event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED"
        or event == "QUEST_DATA_LOAD_RESULT" then
        local kind = event == "QUEST_DATA_LOAD_RESULT" and "quest" or "item"
        local id, success = Q.Number(arg1), Q.Bool(arg2)
        if not id then return end
        local itemLoaded = kind == "item" and success == true
        if success == true and loadSucceeded[kind][id] then
            if itemLoaded then FinishItemCheck(id) end
            return
        end
        if success ~= true and Q.loadFailures[kind][id] then return end
        local request = requested[kind][id]
        if (not request or request.displayOnly) and not carriedRequested[kind][id] then
            if itemLoaded then FinishItemCheck(id) end
            return
        end
        if success == true then
            Q.loadFailures[kind][id] = nil
            Q.CachePut(loadSucceeded[kind], id, true)
        else
            local _, _, evictedFailure = Q.CachePut(Q.loadFailures[kind], id, true)
            if evictedFailure then Q.loadFailureOverflow[kind] = true end
            loadSucceeded[kind][id] = nil
        end
        if kind == "quest" then
            Q.questInfo[id] = nil
            if Q.active[id] then questsDirty = true end
            for itemID, result in pairs(Q.tooltipCache) do
                for _, questID in ipairs(result.quests) do
                    if questID == id then Q.tooltipCache[itemID] = nil; break end
                end
            end
        else Q.tooltipCache[id] = nil end
        if kind == "item" then
            Q.names[id], Q.itemTooltipEvidence[id], Q.bagTooltipEvidence[id] = nil, nil, nil
        end
        if success == true then
            local affected = kind == "quest" and Q.active[id] == true
            if kind == "item" then
                for bag, entries in pairs(slotEvidence) do
                    for slot = 1, entries.count do
                        if entries[slot] and entries[slot].id == id then
                            dirtyBags[bag], affected = true, true; break
                        end
                    end
                end
            else
                for _, result in pairs(Q.cache) do
                    for _, questID in ipairs(result.quests) do
                        if questID == id then affected = true; break end
                    end
                    if affected then break end
                end
            end
            if affected then Q.Schedule() end
            if itemLoaded then FinishItemCheck(id) end
        else
            -- Overflow changes uncertainty globally, unlike an ordinary load.
            if Q.loadFailureOverflow[kind] then Q.Wipe(Q.tooltipCache) end
            -- Failed notifications invalidate hints once, without a rescan/retry
            -- feedback loop. A later success or new session can recover.
            for itemID, result in pairs(Q.cache) do
                local affected = Q.loadFailureOverflow[kind] or (kind == "item" and itemID == id)
                if kind == "quest" then
                    for _, questID in ipairs(result.quests) do if questID == id then affected = true end end
                end
                if affected then
                    if result == unrelatedResult or result == uncertainResult then
                        Q.cache[itemID] = uncertainResult
                    else
                        result.state = "unknown"
                        if kind == "quest" and result.questStates then result.questStates[id] = "pending" end
                    end
                end
            end
            Q.ScheduleBags()
        end
    elseif event == "BAG_UPDATE" then
        local bag = Q.Number(arg1, true)
        if bag and bag >= 0 and bag <= Q.LastBag() then dirtyBags[bag] = true end
    else
        if event == "QUEST_LOG_UPDATE" or event == "QUEST_TURNED_IN" or event == "QUEST_ACCEPTED"
            or event == "QUEST_REMOVED" or event == "PLAYER_LEVEL_UP" then questsDirty = true end
        if event == "PLAYER_LEVEL_UP" then Q.Wipe(Q.questInfo) end
        if event == "BAG_UPDATE_DELAYED" and Q.RequestBagDiscovery then Q.RequestBagDiscovery() end
        Q.Schedule()
    end
end)
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN",
    "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED", "QUEST_DATA_LOAD_RESULT", "ITEM_LOCK_CHANGED", "BAG_CLOSED", "PLAYER_LEVEL_UP", "MODIFIER_STATE_CHANGED" }) do
    -- Some Forever-compatible builds omit newer events.
    pcall(frame.RegisterEvent, frame, event)
end
