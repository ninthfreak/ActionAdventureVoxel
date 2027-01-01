class_name DriveStrip
extends Node3D
## The driving strip's land, road and cities, its car, and the panel that times the drive, while that
## map is open (VoxelWorld.strip, StripMaker). The land is not blocks but large flat faces drawn as blocks
## are: the blocks of so much land would be some hundred times a town's. The cities are only boxes, to
## drive toward.

const LAND := 3072.0                                  ## how far it goes east and west, and on past the ends
const ROAD := 4.5                                     ## from its middle to its edge
const VERGE := 6.5
const FOG := 0.00035                                  ## of a city 5 km off about a sixth is left

## The vehicles at the start: one stands on the road, the others in a row beside it, from here to the east.
const ON_ROAD := "pony"
const PARKED := 8.0
const APART := 1.6

@export var world_path: NodePath
@export var player_path: NodePath
@export var environment_path: NodePath

var cars: Array[Car] = []                             ## one of each vehicle there is
var car: Car                                          ## the one last driven, whose trip it is
var _world: Node
var _player: CharacterBody3D
var _environment: Environment
var _usual_fog := 0.0
var _faces := {}                                      ## material -> [Transform3D, ...], while it is made
var _boxes := {}
var _panel: CanvasLayer
var _text: Label
## The trip: seconds and meters since the car first moved, and when it passed each city.
var _time := 0.0
var _far := 0.0
var _passed := {}

func _ready() -> void:
	_world = get_node(world_path)
	_player = get_node(player_path)
	_environment = (get_node(environment_path) as WorldEnvironment).environment
	_usual_fog = _environment.fog_density
	_world.strip_changed.connect(_update)
	_update()

func _update() -> void:
	for its in cars:
		if its.driver:
			its.let_out()
	cars.clear()
	car = null
	for child in get_children():
		child.queue_free()
	_environment.fog_density = FOG if _world.strip else _usual_fog
	if not _world.strip:
		return
	_lay_land()
	for z: int in StripMaker.CITIES:
		_build_city(z)
	_draw(_faces, _flat())
	_draw(_boxes, BoxMesh.new())
	_make_panel()
	var x := PARKED
	for id in ObjectRegistry.vehicles():
		var its := Car.make(id)
		its.position = Vector3(StripMaker.START) + Vector3(2.2, 0.1, -4.0)
		if id != ON_ROAD:
			its.position.x = x + its.wide * 0.5
			x += its.wide + APART
		add_child(its)
		its.reset_physics_interpolation()
		cars.append(its)
		if id == ON_ROAD:
			car = its
	if car == null:
		car = cars[0]
	_start_trip()

func _start_trip() -> void:
	_time = 0.0
	_far = 0.0
	_passed = {}

# --- The land -----------------------------------------------------------------

func _lay_land() -> void:
	var end := StripMaker.LEG + LAND
	var random := RandomNumberGenerator.new()
	random.seed = 7
	# near the road in pieces of 32 m, so that one kind of ground ends raggedly where the next begins
	for z in range(-int(end), int(end), 32):
		for x in range(-256, 256, 32):
			var from := x + 0.0
			var to := x + 32.0
			if x == 0:
				from = VERGE
			elif x == -32:
				to = -VERGE
			_face(_ground_at(z + random.randf_range(-90.0, 90.0)), from, to, z, z + 32.0)
		_face("gravel", -VERGE, -ROAD, z, z + 32.0)
		_face("gravel", ROAD, VERGE, z, z + 32.0)
		_face("bitumen", -ROAD, -0.5, z, z + 32.0)
		_face("bitumen", 0.5, ROAD, z, z + 32.0)
		for dash in 4:                                # its middle line: 3 m of every 8
			_face("concrete", -0.5, 0.5, z + dash * 8.0, z + dash * 8.0 + 3.0)
			_face("bitumen", -0.5, 0.5, z + dash * 8.0 + 3.0, z + dash * 8.0 + 8.0)
	for z in range(-int(end), int(end), 128):
		for x in range(256, int(LAND), 128):
			for side: int in [-1, 1]:
				_face(_ground_at(z + random.randf_range(-200.0, 200.0)), side * x if side > 0 else -x - 128.0,
					x + 128.0 if side > 0 else -float(x), z, z + 128.0)
	# loose stones by the road: what shows how fast one goes
	for i in 9000:
		var size := random.randf_range(0.15, 0.6)
		var off := VERGE + 1.0 + 60.0 * random.randf() ** 2
		_box("red-rock", Vector3(off * (1 if i % 2 else -1), size * 0.3, random.randf_range(-end, end)),
			Vector3(size, size * 0.6, size * 1.3), random.randf() * TAU)
	var ground := CollisionShape3D.new()
	ground.shape = WorldBoundaryShape3D.new()
	var body := StaticBody3D.new()
	body.add_child(ground)
	add_child(body)

func _ground_at(z: float) -> String:
	return ["red-dirt", "red-sand", "red-dirt", "salt-crust"][posmod(floori(z / 1400.0), 4)]

func _face(material: String, from_x: float, to_x: float, from_z: float, to_z: float) -> void:
	_add(_faces, material, Transform3D(Basis.from_scale(Vector3(to_x - from_x, 1.0, to_z - from_z)),
		Vector3(from_x + to_x, 0.0, from_z + to_z) * 0.5))

func _box(material: String, middle: Vector3, size: Vector3, turn := 0.0) -> void:
	_add(_boxes, material, Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), middle))

func _add(to: Dictionary, material: String, at: Transform3D) -> void:
	if not to.has(material):
		to[material] = []
	to[material].append(at)

