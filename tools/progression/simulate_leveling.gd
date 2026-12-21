extends SceneTree
## The leveling simulator of docs/advancement.md §2.5 (PRG-51): it walks the level curve with the expected mix of
## each band and reports the hours of every band and what its mix asks for (normal NPCs, quests, merits... per hour).
## [br][br]
## [b]Usage[/b], from the project root (the console [code]godot[/code]):
## [codeblock]
## godot --headless --path . -s res://tools/progression/simulate_leveling.gd
## godot --headless --path . -s res://tools/progression/simulate_leveling.gd -- --check
## [/codeblock]
## With [code]--check[/code] it exits with code 1 if the curve is not valid or a band is more than ±10 % away from
## the hours of §1.1; without it, it only prints the report.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var curve: LevelCurve = LevelCurve.shared()
	var problems: PackedStringArray = curve.get_errors()
	problems.append_array(LevelingSimulator.errors(curve))
	for band: Dictionary in LevelingSimulator.report(curve):
		print("banda %s: %.1f h (diseño %.1f h), %d XP (diseño %d)" % [band["name"], band["hours"],
				band["expected_hours"], band["xp"], band["expected_xp"]])
		for source: Dictionary in band["sources"]:
			print("  %-18s %6d XP  %6.0f XP/h  %6.1f %s/h" % [source["unit"], source["xp"], source["xp_per_hour"],
					source["per_hour"], source["unit"]])
	print("total: %.1f h" % LevelingSimulator.total_hours(curve))
	for problem: String in problems:
		printerr("ERROR: " + problem)
	if OS.get_cmdline_user_args().has("--check") and not problems.is_empty():
		quit(1)
		return
	quit(0)
