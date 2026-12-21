class_name TalentWindow
extends UIWindow
## Talent tree window (key K; docs/advancement.md sections 7.1 and 14, UI-30): the tree of each equipped weapon
## family that has one, with the points spent and the mastery points of the family. One tree is shown at a time, with
## a tab per family (the window opens on the weapon in hand). A node that can be taken is
## added with a SET_TALENTS (talents only add: taking one away is the reset) and the whole tree goes back with a
## RESET_TALENTS, which the server only allows at the Master of the Orders. Under the header, the weapon's bar and
## the pool of its abilities (CMB-45): the three it carries and the ones the talents open, which a click puts in
## the selected slot (SET_ABILITIES). Everything shown comes from the server's BUILD_STATE and MASTERY_UPDATE
## ([ClientProgress]): the window keeps no tree of its own. Client only.
## [br][br]
## The ultimate's F slot is a line of text until the specialization (PRG-49) exists, and dragging to the action bar
## is not here yet.

## Context of the window's own texts.
const CONTEXT: StringName = &"talent_window"
## Context of the node names and descriptions (the tree's data).
const NODE_CONTEXT: StringName = &"talent"
const NODE_DESCRIPTION_CONTEXT: StringName = &"talent_desc"
## Context of the branch names (the tree's data).
const BRANCH_CONTEXT: StringName = &"talent_branch"
## Size (px) of a node button and size of its text (the longest names fit; the tooltip carries the whole one).
const NODE_SIZE: Vector2 = Vector2(156.0, 38.0)
const NODE_FONT_SIZE: int = 14
## Width (px) of the notice under the title.
const NOTICE_WIDTH: float = 620.0

const TITLE: String = "Talents"  # l10n ctx=talent_window
const EMPTY_TEXT: String = "No weapon with a talent tree is equipped."  # l10n ctx=talent_window
const POINTS_TEXT: String = "Points: {spent} / {available}"  # l10n ctx=talent_window
const POINTS_UNKNOWN_TEXT: String = "Waiting for the server's mastery level."  # l10n ctx=talent_window
const RESET_TEXT: String = "Reset tree"  # l10n ctx=talent_window
const RESET_FREE_TEXT: String = "Resetting is free."  # l10n ctx=talent_window
const RESET_COST_TEXT: String = "Resetting costs {cost} gold."  # l10n ctx=talent_window
const RESET_MASTER_TEXT: String = "Only at the Master of the Orders."  # l10n ctx=talent_window
const NO_CONNECTION_TEXT: String = "No connection to the server"  # l10n ctx=talent_window
const TAKEN_TEXT: String = "Taken."  # l10n ctx=talent_window
const NO_POINTS_TEXT: String = "No points left."  # l10n ctx=talent_window
const CAPSTONE_TEXT: String = "Only one capstone per tree."  # l10n ctx=talent_window
const NEEDS_BRANCH_TEXT: String = "Needs {points} points in the branch."  # l10n ctx=talent_window
const NEEDS_LEVEL_TEXT: String = "Needs level {level}."  # l10n ctx=talent_window
const NEEDS_NODE_TEXT: String = "Needs another node first."  # l10n ctx=talent_window
## What the server answers to a BUILD_REQUEST that is not OK, by [enum ProgressMessages.BuildState.Result] (OK says
## nothing).
const RESULT_TEXTS: Dictionary = {  # l10n ctx=talent_window
	1: "That tree is not valid.", 2: "Not in combat.", 3: "Resetting a tree is done at the Master of the Orders.",
	4: "Too many requests, wait a moment.", 5: "Not in the middle of an action.",
}
## What each kind of node does, by its letter ([method TalentNode.type_letter]).
const TYPE_TEXTS: Dictionary = {  # l10n ctx=talent_window
	"A": "Opens an ability", "V": "Puts the improved version of an ability on the bar",
	"M": "Improves an ability or an attack", "P": "Passive",
}
## English name of each weapon family with a tree (a family that is not here is shown with its id).
const FAMILY_NAMES: Dictionary = {  # l10n ctx=talent_window
	&"sword_shield": "Sword and Shield", &"bow": "Bow",
}
## Context of the names and descriptions of the abilities (the table below).
const ABILITY_CONTEXT: StringName = &"ability"
## English name and description of each ability a bar can carry, by the id of its resource (an ability that is
## not here is shown with its id and without a description).
const ABILITY_TEXTS: Dictionary = {  # l10n ctx=ability fields=name,description
	&"shield_bash": {"name": "Shield Bash", "description": "Unblockable blow that stuns whoever is in front of you."},
	&"shield_rush": {"name": "Shield Rush", "description": "You dash 6 m forward and push whoever you find."},
	&"shield_wall": {"name": "Shield Wall",
			"description": "Hold to block in a wide arc and stop the arrows of those behind you."},
	&"sword_challenge": {"name": "Challenge", "description": "Taunts the enemies around you and fortifies you."},
	&"sword_rending_thrust": {"name": "Rending Thrust",
			"description": "A piercing thrust that makes its target vulnerable."},
	&"shield_bash_2": {"name": "Quick Bash", "description": "Shield Bash with a 10 s cooldown instead of 12 s."},
	&"sword_rending_thrust_2": {"name": "Quick Thrust",
			"description": "Rending Thrust with a 10 s cooldown instead of 12 s."},
	&"bow_volley": {"name": "Volley", "description": "Three arrows in a fan."},
	&"bow_slowing_shot": {"name": "Slowing Arrow", "description": "An arrow that slows its target."},
	&"bow_evasive_shot": {"name": "Evasive Shot", "description": "You jump back and shoot."},
	&"bow_piercing_shot": {"name": "Piercing Arrow", "description": "A heavy arrow that hits hard at long range."},
	&"bow_poison_arrow": {"name": "Poison Arrow", "description": "An arrow that poisons its target."},
}
const ABILITIES_TITLE: String = "Abilities"  # l10n ctx=talent_window
const BAR_TITLE: String = "Bar"  # l10n ctx=talent_window
const ULTIMATE_TEXT: String = "Ultimate (F): it comes with the specialization."  # l10n ctx=talent_window
const ON_BAR_TEXT: String = "On your bar, slot {slot}."  # l10n ctx=talent_window
const OPEN_TEXT: String = "Open: click to put it in the selected slot."  # l10n ctx=talent_window
const NEEDS_TALENT_TEXT: String = "Needs the {talent} talent."  # l10n ctx=talent_window
const REPLACED_TEXT: String = "Replaced by {ability}."  # l10n ctx=talent_window
const LOCKED_TEXT: String = "Locked."  # l10n ctx=talent_window
const COOLDOWN_TEXT: String = "Cooldown: {seconds} s"  # l10n ctx=talent_window
const CANNOT_CHANGE_TEXT: String = "Only out of combat and with no action in progress."  # l10n ctx=talent_window
## Size (px) of a bar slot button and of a pool button (wide enough for the longest name in both languages; the
## pool wraps into a second row when it does not fit in one).
const SLOT_SIZE: Vector2 = Vector2(156.0, 34.0)
const POOL_SIZE: Vector2 = Vector2(204.0, 32.0)


