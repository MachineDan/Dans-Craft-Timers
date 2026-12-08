-- Dan's Craft Timers: options page (Esc > Options > AddOns > Dan's Craft Timers) and slash commands
local _, ns = ...

local ROW_HEIGHT = 26
local panel, content
local checks = {}
local rows = {}

local SETTINGS = {
    { key = "chat", label = "Tell me in chat",
      desc = "Print a line in chat when a cooldown is ready: at login, and while you play when one comes off." },
    { key = "icon", label = "Minimap icon",
      desc = "Show an icon on the edge of the minimap. It lights up when a cooldown is ready; hover it for every character's timers.",
      set = function(on) ns.db.icon = on; ns.Refresh() end },
}

local function PlayClickSound(on)
    if PlaySound and SOUNDKIT then
        PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
    end
end

-- "Transmute: ready, Mooncloth: 2d 5h"
local function Summary(entry)
    local parts, now = {}, time()
    for _, c in ipairs(entry.cooldowns) do
        local left = (c.entry.readyAt or 0) - now
        parts[#parts + 1] = c.cd.label .. ": " .. (left <= 0 and "|cff40ff40ready|r" or ns.TimeLeft(left))
    end
    if #parts == 0 then return "|cff888888no crafting cooldowns|r" end
    return table.concat(parts, ", ")
end

local function GetRow(i)
    local row = rows[i]
    if row then return row end

    row = CreateFrame("Frame", nil, content)
    row:SetHeight(ROW_HEIGHT)

    local highlight = row:CreateTexture(nil, "BACKGROUND")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.06)
    highlight:Hide()
    row:EnableMouse(true)
    row:SetScript("OnEnter", function() highlight:Show() end)
    row:SetScript("OnLeave", function() highlight:Hide() end)

    row.check = CreateFrame("CheckButton", "DansCraftTimersRow" .. i, row, "UICheckButtonTemplate")
    row.check:SetSize(24, 24)
    row.check:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.check:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        row.char.shown = on
        PlayClickSound(on)
        ns.Refresh()
    end)
    row.check:HookScript("OnEnter", function() highlight:Show() end)
    row.check:HookScript("OnLeave", function() highlight:Hide() end)

    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.name:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
    row.name:SetJustifyH("LEFT")

    row.summary = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.summary:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.summary:SetPoint("LEFT", row.name, "RIGHT", 12, 0)
    row.summary:SetJustifyH("RIGHT")
    row.summary:SetWordWrap(false)

    rows[i] = row
    return row
end

local function RefreshList()
    if not content then return end
    for _, row in ipairs(rows) do row:Hide() end
    local y, width = 0, content:GetWidth()
    for i, e in ipairs(ns.Entries(true)) do
        local row = GetRow(i)
        row.char = e.char
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        row:SetWidth(width)
        row.check:SetChecked(e.char.shown ~= false)
        row.name:SetText(ns.DisplayName(e))
        row.summary:SetText(Summary(e))
        row:Show()
        y = y - ROW_HEIGHT
    end
    content:SetHeight(math.max(-y, 1))
end

local function Refresh()
    ns.ReadCooldowns()
    for key, check in pairs(checks) do check:SetChecked(ns.db[key] == true) end
    RefreshList()
end

local function AddCheck(setting, y)
    local check = CreateFrame("CheckButton", "DansCraftTimersOpt_" .. setting.key, panel, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
    local label = check.Text or _G[check:GetName() .. "Text"]
    label:SetFontObject("GameFontNormal")
    label:SetText(setting.label)

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 28, -2)
    desc:SetPoint("RIGHT", panel, "RIGHT", -20, 0)
    desc:SetJustifyH("LEFT")
    desc:SetTextColor(0.72, 0.72, 0.72)
    desc:SetText(setting.desc)

    check:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        if setting.set then setting.set(on) else ns.db[setting.key] = on end
        PlayClickSound(on)
    end)
    checks[setting.key] = check
end

local function Reset()
    ns.ResetSettings()
    ns.PositionButton()
    ns.Refresh()
    if panel and panel:IsShown() then Refresh() end
    ns.Print("Settings reset; every character is shown again.")
end

