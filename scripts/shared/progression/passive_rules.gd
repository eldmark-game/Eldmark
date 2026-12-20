class_name PassiveRules
extends RefCounted
## Rules of the closed set of passives (CMB-55, docs/advancement.md section 7.3): whether a passive applies in a
## [PassiveContext] and the caps its data must respect. Shared: no clock and no randomness. The validation
## messages follow the catalog's style (Spanish, for the server log; never shown to a player).

## Least internal cooldown of a trigger, and of a capstone (seconds).
const MIN_ICD_S: float = 6.0
const MIN_CAPSTONE_ICD_S: float = 20.0
## Most a STAT adds: unconditional, conditional and capstone.
const MAX_UNCONDITIONAL: float = 0.05
const MAX_CONDITIONAL: float = 0.12
const MAX_CAPSTONE: float = 0.25
## Most the effect of a trigger gives and how long it lasts (seconds).
const MAX_TRIGGER_MAGNITUDE: float = 0.20
const MAX_TRIGGER_DURATION_S: float = 6.0
## Most flat damage a trigger's effect deals (PRG-19: Reprisal).
const MAX_TRIGGER_DAMAGE: int = 100
## Most a STAT takes off the knockback received (a control magnitude, not an efficacy percentage).
const MAX_KNOCKBACK_TAKEN: float = 0.5
## Most seconds a STAT adds to the duration of the statuses it applies to.
const MAX_DURATION_ADD_S: float = 2.0
## Most targets an AREA_TARGETS passive adds.
const MAX_AREA_TARGETS: int = 1

const _EPSILON: float = 0.0001


## true if [param passive] applies in [param context]. The weapon family and the weapon tag are requirements of
## their own (a tree's passive only works with that weapon active, whatever else it asks for).
static func matches(passive: PassiveTicks, context: PassiveContext) -> bool:
	if not passive.family.is_empty() and context.owner_family != passive.family:
		return false
	if passive.weapon_tag != 0 and (context.owner_tags & passive.weapon_tag) == 0:
		return false
	match passive.condition:
		PassiveDefinition.Condition.ALWAYS, PassiveDefinition.Condition.WEAPON_ACTIVE, \
				PassiveDefinition.Condition.WEAPON_TAG:
			return true
		PassiveDefinition.Condition.TARGET_HEALTH_BELOW:
			return context.has_target and context.target_health < passive.threshold
		PassiveDefinition.Condition.SELF_HEALTH_ABOVE:
			return context.owner_health > passive.threshold
		PassiveDefinition.Condition.SELF_HEALTH_BELOW:
			return context.owner_health < passive.threshold
		PassiveDefinition.Condition.TARGET_HAS_STATUS:
			return context.has_target and passive.status_id != 0 and context.target_status_ids.has(passive.status_id)
		PassiveDefinition.Condition.TARGET_CONTROLLED:
			return context.has_target and context.target_controlled
		PassiveDefinition.Condition.RANGE_ABOVE:
			return context.has_target and context.range_m > passive.threshold
		PassiveDefinition.Condition.RANGE_BELOW:
			return context.has_target and context.range_m < passive.threshold
		PassiveDefinition.Condition.SELF_STILL:
			return context.owner_still
		PassiveDefinition.Condition.BLOCKING:
			return context.owner_blocking
		PassiveDefinition.Condition.FROM_BEHIND:
			return context.from_behind
	return false


## Caps and consistency of [param definition]; empty when it is a valid passive of the closed set.
static func errors_of(definition: PassiveDefinition) -> PackedStringArray:
	var errors := PackedStringArray()
	var label: String = "pasiva %s" % definition.id
	if definition.id.is_empty():
		errors.append("pasiva sin id")
	if definition.kind != PassiveDefinition.Kind.STAT and definition.kind != PassiveDefinition.Kind.TRIGGER:
		errors.append("%s: kind %d no válido" % [label, definition.kind])
	if definition.condition < PassiveDefinition.Condition.ALWAYS \
			or definition.condition > PassiveDefinition.Condition.FROM_BEHIND:
		errors.append("%s: condición %d no válida" % [label, definition.condition])
	_check_condition(definition, label, errors)
	if definition.kind == PassiveDefinition.Kind.STAT:
		_check_stat(definition, label, errors)
	else:
		_check_trigger(definition, label, errors)
	return errors


