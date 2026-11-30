# Changelog

Changes in the nopevibecode fork of [OldManAlpha/Puppeteer](https://github.com/OldManAlpha/Puppeteer).

## 1.1.4 - 2026-11-30

- Fixed the error `Util.lua:1557: attempt to perform arithmetic on local 'tz' (a nil value)` when hovering an out-of-range unit with the Out of Range Arrow enabled.
- Added `Distance` to the profile option **Sort Units By**. The group is split into three lists, closest first: Close (0-25 yds), Long (25-45 yds) and Incoming (45+ yds or unknown distance). Frames keep their order inside a list and only move when their unit crosses 25 or 45 yds (1 yd margin). Enemy distances need UnitXP SP3.
