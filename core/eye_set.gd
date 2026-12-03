@tool
class_name EyeSet
extends RefCounted

## An eye style: the open eye, drawn once (SPEC.md 5).
##
## Every look -- neutral, blink, angry, a wink -- is made by the lid-and-brow
## system (EyeLids) over this one drawing, so a set is just the open eye and its
## colors. (The old per-expression drawings were retired by the owner; a file
## that still has them loads its "neutral" drawing as the eye.)
##
## Eyes work like clothes. Their roles -- white, iris, line -- take colors from
## the game's colors through palettes, so eye color is a palette. They
## are not optional: every character has exactly one eye set.
##
## The drawing is stored per eye in BOX CELLS: c counts from that eye's OUTER
## edge, r from its bottom row, and the screen-right eye is mirrored. Only
## painted cells are stored -- an absent cell is skin.

## The eye box, shared by every head (SPEC 5): 5 cells wide and 6 tall. The screen-left eye's box starts BOX_X0
## across from the figure's side edge (x = 0, in the asset files' units), so its middle is 3.5 from the face's
## middle; the low-poly face places it there (LowpolyFace).
const BOX_W := 5
const BOX_H := 6
const BOX_X0 := 6

## The game's standard open eye: [c, r, role] for each painted cell, the same for both eyes.
const STANDARD_CELLS := [[0, 1, "white"], [0, 2, "white"], [0, 3, "white"], [0, 4, "white"], [1, 0, "white"], [1, 1, "white"], [1, 2, "white"], [1, 3, "white"], [1, 4, "white"], [1, 5, "white"], [2, 0, "white"], [2, 1, "white"], [2, 2, "iris"], [2, 3, "iris"], [2, 4, "white"], [2, 5, "white"], [3, 0, "white"], [3, 1, "white"], [3, 2, "white"], [3, 3, "white"], [3, 4, "white"], [3, 5, "white"], [4, 1, "white"], [4, 2, "white"], [4, 3, "white"], [4, 4, "white"]]

const ROLE_WHITE := "white"
## The colored part of the eye. (It was called "pupil" until 2026-12, when it was all there was; the black middle
## that is a pupil is drawn inside it now, the same for every eye: LowpolyFace, GameColors.PUPIL.)
const ROLE_IRIS := "iris"
const ROLE_WAS := {"pupil": "iris"}
const ROLE_LINE := "line"
const ROLE_SKIN := "skin"
## The roles a cell can be painted with. Skin is "not painted".
const ROLES: Array[String] = [ROLE_WHITE, ROLE_IRIS, ROLE_LINE]

const EYE_LEFT := "left"     ## the SCREEN-left eye (the character's right)
const EYE_RIGHT := "right"   ## the screen-right eye

## The drawing's name in older files, which kept one per expression.
const LEGACY_NEUTRAL := "neutral"
const DEFAULT_PALETTE := "default"

var id: String = ""
var name: String = ""
## palette name -> {role -> the name of one of the game's colors}
var palettes: Dictionary = {}
## The open eye: {"left": {Vector2i: role}, "right": {Vector2i: role}}
var cells: Dictionary = {EYE_LEFT: {}, EYE_RIGHT: {}}


static func create(p_id: String, p_name: String) -> EyeSet:
	var eyes := EyeSet.new()
	eyes.id = p_id
	eyes.name = p_name
	eyes.palettes = {DEFAULT_PALETTE: default_colors()}
	return eyes


## The stock eye colors: the white, an iris that follows the character's eye color, a dark lash line.
static func default_colors() -> Dictionary:
	return {ROLE_WHITE: GameColors.WHITE, ROLE_IRIS: GameColors.REF_EYE, ROLE_LINE: "purple 1"}


## The game's standard open eye as an eye set.
static func standard(p_id: String = "standard", p_name: String = "Standard") -> EyeSet:
	var eyes := EyeSet.create(p_id, p_name)
	for eye in [EYE_LEFT, EYE_RIGHT]:
		var drawing := {}
		for cell in STANDARD_CELLS:
			drawing[Vector2i(int(cell[0]), int(cell[1]))] = String(cell[2])
		eyes.cells[eye] = drawing
	return eyes


# ---------------------------------------------------------------- drawing --

## The painted cells of one eye: Vector2i(c, r) -> role.
func eye_cells(eye: String) -> Dictionary:
	return cells.get(eye, {})