ns.OnLogin(function()
    panel = CreateFrame("Frame", "DansCraftTimersOptionsPanel", UIParent)
    panel.name = ns.TITLE

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(ns.TITLE)

    local intro = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    intro:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText("Reminds you when a transmute or Mooncloth is ready again on any of your characters.")

    local y = -70
    for _, setting in ipairs(SETTINGS) do
        AddCheck(setting, y)
        y = y - 56
    end

    local listTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    listTitle:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y - 8)
    listTitle:SetText("Characters")

    local listDesc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    listDesc:SetPoint("TOPLEFT", listTitle, "BOTTOMLEFT", 0, -6)
    listDesc:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    listDesc:SetJustifyH("LEFT")
    listDesc:SetTextColor(0.72, 0.72, 0.72)
    listDesc:SetText("Ticked characters get reminders and show in the minimap tooltip. A character's timers are updated whenever you play it, so log in on each crafter once to add it.")

    local inset = CreateFrame("Frame", nil, panel, "InsetFrameTemplate")
    inset:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y - 58)
    inset:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 48)

    local scroll = CreateFrame("ScrollFrame", "DansCraftTimersScroll", inset, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -26, 4)

    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, width)
        content:SetWidth(width)
        RefreshList()
    end)

    local defaults = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    defaults:SetSize(120, 24)
    defaults:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 16, 14)
    defaults:SetText("Defaults")
    defaults:SetScript("OnClick", Reset)

    panel:SetScript("OnShow", Refresh)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        panel.category = Settings.RegisterCanvasLayoutCategory(panel, ns.TITLE)
        Settings.RegisterAddOnCategory(panel.category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end)

-- The game doesn't let addons open the Options window in combat, so say so instead.
function ns.OpenOptions()
    if InCombatLockdown() then
        ns.Print("Can't open the options during combat. Try again when combat ends.")
    elseif panel and panel.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(panel.category:GetID())
    elseif panel and InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

-- Lists every character's timers in chat.
local function PrintAll(frame)
    local list, now = ns.Entries(), time()
    if #list == 0 then
        ns.Print("None of your characters has a crafting cooldown yet. Log in on a character that knows a transmute or Mooncloth.", frame)
        return
    end
    for _, e in ipairs(list) do
        local parts = {}
        for _, c in ipairs(e.cooldowns) do
            local left = (c.entry.readyAt or 0) - now
            parts[#parts + 1] = c.cd.label .. " " .. (left <= 0 and "|cff40ff40ready|r" or ns.TimeLeft(left))
        end
        ns.Print(ns.DisplayName(e) .. ": " .. table.concat(parts, ", "), frame)
    end
end

SLASH_DANSCRAFTTIMERS1 = "/dct"
SLASH_DANSCRAFTTIMERS2 = "/crafttimers"
SlashCmdList.DANSCRAFTTIMERS = function(msg)
    local cmd = strtrim((msg or ""):lower())
    local frame = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
    if cmd == "" or cmd == "show" then
        ns.ToggleWindow()
    elseif cmd == "list" then
        ns.ReadCooldowns()
        PrintAll(frame)
    elseif cmd == "options" or cmd == "config" then
        ns.OpenOptions()
    elseif cmd == "reset" then
        Reset()
    elseif cmd == "debug" then
        local _, n = ns.DebugSnapshot()
        ns.Print("Saved what the game reports for " .. n .. " crafting spells. It's written to disk on /reload or logout.", frame)
    else
        ns.Print("Commands: |cffffd100/dct|r timers window, |cffffd100/dct list|r timers in chat, |cffffd100/dct options|r, |cffffd100/dct reset|r", frame)
    end
end

-- The AddOns compartment menu next to the minimap (## AddonCompartmentFunc in the TOC).
function DansCraftTimers_OnCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then ns.OpenOptions() else ns.ToggleWindow() end
end
function DansCraftTimers_OnCompartmentEnter(_, button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    ns.FillTooltip(GameTooltip)
    GameTooltip:Show()
end
function DansCraftTimers_OnCompartmentLeave()
    GameTooltip:Hide()
end

-- Exposed for the offline tests.
ns.RefreshOptions = Refresh
ns.optionRows = rows
ns.optionChecks = checks
ns.PrintAll = PrintAll
