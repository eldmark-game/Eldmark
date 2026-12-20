class_name CharacterWindow
extends UIWindow
## Character window (key C; docs/progression.md §11.1, UI-26): the 3D figure (a [SubViewport] with its own
## world, a still [PlayerCharacter] with [HumanoidVisual], its appearance and its weapons, which turns when dragged), the
## two weapon slots (the other five, grayed out with "Próximamente", coming soon), name, realm, level and XP bar, realm
## and attribute points, and the sheet of maximum health and stamina: the health is the player's real maximum, the one
## the server sends in the own extra block of the snapshots ([method NetClient.get_max_health], PRG-01), and the
## stamina the one of the [CombatRules].
## [br][br]
## The equipment slots are [InventorySlotView]s of the EQUIPMENT container and their gestures (drag, drop, double
## click, drop outside) are resolved by the [InventoryWindow] given in [method bind]: items are dragged from one window
## to the other. The figure's weapons are those of the confirmed combat state ([method set_weapons]), not those of the
## inventory's optimistic view: a rejection never makes the weapon flicker.
## [br][br]
## The figure is mounted the first time it is opened ([method ensure_preview]) and its [SubViewport] only draws
## while the window is open. Client only.

const TEXT_TITLE: String = "Personaje"
const TEXT_SOON: String = "Próximamente"
const TEXT_LEVEL: String = "Nivel %d"
const TEXT_XP: String = "%s / %s XP"
const TEXT_XP_CAP: String = "Nivel máximo"
const TEXT_REALM_POINTS: String = "Puntos de reino: %d"
const TEXT_ATTRIBUTE_POINTS: String = "Puntos de atributo: %d"
const TEXT_FREE_POINTS: String = "Puntos libres: %d"
const TEXT_APPLY: String = "Aplicar"
const TEXT_RESET: String = "Reiniciar"
## Name of each attribute, in the order of [constant AttributeRules.IDS].
const TEXT_ATTRIBUTE_NAMES: Array[String] = ["Fuerza", "Destreza", "Inteligencia", "Enfoque", "Constitución"]
## What the server answers to a BUILD_REQUEST ([enum ProgressMessages.BuildState.Result]).
const TEXT_BUILD_RESULTS: Array[String] = ["", "Ese reparto no es válido", "No se puede en combate",
		"Reasignar puntos cuesta oro desde el nivel 20 (aún no disponible)", "Demasiadas peticiones, espera un momento",
		"No se puede en plena acción"]
const TEXT_HEALTH: String = "Vida máxima: %d"
const TEXT_STAMINA: String = "Resistencia máxima: %d"
## Weapon mastery (PRG-18): the title of its section, the level of a family and the text at the cap.
const TEXT_MASTERY_TITLE: String = "Maestría"
const TEXT_MASTERY_LEVEL: String = "Nivel %d"
const TEXT_MASTERY_CAP: String = "Nivel máximo"
## Name of each weapon family (PRG-18); one that is not here is shown with its id.
const TEXT_FAMILY_NAMES: Dictionary[StringName, String] = {
	&"sword_shield": "Espada y escudo",
	&"bow": "Arco",
}
## Ability picker (CMB-45, provisional until the abilities window UI-30): section title, the two buttons that rotate
## the picks and the text of an empty slot.
const TEXT_ABILITIES_TITLE: String = "Habilidades"
const TEXT_ROTATE_LEFT: String = "◀"
const TEXT_ROTATE_RIGHT: String = "▶"
const TEXT_EMPTY_ABILITY: String = "-"
## Name of each equipment slot ([enum InventoryState.EquipmentSlot]).
const SLOT_NAMES: Array[String] = ["Arma 1", "Arma 2", "Cabeza", "Torso", "Manos", "Piernas", "Pies"]
const PLAYER_SCENE_PATH: String = "res://scenes/characters/player_character.tscn"
## Size (px) of the figure.
const PREVIEW_SIZE: Vector2i = Vector2i(220, 300)
## Radians the figure turns per dragged pixel.
const TURN_RATE: float = 0.012
## Camera of the figure: front-facing (the character looks toward −Z) and at chest height. # TODO(arte): framing, light and
## background are provisional until the window gets sign-off (docs/progression.md §16).
const CAMERA_POSITION: Vector3 = Vector3(0.0, 1.1, -3.1)
const CAMERA_TARGET: Vector3 = Vector3(0.0, 0.92, 0.0)
const CAMERA_FOV: float = 38.0
const AMBIENT_COLOR: Color = Color(0.55, 0.55, 0.6, 1.0)