static func _check_condition(definition: PassiveDefinition, label: String, errors: PackedStringArray) -> void:
	match definition.condition:
		PassiveDefinition.Condition.WEAPON_ACTIVE:
			if definition.family.is_empty():
				errors.append("%s: WEAPON_ACTIVE sin familia de arma" % label)
		PassiveDefinition.Condition.WEAPON_TAG:
			if definition.weapon_tag == 0:
				errors.append("%s: WEAPON_TAG sin etiqueta" % label)
		PassiveDefinition.Condition.TARGET_HEALTH_BELOW, PassiveDefinition.Condition.SELF_HEALTH_ABOVE, \
				PassiveDefinition.Condition.SELF_HEALTH_BELOW:
			_check_health_threshold(definition.threshold, label, errors)
		PassiveDefinition.Condition.RANGE_ABOVE, PassiveDefinition.Condition.RANGE_BELOW:
			if definition.threshold <= 0.0:
				errors.append("%s: la distancia del umbral debe ser positiva" % label)
		PassiveDefinition.Condition.TARGET_HAS_STATUS:
			if CombatCatalog.status_id(definition.status) == 0:
				errors.append("%s: el estado %s no existe" % [label, definition.status])
	if not definition.family.is_empty() and not CombatCatalog.families().has(definition.family):
		errors.append("%s: la familia de arma %s no existe" % [label, definition.family])
	if definition.weapon_tag != 0 and (definition.weapon_tag & (definition.weapon_tag - 1)) != 0:
		errors.append("%s: la etiqueta del arma es un solo bit" % label)


static func _check_stat(definition: PassiveDefinition, label: String, errors: PackedStringArray) -> void:
	if definition.statistic < PassiveDefinition.Statistic.DAMAGE \
			or definition.statistic > PassiveDefinition.Statistic.KNOCKBACK_TAKEN:
		errors.append("%s: estadística %d no válida" % [label, definition.statistic])
	if definition.source < PassiveDefinition.Source.ALL or definition.source > PassiveDefinition.Source.DAMAGE_TYPE:
		errors.append("%s: origen %d no válido" % [label, definition.source])
	var unconditional: bool = definition.condition == PassiveDefinition.Condition.ALWAYS \
			and definition.family.is_empty() and definition.weapon_tag == 0
	var cap: float = MAX_UNCONDITIONAL if unconditional else MAX_CONDITIONAL
	if definition.capstone:
		cap = MAX_CAPSTONE
	if definition.statistic == PassiveDefinition.Statistic.KNOCKBACK_TAKEN:
		cap = MAX_KNOCKBACK_TAKEN
	if definition.statistic == PassiveDefinition.Statistic.AREA_TARGETS:
		if definition.value < 0.0 or definition.value > float(MAX_AREA_TARGETS) + _EPSILON \
				or not is_equal_approx(definition.value, roundf(definition.value)):
			errors.append("%s: AREA_TARGETS fuera de rango (0-%d)" % [label, MAX_AREA_TARGETS])
	elif absf(definition.value) > cap + _EPSILON:
		errors.append("%s: %.1f %% supera el tope de %.0f %% (%s)" % [
			label, definition.value * 100.0, cap * 100.0, "incondicional" if unconditional else "condicional"])
	if definition.source == PassiveDefinition.Source.DAMAGE_TYPE and definition.damage_type_mask == 0:
		errors.append("%s: DAMAGE_TYPE sin tipos de daño" % label)
	if definition.statistic != PassiveDefinition.Statistic.DAMAGE and definition.source != PassiveDefinition.Source.ALL:
		errors.append("%s: el filtro de origen solo vale para DAMAGE" % label)
	if definition.projectile_only and definition.statistic != PassiveDefinition.Statistic.DAMAGE \
			and definition.statistic != PassiveDefinition.Statistic.ARMOR_PENETRATION:
		errors.append("%s: projectile_only solo vale para DAMAGE y ARMOR_PENETRATION" % label)
	if definition.full_draw_only and definition.statistic != PassiveDefinition.Statistic.DAMAGE \
			and definition.statistic != PassiveDefinition.Statistic.ARMOR_PENETRATION:
		errors.append("%s: full_draw_only solo vale para DAMAGE y ARMOR_PENETRATION" % label)
	if not definition.status_filter.is_empty():
		if definition.statistic != PassiveDefinition.Statistic.STATUS_DURATION_GIVEN:
			errors.append("%s: el filtro de estado solo vale para STATUS_DURATION_GIVEN" % label)
		elif CombatCatalog.status_id(definition.status_filter) == 0:
			errors.append("%s: el estado %s no existe" % [label, definition.status_filter])
	if definition.duration_add_s != 0.0:
		if definition.statistic != PassiveDefinition.Statistic.STATUS_DURATION_GIVEN \
				or definition.status_filter.is_empty():
			errors.append("%s: duration_add_s solo vale para STATUS_DURATION_GIVEN con filtro de estado" % label)
		elif definition.duration_add_s < 0.0 or definition.duration_add_s > MAX_DURATION_ADD_S + _EPSILON:
			errors.append("%s: duration_add_s va de 0 a %.0f s" % [label, MAX_DURATION_ADD_S])
	if not definition.stack_status.is_empty() or definition.stack_value != 0.0 or definition.stack_cap != 0:
		if definition.statistic != PassiveDefinition.Statistic.DAMAGE:
			errors.append("%s: el valor por acumulaciones solo vale para DAMAGE" % label)
		if CombatCatalog.status_id(definition.stack_status) == 0:
			errors.append("%s: el estado %s no existe" % [label, definition.stack_status])
		if definition.stack_value <= 0.0 or definition.stack_cap < 1:
			errors.append("%s: el valor por acumulaciones necesita valor y tope" % label)
		elif definition.stack_value * float(definition.stack_cap) > cap + _EPSILON:
			errors.append("%s: %.1f %% por acumulaciones supera el tope de %.0f %%" % [
				label, definition.stack_value * float(definition.stack_cap) * 100.0, cap * 100.0])
		if definition.value != 0.0:
			errors.append("%s: con valor por acumulaciones, value es 0" % label)
	if not definition.effect.is_empty() or definition.effect_kind != PassiveDefinition.EffectKind.STATUS \
			or definition.effect_damage != 0:
		errors.append("%s: un STAT no lleva efecto" % label)


