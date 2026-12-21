extends TestCase
## The talent tree window (UI-30, PRG-19; docs/advancement.md sections 7.1 and 14): [TalentWindow] over a real
## [ClientProgress]. The tree of each equipped weapon family that has one, the gates of every node (points in the
## branch under its row, level, the node it requires, the points left), the SET_TALENTS that adds a node and the
## RESET_TALENTS that takes the tree back, the server's answer (the mask it sends back and the reason of a
## refusal), the bar and the pool of the weapon's abilities (SET_ABILITIES, CMB-45), and the texts in English and
## Spanish.

const SWORD: StringName = &"sword_shield"
const BOW: StringName = &"bow"
const OK: int = ProgressMessages.BuildState.Result.OK
const LOCKED: int = ProgressMessages.BuildState.Result.LOCKED
const SET_ABILITIES: int = ProgressMessages.BuildRequest.Op.SET_ABILITIES
## The first eight nodes of the Bulwark branch (rows 0 to 2, Challenge among them) and the Quick Bash variant.
const EIGHT: int = (1 << 8) - 1
const QUICK_BASH: int = 1 << 11


## A client that is not in a session: it only says whether it is in combat.
class FakeClient:
	extends NetClient
	var busy: bool = false

	func is_in_combat() -> bool:
		return busy

	func is_dead() -> bool:
		return false

	func is_downed() -> bool:
		return false

	func get_character() -> PlayerCharacter:
		return null

var _nodes: Array[Node] = []
var _progress: ClientProgress
var _window: TalentWindow
var _sent: Array[ProgressMessages.BuildRequest] = []
var _sword_id: int = 0
var _bow_id: int = 0
var _family_id: int = 0
var _tree: TalentTree = null
var _bow_tree: TalentTree = null


func before_each() -> void:
	InputBindings.ensure_defaults()
	_sent.clear()
	_nodes.clear()
	_progress = ClientProgress.new()
	_sword_id = CombatCatalog.weapon_id(SWORD)
	_bow_id = CombatCatalog.weapon_id(BOW)
	_family_id = CombatCatalog.family_id(SWORD)
	_tree = TalentCatalog.tree(SWORD)
	_bow_tree = TalentCatalog.tree(BOW)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_track(root)
	_window = TalentWindow.new()
	_window.centered = false
	root.add_child(_window)
	_window.bind(_progress)
	_window.send_build = func(message: ProgressMessages.BuildRequest) -> bool:
		_sent.append(message)
		return true


func after_each() -> void:
	_window.send_build = Callable()
	for node: Node in _nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()
	_nodes.clear()
	await wait_process_frames()


# --- Helpers ----------------------------------------------------------------------------------

func _track(node: Node) -> Node:
	tree.root.add_child(node)
	_nodes.append(node)
	return node


func _index(node_id: StringName) -> int:
	return _tree.index_of(node_id)


func _button(node_id: StringName) -> Button:
	return _window.get_node_button(0, _index(node_id))


## The index of the section of the weapon family [param family] (-1 if the window does not show it).
func _section_of(family: StringName) -> int:
	for index: int in _window.get_section_count():
		if _window.get_section_family(index) == family:
			return index
	return -1


## The button of the node [param node_id] of the tree of [param family], in whichever section it is shown.
func _button_of(family: StringName, node_id: StringName) -> Button:
	var tree: TalentTree = _tree if family == SWORD else _bow_tree
	return _window.get_node_button(_section_of(family), tree.index_of(node_id))


func _set_level(level: int) -> void:
	var curve: LevelCurve = LevelCurve.shared()
	_progress.on_progress(ProgressMessages.ProgressUpdate.make(curve, level, curve.total_to(level), 0,
			ProgressMessages.XpSource.STATE, 0))


func _set_mastery(level: int) -> void:
	_progress.on_mastery_update(ProgressMessages.MasteryUpdate.make(_family_id,
			MasteryCurve.shared().total_to(level), 0))


