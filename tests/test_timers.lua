-- Offline checks for Dan's Craft Timers with a fake WoW API.
-- Run from the repo root: luajit tests/test_timers.lua
local T = dofile("tests/fake_wow.lua")
local Expect, Fire = T.Expect, T.Fire

local NOW = T.clock.epoch
local ARCANITE, AIR_TO_FIRE, IRON_GOLD, MOONCLOTH = 17187, 17559, 11479, 18560

local function Printed(pattern)
    local n = 0
    for _, line in ipairs(T.printed) do
        if line:find(pattern) then n = n + 1 end
    end
    return n
end

-- Saved from earlier sessions: Healy's Mooncloth is ready, Frosty's isn't, Hidden is hidden.
DansCraftTimersDB = { realms = { Camelot = {
    ["Healy Dan"] = { class = "PRIEST", shown = true, cds = { mooncloth = { readyAt = NOW - 100 } } },
    ["Frosty Dan"] = { class = "PRIEST", shown = true, cds = { mooncloth = { readyAt = NOW + 2 * 86400 + 3600 } } },
    ["Hidden Dan"] = { class = "PRIEST", shown = false, cds = { mooncloth = { readyAt = NOW - 5 } } },
} } }

-- Boompala knows Arcanite; its transmute cooldown has 10 hours left.
T.known[ARCANITE] = true
T.SetCooldown(ARCANITE, 36000, 169200)

local ns = T.LoadAddon()
Fire("PLAYER_LOGIN")
T.RunTimers()

-- Login ----------------------------------------------------------------------------------------
local me = DansCraftTimersDB.realms.Camelot["Boompala Dan"]
Expect(me and me.class == "PALADIN" and me.shown == true, "current character saved under its full name")
Expect(me and me.cds.transmute and me.cds.transmute.readyAt == NOW + 36000, "transmute ready time read from the spell cooldown")
Expect(me and me.cds.mooncloth == nil and me.cds.irongold == nil, "cooldowns the character doesn't know aren't added")
Expect(DansCraftTimersDB.chat == true and DansCraftTimersDB.icon == true, "defaults filled in")

Expect(Printed("Mooncloth|r is ready on |cffffffffHealy Dan") == 1, "login says Healy's Mooncloth is ready")
Expect(Printed("Frosty") == 0, "Frosty's Mooncloth isn't ready, not announced")
Expect(Printed("Hidden") == 0, "hidden character not announced")
Expect(Printed("Transmute") == 0, "Boompala's transmute isn't ready yet")

local button = DansCraftTimersMinimapButton
Expect(button ~= nil and button:GetName():match("MinimapButton$") ~= nil, "named so minimap button collectors pick it up")
Expect(button and button.count.text == "1" and button.icon.desaturated == false, "icon lit with a count of 1")

-- Tooltip --------------------------------------------------------------------------------------
button.scripts.OnEnter(button)
local lines = GameTooltip.lines
local function Find(left)
    for _, l in ipairs(lines) do if l.left == left then return l end end
