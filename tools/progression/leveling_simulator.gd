class_name LevelingSimulator
extends RefCounted
## The leveling simulator of docs/advancement.md §2.5 (PRG-51): a player with the expected mix of each band walks the
## level curve at the reference pace of §1.1 and the hours of every band are compared with the ones of the design
## (they may not differ more than [constant MARGIN]). It also reports what the mix asks for: how many normal NPCs,
## quests, merits... per hour the band needs at the pace of its first level. Pure: it only reads the curve and its
## own tables. Tools and tests.
## [br][br]
## The mix is a check, not a rule: the hours of a band come from the curve (the XP of each of its levels at the pace
## of that level) and the mix says how that XP is earned. The counts per hour take each kind of the mix as its
## sources in equal parts (main and side quests, daily commissions and gold events) and the rest of the sources of
## §2.1 (finales, trials, captures, gathering and crafting) as extra.

## Largest difference allowed between the hours of a band and the ones of §1.1.
const MARGIN: float = 0.10
## Reference pace r(L) = 6000 · (1 + 0.1 · (L − 1)) XP/h (§1.1).
const PACE_BASE: float = 6000.0
const PACE_STEP: float = 0.1

## The bands of §1.1: the levels they cover, their hours, their XP and the mix of §2.5 (fractions of the XP of the
## band; the 20-45 row of the table is applied to both bands it covers, with its lowest share of quests).
const BANDS: Array[Dictionary] = [
	{"name": "1-10", "from": 1, "to": 10, "hours": 3.5, "xp": 31080,
		"mix": {&"quests": 0.71, &"kills": 0.24, &"discover": 0.05}},
	{"name": "10-20", "from": 10, "to": 20, "hours": 6.5, "xp": 92740,
		"mix": {&"quests": 0.35, &"kills": 0.30, &"repeatables": 0.15, &"dungeons": 0.15, &"discover": 0.05}},
	{"name": "20-32", "from": 20, "to": 32, "hours": 10.0, "xp": 208090,
		"mix": {&"quests": 0.25, &"kills": 0.30, &"repeatables": 0.15, &"dungeons": 0.15, &"war": 0.10,
			&"discover": 0.05}},
	{"name": "32-45", "from": 32, "to": 45, "hours": 12.9, "xp": 365650,
		"mix": {&"quests": 0.25, &"kills": 0.30, &"repeatables": 0.15, &"dungeons": 0.15, &"war": 0.10,
			&"discover": 0.05}},
	{"name": "45-60", "from": 45, "to": 60, "hours": 17.2, "xp": 629800,
		"mix": {&"quests": 0.15, &"kills": 0.30, &"repeatables": 0.15, &"dungeons": 0.15, &"war": 0.25}},
]

## What each source of §2.1 gives as a fraction of the pace r(L), the kind of the mix it belongs to, its share of
## that kind (0: an extra that the mix does not count) and the unit in which the report counts it.
const SOURCES: Dictionary[StringName, Dictionary] = {
	&"normal_npc": {"fraction": 0.006, "mix": &"kills", "weight": 1.0, "unit": "normal NPCs"},
	&"main_quest": {"fraction": 0.11, "mix": &"quests", "weight": 0.5, "unit": "main quests"},
	&"side_quest": {"fraction": 0.075, "mix": &"quests", "weight": 0.5, "unit": "side quests"},
	&"act_finale": {"fraction": 0.22, "mix": &"quests", "weight": 0.0, "unit": "act finales"},
	&"trial": {"fraction": 0.12, "mix": &"quests", "weight": 0.0, "unit": "role trials"},
	&"merit": {"fraction": 0.0025, "mix": &"war", "weight": 1.0, "unit": "war merits"},
	&"commission": {"fraction": 0.06, "mix": &"repeatables", "weight": 0.5, "unit": "daily commissions"},
	&"gold_event": {"fraction": 0.12, "mix": &"repeatables", "weight": 0.5, "unit": "gold events"},
	&"discover": {"fraction": 0.02, "mix": &"discover", "weight": 1.0, "unit": "places discovered"},
	&"capture": {"fraction": 0.05, "mix": &"war", "weight": 0.0, "unit": "captures"},
	&"dungeon": {"fraction": 0.5, "mix": &"dungeons", "weight": 1.0, "unit": "dungeons"},
	&"gather": {"fraction": 0.002, "mix": &"discover", "weight": 0.0, "unit": "nodes gathered"},
	&"craft": {"fraction": 0.03, "mix": &"discover", "weight": 0.0, "unit": "recipes crafted"},
}