## The server's BUILD_STATE with the mask of loadout slot 1 and of slot 2 and the picks of the bar of each slot.
func _build(mask_1: int, mask_2: int = 0, code: int = OK, request_id: int = 0,
		picks_1: PackedInt32Array = PackedInt32Array(), picks_2: PackedInt32Array = PackedInt32Array()) -> void:
	var state := ProgressMessages.BuildState.new()
	state.request_id = request_id
	state.code = code
	state.level = _progress.get_level()
	state.talents_1 = mask_1
	state.talents_2 = mask_2
	state.picks_1 = picks_1
	state.picks_2 = picks_2
	_progress.on_build_state(state)


func _mask(node_ids: Array) -> int:
	return _tree.mask_of(node_ids)


func _slot(slot: int) -> Button:
	return _window.get_slot_button(0, slot)


func _slot_of(section: int, slot: int) -> Button:
	return _window.get_slot_button(section, slot)


func _pool(pick: int) -> Button:
	return _window.get_pool_button(0, pick)


## What the tooltip of [param button] would show: what the provider bound to it gives.
func _tooltip_of(button: Button) -> Dictionary:
	var provider: Callable = button.get_meta(UITooltip.PROVIDER_META, Callable())
	return provider.call() if provider.is_valid() else {}


# --- Tests ------------------------------------------------------------------------------------

## One tree per equipped weapon family (the sword and shield's and the bow's), with a button per node and the texts
## of the data in English and Spanish.
func test_the_window_shows_the_tree_of_each_equipped_weapon_that_has_one() -> void:
	assert_eq(_window.get_section_count(), 0, "without weapons there is no tree")
	assert_true(_window.get_empty_label().visible, "and the window says so")
	_window.set_weapons(_sword_id, _bow_id)
	assert_eq(_window.get_section_count(), 2, "the tree of the sword and shield and the one of the bow")
	assert_eq([_window.get_section_family(0), _window.get_section_family(1)], [SWORD, BOW], "in the order of the weapons")
	assert_false(_window.get_empty_label().visible, "the empty text is hidden")
	# One tree at a time, with a tab per family: the window opens on the weapon in hand.
	assert_true(_window.get_tab_bar().visible, "with two trees there is a tab per family")
	assert_eq([_window.get_tab_bar().get_tab_title(0), _window.get_tab_bar().get_tab_title(1)],
			["Sword and Shield", "Bow"], "named after them")
	assert_eq([_window.get_selected_section(), _window.is_section_shown(0), _window.is_section_shown(1)],
			[0, true, false], "the weapon in hand is the one shown")
	_window.select_section(1)
	assert_eq([_window.get_selected_section(), _window.is_section_shown(0), _window.is_section_shown(1)],
			[1, false, true], "the other tab shows the other tree")
	_window.select_section(0)
	var buttons: int = 0
	for index: int in _tree.nodes.size():
		if _window.get_node_button(0, index) != null:
			buttons += 1
	assert_eq(buttons, TalentRules.NODES, "one button per node")
	var bow_buttons: int = 0
	for index: int in _bow_tree.nodes.size():
		if _window.get_node_button(1, index) != null:
			bow_buttons += 1
	assert_eq(bow_buttons, TalentRules.NODES, "and in the bow's")
	assert_eq(_window.window_title, "Talents", "the title")
	assert_eq([_window.get_name_label(0).text, _window.get_name_label(1).text], ["Sword and Shield", "Bow"],
			"the name of each family")
	assert_eq([_window.get_branch_label(0, 0).text, _window.get_branch_label(0, 1).text], ["Bulwark", "Steel"],
			"the two branches")
	assert_eq([_window.get_branch_label(1, 0).text, _window.get_branch_label(1, 1).text], ["Marksman", "Tracker"],
			"and the bow's")
	assert_eq([_button(&"ss_b0_solid_guard").text, _button(&"ss_b4_quick_bash").text],
			["Solid Guard", "Quick Bash"], "the names of the nodes")
	assert_eq([_button_of(BOW, &"bw_m0_steady_eye").text, _button_of(BOW, &"bw_t5_plague").text], ["Steady Eye", "Plague"],
			"and the bow's")
	# Spanish: the same window with the catalog's translations.
	with_locale("es")
	_window.refresh()
	assert_eq(_window.window_title, "Talentos", "the title in Spanish")
	assert_eq([_window.get_name_label(0).text, _window.get_name_label(1).text], ["Espada y escudo", "Arco"],
			"the families in Spanish")
	assert_eq([_window.get_tab_bar().get_tab_title(0), _window.get_tab_bar().get_tab_title(1)],
			["Espada y escudo", "Arco"], "and the tabs")
	assert_eq([_window.get_branch_label(0, 0).text, _window.get_branch_label(0, 1).text], ["Baluarte", "Acero"],
			"the branches in Spanish")
	assert_eq([_window.get_branch_label(1, 0).text, _window.get_branch_label(1, 1).text], ["Tirador", "Rastreador"],
			"and the bow's")
	assert_eq([_button(&"ss_b0_solid_guard").text, _button(&"ss_b4_quick_bash").text],
			["Guardia sólida", "Golpe rápido"], "the nodes in Spanish")
	assert_eq([_button_of(BOW, &"bw_m0_steady_eye").text, _button_of(BOW, &"bw_t5_plague").text], ["Ojo firme", "Peste"],
			"and the bow's")
	assert_eq(_button(&"ss_b0_bash_stun").text, "Golpe de escudo", "the name of an ability is the one of the bar")
	# A family carried twice is shown once, without tabs; without weapons there is no tree.
	_window.set_weapons(_sword_id, _sword_id)
	assert_eq(_window.get_section_count(), 1, "a family carried twice is shown once")
	assert_false(_window.get_tab_bar().visible, "and with one tree there are no tabs")
	_window.set_weapons(0, 0)
	assert_eq(_window.get_section_count(), 0, "without weapons there is no tree")
	assert_true(_window.get_empty_label().visible, "and the window says so again")


