class_name PassiveDefinition
extends Resource
## A passive of the closed set (CMB-55, docs/advancement.md section 7.3), shared by talent trees, specialization
## ranks and attribute thresholds. Two kinds: STAT, which changes a server-side statistic while a condition
## holds, and TRIGGER, which applies a status effect when an event happens, with an internal cooldown.
## [br][br]
## Everything here is server only: a passive never touches a predicted field (cooldowns, timings, displacement,
## projectiles, mana or stamina), so the client does not need to know which ones a character has.
## [br][br]
## Times are in seconds and values are fractions (0.05 = 5 %); [PassiveCatalog] converts them to ticks and
## validates them against the caps of the closed set.

## Kind of passive.
enum Kind { STAT, TRIGGER }

## Server-side statistics a STAT can change. Percentages of the same statistic add; those of different
## statistics multiply.
enum Statistic {
	DAMAGE, MITIGATION, HEALING_DONE, HEALING_RECEIVED, MAX_HEALTH, BLOCK_STAMINA, CC_TAKEN,
	STATUS_DURATION_GIVEN, BACKSTAB, STRUCTURE_DAMAGE, REVIVED_HEALTH, LIFESTEAL, ARMOR_PENETRATION,
	THREAT, AREA_TARGETS,
	## How far the knockback of a hit pushes the one who takes it (PRG-19: Firm Footing). It is a control
	## magnitude, not an efficacy percentage: its cap is 50 %.
	KNOCKBACK_TAKEN,
}

## What a DAMAGE statistic applies to.
enum Source { ALL, LIGHT, HEAVY, ABILITY, OVER_TIME, DAMAGE_TYPE }

## Conditions under which a STAT applies; a TRIGGER may carry one too, checked when its event happens.
enum Condition {
	ALWAYS, WEAPON_ACTIVE, WEAPON_TAG, TARGET_HEALTH_BELOW, SELF_HEALTH_ABOVE, SELF_HEALTH_BELOW,
	TARGET_HAS_STATUS, TARGET_CONTROLLED, RANGE_ABOVE, RANGE_BELOW, SELF_STILL, BLOCKING, FROM_BEHIND,
}

## Events a TRIGGER listens to. HIT (an impact lands; the source and the damage type choose which ones) is not
## in the list of the design: the INT 100 threshold ("your elemental hits apply...") needs it.
enum Event { PARRY, BLOCK, DODGE, KILL_OR_DOWN, HEAL_GIVEN, HEALTH_BELOW, MULTI_HIT, DRAWN_SHOT_HIT, HIT }

## Who receives the effect of a TRIGGER.
enum EffectTarget { SELF, TARGET, ALLIES_IN_RADIUS, ENEMIES_IN_RADIUS }

## What a TRIGGER does (PRG-19: Reprisal returns damage to whoever hit the block).
enum EffectKind { STATUS, DAMAGE }

## Unique identifier (the catalog assigns it an ID in alphabetical order).
@export var id: StringName
## [enum Kind].
@export var kind: int = Kind.STAT
## WEAPON_ACTIVE, or with any other condition: the weapon family that must be the active one (empty: any).
@export var family: StringName = &""
## WEAPON_TAG, or with any other condition: the bit of [enum WeaponDefinition.Tag] the active weapon must carry.
@export var weapon_tag: int = 0
## STAT: [enum Statistic].
@export var statistic: int = Statistic.DAMAGE
## STAT: what is added to the statistic (0.05 = +5 %; negative lowers it). AREA_TARGETS counts targets.
@export var value: float = 0.0
## STAT DAMAGE: what it applies to ([enum Source]).
@export var source: int = Source.ALL
## Source.DAMAGE_TYPE: the damage types it applies to, one bit per [enum DamageFormula.DamageType].
@export var damage_type_mask: int = 0
## STAT DAMAGE and ARMOR_PENETRATION: only when the hit is a projectile.
@export var projectile_only: bool = false
## STAT DAMAGE and ARMOR_PENETRATION: only when the hit is a fully drawn shot (the bow's heavy attack loosed at
## its maximum charge).
@export var full_draw_only: bool = false
## STAT STATUS_DURATION_GIVEN: the only status it applies to (empty: all).
@export var status_filter: StringName = &""
## STAT STATUS_DURATION_GIVEN: seconds added to the duration of the statuses it applies to (at most 2), on top
## of [member value]. With pulses, the result keeps a whole number of them.
@export var duration_add_s: float = 0.0
## STAT DAMAGE: the value is given per stack of this status on the target (PRG-19: Ruthless), up to
## [member stack_cap] stacks; [member value] is then 0.
@export var stack_status: StringName = &""
@export var stack_value: float = 0.0
@export var stack_cap: int = 0
## [enum Condition]. The weapon family and the weapon tag are requirements of their own, whatever the condition.
@export var condition: int = Condition.ALWAYS
## Threshold of the condition: fraction of health or meters, by condition.
@export var threshold: float = 0.0
## TARGET_HAS_STATUS: the status the target must carry.
@export var status: StringName = &""
## TRIGGER: the event that fires it ([enum Event]).
@export var event: int = Event.PARRY
## MULTI_HIT: the least number of targets that one blow must hit.
@export var event_value: int = 0
## TRIGGER: internal cooldown in seconds (at least 6; 20 for a capstone).
@export var icd_s: float = 6.0
## TRIGGER: the internal cooldown counts per target instead of per character.
@export var icd_per_target: bool = false
## TRIGGER: the status it applies.
@export var effect: StringName = &""
## TRIGGER: [enum EffectKind]; with DAMAGE it deals [member effect_damage] of type [member effect_damage_type]
## to the subject of the event (flat, with no formula) and [member effect] must be empty.
@export var effect_kind: int = EffectKind.STATUS
@export var effect_damage: int = 0
@export var effect_damage_type: int = 0
## TRIGGER: [enum EffectTarget].
@export var effect_target: int = EffectTarget.SELF
## TRIGGER: magnitude of the effect (below 0: the status's own).
@export var effect_magnitude: float = -1.0
## TRIGGER: duration of the effect in seconds (below 0: the status's own).
@export var effect_duration_s: float = -1.0
## TRIGGER: stacks applied at once (for a status that stacks).
@export var effect_stacks: int = 1
## ALLIES_IN_RADIUS and ENEMIES_IN_RADIUS: the radius in meters.
@export var radius_m: float = 0.0
## ALLIES_IN_RADIUS and ENEMIES_IN_RADIUS: the most targets it reaches.
@export var max_targets: int = 1
## The peak of a tree: its caps are higher (docs/advancement.md section 7.3).
@export var capstone: bool = false
