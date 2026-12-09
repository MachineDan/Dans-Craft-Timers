-- Dan's Craft Timers: the icon on the minimap's edge and its tooltip
local _, ns = ...

local button

local function PositionButton()
    if not button then return end
    local angle = math.rad(ns.db.iconAngle or 200)
    local radius = (Minimap:GetWidth() / 2) + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function DragUpdate()
    local mx, my = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    x, y = x / scale, y / scale
    ns.db.iconAngle = math.floor(math.deg(math.atan2(y - my, x - mx)) % 360 + 0.5)
    PositionButton()
end

-- Tooltip: one block per character, each cooldown with "Ready" or the time left.
function ns.FillTooltip(tooltip)
    tooltip:AddLine("Crafting Cooldowns")
    local list, now = ns.Entries(), time()
    if #list == 0 then
        tooltip:AddLine("None of your characters has a crafting cooldown yet. Log in on a character that knows a transmute or Mooncloth.", 0.72, 0.72, 0.72, true)
    end
    for _, e in ipairs(list) do
        tooltip:AddLine(" ")
        tooltip:AddLine(ns.DisplayName(e))
        for _, c in ipairs(e.cooldowns) do
            local left = (c.entry.readyAt or 0) - now
            if left <= 0 then
                tooltip:AddDoubleLine("  " .. c.cd.label, "Ready", 1, 1, 1, 0.25, 1, 0.25)
            else
                tooltip:AddDoubleLine("  " .. c.cd.label, ns.TimeLeft(left), 1, 1, 1, 1, 1, 1)
            end
        end
    end
    tooltip:AddLine(" ")
    tooltip:AddLine("Click: timers window. Right-click: options. Drag to move.", 0.5, 0.5, 0.5)
end

-- Dimmed when nothing is ready; in color with a count when something is.
function ns.Refresh()
    if ns.UpdateWindow then ns.UpdateWindow() end
    if not button then return end
    button:SetShown(ns.db.icon)
    local ready = ns.ReadyCount()
    button.icon:SetDesaturated(ready == 0)
    button.icon:SetAlpha(ready == 0 and 0.6 or 1)
    button.count:SetText(ready > 0 and tostring(ready) or "")
    if button.glow then button.glow:SetShown(ready > 0) end
    if GameTooltip:GetOwner() == button and GameTooltip:IsShown() then
        GameTooltip:ClearLines()
        ns.FillTooltip(GameTooltip)
        GameTooltip:Show()
    end
end

ns.OnLogin(function()
    -- Named "...MinimapButton" so MinimapButtonButton (and similar addons) collect it into their
    -- container like the other addons' minimap buttons.
    button = CreateFrame("Button", "DansCraftTimersMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexture("Interface\\Icons\\Trade_Alchemy")
    button.icon:SetSize(17, 17)
    button.icon:SetPoint("TOPLEFT", 7, -6)
    button.icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button.glow = button:CreateTexture(nil, "OVERLAY", nil, 1)
    button.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    button.glow:SetBlendMode("ADD")
    button.glow:SetVertexColor(0.3, 1, 0.3)
    button.glow:SetSize(46, 46)
    button.glow:SetPoint("CENTER", button.icon, "CENTER")
    button.glow:Hide()

    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.count:SetPoint("BOTTOMRIGHT", button.icon, "BOTTOMRIGHT", 4, -3)

    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        ns.FillTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(_, mouseButton)
        GameTooltip:Hide()
        if mouseButton == "RightButton" then ns.OpenOptions() else ns.ToggleWindow() end
    end)
    button:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", DragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)

    PositionButton()
    ns.Refresh()
end)

ns.PositionButton = PositionButton
