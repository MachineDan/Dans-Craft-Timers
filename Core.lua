-- Dan's Craft Timers: core
-- Remembers when each character's crafting cooldowns (transmutes, Mooncloth...)
-- are ready again, and says so in chat.
--
-- An addon can only read the cooldowns of the character you're playing, so each
-- character's "ready at" time is saved while you play it; the others are shown
-- from what was saved.
--
-- DansCraftTimersDB = {
--     chat = true, icon = true, iconAngle = 200,
--     version = 1,
--     realms = {
--         ["PvP"] = {                  -- see ns.RealmKey()
--             ["Boompala Dan"] = { class = "PALADIN", level = 30, shown = true,
--                                  cds = { transmute = { readyAt = 1790000000 } } },
--         },
--     },
--     debugSnapshot = { ... },         -- /dct debug
-- }
local _, ns = ...

ns.onLogin = {}
ns.TITLE = "Dan's Craft Timers"
ns.DEFAULTS = { chat = true, icon = true, iconAngle = 200 }

-- Crafts with a long cooldown on WoW Forever (client DB2: SpellCooldowns and
-- SpellCategories). Spells in one entry share a cooldown: every transmute
-- except Iron to Gold and Mithril to Truesilver is in the "Transmute" category,
-- and the one you cast decides how long it lasts. Durations (seconds) are only
-- used right after a craft, until the game reports the real cooldown.
ns.COOLDOWNS = {
    { key = "transmute", label = "Transmute", icon = "Interface\\Icons\\Trade_Alchemy", spells = {
        [17187] = 169200,   -- Transmute: Arcanite
        [1317279] = 169200, -- Transmute: Legionite
        [17559] = 82800,    -- Air to Fire
        [17560] = 82800,    -- Fire to Earth
        [17561] = 82800,    -- Earth to Water
        [17562] = 82800,    -- Water to Air
        [17563] = 82800,    -- Undeath to Water
        [17564] = 82800,    -- Water to Undeath
        [17565] = 82800,    -- Life to Earth
        [17566] = 82800,    -- Earth to Life
        [22430] = 7200,     -- Refined Scale of Onyxia
        [25146] = 600,      -- Transmute: Elemental Fire
    } },
    { key = "irongold", label = "Transmute: Iron to Gold", icon = "Interface\\Icons\\INV_Ingot_03",
      spells = { [11479] = 3600 } },
    { key = "truesilver", label = "Transmute: Mithril to Truesilver", icon = "Interface\\Icons\\INV_Ingot_08",
      spells = { [11480] = 3600 } },
    { key = "mooncloth", label = "Mooncloth", icon = "Interface\\Icons\\INV_Fabric_Moonrag_01",
      spells = { [18560] = 342000 } },
}

-- spellID -> cooldown entry
ns.BY_SPELL = {}
for _, cd in ipairs(ns.COOLDOWNS) do
    for spellID in pairs(cd.spells) do ns.BY_SPELL[spellID] = cd end
end
function ns.CooldownInfo(key)
    for _, cd in ipairs(ns.COOLDOWNS) do
        if cd.key == key then return cd end
    end
end

local function Now() return time() end

-- Reminders go to the main chat tab; replies to /dct go to the tab you're looking at.
function ns.Print(msg, frame)
    msg = "|cffffd100Dan's Craft Timers:|r " .. msg
    if frame and frame.AddMessage then frame:AddMessage(msg) else print(msg) end
end

local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v)
end