func role_at(eye: String, c: int, r: int) -> String:
	return String(eye_cells(eye).get(Vector2i(c, r), ROLE_SKIN))


## Paint one box cell. `role` of "skin" clears it. With `both_eyes`, the other
## eye gets the same cell -- the box cells already count from each eye's outer
## edge, so "the same cell" IS the mirror image.
func set_cell(eye: String, c: int, r: int, role: String, both_eyes: bool = false) -> void:
	if c < 0 or c >= BOX_W or r < 0 or r >= BOX_H:
		return
	var which_eyes: Array[String] = [eye]
	if both_eyes:
		which_eyes = [EYE_LEFT, EYE_RIGHT]
	for which in which_eyes:
		if not cells.has(which):
			cells[which] = {}
		var eye_map: Dictionary = cells[which]
		if role == ROLE_SKIN or role.is_empty():
			eye_map.erase(Vector2i(c, r))
		else:
			eye_map[Vector2i(c, r)] = role


func is_symmetric() -> bool:
	return eye_cells(EYE_LEFT) == eye_cells(EYE_RIGHT)


# -------------------------------------------------------------- colors ----

func palette_names() -> Array[String]:
	var out: Array[String] = []
	for k in palettes.keys():
		out.append(String(k))
	out.sort()
	return out


func first_palette() -> String:
	if palettes.has(DEFAULT_PALETTE):
		return DEFAULT_PALETTE
	var names := palette_names()
	return names[0] if not names.is_empty() else ""


func color_name_for(palette: String, role: String) -> String:
	var set_for: Dictionary = palettes.get(palette, {})
	return String(set_for.get(role, ""))


func set_color_name(palette: String, role: String, color_name: String) -> void:
	if not palettes.has(palette):
		palettes[palette] = {}
	(palettes[palette] as Dictionary)[role] = color_name


func add_palette(palette: String, copy_from: String = "") -> void:
	if palettes.has(palette):
		return
	var source: Dictionary = palettes.get(copy_from, default_colors())
	palettes[palette] = source.duplicate()


# --------------------------------------------------------------- JSON I/O ---

func to_json() -> Dictionary:
	var all := {}
	for palette in palettes.keys():
		var set_for: Dictionary = palettes[palette]
		var copy := {}
		for role in set_for.keys():
			copy[String(role)] = String(set_for[role])
		all[String(palette)] = copy
	return {"name": name, "palettes": all, "eye": {
		EYE_LEFT: _cells_to_list(eye_cells(EYE_LEFT)),
		EYE_RIGHT: _cells_to_list(eye_cells(EYE_RIGHT)),
	}}


static func _cells_to_list(source: Dictionary) -> Array:
	var keys := source.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y)
	var out: Array = []
	for k in keys:
		var c: Vector2i = k
		out.append([c.x, c.y, String(source[k])])
	return out


static func from_json(p_id: String, data: Dictionary) -> EyeSet:
	var eyes := EyeSet.new()
	eyes.id = p_id
	eyes.name = String(data.get("name", p_id))
	var all: Dictionary = data.get("palettes", {})
	for palette in all.keys():
		var set_for: Dictionary = all[palette]
		var copy := {}
		for role in set_for.keys():
			copy[String(ROLE_WAS.get(String(role), String(role)))] = String(set_for[role])      # an older file's "pupil"
		eyes.palettes[String(palette)] = copy
	if eyes.palettes.is_empty():
		eyes.palettes[DEFAULT_PALETTE] = default_colors()
	# Older files kept a drawing per expression; their neutral one is the eye.
	var drawing: Dictionary = data.get("eye", {})
	if drawing.is_empty():
		drawing = (data.get("expressions", {}) as Dictionary).get(LEGACY_NEUTRAL, {})
	eyes.cells = {
		EYE_LEFT: _list_to_cells(drawing.get(EYE_LEFT, [])),
		EYE_RIGHT: _list_to_cells(drawing.get(EYE_RIGHT, [])),
	}
	return eyes


static func _list_to_cells(list: Variant) -> Dictionary:
	var out := {}
	for entry in (list as Array):
		var e: Array = entry
		var role := String(e[2])
		if role == ROLE_SKIN:
			continue
		out[Vector2i(int(e[0]), int(e[1]))] = String(ROLE_WAS.get(role, role))
	return out


func duplicate_as(new_id: String, new_name: String) -> EyeSet:
	var copy := EyeSet.from_json(new_id, to_json())
	copy.name = new_name
	return copy
