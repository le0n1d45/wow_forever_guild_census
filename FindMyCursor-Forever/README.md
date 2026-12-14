# FindMyCursor-Forever

*(The addon is named FindMyCursor-Forever because another addon on CurseForge already uses FindMyCursor. The slash commands, `/findmycursor`, and the saved-variables name `FindMyCursorDB` stay as they were.)*

Lose your mouse cursor in the middle of a fight? Press a key and FindMyCursor-Forever draws black rings that
shrink onto it like a sonar ping, ending in a dot on the cursor. One second after the key press
everything disappears.

| Command | What it does |
| --- | --- |
| `/findmycursor ping` (or `/findmycursor`, `/fmc`, `/fmcf`) | Ping now, the same as the key. Use it in a macro: `/findmycursor ping`. Capitals don't matter. |
| `/findmycursor setup` | Opens the setup window: hotkey, rings, size and ring colours. |
| `/findmycursor rings <n>` | How many rings the ping uses, 1 to 8 (default 4). |
| `/findmycursor size <n>` | The outer radius of the ping in UI units, 40 to 300 (default 120). |
| `/findmycursor options` | Opens the same controls on the options page (Options > AddOns > FindMyCursor-Forever). |

![A rainbow ping around the cursor: orange, red and blue rings shrinking onto a black dot](screenshots/rainbow_ping.png)

*Real client, Forever: a three-ring ping in custom colours, with the dot on the cursor.*

![The FindMyCursor setup window: the hotkey bound to Middle Mouse, eight rings, a size slider, one colour swatch per ring, and the Test ping, Colours to black and Rainbow buttons](screenshots/setup_window.png)

*Real client, Forever: the setup window with the Rainbow colours applied to eight rings.*

## Setting the hotkey

- **First time the addon loads**, the setup window opens by itself. Click the **Hotkey** button, then press the key or
  key combination you want (Esc or a left/right click cancels; **Clear** unbinds). A middle or extra mouse button works too.
  The window also has the rings, size and colour settings and a **Test ping** button.
- **Every later load** while no key is bound, a chat message says so and tells you how to bind one
  (`/findmycursor setup`, or Options > Keybindings > AddOns > FindMyCursor-Forever > Ping the mouse cursor).
- The key is stored as an ordinary game key binding (`FINDMYCURSOR_PING`), so it also shows in the Keybindings
  window. Binding a key that already does something replaces it, and the chat message names what it replaced.
  Key bindings can't be changed in combat. While the Hotkey button is waiting for a key it holds the keyboard, and it lets go after one key, Esc, a click, closing the window, or 10 seconds. There is no default key.

## Ring colours

Every ring has its own colour, black to start with. Click a swatch in the setup window or options page to open the
game's colour picker (as many swatches as rings); **Colours to black** resets them, and **Rainbow** spreads red through violet over the configured rings (press it again after changing the ring count). The dot on the cursor takes the colour of the
last ring. Colours are read when a ping starts. They are saved in `FindMyCursorDB.colors`.

## How it works

- `Keys.lua` and `Ping.lua` are plain Lua: key names for the hotkey capture, the settings limits, ring colours and `Ping.Radii(elapsed, rings, size)`, which says where each
  ring is at a given moment. Rings launch one after another from the outer radius, each shrinks to the cursor
  over half a second, and the last ring arrives as the second ends. Tested in `tests/FindMyCursor.test.lua`.
- `FindMyCursor.lua` draws the rings with `Line` objects (48 straight pieces per ring, so no texture files),
  on a full-screen frame in the `TOOLTIP` strata so it sits above everything else. Each frame it reads
  `GetCursorPosition()` divided by `UIParent:GetEffectiveScale()`, so the rings follow the cursor.
- `Bindings.xml` adds the key binding, which calls the global `FindMyCursor_Ping()`. `Options.lua` builds the controls once and uses them in both the options page and the setup window.
- Settings are saved in `FindMyCursorDB` (`rings`, `size`, `colors`, `setupShown`).

Not yet tried on the real client (see the bead "Verify FindMyCursor in the real Forever client").
