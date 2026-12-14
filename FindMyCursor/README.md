# FindMyCursor

Lose your mouse cursor in the middle of a fight? Press a key and FindMyCursor draws black rings that
shrink onto it like a sonar ping, ending in a dot on the cursor. One second after the key press
everything disappears.

| Command | What it does |
| --- | --- |
| `/findmycursor` (or `/fmc`) | Ping now, the same as the key. |
| `/findmycursor rings <n>` | How many rings the ping uses, 1 to 8 (default 4). |
| `/findmycursor size <n>` | The outer radius of the ping in UI units, 40 to 300 (default 120). |
| `/findmycursor options` | Opens the options page (also under Options > AddOns > FindMyCursor): sliders for rings and size, and a **Test ping** button. |

Bind a key under **Options > Keybindings > AddOns > FindMyCursor > Ping the mouse cursor**. There is no
default key, so nothing clashes with your existing bindings. Pressing the key again restarts the ping.

## How it works

- `Ping.lua` is plain Lua: the settings limits and `Ping.Radii(elapsed, rings, size)`, which says where each
  ring is at a given moment. Rings launch one after another from the outer radius, each shrinks to the cursor
  over half a second, and the last ring arrives as the second ends. Tested in `tests/FindMyCursor.test.lua`.
- `FindMyCursor.lua` draws the rings with `Line` objects (48 straight pieces per ring, so no texture files),
  on a full-screen frame in the `TOOLTIP` strata so it sits above everything else. Each frame it reads
  `GetCursorPosition()` divided by `UIParent:GetEffectiveScale()`, so the rings follow the cursor.
- `Bindings.xml` adds the key binding, which calls the global `FindMyCursor_Ping()`.
- Settings are saved in `FindMyCursorDB` (`rings`, `size`).

Not yet tried on the real client (see the bead "Verify FindMyCursor in the real Forever client").
