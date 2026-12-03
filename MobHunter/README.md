# MobHunter

Type `/mobhunt <mob name>` and MobHunter tells you when that mob comes into range.

| Command | What it does |
| --- | --- |
| `/mobhunt <name>` | Start hunting. Part of a name is enough: `/mobhunt pillager` finds "Defias Pillager". Several at once, comma-separated: `/mobhunt raptor, lion`. |
| `/mobhunt stop` | Stop hunting. |
| `/mobhunt` | Show what you're hunting. |
| `/mobhunt options` | Opens the options page (also under Options > AddOns > MobHunter): checkboxes for the Hunt window and for the Target button in it, plus create-macro and debug buttons. |
| `/mobhunt window` | Show or hide the Hunt window (boxes for the mobs to hunt, "Add hunt", Start/Stop, status, the sound checkbox and the Target button; saved in `MobHunterDB`, hidden by default). |
| `/mobhunt sound on\|off` | Turn the alert sound on or off (also a checkbox in the options; saved in `MobHunterDB`; default on). |
| `/mobhunt button on\|off` | Show or hide the Target button in the Hunt window (saved in `MobHunterDB`; default on). |
| `/mobhunt macro` | Creates a "MobHunter" character macro (the targeting macro below, kept up to date) to drag onto an action bar. `/click MobHunterTargetButton` was tried first and did nothing in the client. |
| `/mobhunt quests` | Lists the hunt targets suggested by your quest log (see Quest targets below). |
| `/mobhunt debug` | Opens a copyable window with what the minimap probe can and can't do on this client (also saved as `lastDebug` in the SavedVariables file after `/reload`). |
| `/mobhunt target` | Explains that a slash command can't target (protected) and points to `/mobhunt macro`. |

When a match shows up you get a **sound**, a **chat and on-screen message**, a red **marker above the mob's
nameplate**, and, if the mob is one of your minimap tracking dots, **MobHunter's icon drawn over its dot on the minimap**. A **Target
button** appears on screen only while a matching mob is in targeting range (inside the Hunt window; drag the window with the left mouse button) and can be bound to a key under
**Options > Keybindings > AddOns > MobHunter**. Pressing it runs this macro for the matched mob's full name (e.g. `Prairie Stalker` after `/mobhunt stalker`):

```
/cleartarget [dead]
/targetexact [noexists] Prairie Stalker
/cleartarget [dead]
/stopmacro [noexists]
/tm 8
```

![The Hunt window hunting four mobs at once, with the nameplate marker over a Witchwing Harpy and the Target button reading "Target Witchwing Harpy"](../docs/MobHunter_hunt_window.png)

*Real client, Forever: hunting harpy, raptor, screecher and witchwing at once. "Add hunt" adds a box (the x removes it), the status line lists everything being hunted, and the Target button names the mob last spotted.*

![The MobHunter options page: checkboxes for the Hunt window and the Target button, and buttons for the macro and the minimap debug window](../docs/MobHunter_options.png)

*Real client, Forever: Options > AddOns > MobHunter.*

![MobHunter's icon (the red crosshair) drawn over each hunted mob's tracking dot on the minimap](../docs/MobHunter_minimap_icon.png)

*Real client, Forever, hunting "razormane": the MobHunter icon sits on each matching hostile dot, including ones close together.*

## Quest targets

MobHunter reads your quest log (`C_QuestLog.GetQuestObjectives`) and suggests mobs to hunt. Suggestions are listed
under **Quest targets** in the Hunt window; click one to add it to the hunt (the other hunts keep running), or
tick **Hunt the suggested quest targets automatically** in the options (default off) to have them added for you
and removed again when the objective is done. Stopping by hand keeps an automatic add from restarting the same
target. **Suggest hunt targets from my quests** (default on) turns the list off. Research notes and the checks
made against the real client are in `docs/MobHunter_quest_suggestions_research.md`.

- **Kill objectives** ("Captain Fairmount slain") give the mob's name directly.
- **Item objectives** ("Theramore Medal") name the item, not who drops it. Two sources supply the mobs:
  1. The **QuestieDB** addon, if installed (`LibQuestieDB`, contract 4). MobHunter resolves the quest to its items,
     the items to the mobs that drop them, and ranks them by Wowhead's drop rate, hiding sources under 10% unless
     they are the best one (Raptor Horns lists three raptors; only the Sunscale Scytheclaws at 26% show). QuestieDB's
     data is read at run time and never copied into MobHunter (its licence is unclear).
  2. **Learned drops**: when you loot an item a quest still needs from a mob you have targeted (or moused over),
     MobHunter remembers that mob (`MobHunterDB.learnedDrops`). This works without QuestieDB.