## The widgets of the tree of one weapon.
class Section:
	extends RefCounted
	var box: VBoxContainer = null
	## Weapon slot it was built for (0 = the active weapon, 1 = the other one) and its family.
	var slot: int = 0
	var family: StringName = &""
	var family_id: int = 0
	var tree: TalentTree = null
	var name_label: Label = null
	var points_label: Label = null
	var branch_labels: Array[Label] = []
	## Node index in the tree's wire order -> its button.
	var buttons: Dictionary[int, Button] = {}
	var reset_button: Button = null
	var reset_label: Label = null
	## The weapon (the pool and the bar of its abilities).
	var weapon_id: int = 0
	var abilities_label: Label = null
	var bar_label: Label = null
	## Bar slot -> its button, and the slot that the next click on the pool fills.
	var slot_buttons: Array[Button] = []
	var selected_slot: int = 0
	## Pool index (1-based) -> its button.
	var pool_buttons: Dictionary[int, Button] = {}
	var ultimate_label: Label = null


var _progress: ClientProgress = null
var _client: NetClient = null
var _weapon_ids: PackedInt32Array = PackedInt32Array([0, 0])
var _sections: Array[Section] = []
var _notice: Label = null
var _empty_label: Label = null
## A tab per weapon family with a tree (hidden when there is only one): the tree that is shown.
var _tabs: TabBar = null
## The last BUILD_STATE seen (to notice the answer to a request in [method refresh]).
var _seen_build: ProgressMessages.BuildState = null
## Id of the last BUILD_REQUEST sent (0 = none).
var _request_id: int = 0
## The answer to the last request (-1 = none yet) and whether the last one could not be sent.
var _last_result: int = -1
var _no_connection: bool = false
var _tooltip: UITooltip = null
## [code](message: ProgressMessages.BuildRequest) -> bool[/code]: sends the BUILD_REQUEST (set by tests; by default
## it goes through [member _client]).
var send_build: Callable = Callable()


func _init() -> void:
	super()
	name = "TalentWindow"
	window_title = L10n.t(TITLE, CONTEXT)
	var content: VBoxContainer = get_content()
	_notice = _add_label(content, &"Aviso", &"DimLabel")
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size = Vector2(NOTICE_WIDTH, 0.0)
	_empty_label = _add_label(content, &"Vacio", &"DimLabel")
	_tabs = TabBar.new()
	_tabs.name = "Pestanas"
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.visible = false
	_tabs.tab_changed.connect(_on_tab_changed)
	content.add_child(_tabs)
	opened.connect(_on_opened)
	closed.connect(_on_closed)
	refresh()


