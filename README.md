# QuickMacro

A World of Warcraft: Forever (1.60.1) addon that builds macros by ticking checkboxes.
Pick a spell, choose targeting and extras, preview the text live and save it as a game macro.
You can also edit existing macros, give Shift, Ctrl and Alt their own spells, and target your mouseover
before an emote such as `/wave`.

Open it in game with `/qm` or `/quickmacro`.

The interface follows the game client: Brazilian Portuguese on a Portuguese client, English otherwise.
`/qm en`, `/qm pt` and `/qm auto` override that choice (type `/reload` if the window was already opened).

## Install

Copy this folder to `World of Warcraft\_forever_\Interface\AddOns\QuickMacro` and restart the game.

## Files

| File | Purpose |
|---|---|
| `QuickMacro.toc` | Addon manifest |
| `Locales.lua` | English and Portuguese interface text |
| `Core.lua` | Options, macro text generation and saving |
| `Spells.lua` | Reads the character and pet spellbook |
| `UI.lua` | The window and slash commands |
| `Media/icon.tga` | In-game addon icon |
| `assets/` | Logo options and CurseForge description (not part of the release zip) |

A release zip contains one `QuickMacro` folder with the `.toc`, the `.lua` files and `Media/`.
