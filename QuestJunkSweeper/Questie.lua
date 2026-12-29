local _, Q = ...

-- Validate the shipped packed mapping once; maintained overrides add links.
-- Malformed or missing generated data must never authorize deletion.
local records, recordOrder, recordCursor = {}, {}, 1
local checked, checkedDirectory, checkedPayload, checkedItems, checkedLinks, valid
function Q.InvalidateQuestieRecords()
    for id in pairs(records) do records[id] = nil end
    for key in pairs(recordOrder) do recordOrder[key] = nil end
    recordCursor = 1
    checked = nil
end
local checkedVersion, checkedCommit, checkedFlavor
local function Validate(data, directory, payload, items, expectedLinks, version, commit, flavor)
    if not data or not directory or not payload or not items or not expectedLinks
        or items < 1 or expectedLinks < 1 or #directory ~= items * 20
        or not version or version == "" or not commit or commit == "" or flavor ~= "Forever" then return false end
    local previousItem, offset, links = 0, 1, 0
    for pos = 1, #directory, 20 do
        local entry = directory:sub(pos, pos + 19)
        if not entry:match("^%d+$") then return false end
        local id, start, count = tonumber(entry:sub(1,8)), tonumber(entry:sub(9,16)), tonumber(entry:sub(17,20))
        if id <= previousItem or start ~= offset or count < 1 then return false end
        local previousQuest = 0
        for i = 1, count do
            local stop = payload:find(i == count and ";" or ",", offset, true)
            if not stop then return false end
            local text = payload:sub(offset, stop - 1)
            if not text:match("^%d+$") then return false end
            local delta = tonumber(text)
            if not Q.Number(delta) then return false end
            previousQuest = previousQuest + delta
            if not Q.Number(previousQuest) or previousQuest > 99999999 then return false end
            offset = stop + 1
        end
        previousItem, links = id, links + count
    end
    return offset == #payload + 1 and expectedLinks == links
end
function Q.QuestieIndexStatus()
    local data = Q.Table(Q.ItemQuestIndex)
    -- rawget prevents arbitrary malformed tables from invoking field metamethods.
    local directory = data and Q.String(rawget(data, "directory"))
    local payload = data and Q.String(rawget(data, "payload"))
    local items = data and Q.Number(rawget(data, "items"))
    local links = data and Q.Number(rawget(data, "links"))
    local version = data and Q.String(rawget(data, "version"))
    local commit = data and Q.String(rawget(data, "commit"))
    local flavor = data and Q.String(rawget(data, "flavor"))
    if checked ~= data or checkedDirectory ~= directory or checkedPayload ~= payload or checkedItems ~= items or checkedLinks ~= links
        or checkedVersion ~= version or checkedCommit ~= commit or checkedFlavor ~= flavor then
        Q.InvalidateQuestieRecords()
        local ok, result = pcall(Validate, data, directory, payload, items, links, version, commit, flavor)
        checked, checkedDirectory, checkedPayload, checkedItems, checkedLinks = data, directory, payload, items, links
        checkedVersion, checkedCommit, checkedFlavor = version, commit, flavor
        valid = ok and result == true
    end
    return valid == true, valid and "shipped data valid" or "missing/invalid shipped data"
end
-- Binary search materializes only the requested item's quest IDs.
function Q.ItemIndexQuests(itemID)
    if not Q.Number(itemID) or not Q.QuestieIndexStatus() then return {} end
    local data = Q.ItemQuestIndex
    local directory, low, high = data.directory, 1, data.items
    while low <= high do
        local mid = math.floor((low + high) / 2)
        local pos = (mid - 1) * 20 + 1
        local id = tonumber(directory:sub(pos, pos + 7))
        if id < itemID then low = mid + 1
        elseif id > itemID then high = mid - 1
        else
            local offset = tonumber(directory:sub(pos + 8, pos + 15))
            local count = tonumber(directory:sub(pos + 16, pos + 19))
            local result, previous = {}, 0
            for i = 1, count do
                local stop = data.payload:find(i == count and ";" or ",", offset, true)
                previous = previous + tonumber(data.payload:sub(offset, stop - 1))
                result[i], offset = previous, stop + 1
            end
            return result
        end
    end
    return {}
end
function Q.ItemIndexSource()
    local index = Q.Table(Q.ItemQuestIndex)
    return ("QuestieDB %s; commit %s"):format(index and Q.String(rawget(index, "version")) or "unknown", index and Q.String(rawget(index, "commit")) or "unknown")
end
function Q.QuestieIndexDebug()
    local ready, reason = Q.QuestieIndexStatus()
    return ("Item index: %s; exhaustive=%s (%s)"):format(Q.ItemIndexSource(), tostring(ready), reason)
end
function Q.QuestieRecord(itemID, sources)
    sources = type(sources) == "table" and sources or nil
    if not Q.Number(itemID) then return nil, true end
    local ready = Q.QuestieIndexStatus()
    local override = Q.Table(Q.ItemQuestOverrides) and Q.Table(Q.ItemQuestOverrides[itemID])
    local extra = override and Q.Array(override.quests)
    if not ready and not extra then return nil, true end
    if not sources and records[itemID] then return records[itemID], not ready end
    -- Quest-based owner conditions replace generated associations; always never does.
    local obsoleteOverrides = Q.Table(Q.ItemObsoleteOverrides)
    local obsolete = obsoleteOverrides and Q.Table(obsoleteOverrides[itemID])
    local replaceGenerated = obsolete and Q.String(obsolete.when) ~= "always"
    local record = { quests = replaceGenerated and {} or Q.ItemIndexQuests(itemID), exhaustive = ready }
    local seen = {}
    for _, id in ipairs(record.quests) do
        seen[id] = true
        if sources then sources.index[id] = true end
    end
    for _, id in ipairs(extra or {}) do
        if Q.Number(id) then
            if sources then sources.override[id] = true end
            if not seen[id] then record.quests[#record.quests + 1], seen[id] = id, true end
        end
    end
    table.sort(record.quests)
    if sources then return record, not ready end
    local old = recordOrder[recordCursor]
    if old then records[old] = nil end
    recordOrder[recordCursor] = itemID
    recordCursor = recordCursor % (Q.CACHE_LIMIT or 512) + 1
    records[itemID] = record
    return record, not ready
end