## Reference pace r(L) in XP/h.
static func pace(level: int) -> float:
	return PACE_BASE * (1.0 + PACE_STEP * float(level - 1))


## Minutes per level m(L) = 8 + 8.5 · sqrt(L − 1) at the reference pace (§1.1).
static func minutes(level: int) -> float:
	return 8.0 + 8.5 * sqrt(float(level - 1))


## XP that the source [param source] gives at [param level], as §2.1 says: its fraction of the pace, rounded half up.
static func source_xp(source: StringName, level: int) -> int:
	var entry: Dictionary = SOURCES.get(source, {})
	if entry.is_empty():
		return 0
	return floori(float(entry["fraction"]) * pace(level) + 0.5)


## The report of the band [param band] with [param curve]: its hours (the XP of each of its levels at the pace of
## that level), its XP and what its mix asks for, per source (XP and units per hour at the pace of the band's first
## level).
static func band_report(curve: LevelCurve, band: Dictionary) -> Dictionary:
	var from: int = band["from"]
	var to: int = band["to"]
	var hours: float = 0.0
	for level: int in range(from, to):
		hours += float(curve.xp_for_next(level)) / pace(level)
	var xp: int = curve.total_to(to) - curve.total_to(from)
	var mix: Dictionary = band["mix"]
	var sources: Array[Dictionary] = []
	for source: StringName in SOURCES:
		var entry: Dictionary = SOURCES[source]
		var share: float = float(mix.get(entry["mix"], 0.0)) * float(entry["weight"])
		if share <= 0.0:
			continue
		sources.append({"source": source, "unit": entry["unit"], "xp": roundi(share * float(xp)),
				"xp_per_hour": share * pace(from), "per_hour": share / float(entry["fraction"])})
	return {"name": band["name"], "from": from, "to": to, "hours": hours, "expected_hours": float(band["hours"]),
			"xp": xp, "expected_xp": int(band["xp"]), "sources": sources}


## The report of every band with [param curve].
static func report(curve: LevelCurve) -> Array[Dictionary]:
	var bands: Array[Dictionary] = []
	for band: Dictionary in BANDS:
		bands.append(band_report(curve, band))
	return bands


## Hours of the whole curve at the reference pace.
static func total_hours(curve: LevelCurve) -> float:
	var hours: float = 0.0
	for band: Dictionary in report(curve):
		hours += float(band["hours"])
	return hours


## What the simulator finds wrong with [param curve] (empty when every band is within the margin and every mix adds
## up to 100 %).
static func errors(curve: LevelCurve) -> PackedStringArray:
	var errors := PackedStringArray()
	for band: Dictionary in BANDS:
		var report: Dictionary = band_report(curve, band)
		var expected: float = float(band["hours"])
		if absf(float(report["hours"]) - expected) > expected * MARGIN:
			errors.append("banda %s: %.1f h y el diseño pide %.1f h (±%.0f %%)" % [
					band["name"], report["hours"], expected, MARGIN * 100.0])
		var total: float = 0.0
		for key: StringName in band["mix"]:
			total += float(band["mix"][key])
		if absf(total - 1.0) > 0.001:
			errors.append("banda %s: la mezcla suma %.2f" % [band["name"], total])
	return errors