func _ready() -> void:
	super()
	_tooltip = UITooltip.get_shared(get_tree())
	# The sections built before entering the tree have no tooltip bound.
	_rebuild()


func _notification(what: int) -> void:
	# The language changed while the window is open: its texts are looked up again.
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		refresh()


## Connects the window to the player's progress and to the network client (which sends the BUILD_REQUESTs).
func bind(progress: ClientProgress, client: NetClient = null) -> void:
	if _progress != null and _progress.changed.is_connected(refresh):
		_progress.changed.disconnect(refresh)
	_progress = progress
	_client = client
	if _progress != null:
		_progress.changed.connect(refresh)
	refresh()


## The character's weapons: the active one and the one in the other slot ([CombatCatalog] ids, from the confirmed
## state). The trees are rebuilt when they change.
func set_weapons(weapon_id: int, alt_weapon_id: int) -> void:
	if _weapon_ids[0] == weapon_id and _weapon_ids[1] == alt_weapon_id:
		return
	_weapon_ids = PackedInt32Array([weapon_id, alt_weapon_id])
	_rebuild()


## The weapons and the texts as the server has them.
func refresh() -> void:
	window_title = L10n.t(TITLE, CONTEXT)
	_empty_label.text = L10n.t(EMPTY_TEXT, CONTEXT)
	_empty_label.visible = _sections.is_empty()
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	if build != _seen_build:
		_seen_build = build
		if build != null and build.request_id != 0 and build.request_id == _request_id:
			_last_result = build.code
			_no_connection = false
	_notice.text = L10n.t(NO_CONNECTION_TEXT, CONTEXT) if _no_connection else _result_text(_last_result)
	var can_send: bool = _can_send()
	var level: int = _progress.get_level() if _progress != null else 1
	for index: int in _sections.size():
		var section: Section = _sections[index]
		if index < _tabs.tab_count:
			_tabs.set_tab_title(index, L10n.t(FAMILY_NAMES.get(section.family, String(section.family)), CONTEXT))
		_refresh_section(section, build, level, can_send)


## How many trees are shown (one per equipped weapon family that has one).
func get_section_count() -> int:
	return _sections.size()


## The family of the tree [param index] (0 = the active weapon's).
func get_section_family(index: int) -> StringName:
	return _sections[index].family if index >= 0 and index < _sections.size() else &""


## The index of the tree that is shown (0 = the active weapon's; the window opens on it).
func get_selected_section() -> int:
	return _tabs.current_tab if _tabs.current_tab >= 0 and _tabs.current_tab < _sections.size() else 0


## Shows the tree of the weapon family [param index] (0 = the active weapon's).
func select_section(index: int) -> void:
	_select(index)


## true if the tree [param index] is the one shown (its tab is selected).
func is_section_shown(index: int) -> bool:
	return index >= 0 and index < _sections.size() and _sections[index].box.visible


## The bar with a tab per weapon family that has a tree (hidden when there is only one).
func get_tab_bar() -> TabBar:
	return _tabs


## The button of the node [param node_index] (its position in the tree's wire order) of the tree [param index].
func get_node_button(index: int, node_index: int) -> Button:
	if index < 0 or index >= _sections.size():
		return null
	return _sections[index].buttons.get(node_index, null)


## The button that resets the tree [param index].
func get_reset_button(index: int) -> Button:
	return _sections[index].reset_button if index >= 0 and index < _sections.size() else null


## The label with the points spent and available of the tree [param index].
func get_points_label(index: int) -> Label:
	return _sections[index].points_label if index >= 0 and index < _sections.size() else null


## The label with the name of the weapon family of the tree [param index].
func get_name_label(index: int) -> Label:
	return _sections[index].name_label if index >= 0 and index < _sections.size() else null


## The label with what resetting the tree [param index] costs.
func get_reset_label(index: int) -> Label:
	return _sections[index].reset_label if index >= 0 and index < _sections.size() else null


## The button of bar slot [param slot] of the weapon [param index] (0 = the active weapon).
func get_slot_button(index: int, slot: int) -> Button:
	if index < 0 or index >= _sections.size() or slot < 0 or slot >= _sections[index].slot_buttons.size():
		return null
	return _sections[index].slot_buttons[slot]


## The button of the ability at pool index [param pick] (1-based) of the weapon [param index].
func get_pool_button(index: int, pick: int) -> Button:
	if index < 0 or index >= _sections.size():
		return null
	return _sections[index].pool_buttons.get(pick, null)


## The bar slot of the weapon [param index] that the next click on the pool fills.
func get_selected_slot(index: int) -> int:
	return _sections[index].selected_slot if index >= 0 and index < _sections.size() else -1