---------------------------------------------------------------------------
-- Characters (same keys as Dan's Riches)
---------------------------------------------------------------------------
function ns.PlayerFullName()
    local name, surname = UnitName("player")
    if name and surname and surname ~= "" then
        local consts = Constants and Constants.CharacterNameSeparatorConsts
        return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
    end
    return name
end

-- WoW Forever names are unique per region and ruleset, and GetRealmName() is
-- whichever server you landed on this session, so group by ruleset there.
local function RulesetName()
    local rules, R = C_GameRules, Enum and Enum.GameRule
    if not (rules and rules.IsGameRuleActive and R) then return nil end
    local function On(rule) return rule ~= nil and rules.IsGameRuleActive(rule) end
    local pvp, rp = On(R.PvPRuleset), On(R.RPRuleset)
    if pvp and rp then return "RPPvP" end
    if pvp then return "PvP" end
    if rp then return "RP" end
    if On(R.HardcoreRuleset) then return "HC" end
    return "PvE"
end

function ns.RealmKey()
    if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
        local ok, ruleset = pcall(RulesetName)
        if ok and ruleset then return ruleset end
    end
    return GetRealmName()
end

function ns.ClassColored(text, classFile)
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if color and color.WrapTextInColorCode then return color:WrapTextInColorCode(text) end
    if color and color.colorStr then return "|c" .. color.colorStr .. text .. "|r" end
    return text
end

function ns.LoadSettings()
    local db = type(DansCraftTimersDB) == "table" and DansCraftTimersDB or {}
    DansCraftTimersDB = db
    for key, value in pairs(ns.DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    if type(db.realms) ~= "table" then db.realms = {} end
    db.version = db.version or 1
    ns.db = db
end

function ns.ResetSettings()
    for key, value in pairs(ns.DEFAULTS) do ns.db[key] = value end
    for _, chars in pairs(ns.db.realms) do
        for _, char in pairs(chars) do char.shown = true end
    end
end

-- The logged-in character's saved entry (created on first use).
function ns.Me()
    if not ns.db then return nil end
    local realm, name = ns.RealmKey(), ns.PlayerFullName()
    if not realm or not name or name == "" or name == UNKNOWNOBJECT then return nil end
    local chars = ns.db.realms[realm]
    if not chars then
        chars = {}
        ns.db.realms[realm] = chars
    end
    local char = chars[name]
    if not char then
        char = { shown = true }
        chars[name] = char
    end
    if type(char.cds) ~= "table" then char.cds = {} end
    char.class = select(2, UnitClass("player")) or char.class
    char.level = UnitLevel("player") or char.level
    return char, name, realm
end

---------------------------------------------------------------------------
-- Reading the cooldowns of the character being played
---------------------------------------------------------------------------
local function Knows(spellID)
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
        if ok and known then return true end
    end
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, spellID)
        if ok and known then return true end
    end
    return false
end

-- Seconds left on a spell's cooldown: a number (0 = ready), or nil if the game
-- won't say (unknown spell, secret value in combat or an instance).
local function SpellRemaining(spellID)
    if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
    local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
    if not ok or type(info) ~= "table" then return nil end
    local start, duration = info.startTime, info.duration
    if IsSecret(start) or IsSecret(duration) then return nil end
    if not info.isActive or not start or not duration or duration <= 2 then return 0 end -- 2 s = global cooldown
    return math.max(0, start + duration - GetTime())
end

-- From the profession window's own data; only filled while it's open.
local function RecipeState(spellID)
    local ui = C_TradeSkillUI
    if not (ui and ui.GetRecipeInfo and ui.GetRecipeCooldown) then return nil end
    local ok, info = pcall(ui.GetRecipeInfo, spellID)
    if not ok or type(info) ~= "table" or not info.learned then return nil end
    local ok2, cooldown, _, charges, maxCharges = pcall(ui.GetRecipeCooldown, spellID)
    if not ok2 or IsSecret(cooldown) then return true, nil end
    if maxCharges and charges and maxCharges > 0 and charges > 0 then return true, 0 end
    return true, cooldown or 0
end

local function SetReady(entry, readyAt)
    if readyAt ~= entry.readyAt then
        entry.readyAt = readyAt
        if readyAt > Now() then ns.announced[entry] = nil end
    end
end

-- Updates the logged-in character's cooldowns. `fromCast` is the spellID just
-- crafted, if any.
function ns.ReadCooldowns()
    local char = ns.Me()
    if not char then return end
    local now = Now()
    for _, cd in ipairs(ns.COOLDOWNS) do
        local remaining, known, authoritative = nil, false, false
        for spellID in pairs(cd.spells) do
            local learned, recipeLeft = RecipeState(spellID)
            if learned then
                known = true
                if recipeLeft then
                    remaining, authoritative = math.max(remaining or 0, recipeLeft), true
                end
            end
            if Knows(spellID) then known = true end
            if known or char.cds[cd.key] then
                local left = SpellRemaining(spellID)
                if left and not authoritative then remaining = math.max(remaining or 0, left) end
            end
        end
        local entry = char.cds[cd.key]
        if known and not entry then
            entry = { readyAt = 0 }
            char.cds[cd.key] = entry
        end
        if entry and remaining then
            local readyAt = remaining > 0 and math.floor(now + remaining + 0.5) or 0
            -- A spell cooldown that reads 0 while we saved a later time is
            -- usually the game not having sent cooldowns yet (right after
            -- login); keep the saved time. The profession window is trusted.
            if authoritative or readyAt > 0 or (entry.readyAt or 0) <= now then
                SetReady(entry, readyAt)
            end
        end
    end
    if ns.Refresh then ns.Refresh() end
end

-- Right after a craft the cooldown may not be readable yet: use the known
-- length, then read the real one a moment later.
function ns.OnCrafted(spellID)
    local cd = ns.BY_SPELL[spellID]
    local char = cd and ns.Me()
    if not char then return end
    local entry = char.cds[cd.key] or {}
    char.cds[cd.key] = entry
    local readyAt = Now() + cd.spells[spellID]
    if readyAt > (entry.readyAt or 0) then SetReady(entry, readyAt) end
    if ns.Refresh then ns.Refresh() end
    if C_Timer and C_Timer.After then C_Timer.After(2, ns.ReadCooldowns) end
end

---------------------------------------------------------------------------
-- Lists and chat
---------------------------------------------------------------------------
local function ByName(a, b) return a.name < b.name end

-- { { realm, name, char, cooldowns = { { cd, entry }, ... } }, ... }
-- Shown characters with at least one tracked cooldown, this realm first.
function ns.Entries(includeHidden)
    local list, current = {}, ns.RealmKey()
    for realm, chars in pairs(ns.db and ns.db.realms or {}) do
        for name, char in pairs(chars) do
            if includeHidden or char.shown ~= false then
                local cds = {}
                for _, cd in ipairs(ns.COOLDOWNS) do
                    local entry = char.cds and char.cds[cd.key]
                    if entry then cds[#cds + 1] = { cd = cd, entry = entry } end
                end
                if #cds > 0 or includeHidden then
                    list[#list + 1] = { realm = realm, name = name, char = char, cooldowns = cds,
                                        here = realm == current }
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.realm ~= b.realm then return a.realm < b.realm end
        return ByName(a, b)
    end)
    return list
end

function ns.IsReady(entry, now)
    return (entry.readyAt or 0) <= (now or Now())
end

function ns.ReadyCount()
    local n, now = 0, Now()
    for _, e in ipairs(ns.Entries()) do
        for _, c in ipairs(e.cooldowns) do
            if ns.IsReady(c.entry, now) then n = n + 1 end
        end
    end
    return n
end

-- "2d 5h", "13h 20m", "45m", "< 1m"
function ns.TimeLeft(seconds)
    if seconds < 60 then return "< 1m" end
    local m = math.floor(seconds / 60)
    local h, d = math.floor(m / 60), math.floor(m / 1440)
    if d > 0 then return string.format("%dd %dh", d, h % 24) end
    if h > 0 then return string.format("%dh %dm", h, m % 60) end
    return string.format("%dm", m)
end

function ns.DisplayName(e)
    local text = ns.ClassColored(e.name, e.char.class)
    if not e.here then text = text .. " |cff888888(" .. e.realm .. ")|r" end
    return text
end

-- Cooldowns already reported this session (entry table -> true).
ns.announced = setmetatable({}, { __mode = "k" })

-- Prints every ready cooldown not reported yet. Returns how many.
function ns.Announce()
    if not ns.db then return 0 end
    local now, count = Now(), 0
    for _, e in ipairs(ns.Entries()) do
        for _, c in ipairs(e.cooldowns) do
            if ns.IsReady(c.entry, now) and not ns.announced[c.entry] then
                ns.announced[c.entry] = true
                count = count + 1
                if ns.db.chat then
                    ns.Print("|cff40ff40" .. c.cd.label .. "|r is ready on " .. ns.DisplayName(e) .. ".")
                end
            end
        end
    end
    if count > 0 and ns.Refresh then ns.Refresh() end
    return count
end

---------------------------------------------------------------------------
-- Debug: /dct debug stores what the game reports (saved on /reload)
---------------------------------------------------------------------------
function ns.DebugSnapshot()
    local snap = { time = Now(), character = ns.PlayerFullName(), realm = ns.RealmKey(), spells = {} }
    for spellID, cd in pairs(ns.BY_SPELL) do
        local row = { cooldown = cd.key, known = Knows(spellID) }
        if C_Spell and C_Spell.GetSpellCooldown then
            local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
            if ok and type(info) == "table" then
                for _, k in ipairs({ "startTime", "duration", "isActive", "isEnabled", "activeCategory" }) do
                    local v = info[k]
                    row[k] = IsSecret(v) and "secret" or v
                end
            end
        end
        local learned, left = RecipeState(spellID)
        row.recipeLearned, row.recipeCooldown = learned, left
        row.remaining = SpellRemaining(spellID)
        if row.known or row.isActive or learned then snap.spells[spellID] = row end
    end
    snap.now = GetTime()
    ns.db.debugSnapshot = snap
    local n = 0
    for _ in pairs(snap.spells) do n = n + 1 end
    return snap, n
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local pending = false
local function ReadSoon()
    if pending or not (C_Timer and C_Timer.After) then return end
    pending = true
    C_Timer.After(1, function()
        pending = false
        ns.ReadCooldowns()
    end)
end

local events = CreateFrame("Frame")
-- An unknown event name makes RegisterEvent throw and stops the whole file
-- loading, so the optional ones go through pcall.
events:RegisterEvent("PLAYER_LOGIN")
for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "TRADE_SKILL_LIST_UPDATE", "LEARNED_SPELL_IN_SKILL_LINE",
                         "SKILL_LINES_CHANGED", "UNIT_SPELLCAST_SUCCEEDED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        ns.LoadSettings()
        local ok, err = pcall(ns.ReadCooldowns)
        if not ok then geterrorhandler()(err) end
        for _, fn in ipairs(ns.onLogin) do
            local ok, err = pcall(fn)
            if not ok then geterrorhandler()(err) end
        end
        -- Cooldowns arrive from the server a little after login.
        if C_Timer and C_Timer.After then
            C_Timer.After(5, function()
                ns.ReadCooldowns()
                ns.Announce()
            end)
        end
        if C_Timer and C_Timer.NewTicker then
            C_Timer.NewTicker(30, function()
                ns.Announce()
                if ns.Refresh then ns.Refresh() end
            end)
        end
    elseif not ns.db then
        return
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if unit == "player" and not IsSecret(spellID) and ns.BY_SPELL[spellID] then
            ns.OnCrafted(spellID)
        end
    else
        ReadSoon()
    end
end)

function ns.OnLogin(fn)
    ns.onLogin[#ns.onLogin + 1] = fn
end
