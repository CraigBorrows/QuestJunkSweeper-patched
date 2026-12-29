local _, Q = ...

-- Check before comparing, indexing, formatting or doing arithmetic with API values.
function Q.IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end
function Q.Number(value, allowZero)
    if Q.IsSecret(value) or type(value) ~= "number" then return nil end
    if value ~= value or value == math.huge or value == -math.huge then return nil end
    if value % 1 ~= 0 or value < (allowZero and 0 or 1) then return nil end
    return value
end
function Q.String(value)
    if Q.IsSecret(value) or type(value) ~= "string" then return nil end
    return value
end
function Q.Table(value)
    if Q.IsSecret(value) or type(value) ~= "table" then return nil end
    if type(canaccesstable) == "function" then
        local ok, accessible = pcall(canaccesstable, value)
        if not ok or Q.IsSecret(accessible) or accessible ~= true then return nil end
    end
    return value
end
-- API lists must be dense; ipairs alone silently truncates at the first hole.
function Q.Array(value)
    value = Q.Table(value)
    if not value then return nil end
    local count, maximum = 0, 0
    for key in pairs(value) do
        key = Q.Number(key)
        if not key then return nil end
        count = count + 1
        maximum = math.max(maximum, key)
    end
    if count ~= maximum then return nil end
    return value, count
end
function Q.Bool(value)
    if Q.IsSecret(value) or type(value) ~= "boolean" then return nil end
    return value
end
function Q.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok and not Q.IsSecret(value) then return value end
    return nil
end
function Q.ItemID(link)
    link = Q.String(link)
    return link and Q.Number(tonumber(link:match("item:(%d+)"))) or nil
end

-- Literal maintained conditions accept either one quest or a dense any-of list.
local function ConditionQuests(entry)
    if not entry then return nil end
    if entry.quest ~= nil then
        local id = Q.Number(entry.quest)
        if entry.quests ~= nil or not id or id > 99999999 then return nil end
        return { id }
    end
    local ids, count = Q.Array(entry.quests)
    if not ids or count < 2 or count > 8 then return nil end
    local seen = {}
    for _, value in ipairs(ids) do
        local id = Q.Number(value)
        if not id or id > 99999999 or seen[id] then return nil end
        seen[id] = true
    end
    return ids
end

function Q.ObsoleteCondition(itemID)
    local overrides = Q.Table(Q.ItemObsoleteOverrides)
    local entry = overrides and Q.Table(overrides[itemID])
    if entry and Q.String(entry.when) == "always" then
        if entry.quest == nil and entry.quests == nil then return {}, "always" end
        return nil
    end
    local conditions = ConditionQuests(entry)
    if conditions then return conditions, Q.String(entry.when) end
end

-- Completion is tri-state: unavailable/restricted never means completed.
function Q.Completed(questID)
    local value = Q.Call(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, questID)
    value = Q.Bool(value)
    if value ~= nil then return value end
    return Q.Bool(Q.Call(IsQuestFlaggedCompleted, questID))
end

-- IsOnQuest is sufficient to distinguish accepted from not yet taken. Optional
-- repeatability/cache APIs do not describe the character's current quest state.
function Q.OngoingQuest(questID, noRequest)
    if (Q.loadFailures and Q.loadFailures.quest[questID])
        or (Q.loadFailureOverflow and Q.loadFailureOverflow.quest) then return nil end
    local active = Q.Bool(Q.Call(C_QuestLog and C_QuestLog.IsOnQuest, questID))
    if active == nil and not noRequest and Q.Request then Q.Request("quest", questID) end
    return active
end

function Q.HoverOngoingQuest(questID)
    return Q.OngoingQuest(questID, true)
end

-- Repeatability is separate from acceptance and completion status.
-- Only a readable false can clear a linked quest for an obsolete verdict.
function Q.RepeatableQuest(questID)
    return Q.Bool(Q.Call(C_QuestLog and C_QuestLog.IsRepeatableQuest, questID))