## The gates of a node (the points of its branch under its row, the level, the node it requires and the points
## left) decide whether its button is enabled; an enabled one sends a SET_TALENTS with the mask plus its bit, and
## the tree shown is the one the server sends back.
func test_a_node_is_added_with_set_talents_and_the_gates_follow_the_rules() -> void:
	_window.set_weapons(_sword_id, _bow_id)
	var stun: StringName = &"ss_b0_bash_stun"
	var guard: StringName = &"ss_b0_solid_guard"
	var rush: StringName = &"ss_b1_rush_knockback"
	var hardness: StringName = &"ss_b1_hardness"
	var challenge: StringName = &"ss_b2_challenge"
	var fortified: StringName = &"ss_b2_challenge_fortified"
	# Until the server sends the build nothing can be sent.
	assert_true(_button(stun).disabled, "without the build no node is enabled")
	assert_eq(_window.get_points_label(0).text, "Waiting for the server's mastery level.", "nor the points")
	_set_level(1)
	_set_mastery(3)
	assert_eq(_window.get_points_label(0).text, "Points: 0 / 3", "three mastery points")
	assert_true(_button(stun).disabled, "still without the build")
	# With the build and at level 1 only row 0 is open.
	_build(0)
	assert_eq([_button(stun).disabled, _button(guard).disabled, _button(rush).disabled, _button(challenge).disabled],
			[false, false, true, true], "row 0 is open; row 1 asks 2 points in the branch and row 2 level 8")
	# Two nodes of rows 0 and 1: the third point goes to the other node of row 1, and row 2 still asks 4 points.
	_set_level(20)
	_build(_mask([stun, guard]))
	assert_eq([_button(stun).text, _button(guard).text], ["Shield Bash", "Solid Guard"], "the names of the taken nodes")
	assert_eq([_button(stun).get_theme_color(&"font_disabled_color"),
			_button(guard).get_theme_color(&"font_disabled_color")], [UIPalette.TITLE, UIPalette.TITLE],
			"a taken node is disabled but its name stays lit")
	assert_true(_button(stun).disabled, "a taken node is not pressed again")
	assert_eq([_button(rush).disabled, _button(hardness).disabled, _button(challenge).disabled],
			[false, false, true], "one point left for row 1; row 2 asks 4 points in the branch")
	assert_eq(_window.get_points_label(0).text, "Points: 2 / 3", "two of the three points are spent")
	_button(rush).pressed.emit()
	assert_eq(_sent.size(), 1, "one BUILD_REQUEST")
	assert_eq([_sent[0].op, _sent[0].request_id, _sent[0].family, _sent[0].mask],
			[ProgressMessages.BuildRequest.Op.SET_TALENTS, 1, _family_id, _mask([stun, guard, rush])],
			"SET_TALENTS with the family and the mask plus the node")
	# A locked node and a taken one send nothing, whatever the button does.
	_button(challenge).pressed.emit()
	_button(stun).pressed.emit()
	assert_eq(_sent.size(), 1, "a locked or taken node sends nothing")
	# The server's answer is the tree: with the three points spent nothing else can be taken.
	_build(_mask([stun, guard, rush]), 0, OK, 1)
	assert_eq(_button(rush).text, "Shield Rush", "the node the server accepted")
	assert_eq(_button(rush).get_theme_color(&"font_disabled_color"), UIPalette.TITLE, "and it is shown lit")
	assert_true(_button(hardness).get_theme_color(&"font_disabled_color") != UIPalette.TITLE, "a locked one is not")
	assert_eq(_window.get_points_label(0).text, "Points: 3 / 3", "the three points are spent")
	assert_true(_button(hardness).disabled, "no points left")
	assert_eq(_window.get_notice_label().text, "", "an accepted request says nothing")
	# A node that requires another one: Challenge Fortified asks for Challenge.
	_set_mastery(6)
	_build(_mask([stun, guard, rush, hardness]))
	assert_eq([_button(challenge).disabled, _button(fortified).disabled], [false, true],
			"Challenge is open with 4 points in the branch; its improvement asks for it")
	_button(fortified).pressed.emit()
	assert_eq(_sent.size(), 1, "the node that requires another one sends nothing")
	# A refusal puts the tree back and says why.
	_button(challenge).pressed.emit()
	assert_eq(_sent.size(), 2, "Challenge goes out")
	_build(_mask([stun, guard, rush, hardness]), 0, ProgressMessages.BuildState.Result.IN_COMBAT, 2)
	assert_eq(_window.get_notice_label().text, "Not in combat.", "the reason of the refusal")
	assert_false(_button(challenge).disabled, "and the node is still open: the tree did not change")
	# Without a sender nothing goes out and the window says so.
	_window.send_build = func(_message: ProgressMessages.BuildRequest) -> bool: return false
	_button(challenge).pressed.emit()
	assert_eq(_sent.size(), 2, "nothing was sent")
	assert_eq(_window.get_notice_label().text, "No connection to the server", "the window says why")


