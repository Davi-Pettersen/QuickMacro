# QuickMacro

**Build macros by ticking checkboxes. No syntax to memorize.**

Pick a spell, choose how it should behave, watch the macro text update live, and save it straight to your macro list.

## Features

- **Live preview** of the macro text, editable by hand, with a 255-character counter
- **Spell list** read from your spellbook, grouped by tab, including pet abilities, with optional lower ranks
- **Targeting:** mouseover, focus, `@cursor`, `@player`, Alt to self-cast, fall back to your current target
- **Filters:** allies only (help), enemies only (harm), ignore dead units (nodead)
- **Modifier keys:** give Shift, Ctrl and Alt their own spells in a single macro
- **Edit your existing macros:** pick one by name, change it and save it back
- **Target your mouseover first**, add an emote or any command, then return to your previous target
- **Extras:**
  - #showtooltip
  - Shift to set your focus
  - Stop your current cast
  - Do not clip channeled spells
  - Cancel the spell's aura (toggle)
  - Hide error messages
  - Start auto attack
  - Target an enemy if you have none
  - Send your pet to attack
  - Use trinket 1 and 2
  - Dismount
  - Cancel shapeshift form
- **One-click save** to character or account macros, with confirmation before overwriting
- **Drag the new icon** to your action bar
- Hover any option to see what it does
- **English and Brazilian Portuguese** interface, matching your game client

## How to use

1. Type `/qm` or `/quickmacro`
2. Choose a spell from the list
3. Tick the options you want
4. Name your macro, click **Create macro** and drag the icon to your action bar

## Example

A heal on mouseover, then focus, then your target:

```
#showtooltip
/cast [@mouseover,help,nodead][@focus,help,nodead][] Renew
```

Judgement normally, Exorcism while holding Shift:

```
#showtooltip
/cast [mod:shift] Exorcism; Judgement
```

## Notes

- Made for **World of Warcraft: Forever** (1.60.1)
- The interface is in **Brazilian Portuguese** on a Portuguese client and in **English** on every other client. To override it, type `/qm en`, `/qm pt` or `/qm auto` (then `/reload` if the window was already opened). Spell names follow your game client's language.
- Macros can only be saved out of combat, with the default Macro window closed.
