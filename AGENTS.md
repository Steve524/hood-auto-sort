# Inventory Sort (HOOD mod)

A client mod for HOOD (Steam app 5165390, Godot 4.7, by AOZ). A Sort button on each sheet of the inventory window sorts the player's pockets, or whatever storage is open beside them. It never sorts on its own. User-facing docs: [README.md](README.md).

## Layout

- `auto_sort/mod.json`: the manifest. The display name is Inventory Sort, but the `id` and folder stay `auto_sort` (the mod's first name). Players' approval and their installed folder are keyed to the id, so never rename it. `tags` must come from the game's Workshop list (`HoodWorkshop.CONTENT_TAGS`). The loader drops anything else.
- `auto_sort/main.gd`: the whole mod. Window hooks at the top, the three sort targets in the middle, the planner at the bottom.

## The game's code is the spec

The game ships its scripts inside `HOOD.pck`. Extract them to a git-ignored `reference/` folder with any Godot PCK tool, and read them before guessing. Never commit or publish them. The ones this mod leans on, under `scripts/`:

- `gameplay/inventory.gd`: slot format, `swap_slots` (the swap-or-merge rule), `stacks_onto`.
- `ui/inventory_window.gd`: the three modes (pockets, storage, loot) and their requests.
- `ui/storage_sheet.gd`: the furniture socket mirror and `slot_at`.
- `player/player.gd`: `_server_storage_move`, the server rule for socket moves.
- `modding/hood_api.gd`, `modding/api/ui.gd`: the `hood` API (`hood.ui.on_window`).
- `autoload/mod_loader.gd`, `core/hood_mods.gd`: loading, the manifest schema, consent.

## The one invariant

Every move is a game request: `Inventory.request_swap`, a loot container's `request_exchange`, `Player.request_storage_move`. Each one puts `from` onto `to`. Same item and state with room on `to` merges, anything else swaps. `plan()` simulates that rule on a local copy so the moves it sends land the same way on the host. When you change the planner or add a target, keep the simulation matching the server code for that request. Then co-op clients and server-side refusals stay safe: a refused move does nothing, and later moves name the item they expect, so they fail closed.

## Test it in the game

1. Copy `auto_sort/` to `%APPDATA%\Godot\app_userdata\HOOD\mods\auto_sort\`.
2. Start HOOD, turn the mod on in MODS, approve it. Any file change needs a new approval.
3. Check all three targets: pockets, a loot container (a dumpster), and furniture with open doors (an apartment cabinet). Make each messy first: split stacks, gaps, mixed types. Then click each sheet's Sort button, and confirm opening the window alone moves nothing.
4. Read errors in `%APPDATA%\Godot\app_userdata\HOOD\mods_log.txt` and `logs\godot.log`.

Look at screenshots. A clean log alone doesn't prove the UI works. If you have a game-control MCP server for HOOD (one that can start the game, eval GDScript, teleport and screenshot), use it to drive these checks without clicking.

## Rules

- Prefer the `hood` API and public game methods over `patches`. Patches break on game updates.
- Keep `kind: client`. The mod changes no shared rules. The host enforces everything through the requests above.
- Workshop publishing is public. The maintainer does it from the in-game MODS window. Ask before publishing or updating.
- Follow the HOOD community modding policy: credit others, no paywalled content, no "official" claims.
- When the game updates: re-extract the scripts, re-check the files above, then bump `game_version` in `mod.json`.
