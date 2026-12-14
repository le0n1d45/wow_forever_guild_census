# Changelog

All notable changes to FindMyCursor-Forever are recorded here, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Add an entry under **Unreleased** with every
user-visible change to this addon, and move it under a version heading when that version is released (the
version is `## Version` in `FindMyCursor-Forever/FindMyCursor-Forever.toc`).

## [Unreleased]

## [1.1.0] - 2026-12-14

### Changed
- Renamed to FindMyCursor-Forever, because an addon called FindMyCursor already exists on CurseForge. The slash command is still `/findmycursor` (and `/fmc`), and there is a new short form `/fmcf`. If you tried an earlier build, delete the old `FindMyCursor` folder from your AddOns folder; your settings carry over.

## [1.0.0] - 2026-12-14

### Added
- A setup window opens the first time the addon loads: click the Hotkey button and press a key to bind it, and set the rings, size and colours. `/findmycursor setup` opens it again. The same controls are on the options page.
- Every later load, while no hotkey is bound, a chat message says so and how to bind one.
- Each ring has its own colour, picked with the game's colour picker (default black, so a rainbow of rings is possible). The dot takes the last ring's colour.
- A **Rainbow** button next to "Colours to black" colours the rings red through violet. Rings added afterwards keep their own colour (black unless picked), so press it again after changing the ring count.
- `/findmycursor ping` works from a macro.

### Added
- First version. Bind a key under Keybindings > AddOns > FindMyCursor (or type `/findmycursor`) and black rings shrink onto your mouse cursor, leaving a dot, then disappear one second after the key press. `/findmycursor rings <n>` and `/findmycursor size <n>` (or the options page) set how many rings there are and how big the ping starts.