end
Expect(lines[1].left == "Crafting Cooldowns", "tooltip title")
Expect(lines[3].left == "|cfff48cbaBoompala Dan|r", "characters sorted by name, class colored")
Expect(Find("  Transmute") and Find("  Transmute").right == "10h 0m", "transmute time left")
Expect(Find("  Mooncloth") ~= nil, "mooncloth rows")
local moon = {}
for _, l in ipairs(lines) do if l.left == "  Mooncloth" then moon[#moon + 1] = l.right end end
Expect(moon[1] == "2d 1h" and moon[2] == "Ready", "Frosty 2d 1h, Healy Ready (got " .. tostring(moon[1]) .. ", " .. tostring(moon[2]) .. ")")
for _, l in ipairs(lines) do Expect(not (l.left or ""):find("Hidden"), "hidden character not in tooltip") end

-- Time passes: the ticker announces once -------------------------------------------------------
T.Advance(36001)
T.spellCD[ARCANITE] = nil
T.Tick()
Expect(Printed("Transmute|r is ready on |cfff48cbaBoompala Dan") == 1, "transmute announced when it comes off")
Expect(button.count.text == "2", "count goes up to 2")
T.Tick()
Expect(Printed("Transmute|r is ready") == 1, "not announced twice")
Expect(Printed("Mooncloth|r is ready on |cffffffffHealy") == 1, "Healy not announced again")

-- A craft starts the timer right away, even before the game reports it --------------------------
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-0-0-0-17559-0", AIR_TO_FIRE)
Expect(me.cds.transmute.readyAt == T.clock.epoch + 82800, "Air to Fire sets 23 hours")
Expect(button.count.text == "1", "count back to 1")
T.RunTimers() -- the read 2 s later: game still says 0, saved time is kept
Expect(me.cds.transmute.readyAt == T.clock.epoch + 82800, "a 0 from the spell API doesn't wipe a fresh craft")
T.SetCooldown(AIR_TO_FIRE, 82790, 82800)
ns.ReadCooldowns()
Expect(me.cds.transmute.readyAt == T.clock.epoch + 82790, "the game's own number wins once it's there")

Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "x", ARCANITE)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", "SECRET")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 133)
Expect(me.cds.transmute.readyAt == T.clock.epoch + 82790, "other units, secret IDs and other spells ignored")

-- Secret cooldowns (combat/instance) change nothing ---------------------------------------------
T.cooldownsSecret = true
ns.ReadCooldowns()
Expect(me.cds.transmute.readyAt == T.clock.epoch + 82790, "secret cooldowns ignored")
T.cooldownsSecret = false

-- Profession window is trusted: it says ready, so it's ready ------------------------------------
T.spellCD = {}
T.recipes = { [ARCANITE] = false }
ns.ReadCooldowns()
Expect(me.cds.transmute.readyAt == 0, "profession window saying ready clears a saved time")
T.recipes = { [ARCANITE] = 7200, [IRON_GOLD] = false }
ns.ReadCooldowns()
Expect(me.cds.transmute.readyAt == T.clock.epoch + 7200, "profession window cooldown used")
Expect(me.cds.irongold and me.cds.irongold.readyAt == 0, "recipe learned in the window is added")
T.recipes = nil

-- New session: a cooldown not reported yet at login doesn't make a saved one "ready" -------------
T.printed = {}
T.spellCD = {}
ns = T.LoadAddon()
Fire("PLAYER_LOGIN")
me = DansCraftTimersDB.realms.Camelot["Boompala Dan"]
Expect(me.cds.transmute.readyAt == T.clock.epoch + 7200, "saved time kept across login when the client says 0")
T.RunTimers()
Expect(Printed("Mooncloth|r is ready on |cffffffffHealy") == 1, "each login reminds again")
Expect(Printed("Transmute|r is ready") == 0, "transmute not falsely announced at login")
Expect(Printed("Iron to Gold|r is ready on |cfff48cbaBoompala") == 1, "iron to gold ready")

