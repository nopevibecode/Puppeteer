# Puppeteer

<img align="right" width="40%" src="https://i.imgur.com/hKjSAd5.jpeg">
Puppeteer, formerly HealersMate, is a unit frames addon for World of Warcraft Vanilla 1.12 that strives to be an alternative to modern WoW's VuhDo, Cell, or Healbot. Its features are tailored for healers, but can be a viable unit frames addon for any class and spec.

### Features
- See health, power, marks, incoming healing, mob aggro, PvP status, and relevant buffs & debuffs of your party, raid, pets, and targets
- Bind mouse clicks, the mouse wheel, and keys to spells
- See your bound spells, their cost, and available mana while hovering over frames
- Assign roles to players
- Choose from a variety of preset frame styles, with some customization, eventually to be fully customizable
- See the distance between you and other players (**[SuperWoW or UnitXP SP3 Required](#client-mods-that-enhance-puppeteer)**, otherwise only can check 28 yds)
- See when players/enemies are out of your line-of-sight (**[UnitXP SP3 Required](#client-mods-that-enhance-puppeteer)**)
- See the remaining duration of buffs and HoTs on other players (**[SuperWoW Required](#client-mods-that-enhance-puppeteer)**)
- Add players/enemies to a separate Focus group, even if they're not in your party or raid (**[SuperWoW Required](#client-mods-that-enhance-puppeteer)**)

### What This Fork Adds

This is the [nopevibecode](https://github.com/nopevibecode/Puppeteer) fork of [OldManAlpha/Puppeteer](https://github.com/OldManAlpha/Puppeteer), tuned for PvP on OctoWoW. Every change is listed in [CHANGELOG.md](CHANGELOG.md).

**Enemy frames built for PvP** (SuperWoW required)
- **PvP Tracking** lists every hostile player within 60 yds, in or out of combat. Players are found through nameplates, their casts, targets, mouseover and the combat log, and remembered once seen. Pets and NPCs are left out.
- **Always Show** keeps the Enemy frames on screen, even when empty or solo.
- In battlegrounds the enemy scoreboard is used to know who's still missing, so the combat log is only read while needed. It isn't read at all in raids and dungeons.

**Range windows** (UnitXP SP3 recommended)
- Sort Units By **Distance** splits enemies into range windows you set per character, `25, 45` by default: 0-25, 25-45 and 45+ yds.
- Each window gets its own column (**Separate**), or they stack closest first in one column (**Single**).
- Frames keep their place inside a window and only move when an enemy crosses a limit, so they don't jump around.

**Info bar under the health bar**
- The enemy's target, in its class color, or **YOU** with a red border around the frame when you're the one targeted.
- A cast bar for caster classes, red when the cast is aimed at you. Instant casts aren't shown.
- Hidden in the farthest range window if you choose.

**Enemy buffs and debuffs**
- Buffs: **All**, **Dispellable** (Magic buffs that Purge and Dispel Magic remove, read from Nampower) or **None**. Debuffs can be turned off.
- When the server doesn't send an enemy's buffs, the Magic buffs cast during the fight are rebuilt from cast events and the combat log, with their duration. Buffs already up before the enemy came near can't be seen.

**Casting from frames never steals your target.** Using an ability like Pummel on an enemy frame puts your previous target back when Target While Casting and Target After Casting are off.

**New settings window** (`/pt`)
- A dark sidebar layout: General, Frames, Bindings, Casting, Enemy & PvP, Spell Tooltip, Performance, Advanced, Mods, About.
- **Frames** is edited per frame group (Party, Pets, Raid, Raid Pets, Target, Focus, Enemy), on top of the style it's based on, with Group, Layout, Size, Look, Range and Enemy tabs. **Reset To Style** clears a group's changes.
- **Performance** sets how often Puppeteer checks range, line of sight, enemies, the scoreboard, the cast bar and the distance sort.
- Buttons, dropdowns, sliders, text boxes and tooltips share the flat style.

**Fixes and performance**
- Fixed the `Util.lua:1557` error when hovering an out-of-range unit with the Out of Range Arrow on.
- Lighter range and sight tracking by default, cached lookups, and fixes to the in-combat enemy tracker.

**Troubleshooting commands**
| Command | Shows |
| - | - |
| `/ptranges` | The range windows and which enemies are in each |
| `/ptenemies` | What PvP Tracking is doing: zone, known enemies, scoreboard, combat log |
| `/ptinfobar` | What the info bar sees for each enemy frame |
| `/ptbuffs` | Your target's buffs as the game and Puppeteer see them, with their dispel type |

<p align="left">
  <img src="https://github.com/OldManAlpha/HealersMate/raw/main/Screenshots/Party-Example.PNG" alt="Party Example" width=15%>
  <img src="https://i.imgur.com/nXSCc8F.png" alt="Raid Example" width=31%>
</p>
<br clear="all">

### Simple, Yet Advanced Bindings
<img align="right" width="36%" src="https://i.imgur.com/KoFygXv.png">

Puppeteer boasts the ability to bind mouse clicks, the mouse wheel, and keys to any combination of Shift/Ctrl/Alt modifiers. You can bind spells, macros, items, custom Lua scripts, and menus which contain multiple bindings. **Use the `/pt` command to open the configuration menu.**
<p align="left">
  <img src="https://i.imgur.com/iglcV7z.png" width=30% align="top">
  <img src="https://i.imgur.com/7iIQTkk.png" width=30% align="top">
</p>
<p align="left">
  <img src="https://i.imgur.com/VW0BAYg.png" width=30% align="top">
</p>
<p align="left">
  <img src="https://i.imgur.com/v6GWN9r.png" width=30% align="top">
  <img src="https://i.imgur.com/rOh9k9L.png" width=25% align="top">
</p>
<br clear="all">

### View Spells at a Glance

When hovering over a player, a tooltip is displayed showing you your current power, what spells you have bound, and their power cost.

<p align="left">
  <img src="https://i.imgur.com/ZfChKaQ.png" width=40% align="top">
</p>

### Client Mods That Enhance Puppeteer

While not required, the mods listed below will massively improve your experience with Puppeteer, and likely the game in general. Note that some vanilla servers may not allow these mods and you should check with your server to see if they do. Turtle WoW does not seem to have a problem with any of these. See [this page](https://github.com/RetroCro/TurtleWoW-Mods) for information about how to install mods.

| Mod | Enhancement |
| - | - |
| SuperWoW ([GitHub](https://github.com/balakethelock/SuperWoW)) | - Shows more accurate incoming healing, and shows incoming healing from players that do not have HealComm<br>- Track the remaining duration of many buffs and HoTs on other players<br>- Allows casting on players without doing split-second target switching<br>- Lets you see accurate distance to friendly players/NPCs<br>- Lets you set units you're hovering over as your mouseover target |
| UnitXP SP3 ([Codeberg](https://codeberg.org/konaka/UnitXP_SP3/wiki)) | Allows Puppeteer to show very accurate distance to both friendly players and enemies, and show if they're out of line-of-sight |
| Nampower ([Gitea](https://gitea.com/avitasia/nampower)) | Drastically decreases the amount of time in between casting consecutive spells<br>- In this fork: tells which enemy buffs are Magic (Dispellable filter) and how long combat-log buffs last |

### Roadmap of Major Planned Features

Tentative, this could change at any time.
- [X] ~~1.0.0~~
  - ~~Overhaul bindings~~
  - ~~Lay out groundwork for GUI development~~
- [X] 1.1.0
  - ~~Support non-English clients~~
  - ~~Add Enemy frames (SuperWoW Required)~~
- [ ] 1.2.0 and/or 1.3.0
  - Cell-like unit frame customization
  - Customizable buff/debuff tracking

### FAQ & Known Issues

<details>
  <summary>Click To View</summary>

| Question/Issue | Answer |
| - | - |
| **Focus/Enemy Frames Don't Work** | If you are using the PerfBoost mod, you must turn off the `Filter GUID Events` setting. |
| **Casting on other players doesn't work** | You likely have another addon that is interfering with Puppeteer's ability to cast directly. Try disabling other addons until you find the culprit. CallOfElements is known to cause this issue. To fix it, use [this version of CallOfElements](https://github.com/MarcelineVQ/CallOfElements). |
</details>

### Credits

- [i2ichardt](https://github.com/i2ichardt) - Original HealersMate Author
- Turtle WoW Community - Answers to addon development questions
- [Shagu](https://github.com/shagu) - Utility functions, providing a wealth of research material, and general inspiration
- @blondieart (Discord) - Created the art at the top of this page
