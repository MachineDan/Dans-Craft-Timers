<p align="center">
  <img src="media/dans-craft-timers-logo.webp" alt="Dan's Craft Timers logo" width="320">
</p>

# Dan's Craft Timers

Never forget a transmute again: your crafting cooldowns on every character, with a reminder when one is ready.

Dan's Craft Timers remembers when each of your characters' crafting cooldowns comes off and tells you,
whichever character you're playing. No need to log in on your alchemist just to check.

## Features

- **Chat reminder:** `Transmute is ready on Boompala Dan.` at login and the moment a cooldown comes off.
- **Minimap icon:** lights up with a count when something is ready. Hover it to see each character's
  timers, click it for the timers window, right-click it for the options.
- **Timers window:** every character and cooldown in one list.
- **Choose who shows up:** the options page lists your crafters. Untick a character to stop its reminders
  and keep it out of the minimap tooltip.
- **Tracked cooldowns:** the shared Transmute cooldown (Arcanite, Legionite, elemental transmutes...),
  Iron to Gold, Mithril to Truesilver and Mooncloth.

## Installation

1. Download **`DansCraftTimers-x.y.z.zip`** from the [latest release](https://github.com/MachineDan/Dans-Craft-Timers/releases/latest)
   (not the "Source code" downloads, and not **Code → Download ZIP**).
2. Open the zip and drag the **`DansCraftTimers`** folder inside it into your AddOns folder, for example
   `World of Warcraft\_forever_\Interface\AddOns\`. You should end up with `AddOns\DansCraftTimers\DansCraftTimers.toc`.
3. Restart the game.

Or install it through the CurseForge app, which does all of this for you.

## Usage

Log in once on each crafter so the addon learns its cooldowns. After that, play whoever you like.

Open the options with `/dct options`, by right-clicking the minimap icon, or from
**Esc → Options → AddOns → Dan's Craft Timers**. Changes apply right away.

| Option | What it does |
| --- | --- |
| **Tell me in chat** | A line in chat when a cooldown is ready: at login, and while you play |
| **Minimap icon** | The icon on the minimap that lights up when a cooldown is ready |
| **Characters** | Tick or untick each crafter to get its reminders or not |
| **Defaults** | Turn every option back on |

All options are on by default.

### Slash commands

| Command | What it does |
| --- | --- |
| `/dct` | Open or close the timers window (or left-click the minimap icon) |
| `/dct list` | List every character's timers in chat |
| `/dct options` | Open the options |
| `/dct reset` | Reset all settings to defaults |

## Good to know

- **A character's timers are known once you've logged in on them** with the addon installed. They're
  updated whenever you play that character.
- **MinimapButtonButton:** if you use it, the icon goes into its container with the other addons' buttons.
- **Forever names:** characters have a first name and a surname ("Healy Dan"), and the full name is always shown.

## Compatibility

Made for the WoW Forever (**1.60**) client. No libraries.

## License

[MIT](LICENSE)
