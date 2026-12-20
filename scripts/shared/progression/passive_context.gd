class_name PassiveContext
extends RefCounted
## What the condition of a passive is checked against (CMB-55): the facts about its owner and, when there is
## one, about the target. [PassiveSystem] fills it and [PassiveRules.matches] reads it. Shared and pure: no
## clock, no nodes and no randomness.

## Active weapon of the owner: its family and its tags ([enum WeaponDefinition.Tag]).
var owner_family: StringName = &""
var owner_tags: int = 0
## Health of the owner as a fraction of its maximum.
var owner_health: float = 1.0
## The owner has not moved for a second.
var owner_still: bool = false
## The owner is blocking.
var owner_blocking: bool = false
## Whether there is a target (a hit, a heal, a kill...).
var has_target: bool = false
## Health of the target as a fraction of its maximum.
var target_health: float = 1.0
## Ids of the statuses the target carries.
var target_status_ids: PackedInt32Array = PackedInt32Array()
## Stacks of each status the target carries (status id -> stacks).
var target_stacks: Dictionary[int, int] = {}
## The target is staggered, stunned or rooted.
var target_controlled: bool = false
## Distance between the owner and the target (m).
var range_m: float = 0.0
## The blow comes from behind the target (the backstab rule).
var from_behind: bool = false
## What is being evaluated: a [enum PassiveDefinition.Source], the damage type, whether it is a projectile or
## a fully drawn shot and the status being applied.
var source: int = PassiveDefinition.Source.ALL
var damage_type: int = 0
var is_projectile: bool = false
var full_draw: bool = false
var status_id: int = 0
## MULTI_HIT: how many targets the blow hit.
var event_value: int = 0