func _flat() -> Mesh:
	var out := PlaneMesh.new()
	out.size = Vector2.ONE
	return out

## Each kind of ground is one MultiMesh, drawn by the blocks' own shader.
func _draw(what: Dictionary, mesh: Mesh) -> void:
	var look := MaterialRegistry.make("voxel_blocks_opaque")
	look.set_shader_parameter("merged", true)
	for material: String in what:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = mesh
		many.instance_count = what[material].size()
		for i in many.instance_count:
			many.set_instance_transform(i, what[material][i])
			many.set_instance_custom_data(i, Color(MaterialRegistry.get_id(material), 0.0, 0.0, 0.0))
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		drawn.material_override = look
		if mesh is PlaneMesh or material == "red-rock":     # the stones: thousands, and small
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drawn)
	what.clear()

# --- The cities ---------------------------------------------------------------

## A wall with a gate, 1.2 km of roofs behind it, and stacks. The road ends at the last one and starts
## at the first; it goes by the one between them.
func _build_city(z: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = z
	var frame := Transform3D.IDENTITY                 # the gate is at its middle, the city toward its -z
	if z > 0:
		frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, z + 30.0))
	elif z == 0:
		frame = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(40.0, 0.0, 0.0))
	else:
		frame.origin.z = z - 30.0
	for side: int in [-1, 1]:
		_city_box(frame, "concrete-stained", Vector3(side * 305.0, 7.0, -3.0), Vector3(590.0, 14.0, 6.0), true)
		_city_box(frame, "concrete", Vector3(side * 13.0, 12.0, -3.0), Vector3(10.0, 24.0, 12.0), true)
		_city_box(frame, "concrete-stained", Vector3(side * 597.0, 7.0, -400.0), Vector3(6.0, 14.0, 800.0), true)
	_city_box(frame, "steel-rusted", Vector3(0.0, 6.0, -3.0), Vector3(20.0, 12.0, 1.0), true)
	var walls := ["brick", "concrete-stained", "black-plastic-panel", "brick-gray", "steel-corrugated", "concrete-block"]
	for row in 7:
		for i in 14:
			var tall := random.randf_range(14.0, 26.0) + row * random.randf_range(2.0, 7.0)
			_city_box(frame, walls[random.randi() % walls.size()],
				Vector3(-546.0 + i * 84.0 + random.randf_range(-12.0, 12.0), tall / 2.0, -60.0 - row * 105.0),
				Vector3(random.randf_range(40.0, 74.0), tall, random.randf_range(35.0, 80.0)))
	for i in 7:
		var tall := random.randf_range(85.0, 130.0)
		var at := Vector3(random.randf_range(-450.0, 450.0), tall / 2.0, random.randf_range(-650.0, -250.0))
		_city_box(frame, "brick", at, Vector3(9.0, tall, 9.0))
		_city_box(frame, "concrete-stained", at + Vector3.UP * (tall / 2.0 - 2.0), Vector3(11.0, 4.0, 11.0))
	var sign := Label3D.new()
	sign.text = StripMaker.CITIES[z]
	sign.font_size = 256
	sign.pixel_size = 0.02
	sign.outline_size = 40
	sign.transform = frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 17.0, 3.6))
	add_child(sign)

func _city_box(frame: Transform3D, material: String, middle: Vector3, size: Vector3, solid := false) -> void:
	var at := frame * Transform3D(Basis.IDENTITY, middle)
	_add(_boxes, material, at * Transform3D(Basis.from_scale(size), Vector3.ZERO))
	if solid:
		var box := BoxShape3D.new()
		box.size = size
		var shape := CollisionShape3D.new()
		shape.shape = box
		var body := StaticBody3D.new()
		body.transform = at
		body.add_child(shape)
		add_child(body)

# --- The drive ----------------------------------------------------------------

func _make_panel() -> void:
	_panel = CanvasLayer.new()
	_panel.layer = 0
	var back := PanelContainer.new()
	back.theme_type_variation = "TunerPanel"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)   # over the inventory's bar, clear of the horizon
	back.offset_bottom = -112.0
	back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	back.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.add_child(_text)
	_panel.add_child(back)
	add_child(_panel)

func _physics_process(delta: float) -> void:
	if car == null:
		return
	for its in cars:
		if its.driver and its != car:                 # another one: another trip
			car = its
			_start_trip()
	var speed := car.linear_velocity.length()
	if car.driver and (_time > 0.0 or speed > 0.5):
		_time += delta
		_far += speed * delta
	for z: int in StripMaker.CITIES:
		if z != StripMaker.START.z and not _passed.has(z) and car.position.z < z + 20.0:
			_passed[z] = _time

func _process(_delta: float) -> void:
	if car == null:
		return
	_panel.visible = car.driver != null
	if not _panel.visible:
		return
	var speed := car.linear_velocity.length()
	var parts := ["%d mph (%d km/h)" % [roundi(speed * Car.MPH), roundi(speed * 3.6)],
		"Drive %s, %.1f km" % [_clock(_time), _far / 1000.0]]
	for z: int in StripMaker.CITIES:
		if z != StripMaker.START.z:
			parts.append("%s %s" % [StripMaker.CITIES[z], "reached in " + _clock(_passed[z]) if _passed.has(z)
				else "in %.1f km" % (absf(car.position.z - z) / 1000.0)])
	_text.text = "      ".join(parts) + "\nQ  Engine: %s      E  Get out%s      Space  Hand brake" % [
		car.engine_says(), "" if car.is_still() else "      (stop for Q and E)"]

func _clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