## The reset takes the whole tree back with a RESET_TALENTS; its cost is the one of the rules and the server's
## LOCKED (away from the Master of the Orders) leaves the tree as it was.
func test_reset_sends_reset_talents_and_shows_the_cost_and_the_refusal() -> void:
	_window.set_weapons(_sword_id, 0)
	var stun: StringName = &"ss_b0_bash_stun"
	var guard: StringName = &"ss_b0_solid_guard"
	var two: int = _mask([stun, guard])
	_set_level(20)
	_set_mastery(5)
	_build(0)
	assert_true(_window.get_reset_button(0).disabled, "a tree without talents cannot be reset")
	_build(two)
	assert_false(_window.get_reset_button(0).disabled, "with talents the tree can be reset")
	assert_eq(_window.get_reset_label(0).text, "Resetting costs 130 gold. Only at the Master of the Orders.",
			"4 x 20 + 10 x 5 gold, and only at the Master")
	_window.get_reset_button(0).pressed.emit()
	assert_eq([_sent[0].op, _sent[0].request_id, _sent[0].family],
			[ProgressMessages.BuildRequest.Op.RESET_TALENTS, 1, _family_id], "RESET_TALENTS with the family")
	# Away from the Master of the Orders the server refuses: the tree stays and the notice says why.
	_build(two, 0, LOCKED, 1)
	assert_eq(_window.get_notice_label().text, "Resetting a tree is done at the Master of the Orders.",
			"the reason of the refusal")
	assert_eq(_button(stun).text, "Shield Bash", "the tree stays")
	assert_eq(_button(stun).get_theme_color(&"font_disabled_color"), UIPalette.TITLE, "with its nodes taken")
	# Under level 15 the reset is free.
	_set_level(14)
	assert_eq(_window.get_reset_label(0).text, "Resetting is free. Only at the Master of the Orders.",
			"free under level 15")
	# Accepted: the server sends the empty tree and the nodes are free again.
	_window.get_reset_button(0).pressed.emit()
	_build(0, 0, OK, 2)
	assert_eq(_window.get_notice_label().text, "", "an accepted request says nothing")
	assert_true(_window.get_reset_button(0).disabled, "a tree without talents cannot be reset")
	assert_eq(_button(stun).text, "Shield Bash", "the nodes are free again")
	# The points are the mastery level's, not the character's: with no talents none are spent.
	_set_level(20)
	assert_eq(_window.get_points_label(0).text, "Points: 0 / 5", "the points of the mastery level")


