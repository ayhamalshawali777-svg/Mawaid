extends RefCounted
## Thin static facade over the `Audio` autoload. Looking the node up at run
## time keeps scripts compilable in contexts where autoloads are not yet
## registered (headless tools, tests); calls become no-ops there.

static func _node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Audio") if tree else null

static func sfx(sfx_name: String) -> void:
	var n := _node()
	if n:
		n.sfx(sfx_name)

static func apply() -> void:
	var n := _node()
	if n:
		n.apply()

static func city_enter() -> void:
	var n := _node()
	if n:
		n.city_enter()

static func city_mood(night: bool, raining: bool) -> void:
	var n := _node()
	if n:
		n.city_mood(night, raining)

static func city_leave() -> void:
	var n := _node()
	if n:
		n.city_leave()

static func city_preview() -> void:
	var n := _node()
	if n:
		n.city_preview()

static func siren(which: String) -> void:
	var n := _node()
	if n:
		n.siren(which)