var _inventory: ClientInventory = null
var _progress: ClientProgress = null
var _client: NetClient = null
## Maximum health shown by [member _health_label] (to notice that it changes while the window is open).
var _shown_max_health: int = 0
var _gestures: InventoryWindow = null
var _slots: Array[InventorySlotView] = []
var _name_label: Label = null
var _realm_label: Label = null
var _level_label: Label = null
var _xp_bar: ProgressBar = null
var _xp_label: Label = null
var _realm_points_label: Label = null
var _attribute_label: Label = null
var _free_label: Label = null
var _attribute_value_labels: Array[Label] = []
var _minus_buttons: Array[Button] = []
var _plus_buttons: Array[Button] = []
var _apply_button: Button = null
var _reset_button: Button = null
var _build_notice: Label = null
## The split being edited (points spent in each attribute); it starts from the server's and goes back to it with every
## BUILD_STATE.
var _pending_spent: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## The last BUILD_STATE seen (to notice a new one in [method refresh]).
var _seen_build: ProgressMessages.BuildState = null
## Id of the last BUILD_REQUEST sent (0 = none).
var _request_id: int = 0
## [code](message: ProgressMessages.BuildRequest) -> bool[/code]: sends the BUILD_REQUEST (set by the HUD; by default
## it goes through [member _client]).
var send_build: Callable = Callable()
var _health_label: Label = null
var _stamina_label: Label = null
## One row per equipped weapon (slot 0 and slot 1): the mastery of its family (PRG-18).
var _mastery_rows: Array[MasteryRow] = []
## One row per equipped weapon (slot 0 = the active one, slot 1 = the other one): the three abilities of its bar (CMB-45).
var _ability_rows: Array[AbilityRow] = []
var _preview_container: SubViewportContainer = null
var _viewport: SubViewport = null
var _turntable: Node3D = null
var _preview: PlayerCharacter = null
var _visual: HumanoidVisual = null
var _display_name: String = ""
var _realm: int = NetProtocol.Realm.NONE
var _appearance_bytes: PackedByteArray = PackedByteArray()
var _weapon_id: int = 0
var _alt_weapon_id: int = 0
var _dragging_preview: bool = false


## The widgets of one mastery row (PRG-18): the family of an equipped weapon, its level, its bar and its XP.
class MasteryRow:
	extends RefCounted
	var box: VBoxContainer = null
	var name_label: Label = null
	var level_label: Label = null
	var bar: ProgressBar = null
	var xp_label: Label = null


## The widgets of one ability row (CMB-45): the family of an equipped weapon, the three abilities of its bar in order
## and the two buttons that rotate the picks (provisional until UI-30).
class AbilityRow:
	extends RefCounted
	var box: VBoxContainer = null
	var name_label: Label = null
	var ability_labels: Array[Label] = []
	var left_button: Button = null
	var right_button: Button = null


