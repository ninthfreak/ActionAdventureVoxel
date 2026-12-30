@tool
class_name ItemLight
extends RefCounted

## The light an item gives (LightSettings), as Godot's own: an OmniLight3D or a SpotLight3D, and its flicker an
## AnimationPlayer's, which Godot plays by itself (nothing here runs each frame).
##
## In a hand: GameCharacter does it by itself (hold), and puts it out and lights it (set_lit).
##
## Placed in the world, or an object: load the .glb the editor wrote (PlacedItem, ObjectGlb) and give it what the .json
## beside it says:
##
##   var torch: Node3D = load("res://placed/torch-wall.glb").instantiate()
##   ItemLight.light_up(torch, facts["light"])     # the light flickers; the .glb has the light itself in it
##   ItemLight.set_lit(torch, false)               # out: the light, and every part that glows
##
## Shadows: a light casts them if `shadows` says so. A lamp all around costs six pictures of what is near it each time
## something moves there, so the game decides which few do.

## The item itself casts none in its own light, which is inside it: a flame would throw its own shape on every wall. For that
## it is drawn on the layer OWN (a camera and a light see every layer unless told otherwise), which a light here leaves out
## of what casts. What it lights, other lights throw shadows of as ever.

## The names of the nodes in a scene with a light: the light itself, the parts that glow, and what plays the flicker.
const LIGHT := "light"
const GLOW := "glow"
const FLICKER := "flicker"
const OWN := 1 << 19                     ## the layer (20) of what a light's own shadows leave out

const FLICKER_LENGTH := 3.1              ## seconds the flicker goes on before it starts again
const FLICKER_KEYS := 26                 ## how many times it changes in that
## How far down from its full brightness a flicker goes, and how much the glowing parts shrink with it.
const DEPTH := {LightSettings.SLIGHT: 0.07, LightSettings.FLAME: 0.28}
const SHRINK := {LightSettings.SLIGHT: 0.0, LightSettings.FLAME: 0.07}
## Its own numbers: a game that seeds Godot's randf gets the same ones with lights about or without.
static var _chance := RandomNumberGenerator.new()


## Godot's light for a light's settings, at the item's own origin turned as the item is: the caller moves it to its
## place. A beam goes out of the front, -z.
static func make(light: Dictionary, shadows: bool = false) -> Light3D:
	var out: Light3D
	if String(light["kind"]) == LightSettings.BEAM:
		var spot := SpotLight3D.new()
		spot.spot_range = float(light["reach"])
		spot.spot_angle = float(light["spread"])
		spot.spot_attenuation = 0.8
		out = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = float(light["reach"])
		out = omni
	out.name = LIGHT
	out.light_color = LightSettings.color_of(light)
	out.light_energy = float(light["bright"])
	out.shadow_enabled = shadows
	out.shadow_caster_mask &= ~OWN
	return out


## The scene of an item with a light in it (a placed item's or an object's .glb): its flicker started, and its shadows
## set. facts: what the .json says of its light, or the light's settings. False if there is no light in it.
static func light_up(scene: Node, facts: Dictionary, shadows: bool = false) -> bool:
	var light := _light_in(scene)
	if light == null:
		return false
	light.shadow_enabled = shadows
	light.shadow_caster_mask &= ~OWN
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers = OWN
	_shine(scene, light.visible)
	light.light_energy = float(facts.get("bright", light.light_energy))
	var old := scene.get_node_or_null(FLICKER)
	if old != null:
		scene.remove_child(old)
		old.free()
	var player := flicker(String(facts.get("flicker", LightSettings.STEADY)), light, _glows_in(scene), scene)
	if player != null:
		player.active = light.visible
	return true


## Light what is out, or put it out: its light, and every part that glows.
static func set_lit(scene: Node, on: bool) -> void:
	var light := _light_in(scene)
	if light != null:
		light.visible = on
	for glow in _glows_in(scene):
		glow.visible = on
	_shine(scene, on)
	var player := scene.get_node_or_null(FLICKER) as AnimationPlayer
	if player != null:
		player.active = on


## What is see-through is a lamp's glass: it shines with the light, or it is glass like any other. (Shaded, it would be
## white: the light is a hand's breadth from it.) Its material is its scene's own from here: another of the same lamp may
## be out.
static func _shine(scene: Node, on: bool) -> void:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var shown := node as MeshInstance3D
		for i in shown.mesh.get_surface_count():
			var material := shown.get_active_material(i) as BaseMaterial3D
			if material == null or material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if shown.get_surface_override_material(i) == null:
				material = material.duplicate()
				shown.set_surface_override_material(i, material)
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL


static func is_lit(scene: Node) -> bool:
	var light := _light_in(scene)
	return light != null and light.visible


static func _light_in(scene: Node) -> Light3D:
	for node in scene.find_children(LIGHT + "*", "Light3D", true, false):
		return node as Light3D
	return null


static func _glows_in(scene: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in scene.find_children(GLOW + "*", "MeshInstance3D", true, false):
		out.append(node as Node3D)
	return out


## The flicker of a light, playing: an AnimationPlayer put under `under`, or null for a steady light. The glowing parts
## breathe with it. No two start at the same moment or go at the same pace, so a row of torches is not one torch.
static func flicker(kind: String, light: Light3D, glows: Array[Node3D], under: Node) -> AnimationPlayer:
	if not DEPTH.has(kind):
		return null
	var animation := Animation.new()
	animation.length = FLICKER_LENGTH
	animation.loop_mode = Animation.LOOP_LINEAR
	var bright := light.light_energy
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("%s:light_energy" % under.get_path_to(light)))
	var sizes: Array[int] = []
	var shrink: float = SHRINK[kind]
	for glow in glows:
		if shrink > 0.0:
			var t := animation.add_track(Animation.TYPE_SCALE_3D)
			animation.track_set_path(t, under.get_path_to(glow))
			sizes.append(t)
	for k in FLICKER_KEYS + 1:
		var at := FLICKER_LENGTH * k / FLICKER_KEYS
		var low := dip(k % FLICKER_KEYS)
		animation.track_insert_key(track, at, bright * (1.0 - float(DEPTH[kind]) * low))
		for t in sizes:
			animation.scale_track_insert_key(t, at, Vector3.ONE * (1.0 - shrink * low))
	var library := AnimationLibrary.new()
	library.add_animation(FLICKER, animation)
	var player := AnimationPlayer.new()
	player.name = FLICKER
	player.add_animation_library(&"", library)
	under.add_child(player)
	player.play(FLICKER)
	player.seek(_chance.randf() * FLICKER_LENGTH)
	player.speed_scale = _chance.randf_range(0.85, 1.15)
	return player


## How far down (0 to 1) the flicker is at its kth change: uneven, the same each time round.
static func dip(k: int) -> float:
	var x := sin(12.9898 * (k + 1.0)) * 43758.5453
	var r := x - floorf(x)
	return r * r if k % 5 != 0 else 0.6 + 0.4 * r