## The label with the title of the abilities block of the weapon [param index].
func get_abilities_label(index: int) -> Label:
	return _sections[index].abilities_label if index >= 0 and index < _sections.size() else null


## The label with the title of the bar in the abilities block of the weapon [param index].
func get_bar_label(index: int) -> Label:
	return _sections[index].bar_label if index >= 0 and index < _sections.size() else null


## The label with the text of the ultimate ability of the weapon [param index].
func get_ultimate_label(index: int) -> Label:
	return _sections[index].ultimate_label if index >= 0 and index < _sections.size() else null


## The label with the name of the branch [param branch] of the tree [param index].
func get_branch_label(index: int, branch: int) -> Label:
	if index < 0 or index >= _sections.size() or branch < 0 or branch >= _sections[index].branch_labels.size():
		return null
	return _sections[index].branch_labels[branch]


## The label with the answer to the last request (empty when it was accepted).
func get_notice_label() -> Label:
	return _notice


## The label shown when no equipped weapon has a tree.
func get_empty_label() -> Label:
	return _empty_label


# --- Internals ---------------------------------------------------------------------------------------------------

func _on_opened() -> void:
	refresh()


func _on_closed() -> void:
	_last_result = -1
	_no_connection = false
	_notice.text = ""


# Builds the trees of the equipped weapons that have one (a family carried twice is shown once).
func _rebuild() -> void:
	for section: Section in _sections:
		if is_instance_valid(section.box):
			section.box.get_parent().remove_child(section.box)
			section.box.free()
	_sections.clear()
	var seen: Dictionary[StringName, bool] = {}
	for slot: int in _weapon_ids.size():
		var family: StringName = CombatCatalog.family_of(_weapon_ids[slot])
		if family.is_empty() or seen.has(family):
			continue
		var tree: TalentTree = TalentCatalog.tree(family)
		if tree == null:
			continue
		seen[family] = true
		_sections.append(_build_section(slot, family, tree))
	_tabs.clear_tabs()
	for _section: Section in _sections:
		_tabs.add_tab("")
	_tabs.visible = _sections.size() > 1
	_select(0)
	refresh()


# Shows the tree of the section [param index] (its tab).
func _select(index: int) -> void:
	if index < 0 or index >= _sections.size():
		return
	if _tabs.current_tab == index:
		_on_tab_changed(index)
	else:
		_tabs.current_tab = index


func _on_tab_changed(index: int) -> void:
	for i: int in _sections.size():
		_sections[i].box.visible = i == index


func _build_section(slot: int, family: StringName, tree: TalentTree) -> Section:
	var section := Section.new()
	section.slot = slot
	section.family = family
	section.family_id = CombatCatalog.family_id(family)
	section.tree = tree
	section.weapon_id = _weapon_ids[slot]
	section.box = VBoxContainer.new()
	section.box.name = "Arbol_%s" % family
	section.box.add_theme_constant_override(&"separation", 6)
	get_content().add_child(section.box)
	var head := HBoxContainer.new()
	head.name = "Cabecera"
	section.box.add_child(head)
	section.name_label = _add_label(head, &"Familia", &"HeaderLabel")
	section.name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.points_label = _add_label(head, &"Puntos", &"DimLabel")
	_build_abilities(section)
	var branches := HBoxContainer.new()
	branches.name = "Ramas"
	branches.add_theme_constant_override(&"separation", 18)
	section.box.add_child(branches)
	for branch: int in TalentRules.BRANCHES:
		var column := VBoxContainer.new()
		column.name = "Rama%d" % branch
		column.add_theme_constant_override(&"separation", 4)
		branches.add_child(column)
		var branch_label: Label = _add_label(column, &"Nombre", &"DimLabel")
		branch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		section.branch_labels.append(branch_label)
		for tier: int in TalentRules.TIERS:
			var row := HBoxContainer.new()
			row.name = "Fila%d" % tier
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override(&"separation", 4)
			column.add_child(row)
			for index: int in tree.nodes.size():
				var node: TalentNode = tree.nodes[index]
				if node == null or node.branch != branch or node.tier != tier:
					continue
				var button := Button.new()
				button.name = "Nodo_%s" % node.id
				button.custom_minimum_size = NODE_SIZE
				button.add_theme_font_size_override(&"font_size", NODE_FONT_SIZE)
				button.clip_text = true
				button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				button.pressed.connect(_on_node_pressed.bind(section, index))
				row.add_child(button)
				if _tooltip != null:
					_tooltip.bind_source(button, _node_tooltip.bind(section, index))
				section.buttons[index] = button
	var reset_row := HBoxContainer.new()
	reset_row.name = "Reinicio"
	reset_row.add_theme_constant_override(&"separation", 8)
	section.box.add_child(reset_row)
	section.reset_button = Button.new()
	section.reset_button.name = "Reiniciar"
	section.reset_button.pressed.connect(_on_reset_pressed.bind(section))
	reset_row.add_child(section.reset_button)
	section.reset_label = _add_label(reset_row, &"Coste", &"DimLabel")
	section.reset_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return section


