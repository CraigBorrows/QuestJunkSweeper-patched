local _, Q = ...

local REPORT_BASE = "https://addons.patchfield.de/qjs/report"

-- IEEE CRC-32 over bytes. The public checksum detects damaged/edited links;
-- it is not authentication. Normalize native signed bit results to uint32.
local bxor, band, rshift
if type(bit) == "table" and type(bit.bxor) == "function"
    and type(bit.band) == "function" and type(bit.rshift) == "function" then
    bxor = function(a, b) return bit.bxor(a, b) % 4294967296 end
    band = function(a, b) return bit.band(a, b) % 4294967296 end
    rshift = function(a, n) return bit.rshift(a, n) % 4294967296 end
else
    bxor = function(a, b)
        local value, place = 0, 1
        for _ = 1, 32 do
            local aa, bb = a % 2, b % 2
            if aa ~= bb then value = value + place end
            a, b, place = (a - aa) / 2, (b - bb) / 2, place * 2
        end
        return value
    end
    -- CRC only needs the low byte mask and unsigned right shifts.
    band = function(a) return a % 256 end
    rshift = function(a, n) return math.floor(a / 2 ^ n) end
end
local crcTable
function Q.ReportCRC32(text)
    if not crcTable then
        crcTable = {}
        for byte = 0, 255 do
            local crc = byte
            for _ = 1, 8 do
                local low = crc % 2
                crc = rshift(crc, 1)
                if low == 1 then crc = bxor(crc, 3988292384) end
            end
            crcTable[byte] = crc
        end
    end
    local crc = 4294967295
    for index = 1, #text do
        crc = bxor(rshift(crc, 8), crcTable[band(bxor(crc, text:byte(index)), 255)])
    end
    return ("%08x"):format(bxor(crc, 4294967295))
end
local function Encode(text)
    return (text:gsub("[^A-Za-z0-9%-%._~]", function(byte) return ("%%%02X"):format(byte:byte()) end))
end
local function Truncate(text, limit)
    if #text <= limit then return text end
    -- Do not split a UTF-8 codepoint at the byte limit.
    local stop = limit + 1
    while stop > 1 and text:byte(stop) >= 128 and text:byte(stop) < 192 do stop = stop - 1 end
    return text:sub(1, stop - 1)
end
-- The report format limits identifiers/builds to unsigned 32-bit integers.
local function ReportNumber(value)
    value = Q.Number(value)
    if value and value <= 4294967295 then return value end
