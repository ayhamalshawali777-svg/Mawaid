extends SceneTree
## Contact sheet of all 30 venues: xvfb-run godot --path . -s tools/shots/venue_shots.gd -- <out.png>   (env THEME=meadow|snow|desert|oldtown)
const VenueArt = preload("res://scripts/game/venue_art.gd")
const Venues = preload("res://scripts/core/venues.gd")
class Sheet extends Node2D:
	var theme := "meadow"
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.3, 0.42, 0.26) if theme == "meadow" else (Color(0.82, 0.86, 0.92) if theme == "snow" else Color(0.45, 0.4, 0.34)))
		var font := ThemeDB.fallback_font
		for i in 30:
			var cx: float = float(i % 10) * 128.0 + 25.0
			var cy: float = float(i / 10) * 232.0 + 10.0
			var sc := 1.4
			draw_set_transform(Vector2(cx, cy), 0.0, Vector2(sc, sc))
			VenueArt.draw(self, i + 1, 0.0, 0.0, 76.0, theme)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_string(font, Vector2(cx, cy + 135.0), "%d %s" % [i + 1, Venues.name_of(i + 1, false)], HORIZONTAL_ALIGNMENT_LEFT, 120.0, 14, Color.WHITE)
var out := "/tmp/venues.png"
var frame := 0
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	var s := Sheet.new()
	if OS.get_environment("THEME") != "":
		s.theme = OS.get_environment("THEME")
	root.add_child(s)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 6:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
