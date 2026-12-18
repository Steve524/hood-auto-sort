extends Node

## Auto Sort: sorts the bag and whatever storage sits beside it in the
## inventory window (furniture sockets, or a loot container's slots).
##
## Every move goes through the game's own requests (Inventory.request_swap,
## the container's request_exchange, Player.request_storage_move), so the
## server keeps every rule and co-op clients work too. The plan is made on a
## local copy that copies the server's swap-or-merge rule, so the moves it
## sends land the same way on the server.

const CFG_PATH := "user://auto_sort.cfg"
## Sort order of ItemData.Category: gear first, bulk last.
const CATEGORY_ORDER := [
	ItemData.Category.WEAPON, ItemData.Category.ARMOR, ItemData.Category.TOOL,
	ItemData.Category.VALUABLE, ItemData.Category.FOOD, ItemData.Category.COMPONENT,
	ItemData.Category.MATERIAL, ItemData.Category.PLACEABLE,
]

var hood
var mod: Dictionary
var auto_on_open := true
var include_quick_slots := false

var _window: InventoryWindow
var _bag_button: Button
var _box_button: Button


func _mod_init(_hood, _mod: Dictionary) -> void:
	hood = _hood
	mod = _mod
	_load_settings()
	hood.ui.on_window(&"inventory", _on_inventory_window)
	hood.log_info("loaded v%s" % mod.version, mod.id)


func _mod_settings(box: VBoxContainer, _hood) -> void:
	box.add_child(_toggle("Sort automatically when the inventory opens", auto_on_open,
		func(on: bool) -> void: auto_on_open = on))
	box.add_child(_toggle("Also sort the quick slots (1-5)", include_quick_slots,
		func(on: bool) -> void: include_quick_slots = on))


func _toggle(caption: String, on: bool, apply: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = hood.t(caption)
	check.button_pressed = on
	check.toggled.connect(func(value: bool) -> void:
		apply.call(value)
		_save_settings())
	return check


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		auto_on_open = bool(cfg.get_value("sort", "auto_on_open", auto_on_open))
		include_quick_slots = bool(cfg.get_value("sort", "include_quick_slots", include_quick_slots))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sort", "auto_on_open", auto_on_open)
	cfg.set_value("sort", "include_quick_slots", include_quick_slots)
	cfg.save(CFG_PATH)


# --------------------------------------------------------------------------
# Window hooks
# --------------------------------------------------------------------------

func _on_inventory_window(w: Node) -> void:
	_window = w as InventoryWindow
	if _window == null:
		return
	var header := _window.get_node_or_null(^"SheetView/Panel/Margin/VBox/Header") as HBoxContainer
	var close := _window.get_node_or_null(^"SheetView/Panel/Margin/VBox/Header/CloseButton")
	if header != null:
		_bag_button = _make_button(sort_bag)
		header.add_child(_bag_button)
		if close != null:
			header.move_child(_bag_button, close.get_index())
	_window.opened.connect(_on_opened)


func _make_button(action: Callable) -> Button:
	var b := Button.new()
	b.name = "AutoSortButton"
	b.text = hood.t("Sort")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func() -> void:
		Sfx.play_ui(&"ui_click", -14.0)
		action.call())
	Juicy.attach(b)
	return b


func _on_opened() -> void:
	_ensure_box_button()
	if auto_on_open:
		# One frame on: the storage sheet binds and reads its sockets first.
		_sort_all.call_deferred()


## The storage sheet is built the first time storage opens: give it a button.
func _ensure_box_button() -> void:
	if _box_button != null and is_instance_valid(_box_button):
		return
	var sheet := _window.storage_sheet()
	var title := sheet.find_child("BoxTitle", true, false) as Label if sheet != null else null
	if title == null:
		return
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.get_parent().add_child(spacer)
	_box_button = _make_button(sort_storage)
	title.get_parent().add_child(_box_button)
	# The bag sheet's panel carries the game theme; the storage sheet's doesn't.
	var bag_panel := _window.get_node_or_null(^"SheetView/Panel") as Control
	if bag_panel != null:
		_box_button.theme = bag_panel.theme


func _process(_delta: float) -> void:
	# The header is shared with the Skills and Quests pages: Sort only on Inventory.
	if _bag_button != null and is_instance_valid(_window) and _window.is_open:
		_bag_button.visible = _window.current_tab_id() == &"inventory"


func _sort_all() -> void:
	# Skills and Quests open this same window: leave the pockets alone there.
	if not is_instance_valid(_window) or _window.current_tab_id() != &"inventory":
		return
	sort_bag()
	sort_storage()


# --------------------------------------------------------------------------
# Targets
# --------------------------------------------------------------------------

func sort_bag() -> void:
	var player := UIManager.local_player as Player
	if player == null or player.inventory == null:
		return
	var inv := player.inventory
	var first := 0 if include_quick_slots else Inventory.HOTBAR_SIZE
	var index: Array[int] = []
	for i in range(first, inv.slots.size()):
		index.append(i)
	var rows := _rows_at(inv.slots, index)
	for op: Vector2i in plan(rows, func(a: Dictionary, b: Dictionary) -> bool: return Inventory.stacks_onto(a, b)):
		inv.request_swap(index[op.x], index[op.y])


func sort_storage() -> void:
	if not is_instance_valid(_window) or not _window.is_open:
		return
	var sheet := _window.storage_sheet()
	if sheet == null:
		return
	var loot := _window.loot_container()
	if loot != null:
		_sort_loot(loot, sheet.shown())
	elif _window.storage_container() != null:
		_sort_sockets(sheet)