end

local function QuestStatus(accepted, done, ongoingUnknown)
    if accepted then return "accepted" end
    if done == nil or ongoingUnknown then return "pending" end
    return done and "done" or "notTaken"
end
function Q.QuestStatus(id, active, completed, ongoing)
    local done = Q.Bool(Q.Call(completed, id))
    local onQuest = Q.Bool(Q.Call(ongoing, id))
    return QuestStatus(onQuest == true or active[id] == true, done, onQuest == nil)
end

-- The shipped index establishes association coverage. An obsolete verdict
-- also requires readable per-quest state and tooltip hints.
function Q.Resolve(record, evidence, completed, active, activeReliable, ongoing, repeatable, reuse, itemID)
    evidence = evidence or {}
    local exhaustive = record and record.exhaustive == true
    local result = reuse and reuse.links and reuse or { quests = {}, incomplete = {}, questStates = {}, links = {} }
    local links, quests, incomplete, states = result.links, result.quests, result.incomplete, result.questStates
    for key in pairs(links) do links[key] = nil end
    for key in pairs(quests) do quests[key] = nil end
    for key in pairs(incomplete) do incomplete[key] = nil end
    for key in pairs(states) do states[key] = nil end
    result.obsoleteQuest, result.obsoleteAlways = nil, nil
    if Q.IsConfirmedKeep(itemID) then
        result.state, result.questItem, result.partial = "needed", evidence.questItem == true, false
        result.activeUnknown, result.itemID = false, itemID
        return result
    end
    local unknown, needed = false, evidence.active == true
    local repeatabilityUnknown = false
    if record and type(record.quests) == "table" then
        for _, id in ipairs(record.quests) do if Q.Number(id) then links[id] = true end end
    end
    for id in pairs(evidence.quests or {}) do if Q.Number(id) then links[id] = true end end
    for id in pairs(links) do quests[#quests + 1] = id end
    table.sort(quests)
    for _, id in ipairs(quests) do
        local done = Q.Bool(Q.Call(completed, id))
        local accepted = active and active[id] == true or false
        local onQuest = ongoing and Q.Bool(Q.Call(ongoing, id))
        if accepted or onQuest == true then
            needed, accepted = true, true
        end
        local repeats = Q.Bool(Q.Call(repeatable, id))
        if repeats == true then needed = true end
        if repeats == nil then repeatabilityUnknown = true end
        states[id] = QuestStatus(accepted, done, ongoing and onQuest == nil)
        if states[id] == "pending" then unknown = true end
        if done ~= true then incomplete[#incomplete + 1] = id end
    end
    local state
    if needed then state = "needed"
    elseif #quests == 0 then state = evidence.questItem and "unknown" or "unrelated"
    elseif unknown or evidence.unknown then state = "unknown"
    elseif #incomplete > 0 then state = "incomplete"
    elseif evidence.hintsUnknown or (not exhaustive and activeReliable ~= true) then state = "unknown"
    elseif exhaustive then state = repeatabilityUnknown and "unknown" or "obsolete"
    else state = "candidate" end
    -- QuestieRecord filters generated links for owner-confirmed conditions.
    -- Maintained and live usage links still take precedence here.
    -- As with exhaustive associations, unrelated readable non-item objectives
    -- do not veto it. An unreadable item name/tooltip still prevents clearance.
    local conditions, when = Q.ObsoleteCondition(itemID)
    result.obsoleteQuest = nil
    if when == "always" then
        -- This exception never replaces any known usage, even a completed link.
        if #quests > 0 or evidence.questItem == true or needed then state = "needed"
        elseif not exhaustive or activeReliable ~= true or evidence.questItem ~= false
            or evidence.unknown or evidence.hintsUnknown then state = "unknown"
        else state = "obsolete" end
        result.obsoleteAlways = state == "obsolete"
    end
    if conditions and when ~= "always" and #quests == 0 and exhaustive and evidence.questItem == true
        and not evidence.unknown and not evidence.active and not evidence.hintsUnknown
        and activeReliable == true then
        for _, condition in ipairs(conditions) do
            local done = Q.Bool(Q.Call(completed, condition))
            local onQuest = Q.Bool(Q.Call(ongoing, condition))
            local repeats = Q.Bool(Q.Call(repeatable, condition))
            local accepted = onQuest == true or (active and active[condition] == true)
            if done ~= nil and onQuest ~= nil and repeats == false
                and ((when == "completed" and done and not accepted)
                    or (when == "accepted" and accepted)) then state = "obsolete" end
            -- Display the condition without turning it into an item usage link.
            quests[#quests + 1], result.obsoleteQuest = condition, condition
            states[condition] = QuestStatus(accepted, done, onQuest == nil)
        end
    end
    result.state, result.questItem, result.partial = state, evidence.questItem == true, not exhaustive
    result.activeUnknown = not exhaustive and (activeReliable ~= true or evidence.uncertainObjectives == true)
    result.itemID = itemID
    return result
end

local function VerdictKind(result, confirmedKeep)
    if result.state == "obsolete" and result.partial == false and not result.activeUnknown then return "obsolete" end
    for _, questID in ipairs(result.quests) do
        if result.questStates[questID] == "accepted" then return "keep", questID end
    end
    if confirmedKeep and (result.state == "unknown" or result.state == "needed") then return "keep" end
    if result.state == "unknown" or result.state == "candidate" or result.partial then return "keepUncertain" end
    return "keep"
end

function Q.Verdict(result, confirmedKeep)
    local kind, questID = VerdictKind(result, confirmedKeep)
    if questID then
        local title = Q.QuestInfo(questID)
        return Q.L.keepQuest:format(title)
    end
    return Q.L[kind == "obsolete" and "useless" or kind == "keepUncertain" and "keepUnknown" or "keep"]
end

Q.colors = {
    obsolete = { 0.35, 1, 0.35 }, candidate = { 1, 0.72, 0.15 },
    needed = { 1, 0.35, 0.2 }, incomplete = { 1, 0.82, 0 }, unknown = { 0.7, 0.7, 0.7 }, unrelated = { 0.7, 0.7, 0.7 },
}
local function Color(value)
    value = Q.Table(value)
    if not value then return nil end
    local r, g, b = value.r, value.g, value.b
    if Q.IsSecret(r) or Q.IsSecret(g) or Q.IsSecret(b) then return nil end
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
    if not (r >= 0 and r <= 1 and g >= 0 and g <= 1 and b >= 0 and b <= 1) then return nil end
    return { r, g, b }
end
function Q.QuestColor(questID, level)
    -- Forever's own QuestUtilsOverrides.lua uses this exact color path.
    local difficulty = Q.Call(C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer, questID)
    if Q.Number(difficulty, true) then
        local color = Color(Q.Call(GetDifficultyColor, difficulty))
        if color then return color end
    end
    if Q.Number(level, true) then
        local color = Color(Q.Call(GetQuestDifficultyColor, level))
        if color then return color end
    end
    return { 0.7, 0.7, 0.7 }
end

-- Kept separate from display-only localized hints and quest associations.
function Q.IsConfirmedKeep(itemID)
    itemID = Q.Number(itemID)
    return itemID ~= nil and Q.ItemKeepOverrides ~= nil and Q.ItemKeepOverrides[itemID] ~= nil
end

-- Report only verified absent associations; missing index coverage is unknown.
function Q.CanReport(result)
    return result and not Q.IsConfirmedKeep(result.itemID) and result.state == "unknown" and result.partial == false
        and result.questItem == true and #result.quests == 0
end

function Q.VerdictReportKind(itemID, result)
    if not result or result.questItem ~= true or result.state == "unrelated"
        or Q.IsConfirmedKeep(itemID) or Q.CanReport(result) then return end
    return (VerdictKind(result, false))
end
