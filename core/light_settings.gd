@tool
class_name LightSettings
extends RefCounted

## The light an item gives (owner, 2026-12: "It'll be some new property about light emission"; SPEC.md section 7.15): a
## held item's or an object's, one each (GarmentItem.light, {} for none).
##
##   kind      AROUND (a torch, a lamp: every way) or BEAM (a flashlight: a cone out of the item's front, -y)
##   place     [x, y, z]: where it is, in the item's own units
##   color     one of the game's 64, by name
##   reach     how far it goes, in meters: past it there is nothing
##   bright    how bright: 1 is a lamp (Godot's light_energy)
##   flicker   how it moves: STEADY, SLIGHT (a wick behind glass) or FLAME (an open fire)
##   spread    a beam's: degrees from its middle to its edge (Godot's spot_angle)
##   on        an object's: the piece it is on and moves with ("": the body)
##
## And how an item's color roles are finished (GarmentItem.finishes, role -> one of these; a role not there is plain):
## GLOWS is drawn in its own color whatever the light is, and goes out with the light; GLASS is see-through.
##
## Runtime: ItemLight makes Godot's own lights of it.

const AROUND := "around"
const BEAM := "beam"
const KINDS: Array[String] = [AROUND, BEAM]
const KIND_LABELS: Array[String] = ["All around", "Beam"]

const STEADY := "steady"
const SLIGHT := "slight"
const FLAME := "flame"
const FLICKERS: Array[String] = [STEADY, SLIGHT, FLAME]
const FLICKER_LABELS: Array[String] = ["Steady", "Slight", "Like a flame"]

const REACH := [0.5, 40.0]
const BRIGHT := [0.1, 20.0]
const SPREAD := [5.0, 80.0]
const START := {"kind": AROUND, "place": [0.0, 0.0, 0.0], "color": "brown 5", "reach": 4.0, "bright": 1.0,
	"flicker": STEADY, "spread": 20.0, "on": ""}

const PLAIN := "plain"
const GLOWS := "glows"
const GLASS := "glass"
const FINISHES: Array[String] = [PLAIN, GLOWS, GLASS]
const FINISH_LABELS: Array[String] = ["Plain", "Glows", "See-through"]
const GLASS_ALPHA := 0.38                ## how solid see-through is


## A light as the file keeps it, whatever was read: every field there, within its limits. {} for none.
static func clean(raw: Variant) -> Dictionary:
	if not (raw is Dictionary) or not str((raw as Dictionary).get("kind")) in KINDS:
		return {}
	var out := START.duplicate(true)
	out["kind"] = String(raw["kind"])
	out["place"] = HeldItemShape._numbers(raw.get("place"), START["place"])
	if raw.get("color") is String and GameColors.has(String(raw["color"])):
		out["color"] = String(raw["color"])
	for key: Array in [["reach", REACH], ["bright", BRIGHT], ["spread", SPREAD]]:
		var v: Variant = raw.get(key[0])
		if (v is float or v is int) and is_finite(float(v)):
			out[key[0]] = clampf(float(v), key[1][0], key[1][1])
	if str(raw.get("flicker")) in FLICKERS:
		out["flicker"] = String(raw["flicker"])
	if raw.get("on") is String:
		out["on"] = String(raw["on"])
	return out


## Finishes as the file keeps them: only the item's roles, and only those not plain.
static func clean_finishes(raw: Variant, roles: Array) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for role in roles:
			var finish: Variant = (raw as Dictionary).get(role)
			if finish is String and String(finish) in [GLOWS, GLASS]:
				out[String(role)] = String(finish)
	return out


static func finish_of(it: GarmentItem, role: String) -> String:
	return String(it.finishes.get(role, PLAIN))


static func place_of(light: Dictionary) -> Vector3:
	var p: Array = light["place"]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


## The middle of what glows on an item, or of all of it: where a new light comes from.
static func middle_of(it: GarmentItem) -> Vector3:
	var lo := [Vector3(INF, INF, INF), Vector3(INF, INF, INF)]
	var hi := [-lo[0], -lo[1]]
	for q in HeldItemShape.polygons(it, {}):
		var flat: PackedFloat64Array = q["pts"]
		var glows := finish_of(it, String(it.parts[int(q["part"])]["role"])) == GLOWS
		for k in range(0, flat.size(), 3):
			var p := Vector3(flat[k], flat[k + 1], flat[k + 2])
			for i in ([0, 1] if glows else [1]):
				lo[i] = (lo[i] as Vector3).min(p)
				hi[i] = (hi[i] as Vector3).max(p)
	for i in 2:
		if (lo[i] as Vector3).x <= (hi[i] as Vector3).x:
			return (0.5 * ((lo[i] as Vector3) + (hi[i] as Vector3))).snapped(Vector3.ONE * 0.25)
	return Vector3.ZERO


static func color_of(light: Dictionary) -> Color:
	return GameColors.color(String(light["color"]))


## What the game is told of a light beside the .glb: what a .glb has no word for (the flicker), and the rest again.
static func facts_of(light: Dictionary) -> Dictionary:
	return {"kind": light["kind"], "color": {"color": light["color"], "value": "#" + color_of(light).to_html(false)},
		"reach": light["reach"], "bright": light["bright"], "flicker": light["flicker"], "spread": light["spread"]}