static func _check_trigger(definition: PassiveDefinition, label: String, errors: PackedStringArray) -> void:
	if definition.event < PassiveDefinition.Event.PARRY or definition.event > PassiveDefinition.Event.HIT:
		errors.append("%s: evento %d no válido" % [label, definition.event])
	if definition.source < PassiveDefinition.Source.ALL or definition.source > PassiveDefinition.Source.DAMAGE_TYPE:
		errors.append("%s: origen %d no válido" % [label, definition.source])
	if definition.source == PassiveDefinition.Source.DAMAGE_TYPE and definition.damage_type_mask == 0:
		errors.append("%s: DAMAGE_TYPE sin tipos de daño" % label)
	var damage_effect: bool = definition.effect_kind == PassiveDefinition.EffectKind.DAMAGE
	if definition.effect_kind != PassiveDefinition.EffectKind.STATUS and not damage_effect:
		errors.append("%s: tipo de efecto %d no válido" % [label, definition.effect_kind])
	var effect_id: int = 0 if damage_effect else CombatCatalog.status_id(definition.effect)
	if not damage_effect and effect_id == 0:
		errors.append("%s: el efecto %s no existe" % [label, definition.effect])
	if damage_effect:
		if not definition.effect.is_empty():
			errors.append("%s: un efecto de daño no lleva estado" % label)
		if definition.effect_damage < 1 or definition.effect_damage > MAX_TRIGGER_DAMAGE:
			errors.append("%s: el daño del efecto va de 1 a %d" % [label, MAX_TRIGGER_DAMAGE])
		if definition.effect_target != PassiveDefinition.EffectTarget.TARGET:
			errors.append("%s: el daño del efecto va al objetivo del evento" % label)
		if definition.effect_magnitude >= 0.0 or definition.effect_duration_s >= 0.0 \
				or definition.effect_stacks != 1:
			errors.append("%s: un efecto de daño no lleva magnitud, duración ni acumulaciones" % label)
	elif definition.effect_damage != 0:
		errors.append("%s: effect_damage sin efecto de daño" % label)
	var effect: StatusTicks = CombatCatalog.status(effect_id)
	var magnitude: float = definition.effect_magnitude
	if magnitude < 0.0 and effect != null:
		magnitude = effect.magnitude
	var cap: float = MAX_CAPSTONE if definition.capstone else MAX_TRIGGER_MAGNITUDE
	if magnitude > cap + _EPSILON:
		errors.append("%s: el efecto de %.1f %% supera el tope de %.0f %%" % [label, magnitude * 100.0, cap * 100.0])
	if definition.effect_stacks > 1 and _is_percentage_kind(effect):
		errors.append("%s: un efecto de porcentaje se aplica una sola vez" % label)
	# Below 0 the effect lasts what its status says, which has to fit in the cap as well.
	var duration_s: float = definition.effect_duration_s
	if duration_s < 0.0 and effect != null:
		duration_s = float(effect.duration_ticks) / float(CombatCatalog.seconds_to_ticks(1.0))
	if duration_s >= 0.0:
		if CombatCatalog.seconds_to_ticks(duration_s) < 1 \
				or duration_s > MAX_TRIGGER_DURATION_S + _EPSILON:
			errors.append("%s: la duración del efecto va de 1 tick a %.0f s" % [label, MAX_TRIGGER_DURATION_S])
	var least_icd: float = MIN_CAPSTONE_ICD_S if definition.capstone else MIN_ICD_S
	if definition.icd_s < least_icd - _EPSILON:
		errors.append("%s: el ICD de %.1f s es menor que %.0f s" % [label, definition.icd_s, least_icd])
	if definition.event == PassiveDefinition.Event.MULTI_HIT and definition.event_value < 2:
		errors.append("%s: MULTI_HIT necesita al menos 2 objetivos" % label)
	if definition.event == PassiveDefinition.Event.HEALTH_BELOW:
		_check_health_threshold(definition.threshold, label, errors)
	if definition.effect_target < PassiveDefinition.EffectTarget.SELF \
			or definition.effect_target > PassiveDefinition.EffectTarget.ENEMIES_IN_RADIUS:
		errors.append("%s: objetivo del efecto %d no válido" % [label, definition.effect_target])
	var in_radius: bool = definition.effect_target == PassiveDefinition.EffectTarget.ALLIES_IN_RADIUS \
			or definition.effect_target == PassiveDefinition.EffectTarget.ENEMIES_IN_RADIUS
	if in_radius and (definition.radius_m <= 0.0 or definition.max_targets < 1):
		errors.append("%s: un efecto en radio necesita radio y número de objetivos" % label)
	if not in_radius and definition.radius_m != 0.0:
		errors.append("%s: radio sin objetivo en radio" % label)
	if definition.effect_stacks < 1:
		errors.append("%s: effect_stacks debe ser al menos 1" % label)
	if definition.value != 0.0:
		errors.append("%s: un TRIGGER no lleva valor" % label)
	if not definition.status_filter.is_empty():
		errors.append("%s: un TRIGGER no lleva filtro de estado" % label)
	# What a trigger may ask for depends on what its event tells it.
	var hit_event: bool = definition.event == PassiveDefinition.Event.HIT \
			or definition.event == PassiveDefinition.Event.DRAWN_SHOT_HIT
	if not hit_event and (definition.source != PassiveDefinition.Source.ALL \
			or definition.damage_type_mask != 0 or definition.projectile_only or definition.full_draw_only):
		errors.append("%s: el filtro de golpe solo vale para HIT y DRAWN_SHOT_HIT" % label)
	var has_subject: bool = definition.event != PassiveDefinition.Event.DODGE \
			and definition.event != PassiveDefinition.Event.MULTI_HIT
	if not has_subject and definition.condition in [
			PassiveDefinition.Condition.TARGET_HEALTH_BELOW, PassiveDefinition.Condition.TARGET_HAS_STATUS,
			PassiveDefinition.Condition.TARGET_CONTROLLED, PassiveDefinition.Condition.RANGE_ABOVE,
			PassiveDefinition.Condition.RANGE_BELOW, PassiveDefinition.Condition.FROM_BEHIND]:
		errors.append("%s: esa condición necesita un objetivo y el evento no lo tiene" % label)


# true if [param status] is one whose magnitude is a fraction (a percentage effect).
static func _is_percentage_kind(status: StatusTicks) -> bool:
	if status == null:
		return false
	var kind: int = status.kind
	return kind == StatusEffectDefinition.Kind.DAMAGE_UP or kind == StatusEffectDefinition.Kind.MITIGATION_DOWN \
			or kind == StatusEffectDefinition.Kind.FORTIFY or kind == StatusEffectDefinition.Kind.VULNERABLE \
			or kind == StatusEffectDefinition.Kind.WEAKEN or kind == StatusEffectDefinition.Kind.HEALING_DOWN \
			or kind == StatusEffectDefinition.Kind.LIFESTEAL


static func _check_health_threshold(threshold: float, label: String, errors: PackedStringArray) -> void:
	if threshold <= 0.0 or threshold >= 1.0:
		errors.append("%s: el umbral de vida %.2f va de 0 a 1 (excluidos)" % [label, threshold])
