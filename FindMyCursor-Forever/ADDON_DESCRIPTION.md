# CurseForge listing text

Copy-paste source for the CurseForge project page. The README is for developers and GitHub; this
is for players. When features change, update this file alongside the README, then paste the new
text into CurseForge (Project > Edit > Description).

How to use it:

1. **Summary field:** paste the single line under "Summary" below (CurseForge limits it to about 250
   characters).
2. **Description field:** paste everything under "Description" below, between the two `---` lines.
3. **Screenshots:** CurseForge can't show images stored in this repo, so upload them to the project gallery:
   `FindMyCursor-Forever/screenshots/setup_window.png` (the setup window) and `FindMyCursor-Forever/screenshots/rainbow_ping.png` (a ping).
4. **Icon:** `assets/findmycursor-icon.png` (or `.jpg`) in the repo root.

## Summary

Lost your mouse cursor in the middle of a fight? Press a key and sonar rings (black, or any colours you pick) shrink onto it, ending in a dot, then vanish after one second.

## Description

---

# FindMyCursor-Forever

**Never lose your mouse cursor in a busy fight again.**

With spell effects flying everywhere, it is easy to lose track of where your cursor is. Press a key and
FindMyCursor-Forever draws **black rings around your cursor that shrink onto it like a sonar ping**, ending in a **dot
right on the cursor**. **One second** after you press the key, it all disappears.

## How to use it

1. The first time the addon loads, a **setup window** opens. Click the **Hotkey** button, then press the key or key
   combination you want (**Esc** cancels). Also in the window: how many rings, how big, and a colour for each ring.
2. Press your key whenever you've lost your cursor.
3. Closed the window without choosing a key? The addon reminds you in chat at login until one is bound. Type
   **/findmycursor setup** to open it again, or bind **Ping the mouse cursor** under **Options > Keybindings >
   AddOns > FindMyCursor-Forever**.
4. Prefer a macro? Use **/findmycursor ping**.

## Settings

Open **Options > AddOns > FindMyCursor-Forever**, or type **/findmycursor setup**:

- **Hotkey:** click, then press the key or combination. **Clear** removes it.
- **Rings:** how many rings appear, 1 to 8 (default 4). Also `/findmycursor rings <n>`.
- **Size:** how big the ping starts, 40 to 300 (default 120). Also `/findmycursor size <n>`.
- **Ring colours:** a colour picker for each ring, black by default. Want a rainbow? Press the **Rainbow** button, or pick a
  different colour for each ring. The dot on the cursor takes the last ring's colour.
- **Test ping:** try your settings without a key.

---
