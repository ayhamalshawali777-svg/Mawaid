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