# The bar and the pool of the weapon's abilities (CMB-45, UI-30): the three slots that are carried and every ability
# the weapon's pool holds. A weapon without a pool (its slots are fixed) has no block.
func _build_abilities(section: Section) -> void:
	var weapon: WeaponTicks = CombatCatalog.weapon(section.weapon_id)
	if weapon == null or weapon.ability_pool_ids.is_empty():
		return
	var block := VBoxContainer.new()
	block.name = "Habilidades"
	block.add_theme_constant_override(&"separation", 4)
	section.box.add_child(block)
	section.abilities_label = _add_label(block, &"Titulo", &"DimLabel")
	var bar := HBoxContainer.new()
	bar.name = "Barra"
	bar.add_theme_constant_override(&"separation", 4)
	block.add_child(bar)
	section.bar_label = _add_label(bar, &"BarraTitulo", &"DimLabel")
	section.bar_label.custom_minimum_size = Vector2(40.0, 0.0)
	for index: int in CombatState.ABILITY_SLOTS:
		var slot_button: Button = _ability_button(SLOT_SIZE)
		slot_button.name = "Ranura%d" % index
		slot_button.toggle_mode = true
		slot_button.pressed.connect(_on_slot_pressed.bind(section, index))
		bar.add_child(slot_button)
		if _tooltip != null:
			_tooltip.bind_source(slot_button, _slot_tooltip.bind(section, index))
		section.slot_buttons.append(slot_button)
	var pool := HFlowContainer.new()
	pool.name = "Reserva"
	pool.add_theme_constant_override(&"h_separation", 4)
	pool.add_theme_constant_override(&"v_separation", 4)
	block.add_child(pool)
	for pick: int in range(1, weapon.ability_pool_ids.size() + 1):
		var pool_button: Button = _ability_button(POOL_SIZE)
		pool_button.name = "Reserva%d" % pick
		pool_button.pressed.connect(_on_pool_pressed.bind(section, pick))
		pool.add_child(pool_button)
		if _tooltip != null:
			_tooltip.bind_source(pool_button, _pool_tooltip.bind(section, pick))
		section.pool_buttons[pick] = pool_button
	section.ultimate_label = _add_label(block, &"Definitiva", &"DimLabel")


func _ability_button(size: Vector2) -> Button:
	var button := Button.new()
	button.custom_minimum_size = size
	button.add_theme_font_size_override(&"font_size", NODE_FONT_SIZE)
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return button


func _refresh_section(section: Section, build: ProgressMessages.BuildState, level: int, can_send: bool) -> void:
	section.name_label.text = L10n.t(FAMILY_NAMES.get(section.family, String(section.family)), CONTEXT)
	var names: PackedStringArray = section.tree.branch_names
	for branch: int in section.branch_labels.size():
		section.branch_labels[branch].text = L10n.t(names[branch], BRANCH_CONTEXT) if branch < names.size() else ""
	var mask: int = _mask_of(section, build)
	var update: ProgressMessages.MasteryUpdate = _progress.get_mastery(section.family_id) if _progress != null \
			else null
	var points: int = update.level if update != null else 0
	section.points_label.text = L10n.tf(POINTS_TEXT, {"spent": TalentRules.count(mask), "available": points}, CONTEXT) \
			if update != null else L10n.t(POINTS_UNKNOWN_TEXT, CONTEXT)
	for index: int in section.buttons:
		var button: Button = section.buttons[index]
		var node: TalentNode = section.tree.nodes[index]
		var taken: bool = (mask & (1 << index)) != 0
		button.text = L10n.t(node.display_name, NODE_CONTEXT)
		button.disabled = not can_send or not _can_take(section.tree, mask, index, points, level)
		# A taken node is disabled like a locked one, but its name stays lit.
		if taken:
			button.add_theme_color_override(&"font_disabled_color", UIPalette.TITLE)
		else:
			button.remove_theme_color_override(&"font_disabled_color")
	section.reset_button.text = L10n.t(RESET_TEXT, CONTEXT)
	var cost: int = TalentRules.reset_cost(level, points)
	section.reset_label.text = (L10n.tf(RESET_COST_TEXT, {"cost": cost}, CONTEXT) if cost > 0 \
			else L10n.t(RESET_FREE_TEXT, CONTEXT)) + " " + L10n.t(RESET_MASTER_TEXT, CONTEXT)
	section.reset_button.disabled = not can_send or mask == 0
	_refresh_abilities(section, build, mask, can_send)


