extends RefCounted
## Quality capture bench, habilidades step of the interfaz area (CMB-45): the ability rows of the character window
## (the three abilities of the bar of each equipped weapon, with the buttons that rotate them) and the action bar
## after rotating the picks of the weapon in hand.
## [br][br]
## Captures ([code]progreso/[/code]): [code]ventana_personaje_habilidades[/code] (the default bar),
## [code]ventana_personaje_habilidades_rotadas[/code] (after pressing ▶ once: the server's BUILD_STATE and the
## rotation) and [code]barra_habilidades_reordenadas[/code] (the action bar with the reordered abilities). Run it
## once per language ([code]--locale en[/code] and [code]--locale es[/code]).

const CAMP: Vector2 = Vector2(0.0, -134.0)

var d: Variant


func run(drv: Variant) -> void:
	d = drv
	if not await d.enter_world():
		return
	await d.ensure_alive()
	await d.tp(CAMP.x, CAMP.y, 180.0, 4.0, NAN, 1.0)
	await d.wait(1.5)
	d.hud.toggle_character_window()
	await d.wait(1.2)
	await d.shot("progreso/ventana_personaje_habilidades.png",
			"La ventana de personaje con las habilidades de la barra del arma en mano (las de por defecto)",
			"sc_habilidades: ventana de personaje abierta, barra por defecto")
	# ▶ once: the picks rotate one place and the server answers with the BUILD_STATE.
	var window: CharacterWindow = d.hud.get_character_window()
	var row: CharacterWindow.AbilityRow = window.get_ability_row(0)
	if row != null and not row.right_button.disabled:
		row.right_button.pressed.emit()
	else:
		d.note("el botón de rotar no estaba disponible: sin build o en combate")
	await d.wait(1.5)
	await d.shot("progreso/ventana_personaje_habilidades_rotadas.png",
			"La ventana de personaje tras rotar la barra: las habilidades en su nuevo orden",
			"sc_habilidades: BUILD_REQUEST 5 SET_ABILITIES con la barra rotada y el BUILD_STATE del servidor")
	d.hud.toggle_character_window()
	await d.wait(0.8)
	await d.shot("progreso/barra_habilidades_reordenadas.png",
			"La barra de habilidades con las habilidades reordenadas",
			"sc_habilidades: ventana cerrada, barra de habilidades tras la rotación")
	d.note("barra: %s" % [_bar_summary()])


func _bar_summary() -> String:
	var parts: PackedStringArray = PackedStringArray()
	var state: CombatState = d.client.get_character().combat
	var weapon: WeaponTicks = CombatCatalog.weapon(state.weapon_id)
	for index: int in CombatState.ABILITY_SLOTS:
		var ability: AbilityTicks = CombatCatalog.ability(AbilityRules.bar_ability_id(state, weapon, index))
		parts.append(String(ability.name) if ability != null else "-")
	return ", ".join(parts)