func _sort_loot(loot: Node, inv: Inventory) -> void:
	if inv == null:
		return
	var index: Array[int] = []
	for i in inv.slots.size():
		index.append(i)
	for op: Vector2i in plan(_rows_at(inv.slots, index), func(a: Dictionary, b: Dictionary) -> bool: return Inventory.stacks_onto(a, b)):
		loot.call(&"request_exchange", true, op.x, true, op.y)


## Furniture: sockets of open volumes that hold an item or nothing (clutter
## never moves). Drawers only take small items, so each drawer sorts on its
## own; every shelf and cabinet volume of the piece sorts as one.
func _sort_sockets(sheet: StorageSheet) -> void:
	var player := UIManager.local_player as Player
	if player == null:
		return
	sheet.refresh(true)
	var groups := {}
	for i in sheet.slots.size():
		if sheet.is_shut(i) or sheet.is_blocked(i):
			continue
		var vol := sheet.slot_at(i)[0] as StorageVolume
		var key: Variant = vol if vol.drawer else &"shelves"
		if not groups.has(key):
			var fresh: Array[int] = []
			groups[key] = fresh
		(groups[key] as Array[int]).append(i)
	var merge := func(a: Dictionary, b: Dictionary) -> bool:
		return Inventory.stacks_onto(a, b) and not KitchenCatalog.is_cookware(StringName(a["id"]))
	for key: Variant in groups:
		var index: Array[int] = groups[key]
		var rows := _rows_at(sheet.mirror.slots, index)
		for op: Vector2i in plan(rows.duplicate(true), merge):
			var a := sheet.slot_at(index[op.x])
			var b := sheet.slot_at(index[op.y])
			player.request_storage_move(a[0], int(a[1]), StringName(rows[op.x]["id"]), b[0], int(b[1]))
			_apply(rows, op, merge)


static func _rows_at(slots: Array, index: Array[int]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i: int in index:
		rows.append((slots[i] as Dictionary).duplicate(true))
	return rows


# --------------------------------------------------------------------------
# Planning
# --------------------------------------------------------------------------

## Moves (Vector2i(from, to), indices into [param rows]) that merge partial
## stacks and then order the rows by [method _before], empties last. A move
## puts `from` onto `to` the way the game does: same item and state with room
## on `to` merges, anything else swaps. [param rows] is used up.
static func plan(rows: Array[Dictionary], can_merge: Callable) -> Array[Vector2i]:
	var ops: Array[Vector2i] = []
	var n := rows.size()
	# 1. Merge: top up each partial stack from later stacks of the same kind.
	for i in n:
		for j in range(i + 1, n):
			if _room(rows[i]) <= 0:
				break
			if not rows[j].is_empty() and can_merge.call(rows[j], rows[i]):
				_push(ops, rows, Vector2i(j, i), can_merge)
	# 2. Order: selection sort by swaps.
	var target: Array[Dictionary] = []
	for row in rows:
		if not row.is_empty():
			target.append(row.duplicate(true))
	target.sort_custom(_before)
	for p in target.size():
		if rows[p] == target[p]:
			continue
		var j := -1
		for k in range(p + 1, n):
			if rows[k] == target[p]:
				j = k
				break
		if j < 0:
			continue
		# A swap must never merge: after step 1 two stacks of one kind are
		# never both partial, so move the partial one onto the full one.
		if not rows[p].is_empty() and can_merge.call(rows[j], rows[p]) and _room(rows[p]) > 0:
			_push(ops, rows, Vector2i(p, j), can_merge)
		else:
			_push(ops, rows, Vector2i(j, p), can_merge)
	return ops


static func _push(ops: Array[Vector2i], rows: Array[Dictionary], op: Vector2i, can_merge: Callable) -> void:
	ops.append(op)
	_apply(rows, op, can_merge)


## The game's move rule on the local copy.
static func _apply(rows: Array[Dictionary], op: Vector2i, can_merge: Callable) -> void:
	var a := rows[op.x]
	var b := rows[op.y]
	if not a.is_empty() and not b.is_empty() and can_merge.call(a, b) and _room(b) > 0:
		var moved := mini(_room(b), int(a["count"]))
		b["count"] = int(b["count"]) + moved
		a["count"] = int(a["count"]) - moved
		rows[op.x] = {} if int(a["count"]) <= 0 else a
		return
	rows[op.x] = b
	rows[op.y] = a


static func _room(row: Dictionary) -> int:
	if row.is_empty():
		return 0
	return ItemDB.max_stack(StringName(row["id"])) - int(row.get("count", 0))


## Category, then name, then id, then bigger and fresher stacks first.
static func _before(a: Dictionary, b: Dictionary) -> bool:
	var ia := ItemDB.get_item(StringName(a["id"]))
	var ib := ItemDB.get_item(StringName(b["id"]))
	var ca := CATEGORY_ORDER.find(ia.category) if ia != null else 99
	var cb := CATEGORY_ORDER.find(ib.category) if ib != null else 99
	if ca != cb:
		return ca < cb
	var na := ia.display_name.to_lower() if ia != null else ""
	var nb := ib.display_name.to_lower() if ib != null else ""
	if na != nb:
		return na < nb
	if String(a["id"]) != String(b["id"]):
		return String(a["id"]) < String(b["id"])
	if int(a["count"]) != int(b["count"]):
		return int(a["count"]) > int(b["count"])
	return Inventory.wear_of(a) > Inventory.wear_of(b)