# The bar and the pool as the server has them: the three carried abilities (the picks of the BUILD_STATE, the
# weapon's default bar until it arrives) and, for every ability of the pool, whether the talents open it.
func _refresh_abilities(section: Section, build: ProgressMessages.BuildState, mask: int, can_send: bool) -> void:
	if section.slot_buttons.is_empty():
		return
	var weapon: WeaponTicks = CombatCatalog.weapon(section.weapon_id)
	section.abilities_label.text = L10n.t(ABILITIES_TITLE, CONTEXT)
	section.bar_label.text = L10n.t(BAR_TITLE, CONTEXT)
	section.ultimate_label.text = L10n.t(ULTIMATE_TEXT, CONTEXT)
	var picks: PackedInt32Array = _picks_of(section, build)
	var states: Dictionary = _pool_states(section, mask)
	var may_change: bool = can_send and _can_change_abilities()
	for slot: int in section.slot_buttons.size():
		var slot_button: Button = section.slot_buttons[slot]
		var ability_id: int = weapon.slot_ability_id(slot, picks[slot])
		slot_button.text = _ability_name(ability_id)
		slot_button.button_pressed = slot == section.selected_slot
		slot_button.disabled = ability_id == 0 or not may_change
	for pick: int in section.pool_buttons:
		var pool_button: Button = section.pool_buttons[pick]
		pool_button.text = _ability_name(weapon.ability_pool_ids[pick - 1])
		pool_button.disabled = not may_change or String(states[pick]["state"]) != "open"
		# A carried ability keeps its name lit, like a taken node.
		if picks.has(pick):
			pool_button.add_theme_color_override(&"font_color", UIPalette.TITLE)
		else:
			pool_button.remove_theme_color_override(&"font_color")


# The picks of the bar of [param section] (pool indices): those of [param build] by loadout slot (picks_1 = slot 1,
# picks_2 = slot 2; the active weapon is the one in slot 2 when combat.is_second_slot()) or the weapon's default bar.
func _picks_of(section: Section, build: ProgressMessages.BuildState) -> PackedInt32Array:
	var weapon: WeaponTicks = CombatCatalog.weapon(section.weapon_id)
	var picks := PackedInt32Array()
	for slot: int in CombatState.ABILITY_SLOTS:
		picks.append(weapon.default_pick(slot) if weapon != null else 0)
	if build == null or weapon == null:
		return picks
	var source: PackedInt32Array = build.picks_2 if (section.slot == 0) == _is_second_active() else build.picks_1
	for slot: int in CombatState.ABILITY_SLOTS:
		if slot < source.size() and weapon.has_pick(source[slot]):
			picks[slot] = source[slot]
	return picks


# What the talents of [param section] (with [param mask]) do with every ability of its pool, by pool index:
# [code]{"state": "open"}[/code], [code]{"state": "locked", "node": TalentNode}[/code] (the node that opens it, or
# null) or [code]{"state": "replaced", "by": ability id}[/code] (a base ability whose variant is held). The open
# ones are the base abilities of the weapon, those of the A nodes and the variants of the V nodes, as the server
# applies them.
func _pool_states(section: Section, mask: int) -> Dictionary:
	var weapon: WeaponTicks = CombatCatalog.weapon(section.weapon_id)
	var states: Dictionary = {}
	if weapon == null:
		return states
	var set: TalentSet = TalentCatalog.build_set(section.tree, mask) if section.tree != null else null
	var variants: Dictionary[int, int] = {}
	var open_ids: Dictionary[int, bool] = {}
	for id: int in weapon.ability_ids:
		open_ids[id] = true
	if set != null:
		for i: int in set.variant_ids.size():
			variants[set.variant_base_ids[i]] = set.variant_ids[i]
			open_ids[set.variant_ids[i]] = true
		for id: int in set.unlocked_ability_ids:
			open_ids[id] = true
	for pick: int in range(1, weapon.ability_pool_ids.size() + 1):
		var id: int = weapon.ability_pool_ids[pick - 1]
		if variants.has(id):
			states[pick] = {"state": "replaced", "by": variants[id]}
		elif open_ids.has(id):
			states[pick] = {"state": "open"}
		else:
			states[pick] = {"state": "locked", "node": _node_that_opens(section.tree, id)}
	return states


# The node of [param tree] that opens the ability [param ability_id] (an A node's ability or a V node's variant).
func _node_that_opens(tree: TalentTree, ability_id: int) -> TalentNode:
	if tree == null:
		return null
	for node: TalentNode in tree.nodes:
		if node == null:
			continue
		if node.unlock_ability != null and CombatCatalog.ability_id(node.unlock_ability.id) == ability_id:
			return node
		if node.variant != null and CombatCatalog.ability_id(node.variant.id) == ability_id:
			return node
	return null


