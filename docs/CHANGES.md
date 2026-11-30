# Romhack changes against upstream alchemy

This project is a patch series on top of
[PascalPixel/alchemy](https://github.com/PascalPixel/alchemy), pinned as the
`alchemy` submodule. Nothing from upstream is copied here: the whole romhack is
the `.patch` files in `patches/tbs/`, one per feature layer, plus the notes
below. That keeps the diff against upstream small and lets us rebase onto a
newer upstream, or onto The Lost Age (`games/tla`), later. `docs/WORKFLOW.md`
explains the model.

Target: **The Broken Seal, English (`tbs-en`)**. Edition-specific work (other
languages) is not done; each change below has a switch that turns it off.

## Build kit (no patch number)

Not a patch: tooling so that others can build the hack and so releases can be
cut. `scripts/build.sh` (Linux, macOS, Windows in MSYS2) clones upstream at the pinned commit,
applies `patches/tbs` with `git am`, bootstraps the compilers once, generates the
git-ignored sprite sheets and builds `tbs-en` with one `ROM_END_tbs`; an existing
clone (the developer's `work/alchemy`, whose `arena` branch already has the
patches as commits) is built as it is. `build.ps1` runs it in MSYS2 (and
`scripts/build-native.sh` with `-Native`). The work directory comes from
`$ALCHEMY_DIR`, the git-ignored `.alchemy-dir`, or `work/alchemy`, in every
script (`alchemy-dir.sh`, `alchemy_dir.py`, `msys2.ps1`).
`docs/BUILDING.md` gives the raw commands. `scripts/make-release.sh` zips the
patches, scripts and docs (never a ROM or an asset; it checks) and
`.github/workflows/release.yml` replaces the `alpha` prerelease with it on every
push to main. Verified: the kit build in a fresh clone gives a ROM with the same
SHA-1 as the developer's.

**Windows without WSL (27 Nov 2026).** At the owner's request every build and
test runs natively on Windows, in [MSYS2](https://www.msys2.org); WSL is no
longer used (Linux still builds the same way). Why it had been WSL: upstream's
build is GNU make with Unix shell recipes, `make bootstrap` compiles 2000-era
compilers that assume POSIX, and the desktop spike was Linux-only.
`scripts/msys2/env.sh` makes upstream's build work with no change to its files:
the host tools by UCRT64 GCC with `scripts/msys2/compat.h` force-included
(`mkdir`, a replacing `rename`) and binary stdio, plus copies without `.exe` for
make; the compilers by MSYS GCC (POSIX) with a `stab.h` and two libiberty
switches; a `sha256sum` that prints the Linux format for upstream's source pins;
git symbolic links made after the clone. `scripts/msys2.ps1` replaces `wsl.ps1`
for every `.ps1` script (build, smoke, export, upstream); the smoke drivers are
built with UCRT64's libmgba (`scripts/smoke/env.sh`: Windows `/tmp` is
`C:\tmp`; DLLs that System32 shadows are copied beside the driver).
Verified: on Windows the ROM is byte-identical to the WSL build (SHA-1
`e003f9c9...`), from a fresh clone through `build.ps1` too; `smoke.ps1
fight.txt` runs on Windows; patch 0047 (below) builds the desktop program.

## Workflow

| Task | How |
|---|---|
| Set up from scratch | `.\build.ps1` on Windows (MSYS2), `bash scripts/build.sh` on Linux (clone, patches, compilers, build) |
| Build | `powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1` (ROM to `build\tbs-en.gba`; `-Native` for the desktop build) |
| Edit | work in the work directory (`work/alchemy`), branch `arena`, and commit there (MSYS2's git: it keeps LF) |
| Save the work | `scripts\export-patches.ps1`, then commit this repo |
| Try a newer upstream | `scripts\try-upstream.ps1` (trial rebase, build, smoke), then `scripts\update-upstream.ps1 -Apply`; see `docs/WORKFLOW.md` |

Upstream's `make compare-*` checks no longer pass. They compare against the
original ROM bytes, and the romhack changes them on purpose.

## Upstream moves

- **`0033cb64ef` to `a87775874b` (27 Nov 2026).** Upstream finished naming The
  Broken Seal (and decompiled The Lost Age), renaming most symbols and changing the
  layout, so the 45 patches were re-applied by hand rather than rebased. The logic
  of every patch is unchanged; only names and places moved:
  - Headers lost `module/` (`include/game/game.h`), and ours moved to
    `include/arena/`. Unity parts are flattened (`src/battle/battle_setup.c`) and
    ours sit beside them. `main.ld` and `objects.tsv` became `games/tbs/ld_script.ld`
    (bank starts are `#define`s per edition; `arena_cups` is a line in `.rom_tail`).
    Far-call tables are `src/gamepak/far_call/*.s` (lower case); the per-overlay
    import lists are gone (`imports.inc` rows are `export Name, NameFar`, and each
    overlay's table is derived from what it uses).
  - Renames in our code: `gMainRoutineWork` to `gMainRoutineState` (coins are
    `holdings.coins`, the units are `gCharacterUnits`), `gBattleWork` to
    `gBattleState`, `gMenuWork` to `gMenuState` (`figures`, `figureX`), `atk/def/agi`
    to `attack/defense/agility`, `LOBBY_*` to `BATTLE_ARENA_*`, `Actor_SetAngleToward`
    to `Actor_FaceActor`, `FieldMessage_ShowAtActor` to `Event_OpenMessage`,
    `ShopWork` to `ShopState` (`mode` is `cursorFrames`), `WindowSprite.sentinel` to
    `depth`, `BATTLE_CHARACTER(x)` to `SPRITE_BATTLE_ISAAC` and so on.
  - The data tables (patches 18 to 22) are designated now (`[ABILITY_CURE] = {`), so
    they were regenerated from the old arena ROM's bytes rather than merged, with
    upstream's names for every value; rows Reloaded fills that are blank in stock
    were added. Actor placements use `ACTOR_PLACEMENT(...)` and sprite names.
  - Sprite rows: decimal scales, and the characters' battle sheets are
    `battle_isaac.png` and so on (was `spr_300`), which `gen-opponent-sprites.py` now
    reads; animation files are upstream's row-per-command TSV, which
    `gen-trophy-sprites.py` now writes.
  - Checked: the new build's main image matches the old arena ROM byte for byte in
    every sized symbol (2,692, all the data tables and the text included) except
    three whose only change is an address in a literal pool and one compare that is
    now unsigned (coins are `u32`). In the two overlays we change, every function is
    the same instruction for instruction apart from branch targets and pointers,
    except `BattleArena_PeerIsOtherGame` and `ArenaBoot_NewGame`, which read the same
    memory through upstream's new names (`gSerialPeerPayloads[n].payload`,
    `gCharacterUnits`). The lobby's actor placements are identical.
  - Each patch was also built on its own: 42 of 45 build. Patches 0032 to 0034 stop
    at `sprite pictures have wrong dimensions`, because they expect 16 x 32 trophy
    art and `gen-trophy-sprites.py` now draws the 16 x 16 cups of 0035. That was
    already so before the move. No smoke test was run (no emulator in the cloud).

## How the hack is arranged

**Our code lives in our own files; upstream's files get hooks.** The patches add
these files and edit upstream's only where they must (about 115 lines of hooks
and table rows, plus the `en.po` messages):

| File | What |
|---|---|
| `include/arena_config.h` | the switches `ARENA_BOOT`, `ARENA_LADDER`, `ARENA_TRAINING`, `ARENA_PAUSE_MENU` (define one as 0 to take that part out) |
| `include/arena/arena.h` | what our files export to each other |
| `include/arena/arena_cups.h` | the cups' counts and structs (generated by `scripts/gen-cups.py`) |
| `src/scene/arena_boot.c` | New Game into the arena (included at the end of `file_screen.c`, the FileScreen overlay) |
| `src/battle/arena_ladder.c` | the team ladder (a part of `battle.c`) |
| `src/battle/arena_cups.c` | the cups' teams (its own object, a line in `ld_script.ld`'s `.rom_tail`) |
| `src/window/arena_icon_menu.c` | the shop-style icon menu (a part of `screens.c`) |
| `src/shop/arena_shop.c` | the member picker and the stat, Djinn and Psynergy counters (a part of `shop.c`) |
| `src/scene/arena_menu.c` | the attendant's and the manager's menus (included at the end of `battle_arena.c`, the BattleArena overlay) |
| `src/window/arena_save.c` | saving in the arena (a part of `screens.c`) |
| `src/scene/arena_series.c` | the series flow: give up, round reports, clearing (included in `battle_arena.c`, which it needs for its statics) |

Some upstream objects are unity builds ("Part of shop.c"): new code for them goes
in a new part file included from the parent, not in a new object. Since upstream
`a87775874b` the parts sit beside the parent (`src/shop/shop_stock.c`, not
`src/shop/shop/stock.c`), so ours do too (`src/shop/arena_shop.c`). Hooks that stay
in upstream files: `file_screen.c`, `battle_formation.c`, `battle_arena.c`,
`screens_save.c`, `window_settings_menu.c`, `field_sequence_run.c`, one include each
in `battle.c`, `shop.c`, `screens.c`, the far-call rows (`far_call/window.s`,
`far_call/shop.s`, `far_call/game.s`), the overlay import rows (`imports.inc`; each
overlay's own import table is derived from it), the sprite rows (`sprites.tsv`,
`layout.tsv`), the `arena_cups` line and the bank starts in `ld_script.ld`.

## The patches

Each is one layer, in order; each builds on its own.

### 1. The switches and the header our files share
- Patch: `0001-Arena-the-switches-and-the-header-our-files-share.patch`
- Files: `include/arena_config.h`, `include/module/arena.h` (new).
- No behaviour. Every hook includes `arena_config.h`, so the switches are in one
  place. `arena.h` is where our files declare what they share, so upstream's
  headers stay as they are.

### 2. The messages for the arena's menus
- Patch: `0002-Arena-the-messages-for-the-arena-s-menus.patch`
- Files: `text/en.po` (the `MsgArena*` messages, appended).
- Why messages: text drawn from C strings uses a different, monospaced font and
  does not wrap. Messages draw in the game's own font. Numbers and names go
  through messages too: `MsgArenaNumber` (`{argument_signed_number}`) and
  `MsgArenaName` (`{argument_actor_name:1}`), with `MessageArgument_Push` before
  the draw. The win report is the attendant saying `MsgArenaVictory`. Icon-menu
  labels are *consecutive* messages (`IconMenu_Center` takes a base).
- **Editions:** only `en.po` has them. The other five `.po` files are untouched,
  so those editions do not build (the code names messages they lack).
- Message keys must be contiguous from 0 (`validateCatalog` in
  `tools/ags-text/catalog.c`); new messages go at the end and `MsgEnd` moves up
  with them. `X-Alchemy-Symbol-Count` is the glyph alphabet, not a message count.
- There is no cursor or up-arrow glyph in any message, so the names say "Up".

### 3. New Game boots into the Battle Arena
- Patch: `0003-Arena-New-Game-boots-straight-into-the-Battle-Arena.patch`
- Files: `scene/file_screen.c` (a hook), `scene/arena_boot.c`,
  `scene/import/file_screen.s` (imports `Unit_LevelUpTo`, `Unit_Calculate`),
  `objects.tsv`.