-- Settings ---------------------------------------------------------------------------------------
DansCraftTimersDB.chat = false
T.printed = {}
T.Advance(7201)
T.Tick()
Expect(#T.printed == 0, "chat off: no lines")
Expect(DansCraftTimersMinimapButton.count.text == "3", "icon still counts (got " .. tostring(DansCraftTimersMinimapButton.count.text) .. ")")
DansCraftTimersDB.chat = true

ns.optionChecks.icon.checked = false
ns.optionChecks.icon.scripts.OnClick(ns.optionChecks.icon)
Expect(DansCraftTimersDB.icon == false and DansCraftTimersMinimapButton.shown == false, "icon checkbox hides the icon")
ns.optionChecks.icon.checked = true
ns.optionChecks.icon.scripts.OnClick(ns.optionChecks.icon)
Expect(DansCraftTimersMinimapButton.shown == true, "and shows it again")

-- Options list: every character, hidden ones too, with their summary
ns.RefreshOptions()
local names = {}
for _, row in ipairs(ns.optionRows) do if row.shown then names[#names + 1] = row.name.text end end
Expect(#names == 4, "four characters in the options list (got " .. #names .. ")")
local hiddenRow
for _, row in ipairs(ns.optionRows) do if row.name.text and row.name.text:find("Hidden") then hiddenRow = row end end
Expect(hiddenRow and hiddenRow.check.checked == false, "hidden character unticked")
hiddenRow.check.checked = true
hiddenRow.check.scripts.OnClick(hiddenRow.check)
Expect(DansCraftTimersDB.realms.Camelot["Hidden Dan"].shown == true, "ticking shows it")

-- Window: left-click on the icon opens it, again closes it
DansCraftTimersMinimapButton.scripts.OnClick(DansCraftTimersMinimapButton, "LeftButton")
local win = DansCraftTimersFrame
Expect(win and win.shown == true, "left-click opens the timers window")
local shownText = {}
for _, f in ipairs(T.AllFrames()) do
    if f.shown and f.label and f.label.text then
        shownText[#shownText + 1] = f.label.text .. "=" .. tostring(f.time.text)
    end
end
local joined = table.concat(shownText, "; ")
Expect(joined:find("Boompala Dan|r=;") and joined:find("Transmute=|cff40ff40Ready|r", 1, true)
    and joined:find("Frosty Dan|r=;") and joined:find("Mooncloth=1d", 1, true), "window lists characters and times: " .. joined)
Expect(joined:find("Hidden Dan|r=;", 1, true), "a character ticked back on in the options shows in the window")
Expect(win.height and win.height > 100, "window sized to its rows")
DansCraftTimersMinimapButton.scripts.OnClick(DansCraftTimersMinimapButton, "LeftButton")
Expect(win.shown == false, "second click closes it")
SlashCmdList.DANSCRAFTTIMERS("")
Expect(win.shown == true, "/dct opens it")
SlashCmdList.DANSCRAFTTIMERS("")
Expect(win.shown == false, "/dct closes it")
Expect(UISpecialFrames[1] == "DansCraftTimersFrame", "Esc closes the window")

-- /dct list prints everything, in the tab being viewed
T.printed = {}
SlashCmdList.DANSCRAFTTIMERS("list")
Expect(#T.printed == 0 and #T.selected == 4, "/dct replies in the selected chat tab (got " .. #T.selected .. ")")
T.printed, T.selected = T.selected, {}
Expect(Printed("Boompala Dan|r: Transmute |cff40ff40ready|r, Transmute: Iron to Gold |cff40ff40ready|r") == 1, "/dct lists Boompala")
Expect(Printed("Frosty Dan|r: Mooncloth 1d") == 1, "/dct lists Frosty with time left")

SlashCmdList.DANSCRAFTTIMERS("debug")
local snap = DansCraftTimersDB.debugSnapshot
Expect(snap and snap.character == "Boompala Dan" and snap.spells[ARCANITE] and snap.spells[ARCANITE].known == true, "debug snapshot saved")

-- Time format
Expect(ns.TimeLeft(30) == "< 1m" and ns.TimeLeft(45 * 60) == "45m" and ns.TimeLeft(13 * 3600 + 20 * 60) == "13h 20m"
    and ns.TimeLeft(2 * 86400 + 5 * 3600) == "2d 5h", "time left format")

-- A character with no crafting cooldowns
T.player.first = "Quinn"
T.known = {}
T.printed = {}
ns = T.LoadAddon()
DansCraftTimersDB = nil
Fire("PLAYER_LOGIN")
T.RunTimers()
DansCraftTimersMinimapButton.scripts.OnEnter(DansCraftTimersMinimapButton)
Expect(GameTooltip.lines[2].left:find("None of your characters"), "empty tooltip explains")
Expect(DansCraftTimersMinimapButton.icon.desaturated == true and DansCraftTimersMinimapButton.count.text == "", "icon dimmed with no count")
Expect(#T.printed == 0, "nothing printed")

T.Done()