func _ability_name(ability_id: int) -> String:
	var ability: AbilityTicks = CombatCatalog.ability(ability_id)
	if ability == null:
		return ""
	var texts: Dictionary = ABILITY_TEXTS.get(ability.name, {})
	return L10n.t(texts.get("name", String(ability.name)), ABILITY_CONTEXT)


# The description and the cooldown of ability [param ability_id] for a tooltip.
func _ability_body(ability_id: int) -> String:
	var ability: AbilityTicks = CombatCatalog.ability(ability_id)
	if ability == null:
		return ""
	var texts: Dictionary = ABILITY_TEXTS.get(ability.name, {})
	var body: String = L10n.t(texts["description"], ABILITY_CONTEXT) if texts.has("description") else ""
	if ability.cooldown_ticks > 0:
		var seconds: float = float(ability.cooldown_ticks) / float(CombatCatalog.TICK_RATE)
		var number: String = str(roundi(seconds)) if is_equal_approx(seconds, roundf(seconds)) \
				else String.num(seconds, 1)
		body += ("\n" if not body.is_empty() else "") + L10n.tf(COOLDOWN_TEXT, {"seconds": number}, CONTEXT)
	return body


func _slot_tooltip(section: Section, slot: int) -> Dictionary:
	var weapon: WeaponTicks = CombatCatalog.weapon(section.weapon_id)
	if weapon == null:
		return {}
	var picks: PackedInt32Array = _picks_of(section, _progress.get_build() if _progress != null else null)
	var ability_id: int = weapon.slot_ability_id(slot, picks[slot])
	if ability_id == 0:
		return {}
	return {"title": _ability_name(ability_id), "body": _ability_body(ability_id)}


func _pool_tooltip(section: Section, pick: int) -> Dictionary:
	var weapon: WeaponTicks = CombatCatalog.weapon(section.weapon_id)
	if weapon == null or pick < 1 or pick > weapon.ability_pool_ids.size():
		return {}
	var ability_id: int = weapon.ability_pool_ids[pick - 1]
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	var state: Dictionary = _pool_states(section, _mask_of(section, build))[pick]
	var subtitle: String = ""
	if _progress != null and _progress.has_build() and not _can_change_abilities():
		subtitle = L10n.t(CANNOT_CHANGE_TEXT, CONTEXT)
	elif String(state["state"]) == "open":
		var carried: int = _picks_of(section, build).find(pick)
		subtitle = L10n.tf(ON_BAR_TEXT, {"slot": carried + 1}, CONTEXT) if carried >= 0 \
				else L10n.t(OPEN_TEXT, CONTEXT)
	elif String(state["state"]) == "replaced":
		subtitle = L10n.tf(REPLACED_TEXT, {"ability": _ability_name(int(state["by"]))}, CONTEXT)
	else:
		var node: TalentNode = state.get("node")
		subtitle = L10n.tf(NEEDS_TALENT_TEXT, {"talent": L10n.t(node.display_name, NODE_CONTEXT)}, CONTEXT) \
				if node != null else L10n.t(LOCKED_TEXT, CONTEXT)
	return {"title": _ability_name(ability_id), "subtitle": subtitle, "body": _ability_body(ability_id)}


func _on_slot_pressed(section: Section, slot: int) -> void:
	section.selected_slot = slot
	refresh()


# Puts the ability at pool index [param pick] in the selected slot of the bar (SET_ABILITIES): if it is already in
# another slot, the two slots swap. Nothing when it is not open or the bar cannot change now.
func _on_pool_pressed(section: Section, pick: int) -> void:
	if not _can_send() or not _can_change_abilities():
		return
	var build: ProgressMessages.BuildState = _progress.get_build()
	if String(_pool_states(section, _mask_of(section, build)).get(pick, {}).get("state", "locked")) != "open":
		return
	var picks: PackedInt32Array = _picks_of(section, build)
	var slot: int = section.selected_slot
	var other: int = picks.find(pick)
	if other == slot:
		return
	if other >= 0:
		picks[other] = picks[slot]
	picks[slot] = pick
	_send_build(ProgressMessages.BuildRequest.set_abilities(_next_request_id(), section.family_id, picks))


# true if the local character may change its bar now: out of combat and with no action in progress. Without a
# client it cannot be known from the window and the server is left to refuse (IN_COMBAT or BUSY).
func _can_change_abilities() -> bool:
	if _client == null:
		return true
	if _client.is_in_combat() or _client.is_dead() or _client.is_downed():
		return false
	var character: PlayerCharacter = _client.get_character()
	return not is_instance_valid(character) or character.combat.action == CombatState.Action.NONE


# The node mask of [param section] in [param build]: by loadout slot (talents_1 = slot 1, talents_2 = slot 2; the
# active weapon is the one in slot 2 when combat.is_second_slot()).
func _mask_of(section: Section, build: ProgressMessages.BuildState) -> int:
	if build == null:
		return 0
	return build.talents_2 if (section.slot == 0) == _is_second_active() else build.talents_1


