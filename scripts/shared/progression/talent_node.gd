class_name TalentNode
extends Resource
## A node of a talent tree (PRG-19, docs/advancement.md sections 7.1 and 7.2). Four types: A (it opens an
## ability), V (its catalog variant), M (one or two [ActionModifier]s of an ability or an attack) and P (one
## or two passives of the closed set). A node is of exactly one type.

## Unique identifier ([code]^[a-z0-9_]{3,40}$[/code]); stable, it is what is saved.
@export var id: StringName
## Branch (0 or 1) and row (0 to 5).
@export var branch: int = 0
@export var tier: int = 0
## Column (0 to 2): only for the interface.
@export var column: int = 0
## Another node of the same tree that must be taken first (empty: none).
@export var requires: StringName = &""
## English texts (the Spanish goes in locale/es.po).
@export var display_name: String = ""
@export var description: String = ""
## Type A: the ability it opens (the 4th or 5th of the weapon).
@export var unlock_ability: AbilityDefinition
## Type V: the catalog variant that replaces its base ability on the bar.
@export var variant: AbilityDefinition
## Type M: what it changes of an ability or an attack (server fields).
@export var modifiers: Array[ActionModifier] = []
## Type P: its passives.
@export var passives: Array[PassiveDefinition] = []
## The peak of a branch (row 5): a strong conditional passive.
@export var capstone: bool = false


## "A", "V", "M" or "P".
func type_letter() -> String:
	if unlock_ability != null:
		return "A"
	if variant != null:
		return "V"
	if not modifiers.is_empty():
		return "M"
	return "P"


## How many of the four kinds of content it carries (1 for a valid node).
func content_count() -> int:
	var count: int = 0
	if unlock_ability != null:
		count += 1
	if variant != null:
		count += 1
	if not modifiers.is_empty():
		count += 1
	if not passives.is_empty():
		count += 1
	return count