## The tree of the weapon in the other slot reads the second mask of the BUILD_STATE, and the capstone of a branch
## asks for the 10 points of its branch and level 25.
func test_the_other_weapon_slot_and_the_capstone_of_a_branch() -> void:
	_window.set_weapons(_bow_id, _sword_id)
	_set_level(25)
	_set_mastery(20)
	var branch_0: Array = [&"ss_b0_bash_stun", &"ss_b0_solid_guard", &"ss_b1_rush_knockback", &"ss_b1_hardness",
			&"ss_b1_repression", &"ss_b2_challenge", &"ss_b2_challenge_fortified", &"ss_b2_firmness",
			&"ss_b3_wall_cost", &"ss_b3_reprisal"]
	var unbreakable: StringName = &"ss_b5_unbreakable"
	var thirst: StringName = &"ss_s5_thirst_for_steel"
	var final_slash: StringName = &"ss_s0_final_slash"
	# The sword and shield is in slot 2 (the second section): its tree is the second mask, and the first one is the
	# bow's, whose bit 30 is not a node.
	assert_eq([_window.get_section_family(0), _window.get_section_family(1)], [BOW, SWORD], "the bow and then the sword")
	var sword: int = _section_of(SWORD)
	_build(1 << 30, _mask([final_slash]))
	assert_eq(_button_of(SWORD, final_slash).text, "Final Slash", "the tree of the weapon in slot 2")
	assert_eq(_button_of(SWORD, final_slash).get_theme_color(&"font_disabled_color"), UIPalette.TITLE,
			"with its node taken")
	assert_eq(_window.get_points_label(sword).text, "Points: 1 / 20", "one point spent")
	# The capstone of the Bulwark branch: 10 points under its row and level 25.
	_build(1 << 30, _mask(branch_0))
	assert_eq([_button_of(SWORD, unbreakable).disabled, _button_of(SWORD, thirst).disabled], [false, true],
			"the capstone is open with 10 points in its branch; the other branch's has none")
	_button_of(SWORD, unbreakable).pressed.emit()
	assert_eq([_sent.back().op, _sent.back().family, _sent.back().mask],
			[ProgressMessages.BuildRequest.Op.SET_TALENTS, _family_id, _mask(branch_0) | (1 << _index(unbreakable))],
			"SET_TALENTS with the capstone")
	# With the capstone taken, the points left (9) do not open the other branch's row 5 (it asks 10).
	_build(1 << 30, _mask(branch_0) | (1 << _index(unbreakable)), OK, _sent.back().request_id)
	assert_eq(_button_of(SWORD, unbreakable).text, "Unbreakable", "the capstone the server accepted")
	assert_eq(_button_of(SWORD, unbreakable).get_theme_color(&"font_disabled_color"), UIPalette.TITLE, "shown lit")
	assert_eq(_window.get_points_label(sword).text, "Points: 11 / 20", "eleven points spent")
	assert_true(_button_of(SWORD, thirst).disabled, "the other capstone asks 10 points in its branch")
	# Under level 25 the capstone is closed even with its 10 points.
	_set_level(24)
	assert_true(_button_of(SWORD, unbreakable).disabled, "the capstone asks level 25")


