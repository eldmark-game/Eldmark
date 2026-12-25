extends SceneTree
## Writes the CSV export of the structured combat and progression data for balancing (PRG-52,
## docs/advancement.md §12.2) with [BalanceExport].
## [codeblock]
## godot --headless --path . -s res://tools/progression/export_balance.gd
## godot --headless --path . -s res://tools/progression/export_balance.gd -- --out=build/balance
## [/codeblock]
## Nothing is written in the repository: the files go to [code]build/balance/[/code] unless another folder is
## given. Exit code 1 if the data has an error or a file cannot be written.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir: String = BalanceExport.OUT_DIR
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	var errors := PackedStringArray()
	var files: Dictionary[String, String] = BalanceExport.build_all(errors)
	if not errors.is_empty():
		for message: String in errors:
			printerr(message)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_absolute(out_dir))
	var failed: bool = false
	for file_name: String in files:
		var path: String = "%s/%s" % [out_dir, file_name]
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			printerr("Cannot write %s: %s" % [path, error_string(FileAccess.get_open_error())])
			failed = true
			continue
		file.store_string(files[file_name])
		file.close()
		print("%s written (%d rows)." % [path, files[file_name].get_slice_count("\n") - 2])
	var skipped: Dictionary = BalanceExport.scan(PackedStringArray())["skipped"]
	if not skipped.is_empty():
		var parts := PackedStringArray()
		for kind: String in skipped:
			parts.append("%s (%d)" % [kind, int(skipped[kind])])
		print("Not exported: %s." % ", ".join(parts))
	quit(1 if failed else 0)


func _absolute(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://") or path.is_absolute_path():
		return ProjectSettings.globalize_path(path)
	return ProjectSettings.globalize_path("res://" + path)
