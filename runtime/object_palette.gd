class_name ObjectPalette
extends RefCounted

## An object in another of its palettes: a steel door, an orange one (SPEC.md section 7.10). Its .glb is drawn in the first of
## them. A game copies this file in, and calls it with the object's node (its .glb) and its facts (its .json):
##
##   ObjectPalette.names(facts)                  its palettes, to choose from
##   ObjectPalette.wear(door, facts, "steel")    false if it has none of that name
##
## Every role is a material in the .glb, with the role in its extras. Each gets one like it in the new color, which all the objects that
## wear that color share, so that Godot draws them together; the .glb's own are left as they are.

static var _made := {}                 ## [the .glb's material, a color] -> the one worn. The world is put up on the main thread


static func names(facts: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.assign((facts.get("palettes", {}) as Dictionary).keys())
	return out


static func wear(object: Node, facts: Dictionary, palette: String) -> bool:
	var colors: Variant = (facts.get("palettes", {}) as Dictionary).get(palette)
	if not colors is Dictionary:
		return false
	for found: MeshInstance3D in EngineMount.own(object, "*", "MeshInstance3D"):
		for k in found.mesh.get_surface_count():
			var was := found.mesh.surface_get_material(k) as BaseMaterial3D
			var value := String((colors.get(role_of(was), {}) as Dictionary).get("value", "")) if was != null else ""
			if not value.is_empty():
				found.set_surface_override_material(k, _like(was, Color(value)))
	return true


## The same, or, with no such palette, as its .glb is: in its first.
static func wear_or_first(object: Node, facts: Dictionary, palette: String) -> void:
	if not wear(object, facts, palette):
		for shape: MeshInstance3D in EngineMount.own(object, "*", "MeshInstance3D"):
			for k in shape.mesh.get_surface_count():
				shape.set_surface_override_material(k, null)


## The color role a material of an object's .glb is. Its name is not always that: Godot, reading a .glb, gives one that has
## a piece's name another ("door2", on the piece "Door").
static func role_of(material: Material) -> String:
	var extras: Variant = material.get_meta("extras", {})
	return String((extras as Dictionary).get("role", material.resource_name)) if extras is Dictionary else material.resource_name


static func _like(was: BaseMaterial3D, color: Color) -> BaseMaterial3D:
	color.a = was.albedo_color.a                                    # glass stays glass
	var key := [was, color]
	if not _made.has(key):
		var made := was.duplicate() as BaseMaterial3D
		made.albedo_color = color
		_made[key] = made
	return _made[key]
