class_name PassiveTicks
extends RefCounted
## A passive of the closed set as the server uses it (CMB-55): the ticks, numeric ids and converted values of a
## [PassiveDefinition]. Built and validated by [PassiveCatalog]; [PassiveRules] decides whether it applies and
## [PassiveSystem] keeps the internal cooldowns of the triggers.

## Id in the catalog (1..n in alphabetical order of the name).
var id: int = 0
var name: StringName = &""
## [enum PassiveDefinition.Kind].
var kind: int = PassiveDefinition.Kind.STAT
var family: StringName = &""
var weapon_tag: int = 0
## [enum PassiveDefinition.Statistic].
var statistic: int = PassiveDefinition.Statistic.DAMAGE
var value: float = 0.0
## [enum PassiveDefinition.Source].
var source: int = PassiveDefinition.Source.ALL
var damage_type_mask: int = 0
var projectile_only: bool = false
var full_draw_only: bool = false
## Id of [member PassiveDefinition.status_filter] in the status catalog (0 = all).
var status_filter_id: int = 0
## Ticks added to the duration of the statuses it applies to (0 = none).
var duration_add_ticks: int = 0
## Id of [member PassiveDefinition.stack_status] in the status catalog (0 = none), what each stack gives and
## how many stacks count at most.
var stack_status_id: int = 0
var stack_value: float = 0.0
var stack_cap: int = 0
## [enum PassiveDefinition.Condition].
var condition: int = PassiveDefinition.Condition.ALWAYS
var threshold: float = 0.0
## Id of [member PassiveDefinition.status] in the status catalog (0 = none).
var status_id: int = 0
## [enum PassiveDefinition.Event].
var event: int = PassiveDefinition.Event.PARRY
var event_value: int = 0
var icd_ticks: int = 0
var icd_per_target: bool = false
## Id of [member PassiveDefinition.effect] in the status catalog (0 = none).
var effect_status_id: int = 0
## [enum PassiveDefinition.EffectKind]; with DAMAGE, what it deals and of which type.
var effect_kind: int = PassiveDefinition.EffectKind.STATUS
var effect_damage: int = 0
var effect_damage_type: int = 0
## [enum PassiveDefinition.EffectTarget].
var effect_target: int = PassiveDefinition.EffectTarget.SELF
## Below 0: the status's own magnitude.
var effect_magnitude: float = -1.0
## 0: the status's own duration.
var effect_duration_ticks: int = 0
var effect_stacks: int = 1
var radius_m: float = 0.0
var max_targets: int = 1
var capstone: bool = false


func is_stat() -> bool:
	return kind == PassiveDefinition.Kind.STAT


func is_trigger() -> bool:
	return kind == PassiveDefinition.Kind.TRIGGER


## true if it applies whatever happens: no condition, no weapon family and no tag.
func is_unconditional() -> bool:
	return condition == PassiveDefinition.Condition.ALWAYS and family.is_empty() and weapon_tag == 0


## true if the source filter accepts a hit of kind [param source_kind] ([enum PassiveDefinition.Source]), of
## damage type [param damage_type], [param is_projectile] or not and [param full_draw] or not. Statistics other
## than DAMAGE and ARMOR_PENETRATION ignore it.
func accepts_source(source_kind: int, damage_type: int, is_projectile: bool, full_draw: bool = false) -> bool:
	if projectile_only and not is_projectile:
		return false
	if full_draw_only and not full_draw:
		return false
	match source:
		PassiveDefinition.Source.ALL:
			return true
		PassiveDefinition.Source.DAMAGE_TYPE:
			return damage_type >= 0 and (damage_type_mask & (1 << damage_type)) != 0
	return source == source_kind


## Key of its internal cooldown for [param target_id]: the passive itself, or one per target when the passive
## counts them apart.
func icd_key(target_id: int) -> int:
	if not icd_per_target:
		return id
	return (id << 16) | (target_id & 0xFFFF)