- Switch: `ARENA_BOOT`.
- What: in the New Game branch, after `MainRoutineWork_InitializeDefaults`,
  `ArenaBoot_NewGame` adds Garet, Mia and Ivan, levels all four to 30, gives
  1500 coins, sets `FLAG_IN_BATTLE_ARENA` and sends the game to
  `SceneId_BattleArena` (the stock Battle option's destination). No save file is
  read or written, and there is no Battle option in this flow.
- It also sets `restartScene` and `restartEntrance` to the arena, so Continue on a
  file saved by another build of the ROM (every rebuild is one) lands in the
  arena instead of at a Sanctum.
- Overlay imports: overlays reach only functions listed in
  `scene/import/<scene>.s`.
- Port notes: the file screen and the arena are separate overlays; a `tla` port
  needs the equivalent scene names.

### 4. Team ladder replaces level-matched monster battles
- Patch: `0004-Arena-a-team-ladder-replaces-level-matched-monster-b.patch`
- Files: `battle/battle/arena_ladder.c`, `battle/battle/formation.c` (hooks),
  `battle/battle.c` (one include).
- Switch: `ARENA_LADDER`.
- What: `gArenaLadder[12]` lists fixed mixed teams (rows of
  `game/enemy_table.c`) with a target level each. Under `FLAG_MONSTER_BATTLE`,
  `BattleFormation_BuildEnemyList` takes the team for the series' win count
  (`gMainRoutineWork.linkTallies[3]`, the arena's monster streak) instead of
  calling `BattleFormation_SelectLevelMatchedCandidate`. Past the last rung it
  fights the last again, a level stronger for each win. Enemies are levelled by
  the existing `BattleEnemy_AdjustLevel` through `levelAdjustment`.
- Limits: a small enemy uses one of six sprite slots and any other two
  (`BattleSprite_IsSmall`); keep every rung within six. Rungs 1 to 3 are
  play-tested; the rest are not, and round 3 spikes with a boss.
- Port notes: formation and enemy rows differ in The Lost Age; re-pick the teams
  from its `enemy_table.c`.

### 5. The shop-style icon menu and the party manager's screens
- Patch: `0005-Arena-the-shop-style-icon-menu-and-the-party-manager.patch`
- Files: `window/screens/arena_icon_menu.c`, `shop/shop/arena_shop.c`,
  `gamepak/far_call/WINDOW.S` and `SHOP.S` (one or two exports each),
  `shop/shop.c` and `window/screens.c` (one include each), `main.ld`.
- Why in the main image: these use private state (the shop's work block, the
  icon menu) and have no far-call stubs, so an overlay cannot drive them. They
  sit beside that state and are exported.
- `ArenaMenu_IconChoose(prompt, icons, labelBase, count)`: the prompt opens as a
  message window the way `Shop_ShowKeeperMessage` does
  (`Message_OpenWindow(prompt, 5, 0, 0x22)`), then `IconMenu_Open`/`AddIcon`/
  `Center` (tile row 17) and the stock `IconMenu_Run`. The label is `labelBase`
  plus the position. **Keep icon rows to four**: five or more left the prompt's
  window without its text (VRAM cache pressure). `COMMAND_ICON_EQUIP` does not
  draw in the arena; `COMMAND_ICON_ATTACK` does.
- `ItemPicker_ChooseMember(mode)`: the shops' strip of walking figures, then what
  to show beside it. Modes: 0 items (as the shops' Sell), 1 Djinn, 2 Psynergy,
  3 status. Djinn and Psynergy and status share a 30 by 10 tile panel across the
  top (224 by 64 pixels inside, first pixel at screen 8, 8; 11 tiles tall); no
  coins window in those modes.
  - Djinn: an animated figure and the name, three columns of 16-pixel rows (12
    shown). The figure is an actor `Sprite` (ids 90 to 93, one per element,
    animation 2 for a set Djinni), not per Djinni; it needs
    `Render_ApplyProjectedPlacement` every frame, at scale `0xb000`, placed by
    its feet (x the cell's icon centre, y the bottom of the cell). A sprite that
    cannot be created leaves the element's icon tile (`0x5001` plus element).
  - Psynergy: a 16-pixel ability icon
    (`WindowSprite_CreateFromResource(ICON_KIND_ABILITY, ...)`, sentinel 252 as
    the shops do) and the name, two columns of four rows (8 shown).
  - Status: a copy of the Status screen's top rows, not a call, because
    `ItemMenu_DrawMemberStatus` reads the field menu's work and the shop's work
    holds the same bytes as something else. Conditions are not shown, only
    "Normal".
  - Tile text snaps to an 8-pixel row: a 16-pixel row puts the name at y + 8 and
    the icon at y + 4, as the Status screen does.
- `ArenaShop_Run(kind, unitId)`: counters built like `Shop_SelectBuy`: the stock
  row (seven a page, page arrows, a price tag from `Shop_CreatePriceSprite`), the
  hand cursor (`MenuCursor_Place`), the name/price window (as
  `Shop_DrawItemPrice`), the coins window (`Shop_DrawMoney`) and the description
  (`Shop_DrawMessage`), with `MsgWhatWouldYouLike`. Left/Right move one with wrap,
  Up/Down a page, A buys, B leaves. Kinds: 0 Psynergy, 1 Djinn, 2 stats.
  - Psynergy: ability icons, the chosen one swelling as in the shops; the
    description is `MsgAbilityDescription` plus the ability id; price 150 plus 50
    for each PP of cost.
  - Djinn: the element's animated figure; the description is the Djinni's
    ability (`ABILITY_DJINNI_FIRST` plus its number); 500 coins each.
  - Stats: HP (+20), PP (+10), Attack, Defense and Agility (+5), Luck (+1). Each
    entry uses the icon of the item that raises that stat for good, `<stat> Up`
    for its name and "Raises X by n. Now m." for its description (the two numbers
    pushed with `MessageArgument_PushFar` just before the draw). Prices scale with
    the character's base stat (`ArenaStat_Cost`). At a stat's cap the price window
    says MAX and a purchase does nothing. Stats add to the unit's `base*` fields
    and call `Unit_Calculate`; Psynergy goes through `Unit_LearnPsynergy`.
- **Bank size:** the shop code is in bank `rom_main_06`, which had 114 bytes to
  spare and overflowed by about 2 KB (`cannot move location counter backwards` at
  `main.ld`). Bank 07's start moved from `0x080b5000` to `0x080b6000` for
  `tbs-en` (it had 5 KB free). Check the slack in `out/tbs-en/tbs-en.map` before
  adding code to a bank.
- `gMenuWork` is shared: the shop's `ShopWork` and the field menu's work occupy
  the same block, so shop code must not call menu-bank functions that read the
  other layout.
- Not done: custom icon art (the game's command icons are fixed graphics with
  fixed names, so some do not suit their label).
- Port notes: ability and Djinn ids, the sprite ids for the figures and the
  bank layout all need checking in The Lost Age.

### 6. The attendant's and the party manager's menus
- Patch: `0006-Arena-the-attendant-s-and-the-party-manager-s-menus.patch`
- Files: `scene/arena_menu.c` (new object `3cb`), `scene/battle_arena.c` (hooks),
  `scene/import/battle_arena.s`, `system/overlay/imports.inc`, `objects.tsv`.
- Switch: `ARENA_TRAINING`.
- Attendant (`BattleArena_ChooseBattleMode` hook): `ArenaMenu_AttendantMode` asks
  Solo or Multiplayer, then for Solo the tournament. Solo takes the stock "start a
  monster series" branch, Multiplayer the stock "wait for a link" branch; the
  stock yes/no question is skipped (`answer` is set from the menu). It is not
  asked when a series is already running. The Monster Gauntlet (`gArenaLadder`)
  is the only tournament; a second needs a way for the battle code
  (`ArenaLadder_Select`) to know which one was chosen, for example a game flag
  byte.
- Party manager (`BattleArena_PartyManager`): replaces the talk trigger of
  `ACTOR_LINKED_WINS_TELLER`, the man to the right of the counter (the linked-win
  reporting is no longer reachable). Characters (the status panel and the stat
  counter), Djinn, Psynergy, and Items, which opens the real `Shop_Run` on Xian's
  weapon, armor and item stock rows (16 to 18). The party is healed on the way
  out, since stats and gear may have changed.
- Wins: after a monster win (`BattleArena_RunRoundResult`) the attendant says
  `MsgArenaVictory` with the coins won, 200 plus 100 for each earlier win in the
  series, and the party is healed (`Party_RestoreHpPp(1)`).
- Overlay imports: functions the new code calls need a row in `imports.inc`
  (their far stubs mostly existed: `Unit_LearnPsynergy`, `Window_ClearInteriorTiles`,
  `Sprite_Create`, ...) and in `import/battle_arena.s`. Scene overlays have no
  string literals or static data of their own: use global `const` arrays.
- The list screens call `Window_ClearInteriorTiles` before every redraw; without
  it the previous draw showed through wherever new text was shorter. Canvas text
  (`Text_DrawString`, `Text_DrawNumber`) ignores it and uses a different font;
  use the tile calls.
- Actor ids such as `ACTOR_ATTENDANT` are defined inside `battle_arena.c`, so
  `arena_menu.c` takes them as parameters.
- Port notes: scene, actor and trigger names differ in The Lost Age.

### 7. Saving through the Pause menu
- Patch: `0007-Arena-saving-through-the-Pause-menu.patch`
- Switch: `ARENA_PAUSE_MENU`.
- Files: `field/field_sequence/run.c`, `window/window/settings_menu.c` (hooks),
  `window/screens/arena_save.c`, `window/screens/save.c` (hooks),
  `window/screens.c` (one include).
- The Start (Pause) menu already has Save your quest, Sleep and Change settings.
  Two things shut it in the arena: the field answers `MsgFieldPauseUnavailable`
  when `FLAG_IN_BATTLE_ARENA` is set (`run.c`), and `PauseMenu_Open`/`Choose` show
  only Change settings under that flag (`settings_menu.c`). Both are bypassed.
- Save is the game's own `Save_ToChosenFile` (file list, overwrite question). A
  save holds the whole game state, so base stats, Psynergy, Djinn, items and
  coins persist.
- `ArenaSave_Begin`/`ArenaSave_End` set `next`/`entrance` to the arena at
  `BATTLE_ARENA_FROM_FILE_SCREEN` for the write, then put both back. Without it a
  load enters with the last battle's entrance (`BATTLE_ARENA_AFTER_MONSTER_WIN`)
  and pays its reward again. (This patch also cleared `FLAG_MONSTER_BATTLE` for
  the write, so a load started a new series; patch 9 stopped that.)
- Loading: the title's Continue.
- History: an earlier attempt put Save in the party manager's menu. A fifth icon
  made the prompt's window open without its text, and a second attempt gave it a
  person to talk to; both were dropped for the Pause menu.

### 8. A series you can leave, give up, clear or lose
- Patch: `0008-Arena-a-series-you-can-leave-give-up-clear-or-lose.patch`
- Switch: `ARENA_TRAINING`.
- Files: `scene/arena_series.c` (new, a part of `battle_arena.c`),
  `scene/battle_arena.c` (hooks and the spawn row), `include/module/arena.h`
  (`ARENA_LADDER_COUNT`, now 12, shared with the ladder), `text/en.po` (three
  messages).
- A Gauntlet is twelve rounds. After a win (`BattleArena_RunRoundResult`) the
  attendant says "Round n of 12 won! Step into the circle when you are ready."
  and the series **keeps running**: the stock Yes/No (whose No ended the series) is
  gone. The player stands outside the circle, facing it, and steps in when ready,
  so the manager and its heal sit in between. The `BATTLE_ARENA_AFTER_MONSTER_WIN`
  spawn moved from inside the circle (z 200) to z 240, facing north: inside, the
  stock flow starts the next fight at once ("Good luck!").
- Talking to the attendant while `FLAG_MONSTER_BATTLE` is set asks "Round n of 12.
  Do you want to give up?" (`ArenaSeries_GiveUp`). Yes ends the series
  (`ArenaSeries_End`: the flag and win count cleared, "You won n battles.", the best
  streak kept); No says the stock "Good luck!". Not a loss: the losses tally is
  untouched. With no series running the attendant shows the Solo/Multiplayer menu.
- Clearing round 12 (`linkTallies[LINK_TALLY_MONSTER_STREAK]` reaches 12) is a win
  and ends the series with "You cleared the Monster Gauntlet! Congratulations!".
- A loss ends the series as before (stock loss line, losses tally, the standard
  spawn) and now restores the party to full HP and PP.
- The stock "record" write is skipped under this switch
  (`BattleArena_SaveMonsterBattleResults` returns at once). It writes 16 bytes of
  the file with its own saving messages into a "current file", which does not exist
  after a New Game. The tallies live in `gMainRoutineWork.linkTallies` and are saved
  with the game. Per-tournament stats are possible (the saved struct has unnamed
  spare bytes) and are on the roadmap.
- Traps found (also in `GOTCHAS.md`): ending a series before any fight must clear
  `FLAG_BATTLE_ARENA_PLAYER_AGREED` (which starting one sets) or the link poll
  reports "The link was disconnected."; a field message with two number blanks
  shows the first number twice, so "of 12" is in the message text and the code
  asserts the constant.
- Port notes: the attendant, trigger and flag names differ in The Lost Age; the
  spawn row and the circle position need checking there.

### 9. A series in progress is saved and resumed
- Patch: `0009-Arena-a-series-in-progress-is-saved-and-resumed.patch`
- Files: `window/screens/arena_save.c` only (a smaller `ArenaSaveState`).
- A series needs two things to survive a save, and both were already saved:
  `FLAG_MONSTER_BATTLE` is 0x173, a persistent game flag (the scene and area temp
  ranges start at 0x200 and are cleared on scene or area changes), and the win
  count (`linkTallies[3]`, the round) is in the saved `MainRoutineWork`. Patch 7
  cleared the flag for the write; this patch stops, so Continue resumes the
  Gauntlet at the same round and the attendant asks "Round n of 12. Do you want to
  give up?". The entrance is still overridden to the arena's door, so the last
  battle's reward is not replayed.
- It fixes a bug in patch 7: saving mid-series showed "The link was disconnected."
  (the flag was cleared for the write while `FLAG_BATTLE_ARENA_PLAYER_AGREED`, a
  scene temp flag that is saved raw, stayed set, which the link poll reads as a
  lost link).
- The tournament was not stored here (there was only one); patch 10 stores it.
- Smoke: `resume.txt` saves mid-series, restarts the console (the new `reset`
  driver command), chooses Continue, reads the tally and flag with `peek`, and
  talks to the attendant.

### 10. A second tournament: the Boss Rush, a tournament flag, no healing
- Patch: `0010-Arena-a-second-tournament-the-Boss-Rush-with-a-tourn.patch`
- Files: `include/module/arena.h` (the flag and the tournament macros),
  `battle/battle/arena_ladder.c` (a second ladder, a tournament-aware
  `ArenaLadder_Select`), `scene/arena_series.c`, `scene/arena_menu.c`,
  `text/en.po` (five messages).
- **The tournament flag.** `FLAG_ARENA_TOURNAMENT` is 0x7f8, a persistent byte flag
  (byte 0xff of `gGameFlagBytes`, read with `GameFlag_GetByteFar` in the main image
  and `FieldGameFlag_GetByte` in an overlay), so a save and Continue keep it. How it
  was chosen: persistent flags are those below 0x200 and 0x400 upward (0x200 to
  0x2ff are scene temps, 0x300 to 0x3ff area temps, cleared on a change). Every
  computed range was excluded: the Djinn (from 0x100), the Psynergy tints (0x148),
  the visited areas (0x180), the shop stock (0x400 plus a row, 35 rows),
  `ENEMY_DEFEATED_FLAG(classId)` (0x600 plus an enemy, `battle_internal.h`), and the
  clusters of story flags (0x800 to 0x9f0, 0xec0 to 0xfd7) with their offsets. The
  band 0x7f8 to 0x7ff has no name and no computed use anywhere in `games/tbs/src`
  or `include`. More bytes can be claimed downward from it; list them in `arena.h`.
- **The tournament menu** has two icons and labels (`MsgArenaTournamentGauntlet`
  and `MsgArenaTournamentBossRush`, consecutive). The Boss Rush uses the Summon icon
  (a dark silhouette, which suits a boss). The choice is written to the flag when
  Solo is chosen.
- **Per-tournament data.** `ARENA_ROUNDS(t)` gives 12 or 6 rounds; the ladder is
  `gArenaLadder` (12) or `gArenaBossRush` (6). The Boss Rush's rungs are bosses:
  Orc Lord and Lizard King, Manticore and Chimera, Tempest Lizard and Cerebus,
  Saturos and Menardi, Deadbeard and the Hydros Statue, then the Fusion Dragon
  alone, at target levels 14, 22, 30, 36, 41 and 45 (data only; not balanced).
  Rows are enemy ids less `ENEMY_ID_FIRST` (8).
- **Messages per tournament.** Each tournament has three consecutive messages (give
  up, next round, cleared), so `MsgArenaGiveUpPrompt + 3 * t + kind` finds them. The
  round count is in the text ("of 12", "of 6"), asserted against the macros in
  `arena_series.c`.
- **Healing is a tournament setting.** `ARENA_HEALS(t)` is false for the Boss Rush.
  `ArenaMenu_ShowWin` skips the heal after a win, and the manager's exit skips it
  while a series is running (outside a series it heals as before, so the manager
  cannot undo it mid-run). After a loss the party is restored as before. Without
  healing, the way to recover is items and the field menu's Cure.
- Smoke: `tournaments.txt`, `rungs_rush.txt`, `rush_round.txt` (HP carried into the
  next fight), `heal_round.txt` (the Gauntlet's contrast), `rush_manager.txt` (the
  manager's exit does not heal), `rush_clear.txt` and `resume_rush.txt`.
- Not done: the Boss Rush is not balanced (round 1 cannot be won by pressing A);
  per-tournament stats; the scripts that need a won round use a test trick (start as
  the Gauntlet's easy first team, then set the byte to the Boss Rush).
- Port notes: the flag byte, the tournament macros and the message layout port as
  they are; re-pick the bosses from the Lost Age's enemy table.

### 11. Isaac and Garet start with the Short Sword
- Patch: `0011-Arena-Isaac-and-Garet-start-with-the-Short-Sword-so-.patch`
- Files: `scene/arena_boot.c`, `scene/import/file_screen.s` (imports `Inventory_Equip`).
- A new game gives Isaac and Garet a Machete (`character_table.c`). While it is
  equipped the battle draws it as part of their own **prologue** sprites
  (`SPRITE_ISAAC_MACHETE`, `SPRITE_GARET_MACHETE`, no weapon overlay;
  `battle/placement.c`). The game swaps it for an equipped Short Sword when the
  prologue ends (`Party_EndChildhood`), which gives the normal sprites with the
  weapon drawn over them. The arena's New Game skips the prologue, so they stayed on
  the first sprites. `ArenaBoot_NewGame` now does that one swap for the two of them
  before it calculates their stats (Attack rises by 2: Isaac 146, Garet 129).
- Deliberately not done: the rest of `Party_EndChildhood` (300 coins, Move and
  Retreat for Isaac, Move for Garet, Mind Read for Ivan, a few story flags), so the
  Psynergy shop's stock and the coin economy are unchanged. `FLAG_CHILDHOOD` was
  already clear in the arena (checked with `peek`), so classes were never the cause.
- Port notes: the Lost Age has its own starting equipment and sprite special cases;
  look for the same kind of "drawn as part of the sprite" check.

### 12. Quitting before winning a round
- Patch: `0012-Arena-quitting-before-winning-a-round-says-Try-again.patch`
- Files: `scene/arena_series.c`, `text/en.po` (`MsgArenaTryAgain`).
- Giving up with no wins ends the series with "Try again next time!" instead of
  the stock "You won 0 battle." (its `{plural_suffix}` treats zero as singular):
  they did not want to compete, so the line is generic. With wins it is unchanged.

### 13. Linked battles are four a side
- Patch: `0013-Arena-linked-battles-are-four-a-side-ARENA_LINK4.patch`
- Switch: `ARENA_LINK4` (`arena_config.h`, on by default).
- Files: `scene/battle_arena.c` (the lobby sends and receives four unit records),
  `game/units.c` (the opponent's Djinn recovery table moves from enemy unit 3 to 4),
  `battle/battle/arena_link.c` (new: opponent layout and the half-size sprite map),
  hooks in `placement.c`, `battle.c`, `battle_internal.h`, `main.ld`, `sprites.tsv`,
  `layout.tsv`.
- A spike, proved with `scripts/smoke/link.c` (two consoles, lockstep): a 4v4 runs to
  a result, with Attack, Psynergy and a Djinn crossing the link. See `MULTIPLAYER.md`.
- Eight 64x64 characters fill sprite VRAM, so the opponents use 32x32 sheets made at
  build time (`scripts/gen-opponent-sprites.py`, run by `build.ps1`) with no weapon.
  The ROM grows 20 KB (`main.ld` start of the last region, `ROM_END_tbs` on the make line).
- Port notes: the Lost Age has eight characters; its party order and sprite ids differ.
  Tested since: Djinn recovery over several turns and a Summon (see `MULTIPLAYER.md`).

### 14. Say so when the linked opponent is another version
- Patch: `0014-Arena-say-so-when-the-linked-opponent-is-another-ver.patch`
- Switch: `ARENA_LINK4`. Files: `scene/battle_arena.c`, `text/en.po`
  (`MsgArenaLinkOtherGame`).
- The four-a-side build publishes its own lobby signature word (`BSA4`). While the
  player waits for an opponent, a partner with another word for a second (a stock game,
  or a build with another party size) makes the attendant say "Your opponent has a
  different version of the game!" and stop waiting, through the disconnect event. The
  stock side stays silent, since the stock lobby only leaves such a console out.
- Port notes: only the English signature is changed; other editions do not build.

### 15. The Reloaded engine rules: level-up, ailments, damage
- Patch: `0015-Arena-the-Reloaded-engine-rules-level-up-ailments-an.patch`
- Switches: `ARENA_RULES_LEVELUP`, `ARENA_RULES_AILMENTS`, `ARENA_RULES_DAMAGE`
  (`arena_config.h`), **on by default** (patch 16); they run over the stock tables until the
  rebalance's data is ported.
- Files: `game/game/arena_rules.c` (new part of game.c: the level gain and the effect
  rate tables), hooks in `levels.c`, `battle_arithmetic.c` and `battle/battle/ability.c`.
- See `RELOADED.md` (the decision) and `RELOADED-ENGINE.md` (each rule, how it was
  checked, and the code changes still to decode). Level-up is checked against the
  rebalance's own level 99 stats; bosses (luck 40 and up) are immune to most ailments
  in its table, which we can edit.
- Port notes: the Lost Age has its own patch (v1.83) and eight characters; the same rules
  apply, with different addresses.

### 16. New games start at level 50, the Reloaded rules on
- Patch: `0016-Arena-new-games-start-at-level-50-and-the-Reloaded-e.patch`
- `ARENA_START_LEVEL` 50 (`module/arena.h`, was a literal 30 in `scene/arena_boot.c`), and
  the three `ARENA_RULES_*` switches default to on.
- Psynergy is learnt by class and level (the last at 54 in the stock table), so level 50
  opens every pool and the Djinn alone decide the class.
- Checked: a New Game's base stats at level 50 equal the closed form of the level-up rule
  with the game's own growth curves, for all four characters (HP, PP, attack, defense,
  agility, luck); a Gauntlet battle runs to victory.
- Existing saves keep their stats; only a New Game levels up.

### 17. More Reloaded engine rules: guard, heal, revive, effect ids, stages, recovery
- Patch: `0017-Arena-more-Reloaded-engine-rules-guard-heal-revive-e.patch`
- Switches (`arena_config.h`, all on): `ARENA_RULES_GUARD`, `_HEAL`, `_REVIVE`,
  `_EFFECT_IDS`, `_DURATIONS`, `_STAGES`, `_RECOVERY`, `_STATUS`, `_CLASS20`, `_CAPS`,
  `_ITEMS`, `_SUMMON_TURNS`; `ARENA_RULES_AILMENTS` also sums the Ailment attribute.
- Files: short hooks in `battle/battle/ability.c`, `action.c`, `setup.c`, `turn_end.c`,
  `game/game/units.c`, `battle_arithmetic.c`, `menu/menu/use.c`,
  `window/screens/battle_status.c`; `BattleWork.arenaTurn` (the byte no stock code named).
- Each rule, its address in the original and how it was checked: `RELOADED-ENGINE.md`.
  What is deliberately not ported (UI layout, graphics resources) is listed there too.
- **Needs the data port**: `_EFFECT_IDS` (ability and enemy effect ids) and `_CLASS20`
  (class multipliers doubled) change the meaning of data; on stock data Confuse acts as
  Delude and class stats halve. `_REVIVE` keeps stock amounts for an ability of power 0.
- **Design changes the rules make**: summons wait for turn 2 or 3 (`_SUMMON_TURNS`), a
  deluded unit cannot unleash, Total Defense takes a third, Defense stages are stronger.
- Checked: built with every switch 0 and every switch 1, a Gauntlet battle fought both
  ways, the turn counter read in a battle (`scripts/smoke/rules_turn.txt`), and several
  rebuilt functions compared with the patched original.

### 18 to 26. The Reloaded data port
The data of the Golden Sun Reloaded rebalance (v1.83a; credit: its authors, forum topic
2779, in each table's header) written into our tables, so the engine rules of patches 15
to 17 have the data they were made for. One converter, `scripts/port-reloaded-tables.py`,
read the IPS and an unmodified build and rewrote the fields that differ (rows, comments and
layout kept, named constants where our headers have them); **the source no longer depends
on the patch**. Switches stay as they were (`ARENA_RULES_*`); with the data in, the
stock-data caveats of patch 17 (Isaac's HP halved, Confuse as Delude) are gone.

| Patch | Layer | What changed |
|---|---|---|
| 18 `Reloaded-ability-data` | `ability_table.c`, `arena_config.h` | 292 of 519 rows: power, PP cost, ranges, effects; abilities 23 and 81 to 83 are new (Jupiter damage); `ARENA_EFFECT_*` names for the effect ids (36 to 41, 43, 54) that the stock enum names badly |
| 19 `Reloaded-class-data` | `class_table.c`, `character.h`, `ability.c` | 96 of 203 rows: the six multipliers in twentieths (CLASS20), Psynergy and learning levels, vulnerabilities; **`ClassDefinition.weakEffects[3]` is now the field `ward`** (struct size unchanged) |
| 20 `Reloaded-item-data` | `item_table.c` | 133 of 324 rows: weapons, armour, accessories, prices, unleashes, healing items, effect 24 (Ailment) |
| 21 `Reloaded-enemy-data` | `enemy_table.c`, `element_table.c` | 159 of 165 enemy rows (stats, Psynergy sets, weaknesses by the aliased ids, drops) and 41 of 44 element presets |
| 22 `Reloaded-growth-curves` | `character_table.c`, `djinn_table.c` | the 5 characters with curves (level 99 stats equal the workbook's) and 28 of 80 Djinn |
| 23 `Reloaded-battle-animations` | `ability_staging.c` | 33 of 519 entries of `gAbilityBattleEffects`: the new abilities and the variants |
| 24 `Reloaded-text` | `text/en.po`, table comments | 227 messages decoded from the patch's message archive (names, descriptions with the new numbers); the tables' `// Name` comments follow |
| 25 `Psynergy shop prices` | `arena_shop.c` | the shop kept a copy of each spell's PP cost; it now asks the ability table |
| 26 `lobby signature` | `battle_arena.c` | the signature word is `BSR4` when the Reloaded rules are on (`BSA4` before): consoles with different rules do not link |

- **How it was checked**: `scripts/table-check.py` compares every table of our built ROM
  with the stock ROM with the IPS applied in memory: **0 of 519 abilities, 203 classes, 324
  items, 165 enemies (bytes 30 to 39 aside, see below), 44 presets, 8 characters, 80 Djinn
  and 519 battle effects differ**. The message archive of our ROM equals the patched stock's
  in all 10,723 stock messages. Spot checks against the workbooks (`workbook-check.py`):
  96 spells (PP and power) all but the nine explained ones, 39 weapons and 53 armours
  (price and bonus) all but four that are The Lost Age's, 93 class rows (88 equal; five differ by one twentieth in one stat, the sheet's rounding or an edit after it); level 99 stats for
  Isaac, Garet, Ivan and Mia equal the "Lv99 Character Stats" sheet. Built, and the
  smokes `stats`, `battle`, `win`, `psynergy`, `manager`, `items`, `djinn`, `rungs`, `rules_turn`
  looked at.
- **Not ported (listed so nobody looks for it)**: enemy bytes 30 to 39 of 11 rows (bosses
  and Mimics: the patch writes small numbers there, which no code of the patched game
  reads that we found); graphics (the Psynergy icons it redraws, menu panels); `gFormations`
  (8 bytes), `gBattleSprites` (one entry), shop stock (`sStockTable`), inn prices,
  `gItem_ArtifactSlotTable`. The changelog's "non-overworld Djinn can't escape" is probably
  in `gFormations` (not confirmed) and is not ported.
- **Arena code that reads these tables**: `arena_shop.c` (fixed, patch 25); `arena_ladder.c`
  keys on enemy rows, which the patch does not reorder, so every rung still shows the same
  monsters, but their stats are the story game's retune: at level 50 the party is far ahead
  of the early rungs (a Skeleton hits for about 10), a balance pass for later.

### 28. No win streak after a cup, no Game Tickets
- Patch: `0028-Arena-no-win-streak-after-a-cup-and-the-shops-give-n.patch`
- The attendant no longer tells the streak when a series ends (the best is kept for the endless
  challenge); the shops give no Game Ticket after a purchase (`Shop_BuySpecialItem`).

### 29. Equipment-only cup rewards, and the Djinn reset after a fight
- Patch: `0029-Arena-cup-rewards-are-equipment-only-more-of-it-and-.patch`
- Cup rewards are gear only; more of it (the Unicorn Ring, and drops of the cup's enemies, listed
  by `scripts/cup-drops.py`). After each fight every Djinni is set again and the party's
  recovery list is emptied (`ArenaMenu_RestoreDjinn`). Checked with `scripts/smoke/djinn_reset.txt`
  (a Djinni poked onto standby is set again after the win) and `cup_reward_item.txt` (Fur Coat).

### 30. Cup gear spread over each cup's whole stretch of the story
- Patch: `0030-Arena-cup-gear-is-spread-over-the-whole-story-stretc.patch`
- A cup pays the equipment of everything between the previous cup's boss dungeon and its own
  (chests, gifts, and the rare drops of the stretch's mobs), in story order, at most two a
  round, each piece dearer than the earlier one of its type. The stretch table is
  `scripts/cupstretch.py` (scenes in story order and encounter regions per cup); `cup-gear.py
  --equip` and `cup-drops.py` list by it. Added: Vambrace (Altin), Turtle Boots (Lunpa), Lure
  Cap, Lucky Cap, Thunder Crown, Dragon Scales and Gaia Blade (Lighthouse); the Lighthouse
  gear now runs over rounds 1 to 9. 47 of the 64 reward flags are used. Checked with
  `cup_reward_item.txt` (Fur Coat, round 5) and `cup_reward_item2.txt` (Lighthouse round 6:
  Feathered Robe and Asura's Armor, once). Left out: Colosso prizes (weak) and Bandit's Sword.
  The story position of Vault, Vault Cave, Hammet Palace and Xian is a guess (marked in
  `cupstretch.py`).

## Dropped on the way

- The first training menu was a full-screen canvas-text window with its own list
  screens, then paged icon grids. They were replaced by the shop-style counters
  in layer 5 once it was clear the shops are the model. The original thirteen
  chronological patches are in this repo's history: `patches/tbs/` at commit
  `01a3234`, the one before the re-slice (the branch that held them in `~/alchemy`
  has been deleted).

## 27. The cup framework (patch 0027)

Implements docs/CUP-SPEC.md (owner's revision). **A cup is data** and never sets the
party or its level.

- **Source of truth: `scripts/cupdata.py`.** `scripts/gen-cups.py` (run in WSL) writes
  `include/module/arena_cups.h`, `src/battle/arena_cups.c` (teams; its own object, row in
  `objects.tsv`, `rom_tail_00`, because bank 07 had no room), `src/scene/arena_cup_info.inc`
  (info, rewards, shop rows; included by `arena_menu.c`), `src/shop/shop/arena_djinn_gate.inc`
  and the message block at the end of `text/en.po` (between the GENERATED CUPS comments:
  keep it last). `scripts/cup-check.py` verifies enemy ids, sprite slots (six), the Djinn
  (each obtained once) and items; `scripts/cup-gear.py` lists chests by cup.
- **Cups:** 0 to 6 the main cups A Tret, B Mercury, C Mogall, D Altin, E Tolbi, F Lunpa,
  G Lighthouse; 7 Boss Rush (side, opens after G); 8 Crossbone Isle (side, Deadbeard).
  The Monster Gauntlet is gone. Old saves' tournament byte 0 or 1 now names other cups.
- **State:** `FLAG_ARENA_PROGRESS` 0x7f0, `FLAG_ARENA_SIDE_CLEARED` 0x7e8, reward bits
  0x7a0 to 0x7df (35 used). Persistent; the Pause-menu save keeps them.
- **Attendant:** Solo then Next cup / Replay / Side cups (icon rows of at most four; Early
  and Later groups when more than four are replayable), "Enter the X Cup?", Yes starts.
  Only open cups are offered. The counter-style list of the spec was not built.
- **First clear of a main cup:** the attendant's scene (what opens), the party raised to
  the cup's level (`Unit_LevelUpTo`, never down), progress advances. Replays only
  congratulate. Rewards (Djinni won in a round, chest gear) are given once, after the round.
- **Manager:** Djinn counter lists only Djinn on sale (4 at the start, more per cup);
  item shops follow the last cup cleared; the Psynergy shop is removed. New Game is level 10.
- `main.ld` unchanged. Item shop rows other than Xian's were not visited in the arena.

## 31. Onboarding: the greeter's introduction (patch 0031)

- **Behaviour:** the first time on a save that the player talks to the greeter
  (`ACTOR_GREETER`, sprite 0x6c at (192, 272), beside the New Game spawn), she shows
  `MsgArenaGreeterIntro1` and `2`, three pages each: cups one region at a time; talk to the
  girl in the circle, choose Solo, enter the first cup; a win makes the party stronger and
  puts new Djinn on sale at the party manager; shops and the next cup open, older cups can be
  replayed; gear is found as cup rewards, side cups follow the main line; Multiplayer in the
  circle for two players. After that she says her stock welcome.
- **State:** `FLAG_ARENA_ONBOARDED` = 0x7e0, the byte at index 0xfc (verified free in
  `flags.h`, GOTCHAS and CUP-SPEC 5.1). Set when the second message ends; `ArenaBoot_NewGame`
  clears it. A Pause-menu save keeps it (`resume.txt` peeks it).
- **Code:** `BattleArena_TalkToGreeter` in `battle_arena.c`, switch `ARENA_ONBOARDING`
  (`arena_config.h`, default on). The two messages sit above the generated cup block in
  `en.po`, which therefore moved by two ids; `gen-cups.py` was re-run.
- **Not done:** no automatic start when the player walks near her; the scene's step triggers
  are tile areas by id and the talk is enough. In a smoke run the A press that starts New Game
  also talks to her, which is why `to_lobby.txt` now taps three more times.

## 32. Trophies in the lobby (patch 0032)

- **Behaviour:** one trophy actor per cup (nine), in a row along the ledge above the entrance
  pits (z 268; x 120 to 174 and 240 to 308, the entrance lane between), each placed when its
  flag is set. Bronze (cups 1, 2), silver (3, 4), gold (5, 6), crowned gold (7), blue (the two
  side cups). The lane in front of the counters stays walkable (`trophies_reach.txt`).
- **State:** `FLAG_ARENA_TROPHY_FIRST` = 0x790, bit n = cup n has been cleared (0x790 to 0x798;
  0x790 to 0x79f claimed), set in `ArenaSeries_Cleared` at the first clear. Not derived for
  older saves (new saves only).
- **Art:** `scripts/gen-trophy-sprites.py` (run by `build.ps1`; outputs git-excluded)
  makes `spr_309` to `313`, 16 x 32, one picture, the field sprites' palette; rows in
  `sprites.tsv`, `layout.tsv`. 32 x 32 sprites were tried first and exhausted the sprite VRAM
  cache: the first line of message windows drew as noise. With 9 trophies plus both NPCs at
  16 x 32 text is clean, but the margin is unknown; the lobby shows 28 placed rows of 58.
- **Rows:** `ACTOR_TROPHY_FIRST` to `ACTOR_TROPHY_LAST`, added to both placement tables before
  the party rows (party rows have sprite ids below 8 and take no placed id). Not shared sprites
  (`ACTOR_PLACEMENT_SHARE_PREVIOUS_SPRITE` dereferences the previous actor unchecked).

## 33. Champion and scout (patch 0033)

- Placed actors `ACTOR_CHAMPION` (sprite 0x71, after cup 7) and `ACTOR_SCOUT` (0x87, after cup
  3) beside the door, conditioned on the trophy flags. Talk is a `MSGNO` trigger row, no
  handler: `MsgArenaChampion` and `MsgArenaScout` (2 pages each) above the generated cups
  block; `gen-cups.py` re-run (ids moved by two). Test: `npcs.txt`, `npc_scout.txt`.

## 34. The file list shows cups (patch 0034)

- `SaveFileSummary.djinn[4]` is now `cups[4]`: cups cleared per tier (bronze 0-1, silver 2-3,
  gold 4-6, side cups), counted by `Save_BuildFileSummary` from the trophy flags. The file
  list draws four trophy sprites (309, 310, 311, 313) over two-digit counts; none for a tier
  at 0, no window when all are 0. Functions renamed `FileList_*TrophySprites/Counts`. Same code
  for Continue and the Pause-menu Save. No paging (the four tiers need none; L and R are free
  in the list if wanted). Tests: `filelist_cups.txt`, `filelist_cups_all.txt`.

## 36. Display cases in the lower wings (patch 0036)

- **Behaviour:** nine always-present display cases (sprite 314, 16 x 32, art by
  `gen-trophy-sprites.py`: wooden frame, glass, low plinth) stand in a row along the south edge
  of the two lower wings: four on the left (x 70, 88, 106, 124) and five on the right (x 303,
  318, 333, 348, 363), z 280. Left = main cups 1 to 4, right = main cups 5 to 7 and the two side
  cups. The nine trophy actors moved into them (the old row above the pits is gone); an empty
  case is a goal, a won cup shows inside the glass.
- **Rows:** the cases are the last nine rows of both placement tables (`ACTOR_CASE_FIRST` on,
  after the party rows) so no enum number changed. The first case loads the sprite and the other
  eight use `ACTOR_PLACEMENT_SHARE_PREVIOUS_SPRITE`; with 9 separate loads the champion's
  first message line drew as noise again, with sharing it is clean. No talk.
- **Depth:** actors sort by z in coarse steps (about 8 pixels: z 285 against 284 tied and the case
  hid the trophy), and `height` lifts the picture without changing the sort. So the trophy is at
  z 288 with height 7 (drawn 4 pixels above the case's foot, in front), the case at z 280. Do not
  put a case at z 270: the map's barrels (z <= 262, x 71 to 88 and 340 to 368) push it away.
- **Moved NPCs:** only the wary visitor (sprite 0x74, was (72, 288) in the corner) moved, to (84, 124), the upper left landing, in both tables, same row (patch 0037; (172, 228) beside the attendant blocked the link script's route to her and the 4v4 never started). The man at (104, 248) and the girl at (328, 248) stand
  above the cases and stay. The right wing's last case must not be right of x 363.
- Sprite memory: one extra 16 x 32 picture; text windows clean in `onboarding.txt`, `npcs.txt`.
- Tests: `cases_0/3/9.txt` (walk into both wings; `build\smoke\shots\cases_N.png` joins the left
  and right views, `scripts/compose-shots.py`). Port notes: depth and sharing rules above.

## 38. A trophy appears at once after the first clear (patch 0038)

- `ArenaSeries_Cleared` sets the trophy flag and then calls `Event_SpawnActorPlacements` on the
  scene's table (`gFieldWork->tables[1]`, from `ACTOR_FIRST_PLACED`): it creates the actors whose
  condition now holds and puts the existing ones back in their places (they stand still). No
  reload. The attendant's menu, the manager's Djinn and shop stock and the Djinn gate read the
  progress byte live and were right already (`trophy_refresh_menu.txt`: the menu offers the
  Mercury Cup straight after the clear). Test `trophy_refresh.txt` (first clear, then walk into
  the lower left wing: the trophy stands in the first case).

## 39. A trophy design for every cup (patch 0039)

- Nine 16 x 16 placeholder sprites, cup order: 309 cup, 310 pennant, 311 shield, 312 star on a
  plinth, 313 sword in a stone, 315 laurel wreath, 316 crown, 317 gem on a plinth, 318 mask
  (bronze, silver, gold, blue by tier). `gen-trophy-sprites.py` holds the art as ASCII pictures
  (one letter a colour role); rows 315 to 318 of `sprites.tsv` / `layout.tsv`; both placement
  tables use them (case and flag order unchanged). Redraw by editing the pictures or replacing
  the PNGs.
- **Sprite memory** (`vram_peek.txt` + `scripts/vram-count.py`): lobby with all nine trophies, the
  champion and the scout standing, 350 of 512 blocks used, 162 free; with no cups 282 used. So
  nine distinct trophies cost 36 blocks and both NPCs 32; every message window drew clean
  (`trophies_text_all.txt`: the greeter's six introduction pages with all nine; `npcs.txt`).
- The extra sprite data overflowed the ROM region before the last one ("cannot move location
  counter backwards"): `main.ld` starts the last region at 0x08326000 (was 0x08325000) and
  `build.ps1` pads to `ROM_END_tbs=0x08806000`. Watch this when adding more sprites.

## 40. The file list pages the trophies (patch 0040)

- `SaveFileSummary.cups[4]` is now `cupBits[4]`: bit n set when cup n is cleared (32 cups fit;
  size unchanged). The list draws the cups' own trophies, five to a page; a cup not won is the
  same sprite in grey (`Sprite_SetAnimationColorModesFar(.., SPRITE_COLOR_GREY)`). Under them the
  page indicator "1/2" (`Text_DrawNumberAtOffset` and a "/"); it is drawn for every file with a
  cup (the page total is `ARENA_CUP_COUNT` over five), so there is no stale text. L and R turn
  the page (wrapping, with the cursor sound); up and down reset it to page 1. The fifth sprite
  slot is the first Djinn-menu `phases` word of the menu work (a gap the shop's party sprites do
  not reach). The Continue list and the Pause-menu Save list are the same code (checked in
  `filelist_pages.txt`). New saves only. `sFileListTrophySprites` must grow with the cup count.

## 41. The scout and the champion move (patch 0041)

- Scout (0x87) at (160, 268) facing east, champion (0x71) at (272, 268) facing west: the south
  strip of the hall, at the pits' edge, 56 px from the spawn lane, clear of the door and the old
  man, the counters' fronts (z 236 to 250), the circle, the cases (x 124 and 303, z 280) and the
  wing floors. Both placement tables. Tests: `npcs.txt`, `npc_scout.txt`, `npc_all.txt`,
  `npcs_moved.txt` (the old routes up to the door were replaced).

## 42. A warning before a boss round (patch 0042)

- `cupdata.py`: `R(..., boss=0/1/2)`; when left out `finish_bosses()` derives it: the last round
  of a main cup (or of a side cup that holds a story boss) and every Boss Rush round are bosses
  (2); a round with a story boss (`STORY_BOSSES`) that is not last is a mini-boss (1). Written
  as two bitmasks in `ArenaCupInfo` (`miniBossRounds`, `bossRounds`; bit n is the round after n
  wins). After "Round n won!" the attendant shows `MsgArenaBossWarning` ("Watch out! The next
  round is a boss!") or `MsgArenaMiniBossWarning` ("Careful! A tough opponent is next!") as one
  more window when round n + 1 is marked. Round 1 has none. Marked: Tret, Mercury, Mogall, Altin,
  Tolbi, Lunpa, Lighthouse last rounds, minis: Altin 8, Tolbi 7, Lunpa 9, Lighthouse 9; Boss
  Rush all; Crossbone 10. Tests `boss_warning.txt` (Tret, round 8) and `boss_warning_mini.txt`.

## 43. Stat boosts won by rounds replace the coin stat shop (patch 0043)

- **Which items.** Power Bread (HP +8), Cookie (PP +4), Apple (Attack +5), Hard Nut (Defense +3),
  Mint (Agility +4), Lucky Pepper (Luck +1): `menu/menu/use.c` says which raises what (the old
  shop's icons were wrong; fixed) and `ability_table.c` the amount. They are no longer given as
  items. `cupdata.py` `BOOSTS` attaches the ones the story put in each cup's stretch (chests,
  jars, gifts; `cup-gear.py` lists them) to rounds as `("boost", stat)` rewards, 22 in all: Tret
  HP r2, Attack r3; Mercury Defense r2, r4; Mogall Luck r1, Attack r4; Altin PP r1, HP r2, Luck r4,
  Agility r5, r7, r8; Tolbi Attack r1, HP r3, PP r5; Lunpa Attack r1, HP r3, Defense r4, PP r8;
  Crossbone Luck r2, PP r5, Defense r8. Left out: one Hard Nut in `cottage_rooms_b` (no cup's
  stretch names the scene). The two Mints in `log_rooms_a` and `_b` share a cell behaviour, so
  they may be one box in the story; both are counted.
- **Pool.** One pool per stat for the whole party. The EARNED count is a persistent byte flag per
  stat, `FLAG_ARENA_BOOSTS + 8 * stat` (0x740 to 0x76f, `module/arena.h`); the once-only reward
  bits are in their own block 0x770 to 0x78f (`ARENA_BOOST_REWARD_FLAG_FIRST`), since the main
  block of 64 was nearly full. Winning the round the first time bumps the byte and the attendant
  says "You can boost HP once more!" (`MsgArenaBoostGet*`, generated). New games start at zero.
- **Spending.** The party manager's Stats counter (same place, same screens) is free: the tag
  under each icon and the right window ("Boosts left") show what is left of the stat, the price
  window shows "Used" (applied across the party). A is "apply to this character" (+ the item's
  amount to the base stat), "No boosts left" when the pool is empty, MAX at the stat cap
  (`ArenaStat_Cap`, unchanged). A new last entry, Reset, gives every applied boost back and
  restores the stats ("All boosts are back.").
- **Applied is derived, not stored.** `Unit_GetLevelBase` (`levels.c`; far call
  `Unit_GetLevelBaseFar`) sums `ArenaRules_LevelGain` over levels 1 to the unit's level: the base
  stats from levelling alone. Applied = (base now - that) / amount; used = the sum over the
  party. Cup level raises (`Unit_LevelUpTo`) add the same gains, so it stays valid; equipment and
  Djinn are not in the base. Reset writes the closed form back to the base and recalculates.
  Checked at level 10 (new game) and level 15 (after a Tret clear). If a later patch adds
  base-stat changes of another kind (class change, a Lost Age port with other growth), it breaks.
- Tests: `boost_reward.txt` (message and pool), `boost_shop.txt` (screens, Isaac, Garet, empty
  pool, Reset), `boost_resume.txt` (save, restart, Continue: pool kept), `boost_level.txt` (level
  15). The screens are in `build/smoke/keep/boost_*.png`.

### 44. A class viewer: the scholar in the upper hall

Branch `class-viewer`, patch `0044` (the owner's feedback item 7, `docs/FEEDBACK-1.md`; the screen
spec is "Class viewer" in `docs/UI-SPECS.md`).

- **The NPC.** A scholar uses sprite `0x6f`, the white-haired elder the upper hall already shows
  (two rows already use it), so the sprite memory is unchanged (`vram_all.txt`: 350 used, 162
  free). He stands at (56, 168) in the upper hall, facing east, just below the left table and
  clear of the stairs, the arch, the carpets' visitors (the wary visitor is at (84, 124)) and the
  south hall. One new row after the scout in both placement tables (`ACTOR_CLASS_VIEWER`) and a
  talk trigger to `BattleArena_ClassViewer` (`arena_menu.c`). `to_scholar.txt` walks to him.
- **The flow.** The talk loops the party manager's member picker (status panel) and
  `ClassViewer_Run(unitId)` (`shop/shop/arena_class_viewer.c`, a new part of `shop.c`, far call
  `ClassViewer_RunFar`, import row `ClassViewer_Run`). B at the picker leaves. In the viewer:
  - **Lines.** The class table has 20 lines of up to six classes: the ids that share a tens digit
    and have a series of 1 to 10 (Squire to Sovereign is ids 1 to 5; "Swordsman, Armed and White
    Knight" are three lines of one series). L and R change the line, wrapping. Every line is
    reachable in principle by every character (any element can be made the strongest with its
    seven Djinn), so the lines are not cut per character; what differs is the Djinn counts.
  - **A class.** The hand highlights a class; the top panel shows its name, the Djinn it needs for
    this character, HP, PP, Attack, Defense, Agility and Luck as percentages of the base stat
    (the table's twentieths times 5), the ward and "Reachable now", "Needs more Djinn" or "Out of
    reach". The Djinn needed of an element = ceil((required * 10 - elementBonus) / 10), never
    below 0 (the character's own element starts at 5.4 levels, so Isaac needs no Venus Djinn for
    Squire). Shown as the Djinn panel's animated figures with a count each. "Out of reach" =
    needs more than the seven the game has of an element (Sovereign for Isaac: 8 Venus).
  - **Psynergy.** A shows the class's abilities, eight a page (two columns), the hand moving over
    them; an icon and name for what the character's level has, a red level and name for what it
    has not; the window under shows the class, the character and level, the highlighted one's
    level, PP and "Learned" or "Not yet". L and R page, B goes back.
  - **Now / All (Select).** All lists every class of the line (red = the party's Djinn do not
    reach it). Now lists only those the party **owns the Djinn for**: for each element, the Djinn
    of it held by the four members together (set or on standby; they can be traded) is at least
    what the class needs. It is a per-character view of the pooled Djinn; it does not divide them
    between the characters. L and R skip lines with nothing in Now. The tag in the panel says
    "Can reach now" or "All classes". The viewer opens on All.
- **Built from** the picker's windows (a 30 by 11 panel over a 30 by 9 list window), the hand
  anchored as in `ArenaShop_Run`, tile text (`Text_DrawMessageAsTiles`, `Text_DrawNumberInWindow`),
  `Text_SetColor` red as the stock Psynergy list shows what you cannot use, `ICON_KIND_ABILITY`
  icons and the Djinn figures. No canvas text. Labels are 19 messages (`MsgArenaCv*`) above the
  generated cups block (`scripts/add-cv-messages.py`; `gen-cups.py` re-run).
- **The element icon tiles do not work here**: `DJINN_ELEMENT_TILE` needs the Djinn menu's palette
  setup, so the first try showed wrong colours. The animated figures are used instead.
- **ROM layout.** The shop bank overflowed by 0x81d bytes. `main.ld` moves bank 07 to
  0x080b7000 and bank 08 to 0x080c9d00 (tbs-en); bank 07 now ends at 0x080c9c6c (0x94 below bank 08) and bank 08 at
  0x080efd54 (0x2ac below bank 09). See `docs/GOTCHAS.md`. `scripts/bank-slack.py` estimates each bank's slack from the map.
- Tests: `class_viewer.txt` (Isaac: lines, highlights, the Psynergy pages, Now and All, back
  out), `class_viewer_all.txt` (Garet, Mia, Ivan: the Mars line, Out of reach, Now), 
  `class_viewer_djinn.txt` (Djinn poked into Isaac and Garet: Now shows Squire to Lord, Guard and
  Soldier), `npc_position.txt`. Shots in `build/smoke/keep/cv*.png`, `npc_*.png`.
- **Not done / open:** descriptions of the Psynergy; the character's resulting stats at the
  current level; the series test (a class also needs its series to be the one chosen by the two
  strongest elements, so a mixed class like Brute for a Jupiter character needs more than the
  counts shown); the Now filter counts the Djinn as one pool.

## 45. A mechanics teacher with a topic menu (patch 0045, branch `mechanics-npc`)

- A teacher (field sprite 0x66, already loaded by the lobby: no extra sprite memory; 350 of 512
  blocks as before) stands at (64, 208) facing east, against the west wall of the corridor below
  the upper hall (`ACTOR_MECHANICS_GUIDE`, a row after the scholar in both placement tables). A
  talk trigger runs `BattleArena_MechanicsGuide` (`scene/arena_menu.c`): `MechanicsGuide_Choose`
  (`shop/shop/arena_class_viewer.c`, far call) shows a 22 by 15 list of six topics with the shops'
  hand; A opens the topic's message (field message window, 4 or 5 pages), the list returns on it,
  B leaves.
- Topics and what each states, all read from the code: weaknesses ("!!!" marks the target's weakest
  element, a dot its strongest; Djinn bonus chance Power - Resist + 30 percent; +25 to an effect
  the target is weak to); element power (each set Djinni about +5 Power and Resist, gear adds,
  cap 255; the difference changes magic by 50 percent per 100 and physical by 25; healing
  = power x (1 + (Power - 100) / 200)); damage (physical (Attack - Defense) / 2 x power / 10 x
  element factor; magic (power + max PP / 8) x (1 + max PP / 1024) x factor; Ward 85 to 110
  percent; summons 2, 4, 6, 8 percent of max HP in place of the PP bonus and Ward); unleash chance
  (swords and axes 30, maces 25, rods and staves 35 percent plus Criticals gear; delusion stops
  it; rod unleashes are magic); status chance ((level / 4 - Luck / 2) x 3 + base + Ailment, +25
  weakness, x 100/60/30 by distance, roll 0 to 99 must be below; Luck 40 or more is immune to
  Paralyze, Sleep, Charm, Haunt, Curse, Condemn, Taint, Poison); physical or magic (what is which,
  the stats each uses, Defend halves, Total Defense a third, Agility turn order, Luck status).
- 12 new messages (`MsgArenaMechTopic0..5`, `MsgArenaMechText0..5`) above the generated cups block,
  added by `scripts/add-mech-messages.py` (edit the pages there); `gen-cups.py` re-run.
- The list waits 30 frames before opening, or the message window that has just closed left a ghost
  over its top-left corner.
- Tests: `mechanics_npc.txt` (every page of every topic), `npc_position2.txt`, prefix `to_mech.txt`;
  cup_menu, onboarding, trophies_all, npcs, class_viewer and the linked `full` run unchanged
  (p0_d1 shows the enemy team battle). Shots `build/smoke/keep/mech_*.png`.
- Left out because the code does not state it: that bosses are the high-Luck units (not checked in
  the enemy table); that a class adds element power (only the Djinn it needs do).

## 46. A desktop build of the game (patch 0046, spike)

- The first step of the native port (desktop, then web, then mobile): the game's C compiled for
  a PC, everything in the work tree's `port/` (its `README.md` is the reference). 32-bit
  (`-m32`, non-PIE): the GBA's EWRAM, IWRAM, I/O, palette, VRAM and OAM are mapped at their own
  addresses, and the RAM globals become absolute symbols at their cartridge addresses, so the
  game's pointer-as-`u32` code works unchanged.
- The ARM assembly: data files are converted for the host assembler; the hand-written routines
  (divide, square root, matrices, trigonometry, the LZ decoders, the OAM builder, canvas
  blends, icon and text decoding, sprite pictures, the world map's ground, battle backgrounds)
  have C versions. A routine the game copies to RAM to run becomes a jump back to the host
  routine (the DMA from code writes `mov eax, routine; jmp eax`), so RAM and the stack are
  executable. Far calls become linker aliases; the 96 overlays are all linked in, each made
  self-contained (`ld -r`, globals local, entry points renamed), and loading one restores its
  data and writes its entry table.
- The frame: the VBlank wait's BIOS halt runs the display through 228 lines, each drawn by a
  software PPU (modes 0 to 5, text and affine backgrounds, sprites, windows, blending; no
  mosaic) with its HBlank DMA and interrupts, then VBlank and the game's handler.
- Front ends: headless (runs `scripts/smoke/*.txt` unchanged and writes PNG shots; a 7,000-frame
  battle run takes about 10 seconds) and SDL3 (window with whole-step scaling, keyboard and gamepad, 60 Hz pacing).
  The save is a 64 KB file (`tbs-native.sav`). No ROM is read.
- Upstream hooks, all under `NATIVE`: `system/asm.h` (the inline assembly), `system/task.h`
  (`TASK_IN_OVERLAY`), `Overlay_Load`. The native build defines `UBFIX`; one new UBFIX guard,
  in `Event_SpawnActorPlacements`: the Battle Arena's first placement shares a sprite with
  "the previous actor", which does not exist (the cartridge reads the BIOS there).
- Verified: the GBA ROM is byte-identical with the patch (SHA-1 `e003f9c9...`); the series
  applies to a clean upstream with `git am`; natively, New Game boots into the lobby, and
  `fight.txt` (new: `battle.txt`, then A until the win) fights the Gauntlet's first team to
  "Victory! You won 200 coins." Shots matched the game's look (lobby, battle background,
  party and enemy sprites, status and message windows, command menu).
- Not verified: the SDL3 front end was only compiled against the SDL3 3.2 headers (the cloud
  machine has no 32-bit SDL3 to link or a display to show).
- Gaps: no sound (the m4a driver and mixer are ARM); battle effects draw nothing (the canvas
  blitter splices ARM fragments; they are `ret` stubs); null stores the cartridge drops into
  the BIOS crash natively (seen: the field Psynergy menu's missing markers); 32-bit only.

## 47. The desktop build on Windows (patch 0047)

- Patch 0046's port also builds as a 32-bit Windows program (`tbs-native.exe`,
  needing only system DLLs, plus `SDL3.dll` for the window), with the same
  `port/Makefile` in MSYS2's MINGW32 shell (`OS=Windows_NT`).
  `build.ps1 -Native [-Headless]` runs `scripts/build-native.sh`, which also
  builds on Linux (`--headless`).
- PE symbols: 32-bit Windows C names start with `_`. The converted and
  generated assembly gets it after assembling (`objcopy --prefix-symbols=_`),
  `far_aliases.py` and `overlay_object.py` add it (`SYMBOL_PREFIX`), and
  `ASM_LINKED_NAME` asks the compiler (`__USER_LABEL_PREFIX__`).
  `arm2host_s.py --coff` drops `.type`/`.size` and keeps only `.section`'s name.
- Layout and memory: `-mno-ms-bitfields` (structs as on the GBA); the image at
  0x08000000 (the ROM range, as Linux's 0x08048000), no relocation, no DEP;
  the regions mapped with `VirtualAlloc` before the platform loads anything.
- Windows puts the host stack and heap below EWRAM, which broke two
  assumptions: the frame wait's stack pointer now reads a fixed address above
  every region (both systems), and the DMA's null guard is the lowest host
  address (64 KB on Windows).
- Overlays: each is linked with a small linker script into one `.text`,
  `.data` (data and read-only data) and `.bss`, and `objcopy --add-symbol`
  marks each section's bounds for the table (no ELF `__start_`/`__stop_`
  symbols); `Native_IsOverlayCode` looks them up. Same on Linux.
- Also: smoke script paths take either slash; a crash prints its address (for
  `addr2line`); soft reset restarts through `_execv`.
- Verified: on Windows, `fight.txt` runs to "Victory! You won 200 coins." and
  its nine shots are byte-identical to the Linux build's; Linux with the patch
  gives the same shots again.
- The window: SDL3 from SDL's MinGW developer package, **delay-loaded**
  (`build-native.sh` makes a delay-import library from `SDL3.dll`'s exports).
  Linked normally, SDL3 and the system libraries it pulls in load before
  `main`, and one of them left a mapped view over 0x02000000, so EWRAM could
  not be mapped. Delay-loaded, the program starts with only `KERNEL32` and
  `msvcrt`, as the headless one does. A failed mapping now says what holds the
  address.
- Verified, the window: `build.ps1 -Native` gives `build\native\tbs-native.exe`
  with `SDL3.dll`; it opens a "Broken Seal Arena" window and boots through the
  title and file screen into the lobby (seen in a screenshot).
- Not verified yet: keyboard and gamepad play in the Windows window (left to
  the owner); soft reset on Windows.

## 48. A wider screen on the desktop build (patch 0048, first slice)

- `--width 240|256|288` (also `3:2`, `16:10`, `16:9`, or `TBS_WIDTH`) picks the
  desktop build's width at start-up; 160 lines always. The GBA ROM is
  byte-identical (checked against a build without the patch).
- `DISPLAY_WIDTH` is a variable in the native build (`io_reg.h` hook), so the
  code that already goes by it follows: a quick try with nothing else changed
  showed the lobby and a whole battle already working at 256.
- The field's layers: their BG maps were 32 tiles (256 px), so anything wider
  showed the other edge or blank columns while scrolling. Natively they are 64
  tiles wide, in `gNativeWideMaps`, which a text background reads when its
  control register has bit 13 set (the affine wrap bit, unused by text
  backgrounds on the GBA). `field_map_grid.c` takes its map width, stride and
  screen from macros whose GBA values are the old constants. The camera's
  focus and bounds use the real width natively.
- Why the battle backdrop was black at 288: battle shows the backdrop only
  inside window 0/1, set to `WIN_RANGE(0, DISPLAY_WIDTH)`. The register's edges
  are 8 bits, so 288 became 32 (and the overflow set the left edge to 1): the
  backdrop showed in the left 32 pixels only. 256 worked by luck (it wrapped to
  0, read as full width). Natively `WIN_RANGE` writes a right edge past 255 as
  240, and the renderer takes a right edge of 240 or more as the screen's edge.
- Verified (headless, cloud Linux): `wide_lobby.txt` at 240, 256 and 288 (walking
  round the lobby, the Pause menu), `battle.txt` at all three, `fight.txt` to
  the win at 240 and 256.
- Not yet: the window layer (menus, messages, the battle HUD) is still a
  32-tile map, so at 288 its boxes wrap to the left edge and the battle command
  row writes past it and crashes. The SDL window uses the width but was not
  built here (no SDL3 in the cloud container).

## 49. Native: the window layer is 64 tiles wide (desktop only)

- The window layer (BG0: menus, messages, the battle HUD) reads a 64x32 map
  natively, like the field's layers in 48. `WINDOW_MAP_WIDTH` and
  `WINDOW_MAP_ROW_SHIFT` (`window.h`) replace the 32 (`BG_SCREEN_WIDTH`, 61
  places) and the `<< 5` row shifts (6 places) in the window code; on the GBA
  they are those same values. The `<< 5` shifts left as they were broke the HP
  row of the battle HUD and some labels at every width, which is how they were
  found.
- Crashes only the desktop build had, before this work too: a cursor with no
  anchor (`MenuCursor_SetPositionImmediate`), and the shops' hidden windows at
  x = -5, whose borders and erases wrote before the map. Natively those return
  early.
- Verified: at 288 the battle command row, the HUD and the manager's shops no
  longer wrap or crash; `battle.txt`, `fight.txt` and `manager.txt` at 240 and
  288.

## 50. Native: a UI safe area, so the GBA's screens sit centred

- The GBA's screens were laid out for 240 pixels; stretched across 288 their
  windows drifted apart. Outside battle the window, screen, menu and shop code
  (`window.o`, `screens.o`, `menu.o`, `shop.o`, built with `NATIVE_UI_SPACE`)
  now lays out in 240 pixels centred on the screen: `DISPLAY_WIDTH` there is
  `gNativeUiWidth`, BG0 scrolls by the offset, and the sprites that code queues
  and the field figures it places move by it. In battle the safe area is the
  whole screen. `Screen_SetUiSafeArea` is called where the window system starts
  for the field and for battle.
- Verified: the lobby's Pause menu, the manager and its shops at 240, 256 and
  288 (`wide_lobby.txt`, `manager.txt`): the same layout as at 240, centred.
- Not yet: in the lobby at 288 the room ends before the screen does (black past
  the right wall); the battle screens at 288 are wide but not reviewed.

## 51. Native: touch and mouse, first on the icon rows

- One pointer (`native/touch.h`, `native_touch.c`): SDL's mouse (SDL also
  feeds it from touch) or the headless `touch X Y` script command. Game code
  asks `Touch_TappedRect` / `Touch_TappedUiRect` whether a rectangle was
  pressed and let go this frame. Tap targets are at least 24 pixels.
- The icon rows (`IconMenu_Run`): tap an icon to select it, tap it again to
  choose it. That covers the manager's menu and its choice of shop.
- Verified (headless): `touch_manager_240.txt` and `touch_manager_288.txt` tap
  Items, then Weapons, into the weapon shop. The SDL side builds against the
  SDL 3.2 headers but was not run here.

## 52. Native: touch on the shops and the Pause menu

- `include/arena/arena_touch.h`: a tap on another choice in a window's grid
  moves the selection there; a tap on the selected one presses A for that
  frame, so the screen's own A code runs unchanged. Cells are placed from the
  window's interior, like its sprites; cells under 24 pixels are widened at
  the grid's edges (`Touch_TappedUiCell`).
- Taps now work on the shops' stock row and page arrows, party row and bag
  grid (buy, sell, the item picker), the arena's shops and member choosers, and
  the Pause menu. Yes/No and the shop commands are icon rows, so they already
  did (51). In the SDL build the right mouse button is B.
- Verified (headless, 240 and 288): `touch_shop_*.txt` (Buy, a weapon, a member:
  the purchase goes through), `touch_sell_*.txt` (Sell, a member, a bag slot
  up to the sale's Yes/No), `touch_pause_*.txt` (Change settings).
- Not yet: the GBA's bag icons are 16 pixels, under the 24-pixel target; the
  custom screens are where bigger targets come in. No touch "back" except the
  right mouse button.

## 53. Native: the field Psynergy menu, and tools for building screens

- The field Psynergy menu crashed the desktop build (since 46): it stores
  through two sprites that do not exist, the second marker
  (`MenuCursor_Create`'s comment) and the Psynergy cursor before it is made;
  on the cartridge those stores land in the BIOS. Natively the marker is a
  sprite no window carries and the cursor's store waits until it exists. The
  menu now opens and works (seen in the class viewer script's shots).
- `--screen NAME` / `TBS_SCREEN` / the headless `screen NAME` command open a
  screen straight from the field (`classviewer`, `mechanics`), so screens can be
  built and checked without the walk (`screen_classviewer.txt`).
- The headless build runs `reset` (it starts itself again at the next command,
  keeping the save), so `save_continue.txt` works natively.
- Not yet: `class_viewer.txt`'s walk to the scholar stops on the stairs in the
  native build; the screen is reached with `screen classviewer` instead.

## 54. The UI kit, and the class viewer's touch layout (one code path)

- The owner's direction (2026-11-27): the hack is a port whose source we
  change towards our goals; everything must feel like Golden Sun ("source
  accurate"); one UI code path with layouts, not separate desktop screens;
  GBA byte-identity only as a check on pure refactors (`docs/UI.md`, intents
  6 to 8). This patch changes the GBA ROM (three new messages, the class
  viewer reading its layout).
- `include/arena/ui_kit.h`: the classic layout (always on the GBA) or the
  touch layout (desktop default; `--ui classic|touch`), touch rows sized by
  `--ui-size 16|24` (default 24), full-width mode while a touch layout is open.
- The class viewer now lays itself out from `CvLayout`: classic is the old
  screen exactly; touch is the reviewed spec (header buttons L, R, filter,
  Back; the line as a 3 by 2 grid of 24-pixel rows; the detail under it; the
  Psynergy step with its own windows). Grid movement works for any number of
  columns. Messages `MsgArenaUiBack`, `MsgArenaUiPrevious`, `MsgArenaUiNext`
  (`scripts/add-ui-messages.py`, then `gen-cups.py`).
- Port Makefile: the text object now rebuilds when the GBA build regenerates
  `messages.inc` (new messages linked as undefined before).
- Verified (headless): `touch_classviewer_240/288.txt` (tap a class, its
  Psynergy, Back, next line, filter, Back out), `screen_classviewer.txt` with
  `--ui classic` at 240 and 288 (same screen as before). The GBA ROM builds;
  not run on mGBA here.

## 55. The UI kit's header and list; the mechanics list on the kit

- `src/shop/arena_ui_kit.c` (included by `shop.c`): `UiHeader` (the touch
  header: [L] [R], Back, taps as keys) and `UiList` (message rows, Up and Down
  with wrap, page scrolling with the shop's arrows, tap to select, tap again
  to choose). `docs/UI.md` section 3a lists the calls.
- The mechanics topic list (`MechanicsGuide_Choose`) uses them. Classic is
  the old window (4, 2, 22, 15) unchanged; touch is a full-width list of
  24-pixel rows under a "Battle mechanics" header with Back. New message
  `MsgArenaUiMechanicsTitle` (`add-ui-messages.py` now adds only the missing
  ones). The class viewer draws its header through the kit.
- ROM layout: the shop bank overflowed by 0x7d; the English banks from battle
  onward move up 0x2000 (`GOTCHAS.md`, ROM layout).
- Verified (headless): `touch_mechanics_240/288.txt` (list, tap a topic, the
  page-down arrow, Down twice, Back), `screen_mechanics.txt` with
  `--ui classic` (the old screen; Up wraps to the last topic),
  `touch_classviewer_240/288.txt` again (unchanged). The GBA ROM builds; not
  run on mGBA here.

## 56. The member picker's touch layout

- `ItemPicker_ChooseMember` (party manager, scholar): in the touch layout the
  status and Djinn panels open full width under a header (the panel's name,
  `MsgArenaCharacters` or the next message; Back), the party strip below as
  before. Classic is unchanged; the items mode stays classic in both. Djinn
  figures are placed from the panel window's position.
- Verified (headless): `touch_picker_240/288.txt` (status panel, tap a member,
  Back; Djinn panel, tap a member twice to open the Djinn counter, B, Back),
  `classic_picker.txt` with `--ui classic`. Djinn figures in the panel were
  not seen (a new game has no Djinn).

## 57. The mechanics library, as the game's menus

- The owner found the text-only topic list not Golden Sun enough. The topics
  are now laid out as the field Psynergy and Item menus: a name window, the
  six topics in two columns with an icon each (Weaken, Venus Star, Long
  Sword, Sol Blade, Sleep, Ragnarok), and a line about the chosen topic along
  the bottom (`MsgArenaMechHint0` to `5`). Classic: windows stacked at the
  bottom, 16-pixel rows, the right column 100 pixels on (room for "Physical
  or magic"). Touch: header with Back, 24-pixel rows across the full width.
- `UiList` gains grids (`UiList_SetGrid`) and per-entry icons.
- Verified (headless): `touch_mechanics_240/288.txt`, `screen_mechanics.txt`
  with `--ui classic`.

## 58. The counters' touch layout

- `ArenaShop_Run` (stat and Djinn counters): in the touch layout a header
  (the buyer's name, Back) replaces the "What would you like?" prompt; the
  price, coins, stock row and description windows keep their rows and run
  the full width (coins at the right edge). Classic is unchanged.
- Verified (headless): `touch_counter_240/288.txt` (stat counter: tap a stat,
  tap again for the no-boosts notice, Back; Djinn counter for Garet: tap a
  Djinni, Back; figures sit on their price tags at both widths),
  `classic_counter.txt` with `--ui classic`.

## 59. The shops' touch layout: full width and a Back button

- The owner chose to keep the keeper's lines at the top and add a Back
  button. In the touch layout `Shop_Run` turns the safe area off: coins, the
  bag, sell and repair prices and the quantity window keep to the right edge
  (`UI_SCREEN_TILES - width`), the stock row and description lines stretch.
- `UiBackButton_Open` (kit): a 7 by 3 window with B Back at the top right,
  and a native touch zone (`Touch_SetBackZone`) that holds B for one frame
  when tapped (`Keys_Update`), so every screen inside the shop takes it
  without its own touch code. Upstream hooks: `shop_run.c`, the window
  rectangles in `shop_buy.c`, `shop_sell.c`, `shop_item_picker.c`,
  `shop_repair.c`, and `shop_internal.h` including `ui_kit.h`.
- Verified (headless): `touch_shopback_240/288.txt` (Buy, tap a weapon, Back,
  Sell, Back, Back out of the shop), `touch_shop_288.txt` with
  `--ui classic` (the centred layout as before).

## 60. Battle menus by touch

- `include/arena/battle_touch.h` and short hooks in `screens_battle_*.c`,
  `battle_playback.c` and `battle_playback_queue.c`, all in the touch layout
  only: command row icons (tap to select, tap the selected one to choose),
  the Psynergy, Djinn and item lists (rows; page arrows), targets (tap a unit
  to aim, tap again to confirm; a tap anywhere for an all-units action), a
  Back button window (B, through `Touch_SetBackZone`) above the portrait in
  a member's row and at the left of the lists and targets, and a tap
  anywhere to go on from a battle message.
- Verified (headless): `touch_battle_240/288.txt` (intro messages by taps,
  Fight, Psynergy list, pick Earthquake, its targets, Back twice, Attack, aim
  at another enemy, confirm, Back from Garet to Isaac). The Djinn and item lists
  were built but not tapped in a run.

## 61. Native: the battle command row's icons

- The command row writes its icons into BG1's map (screen block 31, 32 tiles
  wide in every build) but indexed it with `WINDOW_MAP_WIDTH`, 64 natively
  since patch 49, so only the selected icon (a sprite) showed. Now
  `BG_SCREEN_WIDTH`; the GBA build is unchanged (both 32).
- Verified (headless): `touch_battle_240/288.txt`, every icon of the Fight
  and member rows shows.

## 62. Native: the field menu's Item screen opens

- Select, then Item, crashed the desktop build (keys too):
  `ItemMenu_RunCommands` hides `menu->selectedItemIcon` before
  `ItemMenu_SelectMember` has made it, the first time round. The cartridge's
  null write lands in the BIOS; under `UBFIX` it is skipped. GBA unchanged.
- Verified (headless): Select, Item, Garet's items, the commands, Details.

## 63. Native: drag to walk, tap to talk, touch on the field menu

- Drags (`native/touch.h`): a press that moves 8 pixels is a drag and never a
  tap; `Touch_Drag` gives its heading and distance from a centre that trails
  the finger by at most 40 pixels (a virtual stick where the finger went down).
- The field (`include/arena/field_touch.h`): a drag steers the leader in any
  direction (`FIELD_TOUCH_STEER` in `Actor_UpdatePlayerControl`: the drag's
  heading in place of the pad's), past 28 pixels running; a tap in the 96-pixel
  square round the middle of the safe area presses A (talk, check), as Nathan
  asked ("standing in front and tapping on the center-ish of the screen"). The
  leader is not always at the centre (at the room's bottom edge the camera
  stops), so a later step could aim at the leader's own place.
- Messages: a tap anywhere moves one on (`Text_CheckTextDismissed`); a finger
  held down hurries the text and pauses, as a held button.
- The field menu (`include/arena/menu_touch.h`): the party row on the
  Psynergy, Item and Status screens and the Psynergy target picker, the
  Psynergy and item lists, and the item commands (rows 8 pixels apart, as on
  the GBA: small for fingers) take taps the same way as every other menu.
- The battle Summon list takes taps and has the lists' Back button.
- Headless `drag X0 Y0 X1 Y1 N` script command; `docs/CONTROLS.md` lists every
  key, button, gesture and option.
- The GBA ROM is byte-identical (checked against the build before 62).
  A hook written `gKeysPressed |= 0` was not: `gKeysPressed` is volatile, so
  the GBA build kept a load and store; such hooks are empty statements there.
- Verified (headless, `--ui touch`): `touch_walk_240/288.txt` (greeter lines
  by taps, walk and run by drags to the attendant, tap to talk: her menu
  opens), `touch_fieldmenu_240/288.txt`, `touch_fielditems_240/288.txt`,
  `touch_djinn_240.txt` (buy Flint, Djinn list by taps, unleash, next round's
  Summon list, its targets, Back twice), `touch_lists_240.txt` (the item list:
  select, choose, Back). Earlier touch scripts (shop, manager, Pause, picker,
  mechanics, battle) still pass. Not checked: the SDL window itself (only the
  headless front end runs in the cloud).
- Known: the battle Djinn list's Back button is hidden under its stat preview
  (from 60; right-click or Z still go back). The field has no on-screen Start
  or Select yet, so a touch-only player cannot open the Pause or field menu.

## 64. Native: tap the background to go back

Nathan: "clicking outside the menu and the chat ui (the background) should go
back, like a phone"; in the field menu too.

- A tap no screen used (still unconsumed at the next frame's key update) that
  lands on the background holds B for one frame (`Touch_BackgroundTapped`,
  `Keys_Update`). Background means, within 4 pixels of both ends of the press:
  no open window (`ArenaWindow_Covers` in `arena_icon_menu.c`, from the window
  slots) and only BG1 to BG3 or the backdrop in front in the last frame drawn
  (`Ppu_IsBackground`: `ppu.c` keeps each pixel's front layer; BG0 is the
  window layer, and sprites are icons, cursors and people).
- Tried first: the layer test alone. It broke the battle Djinn list
  (`touch_djinn_240`): an affine BG2 is in front of part of the list's window
  there, so a tap on the list's empty row went back. The window slots fix it.
- One switch for every screen: the manager's and attendant's icon rows, the
  field menu, Pause, battle lists (to the command row), shops and so on.
  A drag is never a tap, so steering never goes back; in the field with
  nothing open the B is harmless.
- Only `port/` files and a `NATIVE` block change: the GBA ROM is
  byte-identical (checked).
- Verified (headless, `--ui touch --width 240`): `touch_backtap_240.txt`
  (manager row, field menu and Pause each closed by a floor tap) and
  `touch_backtap_battle_240.txt` (Psynergy list, a tap on the sand: back to the
  command row). The 18 touch scripts at 240 and 288 give identical shots to
  the build before, except `touch_picker_240`'s last shot: its final tap
  lands on the wall beside the manager's row, which now closes the row (as
  intended). Not checked: the SDL window itself.

## 65. Native: tap a person to face and talk to them

Nathan, after trying 63: standing just below and to the side of the attendant,
dragging would not turn Isaac to her; "tapping should hit test if an npc is
underneath, and turn and interact with that npc". And: "Good that the empty
tap brings up the standard menu" (kept).

- `FieldTouch_TalkToTapped` (`include/arena/field_touch.h`, called first in
  `FieldTouch_AddKeys`): for each actor with a single sprite, not the leader
  and not `ACTOR_NOT_TARGETED`, within reach and with a talk event
  (`Scene_FindActorTalkTrigger`), a tap on its figure (24 by 38 pixels round
  the feet's place on screen: x and z less height, less the view's corner, as
  the rooms' camera places it) turns the leader to face it
  (`facing = Trig_Atan(dz, dx)`, as `Actor_FaceActorById`) and sets the talk
  request (`state->talk = id | FIELD_TALK_REQUEST`), as A does once it has
  found someone; the person's script runs and turns them to the leader.
- Reach: 48 pixels, measured as A measures it (`ACTOR_NEAR_TALK` counts ten
  thirteenths, 48 high at most). Tried first: turn and press A. It failed in
  Nathan's spot: the attendant is 34 pixels away across her counter, past A's
  32, so A opened the field menu. Requesting the talk directly fixes it.
- A tap on a person out of reach is not used: it falls through to the middle
  zone (A) or, on a sprite, does nothing. A tap on the floor near the middle
  still presses A (the field menu when nothing is ahead).
- Rooms only (the flat camera); the world map is skipped. Walking up to a
  person out of reach would need a path (the leader's own steering by
  `FIELD_TOUCH_STEER` toward them until in reach, stopping at walls): a
  possible next step.
- GBA ROM byte-identical (the code is under `NATIVE`).
- Verified (headless, `--ui touch --width 240`): `touch_talkto_240.txt` walks
  below and right of the attendant, steps so Isaac faces away, taps her: he
  turns up-left to her and "What would you like to do?" opens with her icon
  row; a floor tap closes it (64); a tap on the old man across the room does
  nothing; a tap on empty floor near the middle opens the field menu. The 20
  touch scripts and the two back-tap scripts give the same shots as after 64.

## 66. Native: an icon row's tap goes to the icon under it

Nathan: with the manager's row on Characters, a tap on the left part of the
Djinn icon chose Characters.

- `IconMenu_TouchedIcon` (from 51) gave each icon a 40-pixel square from 4
  pixels round its picture and took the first that held the tap; the icons are
  24 pixels apart, so neighbours' targets overlapped by 16 pixels and the
  earlier icon won (the selected one is drawn larger too, which hid it). Now a
  target reaches halfway to each neighbour (24 wide, `TOUCH_TARGET_MIN`) and
  4 pixels past the picture at the row's ends; 40 high as before.
- The battle command row was already right: it takes cells one spacing wide
  (`BattleTouch_PickCell`).
- Known, left (CONTROLS "Not yet"): a tap dead centre does not close the field
  menu, since the leader's figure is there and sprites are not background (64).
- GBA ROM byte-identical.
- Verified (headless, `--ui touch --width 240`): `touch_iconedge_240.txt`
  taps Djinn at x 78 (the halfway point is 76; Characters' old target reached
  84) with Characters selected: before, Characters opened; now Djinn is
  selected, and a second tap opens it. The 22 touch scripts give the same shots
  as before.

## 67. Battle: the Back button's text fits

Nathan: the battle Back button's "B Back" ran over its window's right border.

- `BattleTouch_OpenBack` made a 6-tile window, 4 tiles inside, narrower than
  the B glyph and "Back". Now 7 by 3 with the text 4 pixels in, as the shops'
  `UiBackButton_Open`; the Back zone matches the window (56 by 24).
- Placement unchanged: at the command row (0, 14) and beside the lists and
  targets (0, 9), 7 tiles still end before the command icons (x 80) and the
  list window (x 72).
- Found on the way: Nathan's play save (`tbs-native.sav` in the repo root,
  where the desktop build is run from) was also the headless runs' save, so a
  smoke script started from his file and the Gauntlet scripts wrote to it.
  Runs now get a fresh save each (`TBS_SAVE`); see GOTCHAS.
- Verified (headless, `--ui touch`, fresh saves): `touch_battle_240/288`,
  `touch_djinn_240`, `touch_lists_240`, `touch_backtap_battle_240`: the button
  on the command row, the Psynergy list and the targets, text inside the
  border. GBA ROM byte-identical.

## 68. Battle: taller list rows in the touch layout

Nathan: "List UI should have taller list items when in touch layout."

- The battle Psynergy, Item, Djinn and Summon lists drew 16-pixel rows (two
  tile rows; text, PP cost, element and range icons on the first). Their row
  numbers are now layout values (`arena/battle_touch.h`):
  `BATTLE_LIST_ROW_TILES`, `BATTLE_LIST_TILE_Y(row)` / `_TEXT_Y(row)`,
  `BATTLE_LIST_WINDOW_HEIGHT(rows)`, `BATTLE_LIST_HIGHLIGHT(window, row,
  palette)`, `BATTLE_LIST_PLACE_CURSOR`, and the cell height in
  `BattleTouch_List`. `BATTLE_LIST_ROWS` (upstream's enum, menu_list.h) is now
  a page's rows, `BATTLE_LIST_MAX_ROWS` (5) sizes the arrays; the Summon list
  likewise (`SUMMON_LIST_ROWS`, `SUMMON_LIST_MAX_ROWS` 4). So most upstream
  lines stay as they were.
- On the GBA and in the classic layout they are the old constants: the GBA
  ROM is byte-identical (checked after the refactor and after the touch
  values), and `--ui classic` shots are identical to before.
- Touch layout with 24-pixel rows (`UI_ROW_HEIGHT` 24 or more, the default):
  rows of three tiles, the text and tile icons on the middle one (centred),
  the highlight bar the whole row, the hand at the row's text; three rows a
  page (two for Summon, below the standby counts), the window two tiles
  taller than its rows so the last row's bar stays off the border; paging as
  before. `--ui-size 16` keeps the GBA's rows (UI.md rule 7).
- Not done: the field menu's Psynergy and item lists (`menu_touch.h`) keep
  16-pixel rows (CONTROLS "Not yet").
- Smoke scripts: battle list taps now aim at the 24-pixel rows' centres
  (`touch_battle_240/288`, `touch_lists_240`, `touch_djinn_240`). The old taps
  at y 96 sat on a 16-pixel row boundary and took the second row; the new
  ones pick the same rows as before, so every shot after a choice matches the
  build before 68.
- Verified (headless, fresh saves): Psynergy (three rows, page 1 of 2),
  Item, Djinn (Flint, beside its stat preview) and Summon (Venus with its
  cost) lists, each looked at: rows evenly spaced, text centred, the bar over
  the whole row, the hand on the selected row, nothing clipped; targets and
  Back from the lists as before.

## 69. Native: double tap and hold for B in battle

Nathan: "For battles, holding B allows auto scrolling text, I think a double
tap + hold should simulate this."

- `native_touch.c` (`BHold_Update`, `Touch_BHeld`; `Keys_Update` holds B
  while it is set): a press that starts within 15 frames of a tap's release
  and 16 pixels of its place, while a battle runs, and is held still for 10
  frames, holds B until the finger lifts; that release is not a tap. Let go
  sooner, it is an ordinary tap. A drag cancels it. The first tap does its
  usual job (moves a message on).
- Battle indicator: `ArenaWindow_InBattle` (`arena_icon_menu.c`): the window
  system in battle mode (`WindowState.battleMode`, set by
  `WindowSystem_InitBattle`, cleared when the field sets the windows up
  again). No hook in the battle code.
- Headless `hold X Y N`: the finger down N frames with no pause after (two
  with a short `wait` between make a double tap).
- GBA ROM byte-identical.
- Verified (headless, `--ui touch --width 240`): `touch_bhold_240.txt` at the
  battle's first message: tap, down again and held, the messages race by and
  the command row is up 40 frames later; held on the party's row, B does
  nothing there; a quick double tap on the Psynergy list's second row selects
  and chooses it (the targets). `touch_bhold_control_240.txt` (one long press,
  no double tap) is still on the first message at the same point. The 20 touch
  scripts give the same shots as before.

## 70. Native: the intro's logos and title picture at wide widths

Nathan, at `--width 16:9`: the Golden Sun logo had black blocks cut out of
it and a copy of its edge at the far right.

- Cause: the logos, the sky intro and the title picture are the GBA's 30
  tiles wide, but their maps were laid out `DISPLAY_TILE_WIDTH` columns (36
  at 288) plus two padding entries into 32-entry rows, so every row ran into
  the next and tile numbers ran past the picture (the black blocks). BG2's
  32-tile map then wrapped at 256 pixels (the copy at the right).
- The title scene (`scene/title.c`: publisher and Camelot logos, intro,
  title) now runs at the GBA's width: `Screen_UseGbaWidth(1)` before the
  logos, `(0)` after its fade-out. The game sees a 240-pixel screen, so all
  of `title_intro.c` lays out as on the GBA unchanged; the frame keeps the
  chosen width (`gNativeOutputWidth`, `OUTPUT_WIDTH`) and draws the 240
  pixels in the middle with black either side (`Display_Line`); the SDL
  window and headless shots use the output width; the pointer is moved by the
  margin.
- The file screen shows the same logo: there it loops 30 columns
  (`LOGO_TILE_WIDTH`, title.h; the same constant on the GBA) and BG2 scrolls
  it to the middle (`LOGO_SCROLL_X`); the logo's edges are black, so the map
  wrapping either side shows black.
- GBA ROM byte-identical.
- Verified (headless, with a copy of a save so the title screen shows): at
  288 and 256 the Nintendo and Camelot logos, the sky intro and the title
  picture centred with black bars, the logo whole; the file screen's logo
  whole and centred, its icon row as before. At 240 the intro and the file
  screen are pixel-identical to before; the 240 and 288 touch scripts
  (field, shops, manager, battle) give the same shots as before.

## 71. Field menu: taller list rows in the touch layout

- The field menu's Psynergy and item lists (`menu_psynergy.c`,
  `menu_item.c`) take their rows from layout values in `menu/menu.h`:
  `LIST_PAGE_SIZE` is now a page's rows (`MENU_LIST_PAGE_ROWS`), with
  `LIST_PAGE_MAX` (5); `MENU_LIST_ROW_HEIGHT`, `MENU_LIST_TEXT_Y(row)`,
  `MENU_LIST_CURSOR_Y(row)`, `MENU_LIST_HIGHLIGHT(...)`; the icons
  (`Menu_SetPageIcons`, which spaces this page size's icons by the row height
  and every other caller's, the Status lists', by 16) and the taps
  (`MENU_TOUCH_LIST`) follow.
- GBA and classic layout: the old five rows of 16 (GBA ROM byte-identical;
  `--ui classic` shots identical). Touch layout with 24-pixel rows: three rows
  of 24 a page, the name, icon, PP and hand a tile lower (centred), paging as
  before; `--ui-size 16` keeps 16.
- The highlight stays on the text's tile row, as on the GBA: a three-tile bar
  lit blank tiles that these lists never clear (tried; a bar was left behind
  on the first row).
- Not changed: the item commands (Use, Equip, Details / Give, Remove, Drop).
  Taller rows would need their window to grow into the list window below;
  their taps already reach about 16 pixels a row (the grid's outer edges are
  widened to `TOUCH_TARGET_MIN`).
- Seen, not from this change: at 288 the field menu leaves fragments of
  window text in the black margins either side of the safe area (in the
  shots before 71 too).
- Verified (headless, fresh saves): `touch_fieldmenu_240/288`,
  `touch_fielditems_240/288`: Mia's Psynergy list (Ply, Cure Poison, Frost),
  a tap on the second row selects it and a second tap uses it (the target
  picker); Garet's item list (two pages), the second row selected and chosen
  (the item commands); the shots after each choice show the same choices as
  before. The other touch scripts give the same shots as before.

## 72. Native: a tap skips the intro and goes on from the title

Nathan: "touch during startup doesnt skip the intro nor gets passed the title
screen".

- While the title scene runs (`gNativeTitleScene`, set by `Screen_UseGbaWidth`
  from 70), `Keys_Update` turns any tap into A and Start, which the logos, the
  intro and the title read. No game hook. Verified with taps only (73).

## 73. Save: the file list takes taps

Nathan: "touch doesnt work on the save menu".

- `FileList_SelectFile` (`screens_save.c`), the list of files behind the file
  screen's Continue (and its other modes) and the Pause menu's Save: a tap on
  a file the mode allows selects it, a tap on the selected file chooses it
  (rows of 16 pixels, `WindowTouch_Cell`). The overwrite question is the Yes
  and No icon row, which already takes taps; a tap on the background backs
  out (64). GBA ROM byte-identical.
- Smoke scripts, taps only (the Pause menu opened with Start):
  `touch_boot_new_240.txt` (fresh save: logos and file screen by taps, New
  Game, the greeter's lines by taps in a corner, Pause, Save, the first file
  selected and chosen: "Your game was saved."; again: "OK to save over this
  file?", Yes tapped, saved) and `touch_boot_continue_240.txt` (with a copy of
  a save: logos, intro and title by taps, Continue, the file: Isaac in the
  lobby). Looked at each shot. The other touch scripts give the same shots.
- Not checked: the file screen's Copy and Erase (the same list, so they should
  take taps too).

## 74. Native: a finger-sized pager on paged lists

Nathan: "Can we make the pager bigger" (the field Item list's small arrows and
page numbers on the window's top border).

- `UiPager` (`arena_ui_kit.c`, `ui_kit.h`), touch layout only: while a paged
  list is open (`UiPager_Open` and `_Close` around the battle Psynergy, Item,
  Djinn and Summon lists and the field menu's Psynergy and item lists), the
  item menu's 16 by 16 up and down arrows (`gMenu_ArrowTiles`, drawn for the
  window sprites' palette) show as the UI kit's lists page: the up arrow
  (previous page) over the small left arrow on the top border, the down arrow
  (next page) at the window's bottom right. Each takes taps over 24 by 24;
  the small arrows and page numbers stay as they were.
- Battle lists: `BattleTouch_List` steps it and turns a tap into Left or
  Right. Field lists: `MENU_TOUCH_LIST` steps it, turns the page itself (with
  the row kept on the page) and returns 2, and the list redraws the page
  (before, the field lists' page arrows took no taps).
- Tried first: the shops' arrows (`gShop_UpArrowTiles`): drawn for the shop's
  palette, green elsewhere; and the Djinn menu's arrows: diagonal. Hopping
  arrows took the up arrow into the window above, so they stay still.
  Not done: a tap on a page number to jump to it.
- GBA ROM byte-identical; `--ui classic` shots identical.
- Verified (headless): `touch_pager_battle_240.txt` (Isaac's Psynergy, two
  pages: the down arrow shows page 2, Cure; the up arrow page 1) and
  `touch_pager_field_240.txt` (Garet's items, two pages: the down arrow shows
  Herb, the up arrow the first page). Other touch scripts: the same shots,
  apart from the arrows where a paged list is open.

## 75. Web: the game in a browser

Nathan: a web build, run locally, then a private remote one on Cloudflare.

- `port/web.mk` (`make -f port/Makefile WEB=1`, or `build.ps1 -Web`): the
  native port compiled to WebAssembly with Emscripten, SDL3's Emscripten port
  drawing into a WebGL canvas, saves in the browser's IndexedDB. `HEADLESS=1`
  builds the same code with the headless platform for Node, to run the smoke
  scripts. `port/README.md`, "Web", explains each way round what WebAssembly
  lacks; in short:
  - the C goes through LLVM IR (`tools/web_fixll.py`): absolute symbols
    become addresses, far-call aliases their targets, overlays' names their
    own (sections `novl_NAME`, `novlfn_NAME`), direct calls of a stale type
    the definition's, and every indirect call goes through `Native_FnPtr`;
  - the GBA build's data objects become IR (`tools/web_elf2ll.py`), so no
    ARM assembly is assembled again;
  - routines are function-table numbers from 0x10000 (`TABLE_BASE`), above
    message numbers; `FIND_IS_FUNCTION` (field_sequence.h) also takes that
    range as a routine;
  - code copied to RAM leaves a marker that `Native_FnPtr` maps back;
  - Asyncify suspends the frame loop at each display refresh.
- Upstream code touched: the eleven GCC nested functions (battle action,
  enemy AI, playback, link turn exchange, Starfield Fall, the Djinn preview,
  the party commands, the battle window tiles) are file-level `static`
  functions, with a macro at the old place passing what they read from the
  enclosing function, so the call sites read as before; one FAKEMATCH empty
  `asm` naming ARM registers is `hold = value` under `NATIVE_WEB`.
- Arena repo: `scripts/build-web.sh`, `scripts/serve-web.sh` (Python's
  http.server; `--lan`), `build.ps1 -Web` and `-Serve`, `.emsdk-dir`.
- Tried and dropped: optimizing the IR before rewriting it (a call through a
  routine declared as an array became a trap); the table of RAM copies by
  address (a copy made by the CPU, or into a stack buffer, was missed); table
  numbers from 1 (a trigger's event read as a message number: the greeter
  spoke a Xian line).
- Verified: the headless web build against the desktop headless build, the
  same smoke scripts, shots compared byte for byte: all 76 scripts that run there give the same shots (battles won, lost and given up, items, Psynergy, Djinn, Pause, saving, the manager, shops, cups, trophies and the touch scripts at 240 and 288; `scripts/smoke/web-compare.sh`). The 12 others reset (or include a reset), which the headless web build cannot do. In Chrome: boots, the intro, the
  lobby, messages, the field menu, taps and keys. Desktop and headless
  desktop builds still build.
- Not done: sound (none on the desktop either); a page that loads the
  player's own ROM; scripts with `reset` (the headless web build cannot
  restart itself).

## Planned

- Save the Gauntlet rung; more tournaments.
- A balance pass (round 3 spikes with a boss; rungs 4 to 12 are untested).
- Stock arena text still mentions link cables.
- Stock arena resets the party to Isaac, Garet, Ivan and Mia on a save load.
- Characters beyond the four (needs CHILD sprites), other editions, and the Lost
  Age port.