## The bar of each weapon (the three abilities it carries) and the pool it takes them from: the default bar until
## the server sends the picks, the abilities that the talents open (an A node's ability, a V node's variant in place
## of its base), the SET_ABILITIES that puts an open ability in the selected slot (swapping it with the one that was
## there) and nothing while in combat.
func test_the_bar_and_the_pool_of_each_weapon_follow_the_server() -> void:
	var client: FakeClient = _track(FakeClient.new()) as FakeClient
	_window.bind(_progress, client)
	_window.set_weapons(_sword_id, _bow_id)
	# Until the server sends the build nothing can change, and the bar is the weapon's default one.
	assert_eq([_slot(0).text, _slot(1).text, _slot(2).text], ["Shield Bash", "Shield Rush", "Shield Wall"],
			"the default bar of the sword and shield")
	assert_eq([_pool(1).text, _pool(2).text, _pool(3).text, _pool(4).text, _pool(5).text, _pool(6).text, _pool(7).text],
			["Shield Bash", "Shield Rush", "Shield Wall", "Challenge", "Rending Thrust", "Quick Bash", "Quick Thrust"],
			"every ability of its pool")
	assert_null(_window.get_pool_button(0, 8), "the pool has seven abilities")
	assert_eq([_window.get_pool_button(1, 4).text, _window.get_pool_button(1, 5).text], ["Piercing Arrow", "Poison Arrow"],
			"the bow's block shows its own pool")
	assert_null(_window.get_pool_button(1, 6), "which has five abilities")
	assert_eq([_slot(0).disabled, _pool(1).disabled, _pool(4).disabled], [true, true, true],
			"without the build nothing can be changed")
	_build(0)
	assert_eq([_slot(0).disabled, _slot(1).disabled, _slot(2).disabled], [false, false, false],
			"with the build a slot can be selected")
	assert_eq([_pool(1).disabled, _pool(2).disabled, _pool(3).disabled], [false, false, false],
			"the abilities the weapon comes with are open")
	assert_eq([_pool(4).disabled, _pool(5).disabled, _pool(6).disabled, _pool(7).disabled], [true, true, true, true],
			"the others ask for a talent")
	assert_eq([_pool(1).has_theme_color_override(&"font_color"), _pool(4).has_theme_color_override(&"font_color")],
			[true, false], "the carried ones are lit")
	# A slot is selected, and a click on an open ability puts it there; if it was in another slot, they swap.
	assert_eq([_window.get_selected_slot(0), _slot(0).button_pressed, _slot(1).button_pressed], [0, true, false],
			"the first slot is selected")
	_slot(1).pressed.emit()
	assert_eq([_window.get_selected_slot(0), _slot(0).button_pressed, _slot(1).button_pressed], [1, false, true],
			"the second slot is selected")
	_pool(2).pressed.emit()
	assert_eq(_sent.size(), 0, "the ability that is already in the selected slot sends nothing")
	_pool(4).pressed.emit()
	assert_eq(_sent.size(), 0, "nor does one that is not open")
	_pool(3).pressed.emit()
	assert_eq([_sent[0].op, _sent[0].request_id, _sent[0].family, _sent[0].picks],
			[SET_ABILITIES, 1, _family_id, PackedInt32Array([1, 3, 2])],
			"SET_ABILITIES with the family and the picks: Shield Wall and Shield Rush swap")
	# The bar shown is the one the server sends back.
	_build(0, 0, OK, 1, PackedInt32Array([1, 3, 2]))
	assert_eq([_slot(0).text, _slot(1).text, _slot(2).text], ["Shield Bash", "Shield Wall", "Shield Rush"],
			"the picks the server accepted")
	assert_eq([_pool(2).has_theme_color_override(&"font_color"), _pool(3).has_theme_color_override(&"font_color")],
			[true, true], "both are carried now")
	# The talents open abilities: the one of an A node goes into the selected slot.
	_build(EIGHT, 0, OK, 0, PackedInt32Array([1, 3, 2]))
	assert_false(_pool(4).disabled, "Challenge is open with its node")
	_slot(2).pressed.emit()
	_pool(4).pressed.emit()
	assert_eq([_sent[1].op, _sent[1].request_id, _sent[1].family, _sent[1].picks],
			[SET_ABILITIES, 2, _family_id, PackedInt32Array([1, 3, 4])], "Challenge goes to the third slot")
	# A V node puts the improved version in place of the base one.
	_build(EIGHT | QUICK_BASH, 0, OK, 2, PackedInt32Array([1, 3, 4]))
	assert_eq([_pool(1).disabled, _pool(6).disabled], [true, false], "Shield Bash is replaced by Quick Bash")
	_slot(0).pressed.emit()
	_pool(6).pressed.emit()
	assert_eq([_sent[2].op, _sent[2].request_id, _sent[2].family, _sent[2].picks],
			[SET_ABILITIES, 3, _family_id, PackedInt32Array([6, 3, 4])], "Quick Bash goes to the first slot")
	_build(EIGHT | QUICK_BASH, 0, OK, 3, PackedInt32Array([6, 3, 4]))
	assert_eq(_slot(0).text, "Quick Bash", "the bar the server accepted")
	# In combat the bar cannot change.
	client.busy = true
	_window.refresh()
	assert_eq([_slot(0).disabled, _pool(6).disabled, _pool(4).disabled], [true, true, true],
			"in combat nothing is enabled")
	_pool(4).pressed.emit()
	assert_eq(_sent.size(), 3, "and nothing is sent")
	client.busy = false
	# Without a sender nothing goes out and the window says so.
	_window.send_build = func(_message: ProgressMessages.BuildRequest) -> bool: return false
	_window.refresh()
	_slot(1).pressed.emit()
	_pool(2).pressed.emit()
	assert_eq(_sent.size(), 3, "nothing was sent")
	assert_eq(_window.get_notice_label().text, "No connection to the server", "the window says why")
	# The weapon in the other slot reads the second picks of the BUILD_STATE (the second section).
	_window.set_weapons(_bow_id, _sword_id)
	_build(EIGHT | QUICK_BASH, EIGHT | QUICK_BASH, OK, 0, PackedInt32Array([1, 2, 3]), PackedInt32Array([4, 6, 3]))
	assert_eq([_slot_of(1, 0).text, _slot_of(1, 1).text, _slot_of(1, 2).text], ["Challenge", "Quick Bash", "Shield Wall"],
			"the sword and shield in slot 2: picks_2")
	assert_eq([_slot_of(0, 0).text, _slot_of(0, 1).text, _slot_of(0, 2).text], ["Volley", "Slowing Arrow", "Evasive Shot"],
			"and the bow in slot 1: picks_1")


