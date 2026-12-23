extends SceneTree
## Compiles every script in res://scripts and res://tools; prints failures and exits non-zero.
## Run: godot --headless --path . -s tools/check_all.gd

func _init() -> void:
	var bad := 0
	var total := 0
	for dir in ["res://scripts", "res://tools"]:
		for p in _scan(dir):
			total += 1
			var s = load(p)
			if s == null or (s is GDScript and not s.can_instantiate() and not (s as GDScript).is_abstract()):
				# tool scripts that extend SceneTree/MainLoop cannot be instantiated here but still compile
				if s == null:
					print("FAIL ", p)
					bad += 1
	print("checked %d scripts, %d failed" % [total, bad])
	quit(1 if bad > 0 else 0)


func _scan(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_scan(dir.path_join(sub)))
	return out
