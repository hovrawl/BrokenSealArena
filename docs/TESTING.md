# Headless smoke tests

A small driver on libmgba runs the built ROM with no window, presses buttons from
a script, and writes screenshots (PNG) and memory reads. It is about 100 times
faster than real time (a 1,400-frame boot takes under a second), so a change can
be looked at straight after a build.

## Why not mGBA's own debugger

The Windows mGBA 0.10.5 in `C:\Dev\Tools` has no `--script` flag (that arrives in
0.11; scripts can only be loaded from the Qt window's Tools menu) and was built
without the command-line debugger (its `-d` flag is absent). Its GDB server
(`-g`) can read memory and step, but cannot press buttons or capture the screen.
`libmgba` can do all of that, and Alchemy's own Devtools render GIFs the same
way. The driver is `scripts/smoke/smoke.c`.

## Use

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\smoke.ps1 pause.txt -Fresh
```

- Runs `scripts/smoke/<script>` against the work directory's `out/tbs-en/tbs-en.gba` (`work/alchemy`; `scripts/alchemy-dir.sh`) in MSYS2
  (build first with `build.ps1`, which leaves that file in place).
- Screenshots land in `build\smoke\shots`, with `sheet.png`, all of them on one
  page, which is the cheapest way to look at a run.
- `-Fresh` deletes the test cartridge save (`C:\tmp\smokesave`; `/tmp/smokesave` on Linux; not your
  emulator's `.sav`); without it a run keeps the last run's save.

One-time setup: on Windows, the MSYS2 package `mingw-w64-ucrt-x86_64-mgba` (the
rest is there for the build); on Linux, `sudo apt install libmgba-dev python3-pil`.
On Windows the drivers are Windows programs, so a script's `/tmp/shots/NAME.png`
is `C:\tmp\shots\NAME.png` (`scripts/smoke/env.sh`). A DLL of the same name
in System32 shadows MSYS2's (an old `libcrypto-4-x64.dll` there stopped the
driver from starting); the runner copies such DLLs beside the driver.

## Script commands (one a line, `#` comments)

| Command | Does |
|---|---|
| `wait N` | run N frames |
| `press KEYS N` | hold KEYS for N frames, then release |
| `tap KEYS` | press for 4 frames, then 20 frames of nothing |
| `mash KEYS N` | tap N times (steps through dialogue and battle menus) |
| `include FILE` | run another script from this folder first |
| `shot /tmp/shots/NAME.png` | save the screen, 240 by 160 scaled by 3 |
| `peek HEXADDR N` | print N (1, 2 or 4) bytes at an address |
| `poke HEXADDR N VALUE` | write VALUE (decimal) as N bytes |
| `save FILE` / `load FILE` | savestate |
| `reset` | restart the console; the cartridge save is kept (to test Continue) |

Keys: `A B`, `S` select, `T` start, `U D L R` the D-pad, `l r` the shoulders.
Combine them: `press AD 3`.

## The native build runs the same scripts

The desktop build (patch 0046, `port/README.md` in the work tree) has a headless front end that
reads these scripts as they are (`save`, `load` and `reset` are skipped) and writes the shots as
PNG files, with no emulator:

```sh
make -f port/Makefile HEADLESS=1          # in the work tree, after make tbs-en
out/native-tbs-en-headless/tbs-native --script <repo>/scripts/smoke/fight.txt --shots build/native-shots
python3 port/tools/sheet.py build/native-shots
```

Give each run a fresh save (`TBS_SAVE=/tmp/run.sav`, deleted after): without
it the run uses `tbs-native.sav` in the working directory, which is the
owner's own save when run from the repo root (GOTCHAS, Testing).

The native front end adds commands of its own: `touch X Y` (a tap at a screen pixel: down 4
frames, up, then 20 frames of nothing), `hold X Y N` (down N frames, up, no pause), `drag X0 Y0 X1 Y1 N` (down at the first point, slid to the
second over six frames, held there N frames, let go, then 20 frames), and `screen NAME`. Pass the
layout and width the script was written for (`--ui touch --width 240`, or 288 for a `_288`
script). The touch scripts are `touch_*_240.txt` and `touch_*_288.txt`: `touch_walk` (the field:
drag to walk and run, tap to talk, taps through messages), `touch_fieldmenu` and
`touch_fielditems` (Select's menu), `touch_djinn_240` and `touch_lists_240` (the battle Djinn,
Summon and item lists), `touch_backtap_240` and `touch_backtap_battle_240` (a
tap on the background goes back), `touch_iconedge_240` (an icon row tap near the boundary), `touch_boot_new_240` and `touch_boot_continue_240` (power-on to the lobby and saving, taps only; the second needs a copy of a save as TBS_SAVE), `touch_pager_battle_240` and `touch_pager_field_240` (page turns by the pager's arrows), `touch_bhold_240` and `touch_bhold_control_240` (double tap and hold for B in battle), `touch_talkto_240` (tap the attendant from
below and to the side: Isaac turns, her menu opens), and the shop, manager, Pause, picker, mechanics, counter, class viewer
and battle ones.

`fight.txt` fights the Gauntlet's first team to the win (checked natively; on the GBA the frame
counts should match, not yet checked there).

