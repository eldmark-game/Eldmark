extends RefCounted
## Quality capture bench, talentos step of the interfaz area (UI-30, PRG-19; N7): the talent tree window of the bow and
## of the sword and shield with the mastery level and the character level that the debug commands set
## (DEBUG_MASTERY_SET and DEBUG_LEVEL_SET), the first six nodes that can be taken spent through the window with the
## server's BUILD_STATE, an ability that a talent opened put in the bar, and the reset refused away from the Master of
## the Orders. The client enters with the [code]marksman[/code] template ([code]--loadout=marksman[/code], run.py
## passes it), so it carries the bow (in hand at first) and the sword and shield.
## [br][br]
## Captures ([code]progreso/[/code]): [code]ventana_talentos_arco_inicial[/code] (the bow's tree with its points and its
## pool of five abilities), [code]ventana_talentos_arco_habilidades[/code] (six nodes spent and Piercing Arrow, which its
## talent opened, in the third slot of the bar), [code]ventana_talentos_inicial[/code] (the sword and shield's tree with
## its points), [code]ventana_talentos_puntos_gastados[/code] (six nodes taken: the lit ones, the ones still open and the
## locked ones), [code]ventana_talentos_habilidades[/code] (Challenge, which its talent opened, in the third slot) and
## [code]ventana_talentos_reinicio_bloqueado[/code] (the reset away from the Master of the Orders: LOCKED and why). Run
## it once per language ([code]--locale en[/code] and [code]--locale es[/code]).

const CAMP: Vector2 = Vector2(0.0, -134.0)
## Character level the debug command sets: every row is open by level (the points are the mastery's).
const LEVEL: int = 25
## Mastery level of each weapon the debug command sets: its points.
const MASTERY: int = 8
## Nodes spent through the window before the capture (some points are left, so the open nodes are seen).
const NODES_TO_SPEND: int = 6

var d: Variant
## MASTERY_UPDATEs seen: [{family, level, gained}].
var _mastery: Array = []


func run(drv: Variant) -> void:
	d = drv
	if not await d.enter_world():
		return
	d.client.mastery_updated.connect(func(u: ProgressMessages.MasteryUpdate) -> void:
		_mastery.append({"family": u.family, "level": u.level, "gained": u.gained}))
	await d.wait(2.0)
	await d.tp(CAMP.x, CAMP.y, 180.0, 4.0, NAN, 1.0)
	# The debug commands: mastery 8 with the bow and with the sword and shield (their points) and level 25.
	d.cmd(NetProtocol.DEBUG_MASTERY_SET,
			NetMessages.DebugCommand.mastery_set(CombatCatalog.family_id(&"bow"), MASTERY).payload)
	d.cmd(NetProtocol.DEBUG_MASTERY_SET,
			NetMessages.DebugCommand.mastery_set(CombatCatalog.family_id(&"sword_shield"), MASTERY).payload)
	d.cmd(NetProtocol.DEBUG_LEVEL_SET, PackedByteArray([LEVEL]))
	await d.wait(2.0)
	d.hud.toggle_talent_window()
	await d.wait(1.2)
	var window: TalentWindow = d.hud.get_talent_window()
	# The marksman template starts with the bow in hand: its tree is the one shown.
	await d.shot("progreso/ventana_talentos_arco_inicial.png",
			"La ventana de talentos del arco: sus puntos, las filas abiertas por el nivel y su reserva de cinco habilidades",
			"sc_talentos: DEBUG_MASTERY_SET 8 del arco y DEBUG_LEVEL_SET 25, ventana de talentos abierta con el arco en mano")
	var bow_spent: int = await _spend(window, NODES_TO_SPEND)
	await d.wait(1.0)
	# The bar of the bow: Piercing Arrow, which its talent opened, goes to the third slot (SET_ABILITIES).
	window.get_slot_button(0, 2).pressed.emit()
	window.get_pool_button(0, 4).pressed.emit()
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_arco_habilidades.png",
			"El árbol del arco tras gastar seis puntos: Piercing Arrow, abierta por su talento, en la tercera ranura de la barra",
			"sc_talentos: %d nodos pulsados y SET_ABILITIES con la habilidad 4 de la reserva en la ranura 3" % bow_spent)
	# Q puts the sword and shield in hand: the window shows its tree.
	await d.tap(&"swap_weapon")
	await d.wait(1.5)
	window.select_section(0)
	await d.wait(0.5)
	await d.shot("progreso/ventana_talentos_inicial.png",
			"La ventana de talentos de la espada y el escudo: los puntos de la maestría y las filas abiertas por el nivel",
			"sc_talentos: DEBUG_MASTERY_SET 8 y DEBUG_LEVEL_SET 25, ventana de talentos abierta con la espada en mano")
	var spent: int = await _spend(window, NODES_TO_SPEND)
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_puntos_gastados.png",
			"La ventana de talentos tras gastar seis puntos: los nodos adquiridos, los que siguen abiertos y los cerrados",
			"sc_talentos: %d nodos pulsados, cada uno con su SET_TALENTS y el BUILD_STATE del servidor" % spent)
	# The bar of the weapon: Challenge, which its talent opened, goes to the third slot (SET_ABILITIES).
	window.get_slot_button(0, 2).pressed.emit()
	window.get_pool_button(0, 4).pressed.emit()
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_habilidades.png",
			"La barra de habilidades del arma: Challenge, abierta por su talento, en la tercera ranura",
			"sc_talentos: SET_ABILITIES con la habilidad 4 de la reserva en la ranura 3, BUILD_STATE del servidor")
	# The reset away from the Master of the Orders: the server refuses and the window says why.
	window.get_reset_button(0).pressed.emit()
	await d.wait(1.0)
	await d.shot("progreso/ventana_talentos_reinicio_bloqueado.png",
			"El reinicio del árbol lejos del Maestro de las Órdenes: el servidor lo deniega y la ventana lo dice",
			"sc_talentos: RESET_TALENTS sin el Maestro de las Órdenes cerca, respuesta LOCKED")
	d.hud.toggle_talent_window()
	await d.wait(0.5)
	d.note("maestría: %s; nodos gastados: arco %d, espada y escudo %d" % [_mastery_summary(), bow_spent, spent])


## Spends through the window the first [param count] nodes that can be taken of the tree shown (the weapon in hand), one
## at a time, waiting for the server's BUILD_STATE; returns how many were spent.
func _spend(window: TalentWindow, count: int) -> int:
	var tree: TalentTree = TalentCatalog.tree(window.get_section_family(0))
	var spent: int = 0
	if tree == null:
		return spent
	for _round: int in count:
		var clicked: bool = false
		for index: int in tree.nodes.size():
			var button: Button = window.get_node_button(0, index)
			if button == null or button.disabled:
				continue
			button.pressed.emit()
			clicked = true
			spent += 1
			await d.wait(0.7)
			break
		if not clicked:
			break
	return spent


func _mastery_summary() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _mastery:
		parts.append("%s nivel %d +%d" % [CombatCatalog.family_name(int(entry["family"])), int(entry["level"]),
				int(entry["gained"])])
	return ", ".join(parts)
