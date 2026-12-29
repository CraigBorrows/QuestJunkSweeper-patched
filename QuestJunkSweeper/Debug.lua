local addonName, Q = ...
local function number(value, decimals)
    return type(value) == 'number' and string.format('%.' .. (decimals or 1) .. 'f', value) or '?'
end
function Q.DebugReport(section)
    local lines = {}
    -- Snapshot the diagnostic discovery before counters/memory are sampled.
    local bagReport
    if section == 'all' then
        bagReport = Q.BagDebug and Q.BagDebug() or Q.BagReport and Q.BagReport() or Q.L.inspectNone
    end
    if section == 'all' or section == 'cpu' then
        local stats = Q.stats or {}
        lines[#lines+1] = 'CPU'
        lines[#lines+1] = 'refreshes=' .. (stats.refreshes or 0) .. '; visuals=' .. (stats.visuals or 0)
            .. '; discoveries=' .. (stats.discoveries or 0) .. '; visits=' .. (stats.visited or 0)
            .. '; refresh-ms=' .. number(stats.refreshMS, 3)
        lines[#lines+1] = 'Cumulative visits (includes early-outs): paint=' .. (stats.paintVisits or 0)
            .. '; discovery=' .. (stats.discoveryVisits or 0) .. '; discovery frames=' .. (stats.discoveryFrames or 0)
        lines[#lines+1] = 'visits count button attempts across repaint passes; refreshes count content scans; visuals count paint passes'
        local cvar = Q.Table(C_CVar)
        local profile = Q.Call(cvar and cvar.GetCVar or GetCVar, 'scriptProfile')
        if profile == '1' or profile == 1 or profile == true then
            Q.Call(UpdateAddOnCPUUsage)
            lines[#lines+1] = 'QuestJunkSweeper attributed CPU-ms=' .. number(Q.Call(GetAddOnCPUUsage, addonName), 3)
        else lines[#lines+1] = 'CPU profiling off' end
    end
    if section == 'all' or section == 'mem' then
        lines[#lines+1] = 'Memory (KiB; snapshot only, no forced GC; includes uncollected garbage)'
        local before = Q.Call(collectgarbage, 'count')
        local api = Q.Table(C_AddOns)
        Q.Call(api and api.UpdateAddOnMemoryUsage or UpdateAddOnMemoryUsage)
        local usage = api and api.GetAddOnMemoryUsage or GetAddOnMemoryUsage
        lines[#lines+1] = 'QuestJunkSweeper attributed KiB=' .. number(Q.Call(usage, addonName))
        lines[#lines+1] = 'Lua heap before KiB=' .. number(before)
            .. '; after KiB=' .. number(Q.Call(collectgarbage, 'count'))
    end
    if section == 'all' then
        lines[#lines+1] = Q.QuestieIndexDebug and Q.QuestieIndexDebug() or 'Item index: unavailable'
        lines[#lines+1] = bagReport
    end
    return table.concat(lines, '\n')
end
local window
function Q.NextFrame(frame, callback)
    if C_Timer and type(C_Timer.After)=='function' then C_Timer.After(0,callback)
    else
        frame.deferred=frame.deferred or {}
        table.insert(frame.deferred,callback)
        frame:SetScript('OnUpdate',function(self)
            local callbacks=self.deferred
            self.deferred=nil
            self:SetScript('OnUpdate',nil)
            for _,fn in ipairs(callbacks) do fn() end
        end)
    end
end
local function createWindow()
    local frame = CreateFrame('Frame', 'QJSDebugWindow', UIParent, 'BackdropTemplate')
    frame:SetSize(math.max(320, math.min(720, (Q.Call(GetScreenWidth) or 1024)-40)),
        math.max(260, math.min(520, (Q.Call(GetScreenHeight) or 768)-80)))
    frame:SetPoint('CENTER')
    frame:SetFrameStrata('DIALOG')
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart', frame.StartMoving)
    frame:SetScript('OnDragStop', frame.StopMovingOrSizing)
    frame:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',
        edgeFile='Interface\\DialogFrame\\UI-DialogBox-Border',tile=true,tileSize=32,edgeSize=24,
        insets={left=8,right=8,top=8,bottom=8}})
    local title=frame:CreateFontString(nil,'OVERLAY','GameFontNormal')
    title:SetPoint('TOPLEFT',20,-18)
    title:SetText('QJS diagnostics')
    title:SetWordWrap(false)
    title:SetPoint('RIGHT',frame,'RIGHT',-20,0)
    local hint=frame:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    hint:SetPoint('TOPLEFT',20,-40)
    hint:SetWidth(frame:GetWidth()-40)
    hint:SetText('Ctrl+C: copy selection and close\nESC / Close: dismiss')
    local close=CreateFrame('Button',nil,frame,'UIPanelButtonTemplate')
    close:SetSize(100,24); close:SetPoint('BOTTOMRIGHT',-18,14)
    close:SetText(Q.L.reportClose or 'Close')
    close:SetScript('OnClick',function() frame:Hide() end)
    local scroll=CreateFrame('ScrollFrame',nil,frame,'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',20,-76); scroll:SetPoint('BOTTOMRIGHT',-40,48)
    local edit=CreateFrame('EditBox',nil,scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetMaxLetters(0)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(frame:GetWidth()-70); edit:SetHeight(1)
    edit:SetTextInsets(4,4,4,4)
    scroll:SetScrollChild(edit)
    edit:SetScript('OnTextChanged',function(self)
        if self.restoring then return end
        if not self.snapshot or self:GetText()==self.snapshot then scroll:UpdateScrollChildRect(); return end
        self.restoring=true
        self:SetText(self.snapshot)
        self.restoring=false
        scroll:UpdateScrollChildRect()
        self:HighlightText()
    end)
    edit:SetScript('OnCursorChanged',function(_,_,y,_,height)
        -- EditBox cursor Y runs downwards from zero; ScrollFrame offset is positive.
        scroll:UpdateScrollChildRect()
        local offset=scroll:GetVerticalScroll()
        local top=-y
        local bottom=top+height
        local target=offset
        if top<offset then target=top
        elseif bottom>offset+scroll:GetHeight() then target=bottom-scroll:GetHeight() end
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),target)))
    end)
    edit:SetScript('OnEscapePressed',function() frame:Hide() end)
    edit:SetScript('OnKeyDown',function(_,key)
        if key~='C' or Q.Call(IsControlKeyDown)~=true then return end
        local generation=frame.generation
        -- Let EditBox's native Ctrl+C finish before hiding/clearing focus.
        local function finish()
            if frame.generation==generation then frame:Hide() end
        end
        Q.NextFrame(frame,finish)
    end)
    frame:SetScript('OnHide',function() edit:ClearFocus() end)
    UISpecialFrames=UISpecialFrames or {}
    table.insert(UISpecialFrames,'QJSDebugWindow')
    frame.edit,frame.scroll,frame.close,frame.title,frame.hint=edit,scroll,close,title,hint
    return frame
end
function Q.OpenDebug(section)
    if Q.InCombat() then return end
    local report=Q.DebugReport(section or 'all')
    window=window or createWindow()
    window.generation=(window.generation or 0)+1
    window.edit.snapshot=report
    window.edit:SetText(report)
    window.scroll:UpdateScrollChildRect()
    window:Show()
    window.scroll:SetVerticalScroll(0)
    window.edit:SetCursorPosition(0)
    window.edit:SetFocus()
    window.edit:HighlightText()
    local opened=window
    local generation=opened.generation
    Q.NextFrame(opened,function()
        if opened.generation~=generation or not opened:IsShown() then return end
        opened.scroll:UpdateScrollChildRect()
        opened.scroll:SetVerticalScroll(0)
    end)
    Q.Print('Diagnostics opened.')
    return window
end
