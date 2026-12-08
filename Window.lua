-- Dan's Craft Timers: the timers window (minimap icon click or /dct)
local _, ns = ...

local WIDTH, ROW_HEIGHT, HEADER_HEIGHT = 340, 22, 24
local window, empty
local lines = {}

-- When a cooldown ends, as the clock would say it: "Thu 14:05"
local function ReadyAtText(readyAt)
    if (readyAt or 0) <= time() then return "Ready now" end
    return "Ready " .. date("%a %H:%M", readyAt)
end

-- Lines are reused: kind "header" (a character) or "cooldown".
local function GetLine(i)
    local line = lines[i]
    if line then return line end
    line = CreateFrame("Frame", nil, window.Inset)
    line:SetHeight(ROW_HEIGHT)
    line:EnableMouse(true)

    local highlight = line:CreateTexture(nil, "BACKGROUND")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.06)
    highlight:Hide()
    line.highlight = highlight

    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(16, 16)
    line.icon:SetPoint("LEFT", 18, 0)
    line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    line.label = line:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    line.label:SetJustifyH("LEFT")
    line.label:SetWordWrap(false)

    line.time = line:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    line.time:SetPoint("RIGHT", -10, 0)
    line.time:SetJustifyH("RIGHT")
    line.label:SetPoint("RIGHT", line.time, "LEFT", -8, 0)

    line:SetScript("OnEnter", function(self)
        if not self.entry then return end
        highlight:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.cd.label)
        GameTooltip:AddLine(ReadyAtText(self.entry.readyAt), 1, 1, 1)
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function()
        highlight:Hide()
        GameTooltip:Hide()
    end)

    lines[i] = line
    return line
end

local function Update()
    if not (window and window:IsShown()) then return end
    for _, line in ipairs(lines) do line:Hide() end

    local list, now, n, y = ns.Entries(), time(), 0, -6
    for _, e in ipairs(list) do
        n = n + 1
        local header = GetLine(n)
        header.entry, header.cd = nil, nil
        header:SetHeight(HEADER_HEIGHT)
        header:SetPoint("TOPLEFT", window.Inset, "TOPLEFT", 4, y)
        header:SetPoint("RIGHT", window.Inset, "RIGHT", -4, 0)
        header.icon:Hide()
        header.label:SetFontObject("GameFontNormal")
        header.label:SetPoint("LEFT", 6, 0)
        header.label:SetText(ns.DisplayName(e))
        header.time:SetText("")
        header:Show()
        y = y - HEADER_HEIGHT

        for _, c in ipairs(e.cooldowns) do
            n = n + 1
            local line = GetLine(n)
            line.entry, line.cd = c.entry, c.cd
            line:SetHeight(ROW_HEIGHT)
            line:SetPoint("TOPLEFT", window.Inset, "TOPLEFT", 4, y)
            line:SetPoint("RIGHT", window.Inset, "RIGHT", -4, 0)
            line.icon:SetTexture(c.cd.icon)
            line.icon:Show()
            line.label:SetFontObject("GameFontHighlight")
            line.label:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
            line.label:SetText(c.cd.label)
            local left = (c.entry.readyAt or 0) - now
            if left <= 0 then
                line.time:SetText("|cff40ff40Ready|r")
            else
                line.time:SetText(ns.TimeLeft(left))
            end
            line:Show()
            y = y - ROW_HEIGHT
        end
        y = y - 6
    end

    empty:SetShown(#list == 0)
    local contentHeight = #list == 0 and 60 or (-y + 4)
    window:SetHeight(math.min(contentHeight, 600) + 92)
end

local function CreateWindow()
    window = CreateFrame("Frame", "DansCraftTimersFrame", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(window) end
    window:SetSize(WIDTH, 200)
    window:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -230, -200)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetClampedToScreen(true)
    if window.SetTitle then
        window:SetTitle("Crafting Cooldowns")
    elseif window.TitleText then
        window.TitleText:SetText("Crafting Cooldowns")
    end
    tinsert(UISpecialFrames, "DansCraftTimersFrame") -- Esc closes it

    window.Inset:ClearAllPoints()
    window.Inset:SetPoint("TOPLEFT", 4, -60)
    window.Inset:SetPoint("BOTTOMRIGHT", -6, 26)

    local intro = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", 14, -32)
    intro:SetPoint("RIGHT", -14, 0)
    intro:SetJustifyH("LEFT")
    intro:SetTextColor(0.72, 0.72, 0.72)
    intro:SetText("Updated whenever you play a character.")

    empty = window.Inset:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    empty:SetPoint("TOPLEFT", 12, -12)
    empty:SetPoint("RIGHT", -12, 0)
    empty:SetJustifyH("LEFT")
    empty:SetTextColor(0.72, 0.72, 0.72)
    empty:SetText("None of your characters has a crafting cooldown yet. Log in on a character that knows a transmute or Mooncloth.")

    local options = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    options:SetSize(90, 22)
    options:SetPoint("BOTTOMRIGHT", -8, 3)
    options:SetText("Options")
    options:SetScript("OnClick", function()
        window:Hide()
        ns.OpenOptions()
    end)

    -- The times count down while it's open.
    local elapsed = 0
    window:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 1 then
            elapsed = 0
            Update()
        end
    end)
    window:SetScript("OnShow", function()
        ns.ReadCooldowns()
        Update()
    end)
    window:Hide()
end

function ns.ToggleWindow()
    if not window then CreateWindow() end
    window:SetShown(not window:IsShown())
end

ns.UpdateWindow = Update