end
function Q.ReportQuests(name, active, objectiveTexts)
    local quests, texts, seen, seenText = {}, {}, {}, {}
    active = active or Q.active
    if name and name ~= "" then
        for _, objective in ipairs(objectiveTexts or Q.activeObjectiveTexts or Q.unresolvedObjectives) do
            local id, text = ReportNumber(objective.questID), Q.String(objective.text)
            if id and active[id] == true and text and text:find(name, 1, true) then
                if not seen[id] then quests[#quests + 1], seen[id] = id, true end
                if not seenText[text] then texts[#texts + 1], seenText[text] = text, true end
            end
        end
    end
    table.sort(quests)
    for index = #quests, 51, -1 do quests[index] = nil end
    return quests, texts
end
local function ReportLink(itemID, verdict, active, objectiveTexts)
    itemID = ReportNumber(itemID)
    if not itemID then return nil end
    local name = Q.ItemName(itemID, true) or ""
    local build
    if not Q.IsSecret(GetBuildInfo) and type(GetBuildInfo) == "function" then
        local ok, _, number = pcall(GetBuildInfo)
        if ok then build = ReportNumber(number) or ReportNumber(tonumber(Q.String(number))) end
    end
    local query = (verdict and "v=2&item=" or "v=1&item=") .. itemID
        .. "&name=" .. Encode(Truncate(name, 120)) .. "&build=" .. (build or 0)
    if verdict then
        local links, seen = {}, {}
        for _, value in ipairs(Q.ItemIndexQuests(itemID)) do
            local id = ReportNumber(value)
            if id and not seen[id] then links[#links + 1], seen[id] = id, true end
        end
        table.sort(links)
        for index = #links, 51, -1 do links[index] = nil end
        query = query .. "&verdict=" .. verdict .. "&links=" .. table.concat(links, ",")
    end
    local quests, texts = Q.ReportQuests(name, active, objectiveTexts)
    if #quests > 0 then
        query = query .. "&quests=" .. table.concat(quests, ",") .. "&text=" .. Encode(Truncate(table.concat(texts, "\n"), 500))
    end
    return REPORT_BASE .. "?" .. query .. "&c=" .. Q.ReportCRC32(query), quests, name
end
function Q.ReportLink(itemID, active, objectiveTexts)
    return ReportLink(itemID, nil, active, objectiveTexts)
end
function Q.VerdictReportLink(itemID, result, active, objectiveTexts)
    local verdict = Q.VerdictReportKind(itemID, result)
    if verdict then return ReportLink(itemID, verdict, active, objectiveTexts) end
end
function Q.ReportShiftDown()
    local value = Q.Call(IsShiftKeyDown)
    return value == true or value == 1
end
function Q.VerdictReportModifiersDown()
    if not Q.ReportShiftDown() then return false end
    local control = Q.Call(IsControlKeyDown)
    return control == true or control == 1
end
function Q.OpenItemReport(itemID, result)
    if Q.InCombat() then return end
    local link, quests, name
    if result then link, quests, name = Q.VerdictReportLink(itemID, result)
    else link, quests, name = Q.ReportLink(itemID) end
    if not link then return end
    local labels = {}
    for _, id in ipairs(quests) do
        local title = Q.String(Q.Call(Q.QuestInfo, id))
        labels[#labels + 1] = title and title ~= "" and title or tostring(id)
    end
    local window = Q.reportWindow
    if not window then
        window = CreateFrame("Frame", "QJSItemReportWindow", UIParent, "BackdropTemplate")
        Q.reportWindow = window
        window:SetSize(440, 215)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        window:EnableMouse(true)
        window:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16, edgeSize=16, insets={left=4,right=4,top=4,bottom=4}})
        local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        window.title = title
        title:SetPoint("TOPLEFT", 16, -16); title:SetWidth(408)
        local edit = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
        window.edit = edit
        edit:SetSize(400, 28); edit:SetPoint("TOPLEFT", 20, -54)
        edit:SetAutoFocus(false); edit:SetMaxLetters(0)
        edit:SetScript("OnEscapePressed", function() window:Hide() end)
        edit:SetScript("OnKeyDown", function(_, key)
            if key ~= "C" or Q.Call(IsControlKeyDown) ~= true then return end
            local generation = window.generation
            -- Keep focus/selection intact until the EditBox's native copy finishes.
            Q.NextFrame(window, function()
                if window.generation == generation then window:Hide() end
            end)
        end)
        local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        window.status = status
        status:SetPoint("TOPLEFT", 16, -94); status:SetWidth(408); status:SetJustifyH("LEFT")
        local steps = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        window.steps = steps
        steps:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -12); steps:SetWidth(408); steps:SetJustifyH("LEFT")
        local close = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
        close:SetSize(100, 24); close:SetPoint("BOTTOM", 0, 12); close:SetText(Q.L.reportClose)
        close:SetScript("OnClick", function() window:Hide() end)
        window:SetScript("OnHide", function() edit:ClearFocus() end)
        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, "QJSItemReportWindow")
    end
    window.generation = (window.generation or 0) + 1
    window.title:SetText(result and Q.L.verdictReportText or Q.L.itemReportText)
    window.steps:SetText(result and Q.L.verdictReportSteps or Q.L.itemReportSteps)
    local evidence = (not name or name == "") and Q.L.itemReportNamePending
        or (#quests > 0 and Q.L.itemReportQuestFound:format(table.concat(labels, ", ")))
        or (result and Q.L.verdictReportNoQuest or Q.L.itemReportQuestMissing)
    window.status:SetText(result and (Q.L.verdictReportValue:format(Q.Verdict(result, false)) .. "\n" .. evidence) or evidence)
    -- Wrapped hints and up to 50 quest IDs must leave room for steps and Close.
    window:SetHeight(94 + window.status:GetStringHeight() + 12 + window.steps:GetStringHeight() + 60)
    window.edit:SetText(link)
    window:Show(); window.edit:SetFocus(); window.edit:HighlightText()
end
