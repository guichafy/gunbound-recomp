extends SceneTree
## Batch GDScript parse/compile check used by scripts/ci/check.py.
## Reads newline-separated project-relative .gd paths from --list=<path> and
## loads each script via ResourceLoader so parse/type errors fail closed.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var list_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--list="):
			list_path = arg.substr(7)
	if list_path.is_empty():
		printerr("ERROR: missing --list=<path>")
		quit(1)
		return
	var file := FileAccess.open(list_path, FileAccess.READ)
	if file == null:
		printerr("ERROR: cannot open script list: ", list_path)
		quit(1)
		return
	var checked := 0
	var failures := 0
	while not file.eof_reached():
		var rel := file.get_line().strip_edges()
		if rel.is_empty():
			continue
		checked += 1
		var loaded: Resource = ResourceLoader.load("res://" + rel, "GDScript")
		if loaded == null or not (loaded is GDScript):
			failures += 1
			printerr("FAIL: parse ", rel)
		else:
			print("PARSE OK ", rel)
	file.close()
	print("CHECKS: ", checked, " | FAILURES: ", failures)
	quit(0 if failures == 0 and checked > 0 else 1)
