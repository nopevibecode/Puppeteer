# Changelog

Changes in the nopevibecode fork of [OldManAlpha/Puppeteer](https://github.com/OldManAlpha/Puppeteer).

## 1.1.4 - 2026-11-30

- Fixed the error `Util.lua:1557: attempt to perform arithmetic on local 'tz' (a nil value)` when hovering an out-of-range unit with the Out of Range Arrow enabled.
- Added `Distance` to the profile option **Sort Units By**. The group is split into three lists, closest first: Close (0-25 yds), Long (25-45 yds) and Incoming (45+ yds or unknown distance). Frames keep their order inside a list and only move when their unit crosses 25 or 45 yds (1 yd margin). Enemy distances need UnitXP SP3.
- Added an info bar under the health bar (style option **Info Bar Height**, on by default in the Enemy styles, needs SuperWoW):
  - Shows the unit's target on the right, in its class color, or **YOU** in red with a red strip when it's targeting you.
  - Caster classes (Mage, Warlock, Priest, Druid, Shaman, Paladin, Hunter) get a cast bar in that strip: yellow for casts, blue for channels, red when aimed at you, red flash when interrupted. Instant casts and Auto Shot are not shown.
  - Units in the Incoming distance list show neither.
  - Style options **Show Enemy Casts** and **Show Enemy Target** turn each part off.
- Enemy frames, new experiments under Advanced (both on by default, per character):
  - **PvP Tracking**: lists hostile players within 60 yds, in or out of combat, found through enemy nameplates, their casts, target, mouseover and combat. Pets and NPCs are left out. A player is dropped when dead, past 62 yds, or out of sight for 5 seconds.
  - **Always Show**: the Enemy frame group stays visible when empty and ignores Hide While Solo.
- Casting a melee ability (Pummel, Shield Bash...) from a frame no longer leaves the clicked unit as your target when Target While Casting and Target After Casting are off: your previous target is restored. Needs SuperWoW.
- Added `/ptinfobar`, which prints what the enemy info bar sees, for troubleshooting.
- Range windows for the Distance sort are now set per character in Options > Other: **Range Windows** (up to 5 limits in yds, 60 max, default `25, 45`), **Range Layout** (Separate: a column per window; Single: one column, closest window first) and **Hide Info In Last Window**.
- Info bar is taller (14 px in Enemy, 12 px in Enemy (Small)), and an enemy targeting you gets a red border around its whole frame instead of a red strip.
- Enemy styles now sort by Distance by default, so the range windows apply without changing Sort Units By.
- PvP Tracking also finds enemy players through SuperWoW's raw combat log (`RAW_COMBATLOG`), beyond nameplate range.
- Style options **Show Enemy Buffs** and **Show Enemy Debuffs** (Style Overrides) hide auras on enemy frames.
- Performance:
  - Range and sight tracking default to every 0.2s for units between 25 and 50 yds (was every 0.1s for 0 to 80 yds). Existing characters are upgraded only where they still had the old defaults.
  - Combat log enemy detection skips GUIDs that aren't hostile players for 10 seconds.
  - The enemy info bar only updates frames that show it, animates the cast bar only while casting, and caches classes.
- Fixed the in-combat enemy tracker leaving stale enemies listed and catching up after loading screens.
- PvP Tracking remembers enemy players once seen and checks them directly, so they're listed when within 60 yds even without a nameplate or combat. The combat log is no longer read in raids and dungeons, and in battlegrounds only while someone on the enemy scoreboard hasn't been seen yet (checked every 10 seconds). `/ptenemies` shows what the tracking is doing.
- New settings window (work in progress): a flat dark window with a sidebar of sections: General, Frames, Bindings, Casting, Enemy & PvP, Spell Tooltip, Advanced, Mods, About. Enemy options are grouped in Enemy & PvP, with a SuperWoW Nameplate Range slider. Buttons, checkboxes, backgrounds and text across Puppeteer's windows use a flat style.
- Frame settings are now edited per frame group: pick a group in Frames and change its settings directly, on top of the style it's based on (**Based On Style**). **Reset To Style** clears a group's changes. Existing Style Overrides are copied once to every frame group using that style (a backup is kept in the saved settings).
- Frames page rebuilt: a row of frame group buttons, then the group's settings split into Group, Layout, Size, Look, Range and Enemy tabs. Settings a group hasn't changed show the style's value. Dropdowns, sliders and text boxes use the flat style.
- Dropdown lists opened from Puppeteer and Puppeteer's tooltips use the flat style too; other addons' menus keep the Blizzard look.
- New **Performance** section (between Spell Tooltip and Advanced) to tune how often Puppeteer checks range, line of sight, enemies, the scoreboard, the cast bar and the distance sort. Changes apply right away; **Reset To Defaults** restores them.
- Enemy buffs: **All**, **Dispellable** (Magic buffs only, the ones Dispel Magic and Purge remove) or **None**, in Frames > Enemy tab. A previous "buffs off" setting becomes None.
- Enemy players' Magic buffs cast during the fight are rebuilt from SuperWoW cast events and the combat log (gains, fades, removed, dies) when the server doesn't send enemy buffs. Buffs that were up before the enemy came near can't be seen. Their tooltip says "Seen in the combat log".