## The tooltip of a bar slot and of an ability of the pool (its description and its cooldown, whether it is carried,
## open, replaced or asks for a talent), and the texts of the block in English and Spanish.
func test_the_tooltips_of_the_bar_and_the_pool_and_their_texts() -> void:
	var client: FakeClient = _track(FakeClient.new()) as FakeClient
	_window.bind(_progress, client)
	_window.set_weapons(_sword_id, 0)
	_build(EIGHT | QUICK_BASH, 0, OK, 0, PackedInt32Array([6, 3, 4]))
	assert_eq([_window.get_abilities_label(0).text, _window.get_bar_label(0).text], ["Abilities", "Bar"],
			"the titles of the block")
	assert_eq(_window.get_ultimate_label(0).text, "Ultimate (F): it comes with the specialization.",
			"the ultimate is a text until it comes with the specialization")
	assert_eq(_tooltip_of(_slot(0)), {"title": "Quick Bash",
			"body": "Shield Bash with a 10 s cooldown instead of 12 s.\nCooldown: 10 s"}, "the tooltip of a bar slot")
	assert_eq(_tooltip_of(_pool(6)), {"title": "Quick Bash", "subtitle": "On your bar, slot 1.",
			"body": "Shield Bash with a 10 s cooldown instead of 12 s.\nCooldown: 10 s"}, "a carried ability")
	assert_eq(_tooltip_of(_pool(2)), {"title": "Shield Rush", "subtitle": "Open: click to put it in the selected slot.",
			"body": "You dash 6 m forward and push whoever you find.\nCooldown: 16 s"}, "an open one that is not carried")
	assert_eq(_tooltip_of(_pool(1)), {"title": "Shield Bash", "subtitle": "Replaced by Quick Bash.",
			"body": "Unblockable blow that stuns whoever is in front of you.\nCooldown: 12 s"}, "the base of a variant")
	assert_eq(_tooltip_of(_pool(5)), {"title": "Rending Thrust", "subtitle": "Needs the Rending Thrust talent.",
			"body": "A piercing thrust that makes its target vulnerable.\nCooldown: 12 s"}, "one that asks for a talent")
	assert_eq(_tooltip_of(_pool(7)), {"title": "Quick Thrust", "subtitle": "Needs the Quick Thrust talent.",
			"body": "Rending Thrust with a 10 s cooldown instead of 12 s.\nCooldown: 10 s"}, "and its variant")
	# In combat the tooltip says why the bar cannot change.
	client.busy = true
	assert_eq(_tooltip_of(_pool(2))["subtitle"], "Only out of combat and with no action in progress.",
			"in combat the tooltip says why")
	client.busy = false
	# Spanish: the same window with the translations of the catalog.
	with_locale("es")
	_window.refresh()
	assert_eq([_slot(0).text, _slot(1).text, _slot(2).text], ["Golpe rápido", "Muro de escudos", "Desafío"],
			"the bar in Spanish")
	assert_eq([_pool(5).text, _pool(7).text], ["Estocada desgarradora", "Estocada rápida"], "the pool in Spanish")
	assert_eq([_window.get_abilities_label(0).text, _window.get_bar_label(0).text,
			_window.get_ultimate_label(0).text], ["Habilidades", "Barra", "Definitiva (F): llega con la especialización."],
			"the titles in Spanish")
	assert_eq(_tooltip_of(_pool(5)), {"title": "Estocada desgarradora",
			"subtitle": "Necesita el talento Estocada desgarradora.",
			"body": "Una estocada perforante que vuelve vulnerable a su objetivo.\nEnfriamiento: 12 s"},
			"the tooltip in Spanish")
	assert_eq(_tooltip_of(_pool(1))["subtitle"], "Sustituida por Golpe rápido.", "the replaced one in Spanish")
	assert_eq(_tooltip_of(_pool(2))["subtitle"], "Abierta: pulsa para ponerla en la ranura seleccionada.",
			"the open one in Spanish")
	assert_eq(_tooltip_of(_pool(6))["subtitle"], "En tu barra, ranura 1.", "the carried one in Spanish")
