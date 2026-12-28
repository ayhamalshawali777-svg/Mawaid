extends RefCounted
## Optional progress backup WITHOUT any server or account.
## The campaign stars and the endless best are packed into a short code such as "K7M2QX-4HNPAB-RT9CVD-WE3FGH".
## The player keeps it anywhere (clipboard, notes, or e-mails it to themselves) and pastes it on another device.
## Restoring only ever RAISES progress (best of both), so a wrong or old code can never erase anything.
## The code is a typo-proof format, not a secret: progress in a single-player game is not security sensitive.

const Save = preload("res://scripts/systems/save.gd")
const Lv = preload("res://scripts/core/levels.gd")

const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"     # no 0/1/I/O: nothing to mix up when typing
const VERSION := 1
const PAYLOAD_BYTES := 15                                 # 1 version + 8 stars (2 bits x 32 stages) + 4 endless + 2 check
const CODE_LEN := 24                                      # 120 bits / 5 bits per symbol
const SLOTS := 32
const ERR_FORMAT := "backup.err_format"
const ERR_CHECK := "backup.err_check"
const ERR_VERSION := "backup.err_version"


## The code for the progress currently stored on this device.
static func current_code() -> String:
	var stars := {}
	for id in range(1, Lv.LEVEL_COUNT + 1):
		stars[id] = Save.stars(id)
	return encode(stars, Save.best_endless())


static func encode(stars: Dictionary, endless: int) -> String:
	var b := PackedByteArray()
	b.resize(PAYLOAD_BYTES)
	b[0] = VERSION
	for id in range(1, Lv.LEVEL_COUNT + 1):
		var n := clampi(int(stars.get(id, 0)), 0, 3)
		var i := id - 1
		b[1 + i / 4] = b[1 + i / 4] | (n << ((i % 4) * 2))
	var e := clampi(endless, 0, 0xFFFFFFFF)
	for k in 4:
		b[9 + k] = (e >> (8 * (3 - k))) & 0xFF
	var ck := _check(b)
	b[13] = (ck >> 8) & 0xFF
	b[14] = ck & 0xFF
	var s := _b32(b)
	var out := PackedStringArray()
	for g in 4:
		out.append(s.substr(g * 6, 6))
	return "-".join(out)


## Returns {"ok": true, "stars": {id: n}, "endless": int} or {"ok": false, "error": key}.
static func decode(text: String) -> Dictionary:
	var s := _extract(text)
	if s.length() != CODE_LEN:
		return {"ok": false, "error": ERR_FORMAT}
	var b := _unb32(s)
	if b.size() != PAYLOAD_BYTES:
		return {"ok": false, "error": ERR_FORMAT}
	if ((int(b[13]) << 8) | int(b[14])) != _check(b):
		return {"ok": false, "error": ERR_CHECK}
	if int(b[0]) != VERSION:
		return {"ok": false, "error": ERR_VERSION}
	var stars := {}
	for id in range(1, Lv.LEVEL_COUNT + 1):
		var i := id - 1
		stars[id] = (int(b[1 + i / 4]) >> ((i % 4) * 2)) & 3
	var e := 0
	for k in 4:
		e = (e << 8) | int(b[9 + k])
	return {"ok": true, "stars": stars, "endless": e}


## Merges a code into the saved progress (never lowers anything). Returns {"ok", "gained_stars"} or {"ok": false, "error"}.
static func restore(text: String) -> Dictionary:
	var d := decode(text)
	if not d["ok"]:
		return d
	var before := Save.total_stars()
	for id in d["stars"]:
		var n := int(d["stars"][id])
		if n > 0:
			Save.set_stars(int(id), n)
	Save.set_best_endless(int(d["endless"]))
	return {"ok": true, "gained_stars": Save.total_stars() - before}


# ---- e-mail it to yourself (opens the phone's own mail app; nothing is sent by the game) -------------------------

static func mailto_url(email: String, subject: String, body: String) -> String:
	return "mailto:%s?subject=%s&body=%s" % [email, subject.uri_encode(), body.uri_encode()]


## Opens the mail app with a draft containing the code. Only a strictly valid address is accepted.
static func email_draft(email: String, subject: String, body: String) -> bool:
	email = email.strip_edges()
	if not Save.is_valid_email(email):
		return false
	return OS.shell_open(mailto_url(email, subject, body)) == OK


# ---- internals ------------------------------------------------------------------------------------------------

static func _check(b: PackedByteArray) -> int:
	var s1 := 7
	var s2 := 13
	for i in 13:
		s1 = (s1 + int(b[i]) + 1) % 251
		s2 = (s2 + s1) % 251
	return (s1 << 8) | s2


static func _b32(b: PackedByteArray) -> String:
	var out := ""
	var acc := 0
	var bits := 0
	for byte in b:
		acc = (acc << 8) | int(byte)
		bits += 8
		while bits >= 5:
			out += ALPHABET[(acc >> (bits - 5)) & 31]
			bits -= 5
		acc &= (1 << bits) - 1
	return out


static func _unb32(s: String) -> PackedByteArray:
	var out := PackedByteArray()
	var acc := 0
	var bits := 0
	for ch in s:
		var v := ALPHABET.find(ch)
		if v < 0:
			return PackedByteArray()
		acc = (acc << 5) | v
		bits += 5
		if bits >= 8:
			out.append((acc >> (bits - 8)) & 0xFF)
			bits -= 8
			acc &= (1 << bits) - 1
	return out


## Finds the code inside whatever was pasted (the code alone, or a whole e-mail), ignoring case, dashes and spaces.
static func _extract(text: String) -> String:
	var t := text.substr(0, 4000).to_upper()
	var re := RegEx.new()
	re.compile("(?<![A-HJ-NP-Z2-9])([A-HJ-NP-Z2-9]{6})[\\s\\-]+([A-HJ-NP-Z2-9]{6})[\\s\\-]+([A-HJ-NP-Z2-9]{6})[\\s\\-]+([A-HJ-NP-Z2-9]{6})(?![A-HJ-NP-Z2-9])")
	var m := re.search(t)
	if m != null:
		return m.get_string(1) + m.get_string(2) + m.get_string(3) + m.get_string(4)
	var clean := ""
	for ch in t:
		if ALPHABET.find(ch) >= 0:
			clean += ch
		elif ch != "-" and ch != " " and ch != "\n" and ch != "\t" and ch != "\r":
			return ""            # stray characters: not a bare code
	return clean
