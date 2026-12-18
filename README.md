![Inventory Sort](docs/banner.png)
# Inventory Sort for HOOD

A client mod for [HOOD](https://store.steampowered.com/app/5165390/HOOD/) that adds a **Sort** button to your inventory and to any storage you open. Click it and everything lines up.

![Sort button in action](docs/demo.gif)

- **Pockets**: slots 6-20. The quick slots (1-5) stay put unless you turn that on.
- **Furniture**: shelves, cabinets, fridges, drawers (the items sitting in the sockets).
- **Loot containers**: dumpsters, apartment stashes, ATM guts, body searches, the heist crate.

Each sort first merges partial stacks of the same item, then orders by type (weapons, armor, tools, valuables, food, components, materials, placeables), then by name, empties last.

The button sits in each sheet's header, styled like the game's own buttons. Nothing moves until you click it.

## Install

**Workshop**: [subscribe](https://steamcommunity.com/sharedfiles/filedetails/?id=3858094385), then turn it on in the game's MODS window.

**By hand**: copy the `auto_sort` folder to `%APPDATA%\Godot\app_userdata\HOOD\mods\`, start HOOD, turn it on in MODS, and approve it once (it runs code).

## Settings

MODS window → Inventory Sort → SETTINGS:

| Setting | Default |
| --- | --- |
| Also sort the quick slots (1-5) | off |

## How it works

Every move goes through the game's own requests (the same ones a drag makes), so the host keeps every rule: reach, drawer size limits, shut doors. It works in solo and as a co-op host or client. It's a `client` mod, so co-op players don't need to match.

- Drawers only take small items, so each drawer sorts on its own. All the shelf and cabinet sockets of one piece sort together.
- Scene clutter (props that aren't items) never moves.

## Compatibility

Built for mod API 1, game 0.14.38. It uses the game's API and public methods only, with no script patches.

Unofficial fan mod. Not affiliated with AOZ.

## License

[MIT](LICENSE)