- Items that come from objects (eggs, banners) have no mob, so nothing is suggested for them.
- The client's row text puts the count first (`QUEST_MONSTERS_KILLED = "%2$d/%3$d %1$s slain"`) and an item's name
  can be blank until it loads (`"0/15  "`); `Quests.CompileFormat` reads the argument order from the format
  strings and the quest list is read again when item info arrives.

## What it looks at

1. **Mobs in range.** Enemy nameplates the game is already showing (turn on enemy nameplates, or MobHunter
   will say so). Each mob alerts once while it stays in range.
2. **Minimap tracking dots**, when you are tracking something (Find Herbs, Track Beasts, ...). The game has
   no call that lists minimap blips, so MobHunter does what the NodeSight addon does: it moves the
   minimap's soft cursor over a grid of points and reads the tooltip the game would show there. A dot
   whose tooltip names the hunted mob gets the icon. The dot itself can't be hidden by an addon, so the icon (a child frame of the minimap,
   a pixel larger than a dot) is drawn on top of it.

> **Broken since the 2026-11-07 game update.** `UpdateMouseoverAtPoint` now returns no tooltip content at any point (`/mobhunt debug`: "0 points returned tooltip content") although dots are visible. NodeSight's author reports Blizzard patched out the same technique on every version. Only nameplate detection works for now.

## Why it doesn't target the mob by itself

`TargetUnit` is a protected function: addon code isn't allowed to call it, and Blizzard's design (the
secure-execution model) lets addons start a protected action only when the player presses something. So
MobHunter alerts you and gives you a one-press way to target. The button's macro text can only be changed
out of combat; if you start a hunt in combat it is armed when combat ends. The keybind works in combat once
it's armed. `/target <name>` picks the nearest match, which isn't necessarily the mob that triggered the
alert.

## Terms of service

This is a read of Blizzard's published rules, not legal advice, and I (the author's assistant) could not
read the current Terms of Use or EULA text. What I did read:

- Blizzard's **UI Add-On Development Policy** (forum thread 24534). Its eight rules cover: free of charge,
  no hidden code, no negative effect on performance or other players, no advertising or donation requests,
  content rating, compliance with the Terms of Use and EULA, and Blizzard's right to disable add-on
  functionality. Nothing in it names automation, targeting or minimap information.
- Blizzard's long-standing design: addons may display information and may start protected actions
  (targeting, casting) only through player input. Blizzard has disabled addons that automate play, such as
  one-button combat. That is why MobHunter does not auto-target.

How MobHunter fits: it only reads what the client already shows (nameplates and minimap tooltips), it does
not act for you, and a targeting action needs your own key press. The remaining risks are (a) minimap
probing runs many tooltip lookups every second, which is a performance question under rule 3, and (b) the
minimap technique is a workaround rather than a documented API, so Blizzard could restrict it, as it has
done for other information with "secret values". NodeSight, which uses the same technique, is published for
WoW Forever, which is evidence it is tolerated but not a guarantee. Re-check the policy and the in-game
EULA before publishing.

## Not verified on a real client

- Quest targets: the quest log rows, the format strings and the QuestieDB calls were dumped in the Forever client, but the Hunt window's quest list, automatic adding and learned drops have only run against the test stub.
- `Minimap:UpdateMouseoverAtPoint` and `C_TooltipInfo.GetMinimapMouseover`: the second is on the Warcraft
  Wiki for Forever 1.60.1; the first came from NodeSight's source and has no wiki page I could read. The
  coordinates follow NodeSight's call (screen coordinates: `(left + x) * scale`); that fixed an earlier guess that returned empty tooltips.
- The hit radius of a tracking dot (how far from its centre the tooltip still names it): `Probe.FitBest` tries 7 to 24 units and keeps the one that explains the probe results best, then reuses it for ten scans. NodeSight's source puts it at 11-24; a debug dump from the Forever client suggests about 10-11. `/mobhunt debug` while hunting prints the radius chosen.
- That tracked creatures list their name on a tooltip line, and that probing works in combat.
- That nameplate unit names are readable (they may be "secret values" in some situations; MobHunter treats
  an unreadable name as "no match").
- Anchoring a marker to a nameplate, the sound ID, and the key binding file (`Bindings.xml`).
- Performance of the minimap probe. A scan is about 500 tooltip lookups (8-unit grid) plus a finer pass around hits, done 30 per frame (at most about 1 ms of them) and then waiting 1-4 s (longer when it finds nothing), so it never lands on one frame; CPU use with the real client is not measured.

## Development

`lua tests/run.lua` covers the matching logic, the minimap probe against a fake minimap, and that
`MobHunter.lua` loads and runs a hunt against a permissive fake client.
