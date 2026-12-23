extends SceneTree
## Progress-backup code: round trip, typo detection, merge-only restore, e-mail validation.
## godot --headless --path . -s tools/tests/backup_test.gd   (expect "fails: 0")
const Save := preload("res://scripts/systems/save.gd")
const Backup := preload("res://scripts/systems/backup.gd")
var fails := 0

func check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL ", name)

func _init() -> void:
	Save._loaded = true
	Save.data = {"stars": {}, "best_endless": 0, "settings": {}}
	# round trip of random progress
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for round_i in 300:
		var st := {}
		for id in range(1, 31):
			st[id] = rng.randi_range(0, 3)
		var e := rng.randi_range(0, 5000) if round_i % 3 else int(rng.randi())
		var code := Backup.encode(st, e)
		check("format", code.length() == 27 and code.count("-") == 3)
		var d := Backup.decode(code)
		check("round trip ok", d["ok"] and int(d["endless"]) == e)
		for id in st:
			if int(d["stars"][id]) != int(st[id]):
				check("stars equal", false); break
	var base := {1: 3, 2: 2, 5: 1}
	var code := Backup.encode(base, 77)
	# tolerant input
	check("lowercase + spaces", Backup.decode(code.to_lower().replace("-", " "))["ok"])
	check("no dashes", Backup.decode(code.replace("-", ""))["ok"])
	check("inside an e-mail", Backup.decode("Hi!\nYour progress code:\n\n  %s \n\nThanks" % code)["ok"])
	# typos and junk are rejected
	var bad := code.substr(0, 3) + ("A" if code[3] != "A" else "B") + code.substr(4)
	check("one wrong char caught", not Backup.decode(bad)["ok"])
	for junk in ["", "hello", "1234", code.substr(0, 20), code + "X", "<script>alert(1)</script>", "ABCDEF-GHJKLM-NPQRST-UVWXYZ", "0000000000000000000000000"]:
		check("junk rejected: " + junk, not Backup.decode(junk)["ok"])
	check("huge input safe", not Backup.decode("A".repeat(100000))["ok"])
	# restore only raises
	Save.data = {"stars": {"1": 1, "2": 3}, "best_endless": 90, "settings": {}}
	var r := Backup.restore(code)
	check("restore ok", r["ok"])
	check("raises stage 1", Save.stars(1) == 3)
	check("keeps higher stage 2", Save.stars(2) == 3)
	check("adds stage 5", Save.stars(5) == 1)
	check("keeps higher endless", Save.best_endless() == 90)
	check("gained stars", int(r["gained_stars"]) == 3)
	check("current_code decodes to the same", Backup.decode(Backup.current_code())["stars"][1] == 3)
	check("bad code changes nothing", not Backup.restore("nonsense")["ok"] and Save.stars(1) == 3)
	# e-mail
	for ok_mail in ["a@b.co", "john.doe+psc@example.com", "x_y-z@sub.domain.org"]:
		check("valid " + ok_mail, Save.is_valid_email(ok_mail))
	for bad_mail in ["", "a", "a@b", "a b@c.com", "a@b.c", "a@b.com?cc=evil@x.com", "a@b.com&bcc=x", "a@b.com,c@d.com", "a@b.com\nBcc: x@y.com", "<a>@b.com", "a@" + "b".repeat(130) + ".com"]:
		check("invalid " + bad_mail, not Save.is_valid_email(bad_mail))
	check("draft refuses bad address", not Backup.email_draft("a@b.com?cc=x", "s", "b"))
	check("url encodes", Backup.mailto_url("a@b.com", "A B", "x&y\nz") == "mailto:a@b.com?subject=A%20B&body=x%26y%0Az")
	print("code sample: ", code)
	print("fails: ", fails)
	quit(fails)