func _is_second_active() -> bool:
	if _client == null:
		return false
	var character: PlayerCharacter = _client.get_character()
	return is_instance_valid(character) and character.combat.is_second_slot()


# true if the node [param index] of [param tree] can be added to [param mask] with [param points] mastery points at
# character level [param level] (the same gates as TalentRules.errors_of_mask, without the capstone count).
func _can_take(tree: TalentTree, mask: int, index: int, points: int, level: int) -> bool:
	return _lock_reason(tree, mask, index, points, level).is_empty()


# Why the node [param index] cannot be taken ("" when it can): what the tooltip says.
func _lock_reason(tree: TalentTree, mask: int, index: int, points: int, level: int) -> String:
	var node: TalentNode = tree.nodes[index]
	if (mask & (1 << index)) != 0:
		return L10n.t(TAKEN_TEXT, CONTEXT)
	if TalentRules.branch_points_below(tree, mask, node.branch, node.tier) < TalentRules.tier_points(node.tier):
		return L10n.tf(NEEDS_BRANCH_TEXT, {"points": TalentRules.tier_points(node.tier)}, CONTEXT)
	if level < TalentRules.tier_level(node.tier):
		return L10n.tf(NEEDS_LEVEL_TEXT, {"level": TalentRules.tier_level(node.tier)}, CONTEXT)
	if not node.requires.is_empty():
		var required: int = tree.index_of(node.requires)
		if required < 0 or (mask & (1 << required)) == 0:
			return L10n.t(NEEDS_NODE_TEXT, CONTEXT)
	if TalentRules.count(mask) >= points:
		return L10n.t(NO_POINTS_TEXT, CONTEXT)
	if node.capstone and _capstones(tree, mask) > 0:
		return L10n.t(CAPSTONE_TEXT, CONTEXT)
	return ""


func _capstones(tree: TalentTree, mask: int) -> int:
	var total: int = 0
	for i: int in tree.nodes.size():
		if (mask & (1 << i)) != 0 and tree.nodes[i] != null and tree.nodes[i].capstone:
			total += 1
	return total


func _node_tooltip(section: Section, index: int) -> Dictionary:
	var node: TalentNode = section.tree.nodes[index]
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	var update: ProgressMessages.MasteryUpdate = _progress.get_mastery(section.family_id) if _progress != null \
			else null
	var reason: String = _lock_reason(section.tree, _mask_of(section, build), index,
			update.level if update != null else 0, _progress.get_level() if _progress != null else 1)
	var body: String = L10n.t(node.description, NODE_DESCRIPTION_CONTEXT)
	if not reason.is_empty():
		body += "\n" + reason
	var type_text: String = TYPE_TEXTS.get(node.type_letter(), "")
	return {
		"title": L10n.t(node.display_name, NODE_CONTEXT),
		"subtitle": L10n.t(type_text, CONTEXT) if not type_text.is_empty() else "",
		"body": body,
	}


# The text of the answer [param code] of a BUILD_REQUEST ("" when it was accepted).
func _result_text(code: int) -> String:
	return L10n.t(RESULT_TEXTS[code], CONTEXT) if RESULT_TEXTS.has(code) else ""


func _on_node_pressed(section: Section, index: int) -> void:
	if not _can_send():
		return
	var build: ProgressMessages.BuildState = _progress.get_build()
	var update: ProgressMessages.MasteryUpdate = _progress.get_mastery(section.family_id)
	var mask: int = _mask_of(section, build)
	if not _can_take(section.tree, mask, index, update.level if update != null else 0, _progress.get_level()):
		return
	_send_build(ProgressMessages.BuildRequest.set_talents(_next_request_id(), section.family_id,
			mask | (1 << index)))


func _on_reset_pressed(section: Section) -> void:
	if not _can_send():
		return
	_send_build(ProgressMessages.BuildRequest.reset_talents(_next_request_id(), section.family_id))


# true if a BUILD_REQUEST can be sent: the server has sent the build and there is a client (or a sender).
func _can_send() -> bool:
	return _progress != null and _progress.has_build() and (_client != null or send_build.is_valid())


func _next_request_id() -> int:
	_request_id = (_request_id % 0xFFFFFFFE) + 1
	return _request_id


func _send_build(message: ProgressMessages.BuildRequest) -> void:
	var sent: bool = false
	if send_build.is_valid():
		sent = send_build.call(message)
	elif _client != null:
		sent = _client.send_build_request(message)
	_no_connection = not sent
	if not sent:
		_notice.text = L10n.t(NO_CONNECTION_TEXT, CONTEXT)


static func _add_label(parent: Control, label_name: StringName, variation: StringName) -> Label:
	var label := Label.new()
	label.name = label_name
	label.theme_type_variation = variation
	parent.add_child(label)
	return label