func _init() -> void:
	super()
	name = "CharacterWindow"
	window_title = TEXT_TITLE
	var content: VBoxContainer = get_content()
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 14)
	content.add_child(top)
	_preview_container = SubViewportContainer.new()
	_preview_container.name = "Figura"
	_preview_container.stretch = true
	_preview_container.custom_minimum_size = Vector2(PREVIEW_SIZE)
	_preview_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_container.gui_input.connect(_on_preview_input)
	top.add_child(_preview_container)
	var sheet := VBoxContainer.new()
	sheet.name = "Hoja"
	sheet.custom_minimum_size = Vector2(220.0, 0.0)
	sheet.add_theme_constant_override(&"separation", 6)
	top.add_child(sheet)
	_name_label = _add_label(sheet, "Nombre", &"HeaderLabel")
	_realm_label = _add_label(sheet, "Reino", &"DimLabel")
	_level_label = _add_label(sheet, "Nivel", &"")
	_xp_bar = ProgressBar.new()
	_xp_bar.name = "BarraXP"
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 1.0
	_xp_bar.step = 0.0
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0.0, 10.0)
	sheet.add_child(_xp_bar)
	_xp_label = _add_label(sheet, "XP", &"DimLabel")
	_realm_points_label = _add_label(sheet, "PuntosReino", &"")
	_attribute_label = _add_label(sheet, "PuntosAtributo", &"")
	_free_label = _add_label(sheet, "PuntosLibres", &"DimLabel")
	for index: int in AttributeRules.COUNT:
		var row := HBoxContainer.new()
		row.name = "Atributo%d" % index
		sheet.add_child(row)
		var attribute_name := Label.new()
		attribute_name.text = TEXT_ATTRIBUTE_NAMES[index]
		attribute_name.custom_minimum_size = Vector2(108.0, 0.0)
		row.add_child(attribute_name)
		var value := Label.new()
		value.custom_minimum_size = Vector2(34.0, 0.0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		var minus := Button.new()
		minus.text = "-"
		minus.pressed.connect(_on_attribute_step.bind(index, -1))
		row.add_child(minus)
		var plus := Button.new()
		plus.text = "+"
		plus.pressed.connect(_on_attribute_step.bind(index, 1))
		row.add_child(plus)
		_attribute_value_labels.append(value)
		_minus_buttons.append(minus)
		_plus_buttons.append(plus)
	var build_buttons := HBoxContainer.new()
	build_buttons.name = "BotonesBuild"
	sheet.add_child(build_buttons)
	_apply_button = Button.new()
	_apply_button.text = TEXT_APPLY
	_apply_button.pressed.connect(_on_apply_pressed)
	build_buttons.add_child(_apply_button)
	_reset_button = Button.new()
	_reset_button.text = TEXT_RESET
	_reset_button.pressed.connect(_on_reset_pressed)
	build_buttons.add_child(_reset_button)
	_build_notice = _add_label(sheet, "AvisoBuild", &"DimLabel")
	_build_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_notice.custom_minimum_size = Vector2(220.0, 0.0)
	sheet.add_child(HSeparator.new())
	_health_label = _add_label(sheet, "Vida", &"")
	_stamina_label = _add_label(sheet, "Resistencia", &"")
	sheet.add_child(HSeparator.new())
	_add_label(sheet, "MaestriaTitulo", &"DimLabel").text = TEXT_MASTERY_TITLE
	for slot: int in range(InventoryState.OPEN_EQUIPMENT_SLOTS):
		var row := MasteryRow.new()
		row.box = VBoxContainer.new()
		row.box.name = "Maestria%d" % slot
		row.box.add_theme_constant_override(&"separation", 1)
		sheet.add_child(row.box)
		var head := HBoxContainer.new()
		row.box.add_child(head)
		row.name_label = _add_label(head, "Nombre", &"")
		row.name_label.custom_minimum_size = Vector2(120.0, 0.0)
		row.level_label = _add_label(head, "Nivel", &"")
		row.level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.bar = ProgressBar.new()
		row.bar.name = "Barra"
		row.bar.min_value = 0.0
		row.bar.max_value = 1.0
		row.bar.step = 0.0
		row.bar.show_percentage = false
		row.bar.custom_minimum_size = Vector2(0.0, 8.0)
		row.box.add_child(row.bar)
		row.xp_label = _add_label(row.box, "XP", &"DimLabel")
		_mastery_rows.append(row)
	sheet.add_child(HSeparator.new())
	_add_label(sheet, "HabilidadesTitulo", &"DimLabel").text = TEXT_ABILITIES_TITLE
	for slot: int in range(InventoryState.OPEN_EQUIPMENT_SLOTS):
		var ability_row := AbilityRow.new()
		ability_row.box = VBoxContainer.new()
		ability_row.box.name = "Habilidades%d" % slot
		ability_row.box.add_theme_constant_override(&"separation", 1)
		sheet.add_child(ability_row.box)
		var abilities_head := HBoxContainer.new()
		ability_row.box.add_child(abilities_head)
		ability_row.name_label = _add_label(abilities_head, "Nombre", &"")
		ability_row.name_label.custom_minimum_size = Vector2(120.0, 0.0)
		ability_row.name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ability_row.left_button = Button.new()
		ability_row.left_button.name = "Izquierda"
		ability_row.left_button.text = TEXT_ROTATE_LEFT
		ability_row.left_button.pressed.connect(_rotate_picks.bind(slot, -1))
		abilities_head.add_child(ability_row.left_button)
		ability_row.right_button = Button.new()
		ability_row.right_button.name = "Derecha"
		ability_row.right_button.text = TEXT_ROTATE_RIGHT
		ability_row.right_button.pressed.connect(_rotate_picks.bind(slot, 1))
		abilities_head.add_child(ability_row.right_button)
		var abilities_row := HBoxContainer.new()
		abilities_row.name = "Barra"
		abilities_row.add_theme_constant_override(&"separation", 4)
		ability_row.box.add_child(abilities_row)
		for index: int in CombatState.ABILITY_SLOTS:
			var ability_label: Label = _add_label(abilities_row, "Habilidad%d" % index, &"DimLabel")
			ability_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ability_row.ability_labels.append(ability_label)
		_ability_rows.append(ability_row)
	content.add_child(HSeparator.new())
	var equipment := HBoxContainer.new()
	equipment.name = "Equipo"
	equipment.add_theme_constant_override(&"separation", 6)
	content.add_child(equipment)
	for slot: int in range(InventoryState.EQUIPMENT_SLOTS):
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override(&"separation", 2)
		equipment.add_child(cell)
		var view_slot := InventorySlotView.new()
		view_slot.name = "Ranura%d" % slot
		view_slot.container = InventoryState.ContainerId.EQUIPMENT
		view_slot.slot = slot
		view_slot.empty_title = SLOT_NAMES[slot]
		if slot >= InventoryState.OPEN_EQUIPMENT_SLOTS:
			view_slot.locked = true
			view_slot.empty_subtitle = TEXT_SOON
		cell.add_child(view_slot)
		var caption := Label.new()
		caption.theme_type_variation = &"DimLabel"
		caption.text = SLOT_NAMES[slot]
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override(&"font_size", 12)
		cell.add_child(caption)
		_slots.append(view_slot)
	opened.connect(_on_opened)
	closed.connect(_on_closed)
	refresh()


func _ready() -> void:
	super()
	var tooltip: UITooltip = UITooltip.get_shared(get_tree())
	for view_slot: InventorySlotView in _slots:
		view_slot.bind_tooltip(tooltip)


## Connects the window to the player's inventory and progress and to the [InventoryWindow] that resolves the
## gestures of its slots (this window also counts as "inside" when dropping).
func bind(inventory: ClientInventory, progress: ClientProgress, gestures: InventoryWindow) -> void:
	if _inventory != null and _inventory.view_changed.is_connected(refresh):
		_inventory.view_changed.disconnect(refresh)
	if _progress != null and _progress.changed.is_connected(refresh):
		_progress.changed.disconnect(refresh)
	_inventory = inventory
	_progress = progress
	if _inventory != null:
		_inventory.view_changed.connect(refresh)
	if _progress != null:
		_progress.changed.connect(refresh)
	if gestures != _gestures:
		_gestures = gestures
		if _gestures != null:
			_gestures.add_drop_zone(self)
			for view_slot: InventorySlotView in _slots:
				_gestures.connect_slot(view_slot)
	refresh()


## Connects the window to the network client: its snapshots carry the player's real maximum health (PRG-01). Without
## a client, or until the first extra block arrives, the sheet shows the maximum of the [CombatRules].
func bind_client(client: NetClient) -> void:
	_client = client
	refresh()


## Name, realm (code from [enum NetProtocol.Realm]) and the 8 B of the player's appearance (those from their own
## SPAWN; invalid ones fall back to their realm's default, [method AppearanceApplier.resolve]).
func set_identity(display_name: String, realm: int, appearance: PackedByteArray) -> void:
	_display_name = display_name
	_realm = realm
	_appearance_bytes = appearance
	if is_instance_valid(_visual):
		AppearanceApplier.apply_bytes(_visual, _appearance_bytes, _realm)
	refresh()


## The figure's weapons: the active one and the one in the other slot ([CombatCatalog] ids, from the confirmed state).
func set_weapons(weapon_id: int, alt_weapon_id: int) -> void:
	_weapon_id = weapon_id
	_alt_weapon_id = alt_weapon_id
	if is_instance_valid(_preview):
		_preview.combat.weapon_id = weapon_id
		_preview.combat.alt_weapon_id = alt_weapon_id
	_refresh_mastery()
	_refresh_ability_rows()


## Rebuilds the equipment slots and the texts.
func refresh() -> void:
	for view_slot: InventorySlotView in _slots:
		if _gestures != null and _inventory != null:
			_gestures.present_slot(view_slot)
		else:
			view_slot.show_item(null)
	_name_label.text = _display_name
	_realm_label.text = NetProtocol.realm_display_name(_realm) if _realm != NetProtocol.Realm.NONE else ""
	var level: int = _progress.get_level() if _progress != null else 1
	_level_label.text = TEXT_LEVEL % level
	_xp_bar.value = _progress.get_xp_fraction() if _progress != null else 0.0
	if _progress != null and _progress.get_xp_to_next() <= 0 and _progress.has_progress():
		_xp_label.text = TEXT_XP_CAP
	else:
		_xp_label.text = TEXT_XP % [str(_progress.get_xp_in_level() if _progress != null else 0),
				str(_progress.get_xp_to_next() if _progress != null else 0)]
	_realm_points_label.text = TEXT_REALM_POINTS % (_progress.get_realm_points() if _progress != null else 0)
	# With the build, the points the level has given (the free ones are those minus what is spent).
	var earned: int = _progress.get_attribute_points() if _progress != null else 0
	if _progress != null and _progress.has_build():
		earned = AttributeRules.points_at(_progress.get_level())
	_attribute_label.text = TEXT_ATTRIBUTE_POINTS % earned
	_refresh_attributes()
	var rules: CombatRules = CombatCatalog.rules()
	_shown_max_health = _max_health(rules)
	_health_label.text = TEXT_HEALTH % _shown_max_health
	_stamina_label.text = TEXT_STAMINA % rules.stamina_max
	_refresh_mastery()
	_refresh_ability_rows()


## The mastery rows (PRG-18): one per equipped weapon, with the name of its family, its level and the bar of its
## XP. A slot without a weapon hides its row; until the server's MASTERY_UPDATE of the family arrives, the row shows
## only the name.
func _refresh_mastery() -> void:
	for slot: int in _mastery_rows.size():
		var row: MasteryRow = _mastery_rows[slot]
		var family: StringName = CombatCatalog.family_of(_weapon_id if slot == 0 else _alt_weapon_id)
		row.box.visible = not family.is_empty()
		if family.is_empty():
			continue
		row.name_label.text = TEXT_FAMILY_NAMES.get(family, String(family))
		var update: ProgressMessages.MasteryUpdate = null
		if _progress != null:
			update = _progress.get_mastery(CombatCatalog.family_id(family))
		if update == null:
			row.level_label.text = ""
			row.bar.value = 0.0
			row.xp_label.text = ""
			continue
		row.level_label.text = TEXT_MASTERY_LEVEL % update.level
		row.bar.value = 0.0 if update.xp_to_next <= 0 \
				else clampf(float(update.xp_in_level) / float(update.xp_to_next), 0.0, 1.0)
		row.xp_label.text = TEXT_MASTERY_CAP if update.xp_to_next <= 0 \
				else TEXT_XP % [str(update.xp_in_level), str(update.xp_to_next)]


## The ability rows (CMB-45): one per equipped weapon, with the name of its family and the three abilities its bar
## carries now, from the last BUILD_STATE (by loadout slot) or the weapon's default picks until it arrives. Provisional
## until the abilities window (UI-30).
func _refresh_ability_rows() -> void:
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	var second_active: bool = _is_second_active()
	for slot: int in _ability_rows.size():
		var row: AbilityRow = _ability_rows[slot]
		var weapon_id: int = _weapon_id if slot == 0 else _alt_weapon_id
		var family: StringName = CombatCatalog.family_of(weapon_id)
		var weapon: WeaponTicks = CombatCatalog.weapon(weapon_id) if weapon_id != 0 else null
		row.box.visible = not family.is_empty() and weapon != null
		if not row.box.visible:
			continue
		row.name_label.text = TEXT_FAMILY_NAMES.get(family, String(family))
		var picks: PackedInt32Array = _row_picks(slot, weapon, build, second_active)
		for index: int in CombatState.ABILITY_SLOTS:
			var ability_id: int = weapon.slot_ability_id(index, picks[index])
			row.ability_labels[index].text = CombatText.ability_title(ability_id) if ability_id != 0 \
					else TEXT_EMPTY_ABILITY
		var can_rotate: bool = _can_send() and CombatCatalog.family_id(family) != 0 \
				and not weapon.ability_pool_ids.is_empty() and _can_change_abilities()
		row.left_button.disabled = not can_rotate
		row.right_button.disabled = not can_rotate


# The three picks of window row [param slot] (0 = the active weapon, 1 = the other one): from [param build] by loadout
# slot (picks_1 = slot 1, picks_2 = slot 2; the active weapon is the one in slot 2 when combat.is_second_slot()), or
# the weapon's default picks until the build arrives.
func _row_picks(slot: int, weapon: WeaponTicks, build: ProgressMessages.BuildState,
		second_active: bool) -> PackedInt32Array:
	var picks := PackedInt32Array()
	if build == null:
		for index: int in CombatState.ABILITY_SLOTS:
			picks.append(weapon.default_pick(index))
		return picks
	var source: PackedInt32Array = build.picks_2 if (slot == 0) == second_active else build.picks_1
	for index: int in CombatState.ABILITY_SLOTS:
		picks.append(source[index] if index < source.size() else 0)
	return picks


# true if the local character's active weapon is the one in loadout slot 2 (picks_2), from the client's state; false
# without a client or a character.
func _is_second_active() -> bool:
	if _client == null:
		return false
	var character: PlayerCharacter = _client.get_character()
	return is_instance_valid(character) and character.combat.is_second_slot()


# true if the local character may change its picks now: out of combat and with no action in progress. Without a client
# it cannot be known from the window and the server is left to refuse (IN_COMBAT or BUSY).
func _can_change_abilities() -> bool:
	if _client == null:
		return true
	if _client.is_in_combat() or _client.is_dead() or _client.is_downed():
		return false
	var character: PlayerCharacter = _client.get_character()
	return not is_instance_valid(character) or character.combat.action == CombatState.Action.NONE


## The attribute rows (UI-74): the totals being edited, the points still free and the buttons. A new BUILD_STATE puts
## the split back to the server's one and, if it answers the last request, shows why it was refused.
func _refresh_attributes() -> void:
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	if build != _seen_build:
		_seen_build = build
		if build != null:
			_pending_spent = build.spent.duplicate()
			if build.request_id != 0 and build.request_id == _request_id:
				_build_notice.text = TEXT_BUILD_RESULTS[clampi(build.code, 0, TEXT_BUILD_RESULTS.size() - 1)]
	var can_send: bool = _can_send()
	var left: int = _points_left()
	_free_label.text = TEXT_FREE_POINTS % maxi(left, 0)
	for index: int in AttributeRules.COUNT:
		_attribute_value_labels[index].text = str(AttributeRules.BASE + _pending_spent[index])
		_minus_buttons[index].disabled = not can_send or _pending_spent[index] <= 0
		_plus_buttons[index].disabled = not can_send or left <= 0
	_apply_button.disabled = not can_send or _pending_spent == (build.spent if build != null else _pending_spent)
	_reset_button.disabled = not can_send or _pending_spent == PackedInt32Array([0, 0, 0, 0, 0])


# Points still free with the split being edited: those the level gives minus what the server has, minus what was added.
func _points_left() -> int:
	var free: int = _progress.get_free_points() if _progress != null else 0
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	for index: int in AttributeRules.COUNT:
		free -= _pending_spent[index] - (build.spent[index] if build != null else 0)
	return free


# true if a BUILD_REQUEST can be sent: the server has sent the build and there is a client (or a sender).
func _can_send() -> bool:
	return _progress != null and _progress.has_build() and (_client != null or send_build.is_valid())


## Adds a point to attribute [param index] (false if none is free or nothing can be sent).
func add_attribute_point(index: int) -> bool:
	if not _can_send() or index < 0 or index >= AttributeRules.COUNT or _points_left() <= 0:
		return false
	_pending_spent[index] += 1
	refresh()
	return true


## Takes a point back from attribute [param index] (false if it has none spent or nothing can be sent).
func remove_attribute_point(index: int) -> bool:
	if not _can_send() or index < 0 or index >= AttributeRules.COUNT or _pending_spent[index] <= 0:
		return false
	_pending_spent[index] -= 1
	refresh()
	return true


## The split being edited (points spent in each attribute).
func get_pending_spent() -> PackedInt32Array:
	return _pending_spent.duplicate()


func get_free_label() -> Label:
	return _free_label


func get_attribute_value_label(index: int) -> Label:
	return _attribute_value_labels[index]


func get_apply_button() -> Button:
	return _apply_button


func get_reset_button() -> Button:
	return _reset_button


func get_build_notice() -> Label:
	return _build_notice


func _on_attribute_step(index: int, step: int) -> void:
	if step > 0:
		add_attribute_point(index)
	else:
		remove_attribute_point(index)


func _on_apply_pressed() -> void:
	_send_build(ProgressMessages.BuildRequest.spend(_next_request_id(), _pending_spent))


func _on_reset_pressed() -> void:
	_send_build(ProgressMessages.BuildRequest.reset(_next_request_id()))


# ◀ (step -1) moves each pick one slot to the left ([1, 2, 3] -> [2, 3, 1]) and ▶ (step 1) one to the right
# ([1, 2, 3] -> [3, 1, 2]); the rotated picks go in a SET_ABILITIES to the server (CMB-45). It sends only when the build
# has arrived, the family has an id and a pool and the local character is out of combat with no action in progress.
func _rotate_picks(slot: int, step: int) -> void:
	if step == 0 or slot < 0 or slot >= _ability_rows.size() or not _can_send():
		return
	var weapon_id: int = _weapon_id if slot == 0 else _alt_weapon_id
	var family: StringName = CombatCatalog.family_of(weapon_id)
	var family_id: int = CombatCatalog.family_id(family)
	var weapon: WeaponTicks = CombatCatalog.weapon(weapon_id) if weapon_id != 0 else null
	if family.is_empty() or family_id == 0 or weapon == null or weapon.ability_pool_ids.is_empty() \
			or not _can_change_abilities():
		return
	var build: ProgressMessages.BuildState = _progress.get_build() if _progress != null else null
	var picks: PackedInt32Array = _row_picks(slot, weapon, build, _is_second_active())
	var rotated := PackedInt32Array()
	for index: int in CombatState.ABILITY_SLOTS:
		var source: int = (index + (1 if step < 0 else CombatState.ABILITY_SLOTS - 1)) % CombatState.ABILITY_SLOTS
		rotated.append(picks[source])
	_send_build(ProgressMessages.BuildRequest.set_abilities(_next_request_id(), family_id, rotated))


func _next_request_id() -> int:
	_request_id = (_request_id % 0xFFFFFFFE) + 1
	return _request_id


func _send_build(message: ProgressMessages.BuildRequest) -> void:
	var sent: bool = false
	if send_build.is_valid():
		sent = send_build.call(message)
	elif _client != null:
		sent = _client.send_build_request(message)
	if not sent:
		_build_notice.text = "Sin conexión con el servidor"


## The player's real maximum health (the server's, from the own extra block of the snapshots) or, without a client or
## until it arrives, the maximum of [param rules].
func _max_health(rules: CombatRules) -> int:
	if _client != null and _client.has_health() and _client.get_max_health() > 0:
		return _client.get_max_health()
	return rules.health_max


## Equipment slot [param slot] ([enum InventoryState.EquipmentSlot]).
func get_slot_view(slot: int) -> InventorySlotView:
	return _slots[slot] if slot >= 0 and slot < _slots.size() else null


func get_level_label() -> Label:
	return _level_label


func get_xp_bar() -> ProgressBar:
	return _xp_bar


func get_xp_label() -> Label:
	return _xp_label


func get_name_label() -> Label:
	return _name_label


func get_realm_points_label() -> Label:
	return _realm_points_label


func get_attribute_label() -> Label:
	return _attribute_label


func get_health_label() -> Label:
	return _health_label


## The row of the mastery of the weapon in slot [param slot] (0 or 1); null if there is none.
func get_mastery_row(slot: int) -> MasteryRow:
	return _mastery_rows[slot] if slot >= 0 and slot < _mastery_rows.size() else null


## The ability row of the weapon in window slot [param slot] (0 = the active weapon, 1 = the other one); null if there
## is none.
func get_ability_row(slot: int) -> AbilityRow:
	return _ability_rows[slot] if slot >= 0 and slot < _ability_rows.size() else null


## The figure's [HumanoidVisual] (null until [method ensure_preview]).
func get_preview_visual() -> HumanoidVisual:
	return _visual


## The figure's still [PlayerCharacter] (null until [method ensure_preview]).
func get_preview_character() -> PlayerCharacter:
	return _preview


func get_preview_viewport() -> SubViewport:
	return _viewport


## Turn of the figure (radians).
func get_preview_yaw() -> float:
	return _turntable.rotation.y if is_instance_valid(_turntable) else 0.0


## Turns the figure by the amount corresponding to dragging [param pixels] horizontally.
func rotate_preview(pixels: float) -> void:
	if is_instance_valid(_turntable):
		_turntable.rotation.y = wrapf(_turntable.rotation.y + pixels * TURN_RATE, -PI, PI)


## Mounts the figure if it is not there yet (when the window is first opened) and returns it. Null if there is no tree or
## the character could not be loaded.
func ensure_preview() -> HumanoidVisual:
	if is_instance_valid(_visual):
		return _visual
	if not is_inside_tree():
		return null
	_viewport = SubViewport.new()
	_viewport.name = "Mundo"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.size = PREVIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_preview_container.add_child(_viewport)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = AMBIENT_COLOR
	_viewport.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 160.0, 0.0)
	_viewport.add_child(light)
	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	_viewport.add_child(camera)
	camera.look_at_from_position(CAMERA_POSITION, CAMERA_TARGET, Vector3.UP)
	_turntable = Node3D.new()
	_turntable.name = "Giro"
	_viewport.add_child(_turntable)
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	_preview = scene.instantiate() as PlayerCharacter if scene != null else null
	if _preview == null:
		push_warning("[Eldmark] No se pudo montar la figura de la ventana de personaje")
		return null
	_preview.name = "Figura"
	# Nobody simulates this character: without this the animator always sees it in the air and shows it in the fall pose (UI-49).
	_preview.grounded = true
	_turntable.add_child(_preview)
	_visual = HumanoidVisual.install_replacing_placeholder(_preview)
	if _visual != null:
		AppearanceApplier.apply_bytes(_visual, _appearance_bytes, _realm)
	set_weapons(_weapon_id, _alt_weapon_id)
	return _visual


func _on_opened() -> void:
	ensure_preview()
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	refresh()


func _on_closed() -> void:
	_dragging_preview = false
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## The maximum health changes with the level and with the zone (normalized or not): while the window is open the
## sheet is refreshed when the server's value changes.
func _process(_delta: float) -> void:
	if _client == null or not is_visible_in_tree():
		return
	if _shown_max_health != _max_health(CombatCatalog.rules()):
		refresh()


func _on_preview_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging_preview = button.pressed
		_preview_container.accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging_preview:
		rotate_preview(motion.relative.x)
		_preview_container.accept_event()


static func _add_label(parent: Control, label_name: String, variation: StringName) -> Label:
	var label := Label.new()
	label.name = label_name
	label.theme_type_variation = variation
	parent.add_child(label)
	return label
