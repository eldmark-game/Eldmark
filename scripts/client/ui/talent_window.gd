class_name TalentWindow
extends UIWindow
## Talent tree window (key K; docs/advancement.md sections 7.1 and 14, UI-30): the tree of each equipped weapon
## family that has one, with the points spent and the mastery points of the family. A node that can be taken is
## added with a SET_TALENTS (talents only add: taking one away is the reset) and the whole tree goes back with a
## RESET_TALENTS, which the server only allows at the Master of the Orders. Everything shown comes from the
## server's BUILD_STATE and MASTERY_UPDATE ([ClientProgress]): the window keeps no tree of its own. Client only.
## [br][br]
## The list of abilities of each weapon (the three carried ones) is the other half of UI-30 and is not here yet.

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


var _progress: ClientProgress = null
var _client: NetClient = null
var _weapon_ids: PackedInt32Array = PackedInt32Array([0, 0])
var _sections: Array[Section] = []
var _notice: Label = null
var _empty_label: Label = null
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
	for section: Section in _sections:
		_refresh_section(section, build, level, can_send)


## How many trees are shown (one per equipped weapon family that has one).
func get_section_count() -> int:
	return _sections.size()


## The family of the tree [param index] (0 = the active weapon's).
func get_section_family(index: int) -> StringName:
	return _sections[index].family if index >= 0 and index < _sections.size() else &""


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
	refresh()


func _build_section(slot: int, family: StringName, tree: TalentTree) -> Section:
	var section := Section.new()
	section.slot = slot
	section.family = family
	section.family_id = CombatCatalog.family_id(family)
	section.tree = tree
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
