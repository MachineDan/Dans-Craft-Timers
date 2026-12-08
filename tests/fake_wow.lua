-- Fake WoW API shared by the offline tests. Returns helpers; sets globals.
local T = {}
local failures, checks = 0, 0
function T.Expect(cond, msg)
    checks = checks + 1
    if not cond then
        failures = failures + 1
        io.write("FAIL " .. msg .. "\n")
    end
end
function T.Done()
    io.write(string.format("%d checks, %d failures\n", checks, failures))
    os.exit(failures == 0 and 0 or 1)
end

-- Fake frames ----------------------------------------------------------------------------------
local frames = {}
local FrameMethods = {}
function FrameMethods:SetScript(name, fn) self.scripts[name] = fn end
function FrameMethods:GetScript(name) return self.scripts[name] end
function FrameMethods:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = function(...) if old then old(...) end fn(...) end
end
-- Events that exist on the Forever client (Blizzard_APIDocumentationGenerated); others throw like the game.
local KNOWN_EVENTS = { PLAYER_LOGIN = true, SPELL_UPDATE_COOLDOWN = true, TRADE_SKILL_LIST_UPDATE = true,
    LEARNED_SPELL_IN_SKILL_LINE = true, SKILL_LINES_CHANGED = true, UNIT_SPELLCAST_SUCCEEDED = true }
function FrameMethods:RegisterEvent(e)
    if not KNOWN_EVENTS[e] then error("Attempt to register unknown event \"" .. e .. "\"") end
    self.events[e] = true
end
function FrameMethods:Show()
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function FrameMethods:Hide() self.shown = false end
function FrameMethods:SetShown(on) if on then self:Show() else self:Hide() end end
function FrameMethods:IsShown() return self.shown end
function FrameMethods:SetText(t) self.text = t end
function FrameMethods:SetHeight(h) self.height = h end
function FrameMethods:GetText() return self.text end
function FrameMethods:SetChecked(on) self.checked = on and true or false end
function FrameMethods:GetChecked() return self.checked end
function FrameMethods:SetDesaturated(on) self.desaturated = on end
function FrameMethods:GetName() return self.name end
function FrameMethods:GetWidth() return self.width or 140 end
function FrameMethods:SetWidth(w) self.width = w end
function FrameMethods:GetFrameLevel() return 2 end
function FrameMethods:SetPoint(...) self.point = { ... } end
function FrameMethods:CreateFontString() return NewFrame() end
function FrameMethods:CreateTexture() return NewFrame() end
local function NoOp() end
local FrameMeta = { __index = function(_, k)
    if FrameMethods[k] then return FrameMethods[k] end
    if k ~= "Text" and k:match("^%u") then return NoOp end
end }
function NewFrame(name)
    local f = setmetatable({ scripts = {}, events = {}, shown = true, name = name }, FrameMeta)
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
CreateFrame = function(kind, name, _, template)
    if kind == "CheckButton" and name then NewFrame(name .. "Text") end
    local f = NewFrame(name)
    if template == "ButtonFrameTemplate" then f.Inset = NewFrame() end
    return f
end
UISpecialFrames = {}
tinsert = table.insert
local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Clocks: epoch seconds (time) and the session clock (GetTime) move together.
local clock = { epoch = 1790000000, session = 5000 }
time = function() return clock.epoch end
GetTime = function() return clock.session end
function T.Advance(seconds)
    clock.epoch = clock.epoch + seconds
    clock.session = clock.session + seconds
end
T.clock = clock

-- Fake game state -------------------------------------------------------------------------------
local player = { first = "Boompala", surname = "Dan", realm = "Camelot", class = "PALADIN", level = 30 }
UnitName = function() return player.first, player.surname end
GetRealmName = function() return player.realm end
UnitClass = function() return "Paladin", player.class end
UnitLevel = function() return player.level end

-- Spells the player knows, cooldowns the client reports (spellID -> { start, duration }),
-- and the profession window (nil = closed; else spellID -> seconds left or false).
T.known, T.spellCD, T.recipes = {}, {}, nil
T.cooldownsSecret = false
C_SpellBook = { IsSpellKnown = function(id) return T.known[id] == true end }
C_Spell = { GetSpellCooldown = function(id)
    local cd = T.spellCD[id]
    if T.cooldownsSecret then
        return { startTime = "SECRET", duration = "SECRET", isActive = true, isEnabled = true }
    end
    if not cd then return { startTime = 0, duration = 0, isActive = false, isEnabled = true, modRate = 1 } end
    return { startTime = cd[1], duration = cd[2], isActive = true, isEnabled = true, modRate = 1 }
end }
issecretvalue = function(v) return v == "SECRET" end
C_TradeSkillUI = {
    GetRecipeInfo = function(id)
        if not T.recipes or T.recipes[id] == nil then return nil end
        return { recipeID = id, learned = true }
    end,
    GetRecipeCooldown = function(id)
        local left = T.recipes and T.recipes[id]
        if left then return left, true, 0, 0 end
        return nil, false, 0, 0
    end,
}

-- Cooldown the client reports for `spellID`, ending `seconds` from now.
function T.SetCooldown(spellID, seconds, duration)
    duration = duration or seconds
    T.spellCD[spellID] = { clock.session - (duration - seconds), duration }
end

T.printed = {}
print = function(msg) T.printed[#T.printed + 1] = msg end
-- The tab being viewed (a whisper tab, say) is not the main one print() writes to.
T.selected = {}
SELECTED_CHAT_FRAME = { AddMessage = function(_, msg) T.selected[#T.selected + 1] = msg end }
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
geterrorhandler = function() return function(e) error(e) end end
InCombatLockdown = function() return false end
RAID_CLASS_COLORS = {
    PALADIN = { WrapTextInColorCode = function(_, t) return "|cfff48cba" .. t .. "|r" end },
    PRIEST = { WrapTextInColorCode = function(_, t) return "|cffffffff" .. t .. "|r" end },
}
SlashCmdList = {}
Minimap = NewFrame("Minimap")
UIParent = NewFrame("UIParent")
GetCursorPosition = function() return 0, 0 end

GameTooltip = NewFrame("GameTooltip")
GameTooltip.lines = {}
function GameTooltip:SetOwner(o) self.owner = o; self.lines = {}; self.shown = false end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:ClearLines() self.lines = {} end
function GameTooltip:AddLine(t) self.lines[#self.lines + 1] = { left = t } end
function GameTooltip:AddDoubleLine(l, r) self.lines[#self.lines + 1] = { left = l, right = r } end

-- C_Timer: After callbacks run with T.RunTimers(); tickers with T.Tick().
local timers, tickers = {}, {}
C_Timer = {
    After = function(_, fn) timers[#timers + 1] = fn end,
    NewTicker = function(_, fn) tickers[#tickers + 1] = fn end,
}
function T.RunTimers()
    local n = 0
    while #timers > 0 and n < 100 do
        table.remove(timers, 1)()
        n = n + 1
    end
    return n
end
function T.Tick() for _, fn in ipairs(tickers) do fn() end end

T.player, T.Fire, T.NewFrame = player, Fire, NewFrame
function T.AllFrames() return frames end

-- Loading again acts like a fresh session: the old copy's frames stop listening.
function T.LoadAddon()
    for _, frame in ipairs(frames) do frame.events = {} end
    timers, tickers = {}, {}
    local ns = {}
    for _, file in ipairs({ "Core.lua", "Button.lua", "Window.lua", "Options.lua" }) do
        assert(loadfile(file))("DansCraftTimers", ns)
    end
    return ns
end

return T