## The web build runs them too

The web build (patch 0075) has the same headless front end, compiled to WebAssembly and run by
Node (`make -f port/Makefile WEB=1 HEADLESS=1` in the work tree). Its shots should be the
desktop headless build's byte for byte, so the check is a comparison:

```sh
bash scripts/smoke/web-compare.sh battle fight lose pause save touch_battle_240
```

It prints, for each script, how many shots are the same and which differ (both runs' shots and
logs are in `build/web-compare/NAME/`). Scripts with `reset` do not run on the web build.

## Scripts here

Prefixes (use them with `include`):
- `to_lobby.txt`: New Game and the greeter's introduction (six pages); ends with control of Isaac.
- `onboarding.txt`: the introduction page by page, the flag peeked (0x0200013C: 0 then 1),
  then her stock welcome. `onboarding_seen.txt`: the flag poked to 1, stock welcome at once.
- `to_manager.txt`: walk to the party manager (right counter) and talk to him.
- `to_solo.txt`: talk to the attendant (left counter), choose Solo and the
  Monster Gauntlet.

Tests (each ends in shots; `build\smoke\shots\sheet.png` shows them all):
- `attendant.txt`: Solo/Multiplayer, tournaments, her last line.
- `manager.txt`: Characters: status panel, the stat counter, a purchase.
- `djinn.txt`, `psynergy.txt`: picker panel, counter, a purchase, paging.
- `items.txt`: the shop choice and the real Xian shop.
- `battle.txt`: walk into the circle; the first team appears.
- `win.txt`: fight the Gauntlet by mashing A; shows each step and the
  "Victory! You won 200 coins." message.
- `give_up.txt`: talk to the attendant mid-series: the give-up question, No
  ("Good luck!"), then Yes (the series ends) and the normal menu is back.
- `round.txt`: win round 1; the next-round line, and the player outside the circle
  with control.
- `clear.txt`: win with the win count poked to 11 mid-battle (`poke 0x020004EA 2
  11`: `gMainRoutineState` (was `gMainRoutineWork`) 0x02000240 + 0x2a4 + 6, the streak tally), so the win is
  the 12th: the cleared line and the end-of-series line.
- `lose.txt`: the win count poked to 11 before the circle, so the fight is round 12
  and mashing A loses; shots every few presses to catch the loss line (more A
  presses open the field menu, which shows the party restored).
- `rungs.txt`: the first frame of every Gauntlet rung. It reaches the series once,
  saves a state, then for each rung loads it, pokes the win count and walks into the
  circle (all twelve teams render, within six sprite slots).
- `resume.txt`: save mid-series through the Pause menu, `reset`, choose Continue,
  `peek` the win count (0x020004EA) and the series flag (0x0200006E, 8 when set),
  walk up and talk: "Round 6 of 12. Do you want to give up?". The title needs
  Continue chosen with D, A, A, A (with waits); Isaac starts at the door with no
  greeter walk-in, so the walk to the attendant differs from `to_solo.txt`.
- `tournaments.txt`: the tournament menu (two icons), choosing the Boss Rush, the
  give-up question saying "of 6", and the tournament byte (`peek 0x0200013F`).
  `to_rush.txt` is the prefix that picks it.
- `rungs_rush.txt`: the first frame of each of the six Boss Rush rungs.
- `rush_round.txt` / `heal_round.txt`: win round 1 and walk into the next fight; the
  HUD shows the HP carried over (Boss Rush) or full HP (Gauntlet).
- `rush_manager.txt`: after a Boss Rush win, leave the manager with B and read
  Garet's HP in his Characters panel (it stays hurt; the exit does not heal).
- `rush_clear.txt`: clear the Boss Rush (win count poked to 5): 700 coins, the
  cleared line, "You won 6 battles."
