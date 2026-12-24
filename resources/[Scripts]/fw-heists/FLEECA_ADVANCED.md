# Advanced Fleeca

Banks with an `Advanced` block in `config/sh_fleeca.lua` (Legion Square for now) use this flow instead of thermite + lockpick:

All prompts use the `interact` resource (no eye).

1. **Power box** (interact on the prop_elecbox_09): "Cut internet", needs `heavy-cutters`. The branch goes offline: `powerbox` 1,
   police alert.
2. **Staff door** (every Fleeca, `Config.FleecaDoor`, `cl_fleeca_door.lua` / `sv_fleeca_door.lua`): "Pry open" with a `weapon_crowbar`
   in hand, only while the branch is offline. Unlocks `DoorIds[1]` (fw-doors) and sets `door-lockpicked`; the door then swings like
   any other door. The map's own door is pinned in place, so fw-doors hides it and creates a real one (`MapProp`, `client/cl_props.lua`). The other banks can still lockpick it too.
3. **Lobby terminal** (after the staff door): the bank monitor closest to `Advanced.Terminal` gets "Use terminal" and shows the
   Fleeca Branch Terminal app (`html/fleeca/terminal.html`). The password is typed on the screen (fw-dui). Password = the sticky
   note serviced most recently ("Backdoor code, serviced <age> ago"), the others are decoys; "Password hint" reveals the first
   letter + length. 3 wrong = 60s lockout + alert.
   **Codes**: generate a code for a door: a 6-digit number to memorise (`CodeMemorise` s), then instructions (backwards, +1 / -1
   every digit, swap first and last; `Rules` per door). Type the result on that door's keypad (the interior's own
   `v_corp_bk_secpanel` with a DUI display, `cl_fleeca_keypad.lua`) before `CodeLifetime` runs out: digits, Backspace, Enter.
   - **Vault door** (`Vault = true`): the keypad counts down `Delay` seconds (5 min), then the vault swings open (`vault` = 2).
     The same keypad then counts down `Close` seconds (15 min): the vault closes, locks and needs a new code.
   - **Security door** (`FLEECA_LEGIONSQUARE_VAULT_GATE`, after the vault door): sets `vault-gate` = 2.
4. **Deposit boxes** (interact "Drill box", needs `heist-drill-basic`; every Fleeca, `config/sh_depobox.lua`): 2 in the front
   vault room, 6 behind the security door. The robber puts a bag down, takes the drill out and puts it on the lock
   (`Config.DepositBoxes.Drill`), then `exports['fw-minigames']:StartDrillMinigame()`: Space drills, Q / E refill lubricant /
   coolant, Esc stops; running dry and drilling through pins wears the bit out. Its sounds are
   fw-minigames' own (`html/sounds/drill*.ogg`), also heard by players nearby. Then the robber opens the door
   and picks up the bag. The box stays inside until someone uses "Take deposit box", which pays the loot. The vault uses the same minigame (`DrillMinigame()`).
   The Paleto bank (default interior) has 8 of these boxes too: `Layouts.paleto` in the same config, needs `heist-drill-adv`, only while
   `Config.Paleto.State` is 4. Test it with `/paletotest start` (then `boxes`, `reset`).
5. **Table** (`Config.FleecaAdvanced.Table`, `cl_fleeca_table.lua` / `sv_fleeca_table.lua`, after the security door): two stacks of
   cash and one of gold, "Grab cash" / "Grab gold". Space grabs faster, X stops early (you keep that part).
   The robber first walks to the stack, around the table (`GoToSyncedScene`, also used for the deposit boxes).

Every bank resets every `Config.FleecaReset` minutes (2 hours, `sv_fleeca.lua`): doors locked, loot back, new password + notes. A bank
that's being robbed waits until nobody is around it. All checks (items, distance, password, codes, doors) are server side.

## Adjust
- `Advanced.Terminal` (`/duiprop prop_monitor_01a` at the prop). Keypad + door positions come from the vanilla `v_genbank` interior.
- Keypad display corners: `/duieditor` (fw-dui). Items, timings, difficulty: `config/sh_fleeca_advanced.lua`.

Preview pages in a browser: `html/fleeca/terminal.html?mock`, `html/fleeca/keypad.html?mock` (`?timer`, `?closing`), fw-minigames `html/index.html?drill`.

## Testing: `/fleecatest <action>` (admin)
Works on the advanced bank you're in (Legion Square). Output in a notification + F8.

1. `/fleecatest start`: test mode (no cops / cooldown), clean bank, cutters + crowbar + drill, teleport to the power box
2. Cut the internet (skip: `cut`)
3. `/fleecatest tp staff`, crowbar in hand, pry the door (skip: `staff`)
4. `/fleecatest tp terminal`, Use terminal; `/fleecatest password` shows the password
5. Generate the vault code; `/fleecatest code` shows the answer, `/fleecatest tp panel1`, type it (skip: `door 1`, also skips the countdown)
6. Same for the security door: `tp panel2` (skip: `door 2`)
7. Boxes + table: `tp vault`, `boxes` (opens all), `tp table`
8. `/fleecatest status` any time, `reset` to start over, `off` when done. `panels` checks that the keypads are found
