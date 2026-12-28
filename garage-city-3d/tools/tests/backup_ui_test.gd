extends SceneTree
## Backup dialog through the real menu: open, copy, bad e-mail, restore (merge-only), close.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/backup_ui_test.gd   (expect "fails: 0")
const Save := preload("res://scripts/systems/save.gd")
const Backup := preload("res://scripts/systems/backup.gd")
var main
var frame := 0
var fails := 0
var dlg

# The tests write the real save file, so keep the developer's own save safe and put it back afterwards.
var _kept := {}
func _keep_save() -> void:
	for p in [Save.PATH, Save.PATH + ".bak"]:
		if FileAccess.file_exists(p):
			_kept[p] = FileAccess.get_file_as_bytes(p)
func _restore_save() -> void:
	for p in [Save.PATH, Save.PATH + ".bak", Save.PATH + ".tmp"]:
		DirAccess.remove_absolute(p)
	for p in _kept:
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_buffer(_kept[p])
		f.close()

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	_keep_save()
	Save._loaded = true
	Save.data = {"stars": {"1": 1}, "best_endless": 0, "settings": {"lang": "en"}, "coins": 0, "skills": {}, "paint": {}}
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.menu._open_backup()
		20:
			dlg = main.menu.get_children().filter(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("backup_view.gd")).back()
			check("dialog opened", dlg != null)
			check("shows the current code", Backup.decode(dlg._code_lbl.text)["ok"])
			dlg._on_copy()
			if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):      # (only with a real window)
				check("copy puts the code on the clipboard", DisplayServer.clipboard_get() == dlg._code_lbl.text)
			else:
				print("SKIP  copy puts the code on the clipboard: no clipboard without a window")
			dlg._email.text = "not an email?cc=x"
			dlg._on_email()
			check("bad e-mail refused, not stored", Save.get_setting("backup_email") == "" and dlg._status.text != "")
			dlg._paste.text = "garbage"
			dlg._on_restore()
			check("garbage code reports an error", dlg._status.text != "" and Save.stars(1) == 1)
			dlg._paste.text = Backup.encode({1: 3, 2: 2}, 40)
			dlg._on_restore()
			check("restore raised stars", Save.stars(1) == 3 and Save.stars(2) == 2 and Save.best_endless() == 40)
		30:
			dlg.on_back()
		40:
			check("dialog closed", not is_instance_valid(dlg))
			_restore_save()
			print("fails: ", fails)
			quit(fails)
	return false
