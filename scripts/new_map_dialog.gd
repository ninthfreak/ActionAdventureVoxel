class_name NewMapDialog
extends ConfirmationDialog
## File > New: what the map is to have, how large it is, and its seed. Nothing checked is flat
## grass. What was checked last stays checked while the game runs; the seed is a new one each time.

signal chosen(params: MapGenParams)

## A feature (MapGenParams.for_map), its name and what it is.
const FEATURES := [
	["hills", "Hills", "with snow on the highest"],
	["lake", "Lake", ""],
	["river", "River", ""],
	["town", "Town", "roads, houses and a plaza"],
	["trees", "Trees", "oaks, and groves of birch"],
	["boulders", "Ore boulders", "on high ground: needs Hills"],
	["mine", "Mine", "timbered tunnels, lit near the entrance"],
	["caves", "Caves", "winding, with a pool, and dark"],
	["street", "City street", "a factory city's, on red dirt: always alone"],
	["strip", "Driving strip", "13 km of road with a car, past three cities: always alone"],
]
const ALONE: Array[String] = ["street", "strip"]
const SIZES := [["Small", 96], ["Medium", 160], ["Large", 256]]

var _checks := {}                                    ## feature -> CheckBox
var _size: OptionButton
var _seed: SpinBox
var _another: Button

func _init() -> void:
	title = "New Map"
	ok_button_text = "Create"
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	add_child(page)
	_label(page, "What to generate. Nothing checked: flat grass.")
	for feature: Array in FEATURES:
		var check := CheckBox.new()
		check.text = feature[1] + ("  (%s)" % feature[2] if feature[2] else "")
		check.toggled.connect(func(_on: bool) -> void: _update())
		page.add_child(check)
		_checks[feature[0]] = check
	page.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	page.add_child(grid)
	_label(grid, "Size")
	_size = OptionButton.new()
	for size: Array in SIZES:
		_size.add_item("%s  (%d m across)" % size)
	_size.select(1)
	grid.add_child(_size)
	grid.add_child(Control.new())
	_label(grid, "Seed")
	_seed = SpinBox.new()
	_seed.max_value = 999999
	_seed.tooltip_text = "The same seed and the same choices make the same map"
	grid.add_child(_seed)
	_another = Button.new()
	_another.text = "Another"
	_another.pressed.connect(_new_seed)
	grid.add_child(_another)
	page.add_child(HSeparator.new())
	_label(page, "It replaces the open map. Save that first to keep it.")
	about_to_popup.connect(_new_seed)
	confirmed.connect(func() -> void: chosen.emit(params()))
	_update()

func params() -> MapGenParams:
	var features: Array[String] = []
	for feature: String in _checks:
		if _checks[feature].button_pressed and not _checks[feature].disabled:
			features.append(feature)
	return MapGenParams.for_map(features, SIZES[_size.selected][1], int(_seed.value))

func _new_seed() -> void:
	_seed.value = randi() % 1000000

func _update() -> void:
	var alone := ""
	for feature in ALONE:
		if not alone and _checks[feature].button_pressed:
			alone = feature
	for feature: String in _checks:
		_checks[feature].disabled = alone and feature != alone
	_size.disabled = alone == "strip"                # it has its own
	_checks["boulders"].disabled = alone or not _checks["hills"].button_pressed
	var flat: bool = not _checks.values().any(func(check: CheckBox) -> bool: return check.button_pressed and not check.disabled)
	_seed.editable = not flat and not alone         # those are the same with any
	_another.disabled = not _seed.editable

func _label(under: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	under.add_child(label)