- `resume_rush.txt`: save in the Boss Rush, `reset`, Continue: "Round 4 of 6.", and
  the tournament byte is kept.
  Boss Rush round 1 cannot be won by pressing A (bosses), so the scripts that need
  a win start the battle as the Gauntlet's easy first team (poke the tournament byte
  to 0), then poke it back to 1 once the battle is under way.
- `link.c` + `link.sh`: a **two-console** driver (two ROM instances on libmgba's
  lockstep link; `link.sh SCRIPT0 SCRIPT1`, shots named `p0_*` and `p1_*`).
  `link_att_*.txt` brings the link up at the attendant; `link_battle_*.txt` runs the
  whole stock Multiplayer flow to a linked battle. See `docs/MULTIPLAYER.md`. It must
  be built with `-DENABLE_SCRIPTING` (`link.sh` does). `link-run.sh NAME` runs
  `link_NAME_0/1.txt` and keeps the log and shots under `build/smoke/link/NAME/`; set
  `ROM1=` to a second ROM to link two builds (`link_mm_*` waits for an opponent,
  `link_recover_*` is five turns with Djinn, a Summon and the recovery tables).
  **Turns:** a turn's messages wait for a button, so step them with `tap B` (30 taps of
  100 frames); B does nothing at the command menu, so extra taps are harmless, unlike A.
  A unit that dies changes the order of the command menus, so keep the scripts short.
- `rules_turn.txt`: fight a few rounds and `peek` `BattleWork.arenaTurn` (0x47 into the
  battle work, which `gBattleWork`, 0x03001e74, points to): 0 in the first turn, 1 after it.
- `pause.txt`, `save.txt`: the Pause menu and Save your quest.
- `boot.txt`, `walk.txt`: calibration runs.
## Checking the Reloaded data port (no emulator)

These read the built ROM, an unmodified upstream build (`~/alchemy-stock`) and the
git-ignored `reloaded/` folder; they print counts and differences, never the numbers
themselves, and write nothing in the repository. Run them in an MSYS2 UCRT64 shell (or on Linux) with `python3` (they call
`arm-none-eabi-nm`); `workbook-check.py` also runs on Windows.

- `scripts/port-reloaded-tables.py --check` renders every row of each stock table with the
  converter's formatter and compares it with our C source (must say 0 mismatches), then says
  how many rows the patch changes. Without `--check` it rewrites the source (the port itself;
  run once on pristine tables).
- `scripts/table-check.py` compares each table of our built ROM with the stock ROM with the
  IPS applied in memory, record by record. After the port it must say 0 records differ for
  every table (`--ignore-reserved` leaves out the enemy bytes 30 to 39 the port skips).
- `scripts/ips-text-diff.py ... --ours OURROM OURELF` decodes the message archive of the
  stock, patched and our ROMs (the decoder reads all 10,723 stock messages back identically to
  `en.po`), lists the messages the patch changes and checks ours match the patched stock.
- `scripts/workbook-check.py` spot-checks our tables against the authors' Excel documentation:
  spell PP and power by name, weapon attack and price, armour defense and price, class
  multipliers. The workbooks also document The Lost Age, so a few names (Masamune, Dragon
  Shield, the Gale family) are listed that differ for that reason; renamed classes are matched
  by their numbers.
- `scripts/levelup-check.py - OURROM OURELF 99` prints the base stats at a level from OUR
  curves with the deterministic rule: level 99 equals the workbook's "Lv99 Character Stats".
  `scripts/smoke/stats.txt` prints the in-game base stats; at level 50 they match
  `levelup-check.py ... 50`.

## Tips

- New Game starts a fresh arena with the greeter talking at once; each `tap A`
  moves one page. A stray A beside a person starts their talk, so tap, wait and
  shoot, then decide the next key from the picture.
- Addresses for `peek`: EWRAM variables are in the build's map
  (`work/alchemy/out/tbs-en/tbs-en.map`).
- The ROM is copied to the save directory first, so the run never touches
  `build\tbs-en.gba` or your own saves.

## Cup scripts (patch 0027)

The Gauntlet and Boss Rush scripts (`clear`, `rungs`, `rungs_rush`, `tournaments`,
`to_rush`, `rush_*`, `resume_rush`) were removed. `to_solo.txt` now starts the first cup.
- `cup_menu.txt`: nothing cleared: Solo goes to "Enter the Tret Cup?".
- `cup_menu2.txt`, `cup_menu3.txt`: progress poked (0x0200013E) to 6 and 7: Next/Replay,
  Early/Later groups, rows of four and two, Replay/Side cups, the side row.
