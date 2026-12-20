class_name ActionModifier
extends Resource
## What a talent node of type M does to an ability or an attack of its weapon (PRG-19, docs/advancement.md
## section 7.1). Server fields only: there is no cooldown, timing, displacement or projectile here, because
## whatever changes a predicted field is a catalog variant ([member AbilityDefinition.upgrade_of]).
## [br][br]
## Several nodes may improve the same ability or attack: their modifiers add up (damage) or take the largest
## value (controls, scales).

## The ability or the attack it improves (exactly one of the two).
@export var ability: AbilityDefinition
@export var attack: AttackDefinition
## Damage: added to the base and multiplied by the scale.
@export var damage_add: int = 0
@export var damage_scale: float = 1.0
## Controls: seconds added to the stun and to the stagger, m/s added to the knockback.
@export var stun_add_s: float = 0.0
@export var stagger_add_s: float = 0.0
@export var knockback_add: float = 0.0
## Status applied to whoever is hit (null = none) and the stacks it applies; with a duration of its own in
## seconds (0 = the status's own).
@export var target_status: StatusEffectDefinition
@export var target_status_stacks: int = 1
@export var target_status_duration_s: float = 0.0
## Seconds added to the duration of the statuses the hit already applies, and magnitude added to them
## (a fraction; server-only statuses such as fortified or vulnerable).
@export var status_duration_add_s: float = 0.0
@export var status_magnitude_add: float = 0.0
## Status applied to the caster on commit (null = none).
@export var self_status: StatusEffectDefinition
## Only when the hit is a heavy attack at its maximum charge.
@export var full_charge_only: bool = false
## The rest of the server fields.
@export var hyper_armor_in_recovery: bool = false
@export var armor_penetration: float = 0.0
@export var block_stamina_scale: float = 1.0
@export var wall_half_extents_add: Vector3 = Vector3.ZERO
@export var radius_add_m: float = 0.0
@export var taunt_add_s: float = 0.0


## true if it changes nothing.
func is_empty() -> bool:
	return damage_add == 0 and is_equal_approx(damage_scale, 1.0) and stun_add_s == 0.0 and stagger_add_s == 0.0 \
			and knockback_add == 0.0 and target_status == null and status_duration_add_s == 0.0 \
			and status_magnitude_add == 0.0 and self_status == null and not hyper_armor_in_recovery \
			and armor_penetration == 0.0 and is_equal_approx(block_stamina_scale, 1.0) \
			and wall_half_extents_add == Vector3.ZERO and radius_add_m == 0.0 and taunt_add_s == 0.0