- `cup_clear.txt`: first clear of the Tret Cup (win count poked to 7 mid-battle): victory,
  the unlock scene, level 15.
- `cup_reward_item.txt`, `cup_reward_djinn.txt`: a gear round (Power Bread) and the Forge round.
- `cup_reward_item2.txt`: the Lighthouse Cup (cup byte poked to 6), round 6: two gear messages.
- `cup_rungs.txt`: the first frame of all 76 rounds of the 9 cups (generated; cup byte 0x0200013F).
Poke map: cup 0x0200013F, progress 0x0200013E, side bits 0x0200013D, streak 0x020004EA.

## Trophies, NPCs and the file list

`save_continue.txt` (prefix) saves through the Pause menu, resets and Continues, so the lobby
is rebuilt from poked flags (trophy bits are bytes 0x02000132 and 0x02000133; progress
0x0200013E; side cups 0x0200013D). Tests: `trophies_none/some/all.txt`, `trophies_reach.txt`
(counter still reachable), `trophies_text.txt`, `npcs.txt`, `npc_scout.txt`, `npc_all.txt`,
`filelist_cups.txt`, `filelist_cups_all.txt`.

`cases_0/3/9.txt` (no, three and all cups): the lobby, then Isaac walks into the lower left and
lower right wings (`press U 30`, `press L 400`, `press R 700`); shots `cases_N_start/_L/_R.png`.
`scripts/compose-shots.py` joins L and R into `cases_N.png` (the smoke run wipes the shots
folder each time, so copy them out between runs). Check the champion's first message line in
`npcs.txt` for sprite-memory noise.

## Polish scripts (patches 0038 to 0042)

- `trophy_refresh.txt`: first clear, then the lobby at once: the trophy stands in the case (no
  reload). `trophy_refresh_menu.txt`: the attendant's menu then offers the next cup.
- `trophies_text_all.txt`: all nine trophies, the greeter's introduction pages (flag poked to 0)
  to see that the first line of each window is clean. `vram_peek.txt` (a prefix that prints the
  512 sprite VRAM block owners; `vram_all.txt`, `vram_none.txt` use it) and
  `scripts/vram-count.py OUTPUT` count the free blocks: capture the run's text with
  `smoke.ps1 ... > file` and pass it. All nine trophies, champion and scout: 350 used, 162 free.
- `filelist_pages.txt`: Continue list pages (`tap r`, `tap l`) and the Pause-menu Save list.
- `npcs_moved.txt`: scout and champion at the new spots, both talks.
- `boss_warning.txt`, `boss_warning_mini.txt`: the warning page after "Round 7 won!" (the second
  pokes the cup byte 0x0200013F to 3 mid-battle).
- `boost_reward.txt`: Tret round 2 won: "You can boost HP once more!", the HP pool byte
  (0x02000128: HP, then PP, Attack, Defense, Agility, Luck) 0 to 1 and the reward bit
  (0x0200012E) set. `boost_shop.txt`: pools poked, the stat counter for Isaac and Garet (boosts
  left, used, "No boosts left", Reset and its message); base HP peeks 0x02000510 (Isaac),
  0x0200065C (Garet). `boost_resume.txt`: pools and bits kept through save, reset, Continue.
  `boost_level.txt`: after a Tret clear (party level 15) Used reads 0, then 1, then 0 again.
Screenshots worth showing are copied into `build\smoke\keep\` by hand (the driver wipes
`build\smoke\shots`).

## Class viewer (patch 0044)

`to_scholar.txt` (prefix): all cups poked cleared, Continue, up the left stairs, talk to the
scholar; ends with the character picker open (it opens on Isaac each time; the party order is
Isaac, Garet, Mia, Ivan). Keys here: `r` and `l` are the shoulders (line), `R` and `L` the D-pad,
`S` Select (Now/All). Tests: `mechanics_npc.txt` (the teacher: list, every page of every topic, back; prefix `to_mech.txt`), `npc_position2.txt` (the lobby with him), `class_viewer.txt` (Isaac: lines, highlight, Psynergy, filter, back
out), `class_viewer_all.txt` (Garet, Ivan, Mia), `class_viewer_djinn.txt` (pokes Djinn bits:
Isaac's `djinnHeld[0]` 0x020005f8 and Garet's `djinnHeld[2]` 0x0200074C; units are at 0x02000500 +
id * 0x14c, `djinnHeld` at +0xf8), `npc_position.txt` (the scholar's spot, full size).

