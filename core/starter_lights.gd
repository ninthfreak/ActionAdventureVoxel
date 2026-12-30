@tool
class_name StarterLights
extends RefCounted

## The three lights a new game starts with (owner, 2026-12), held items like any other, to use and to change:
##
##   Torch           half a meter, and its flame: glass wool soaked in petroleum in a steel cage, on a steel handle. Held up
##                   in front; on a wall in a bracket; on something flat on a steel foot.
##   Kerosene lamp   30 cm, 38 with its handle up: carried by its handle at the end of the arm; on something flat, its
##                   handle folded down; hung from above on a hook.
##   Mantle torch    38 cm: a pressurized petroleum lantern in a flashlight's shape, its grip the tank, with a thumb pump, a
##                   reflector and a hood. Held up in front, its beam ahead. Only held.
##
## Real sizes: 24 units a meter.

const IDS: Array[String] = ["torch", "kerosene_lamp", "mantle_torch"]
const DROP := [[0, 0], [9, 1], [15, 4], [14, 7], [8, 11], [3, 14], [0, 16]]     ## half a flame's side view


static func items() -> Array[GarmentItem]:
	return [torch(), lamp(), mantle_torch()]


static func torch() -> GarmentItem:
	var it := _item("torch", "Torch", {"handle": "olive 1", "steel": "cool gray 2", "wadding": "warm gray 2",
		"flame": "flame 3", "flame heart": "flame 5"})
	it.parts = [_p("spin", "handle", [1.0, 1.0, 9.6], [0, 0, 4.8], [0, 0, 0], 8, [[11, 0], [13, 8], [16, 16]]),
		_p("cylinder", "steel", [1.05, 1.05, 0.5], [0, 0, 0.25]),
		_p("spin", "steel", [2.3, 2.3, 1.1], [0, 0, 9.6], [0, 0, 0], 8, [[7, 0], [16, 16]]),
		_p("spin", "wadding", [2.5, 2.5, 2.9], [0, 0, 11.3], [0, 0, 0], 8, [[12, 0], [16, 4], [15, 11], [9, 16]]),
		_ring(_p("box", "steel", [0.34, 0.22, 2.4], [0, -1.24, 11.0]), 4),
		_p("cylinder", "steel", [2.62, 2.62, 0.3], [0, 0, 11.9]),
		_p("spin", "flame", [2.3, 2.3, 4.68], [0, 0, 14.86], [0, 0, 0], 6, DROP),
		_p("spin", "flame", [1.25, 1.25, 2.86], [0.85, -0.25, 14.18], [0, 12, 0], 5, DROP),
		_p("spin", "flame", [1.2, 1.2, 2.39], [-0.9, 0.35, 13.87], [0, -13, 20], 5, DROP),
		_p("spin", "flame heart", [2.62, 2.62, 1.14], [0, 0, 12.52], [0, 0, 30], 6, [[8, 0], [16, 7], [13, 16]]),
		_ring(_p("cone", "flame heart", [0.9, 0.9, 2.18], [-0.05, -0.95, 13.87], [-7, 0, 0], 4), 4),
		_ring(_p("cone", "flame heart", [0.75, 0.75, 1.56], [0.72, -0.72, 13.56], [-7, 0, 45], 4), 4),
		_only(_p("cylinder", "steel", [4.6, 4.6, 0.35], [0, 0, -0.17]), HeldItemShape.STAND),
		_only(_p("spin", "steel", [1.9, 1.9, 1.5], [0, 0, 0.6], [0, 0, 0], 8, [[16, 0], [10, 16]]), HeldItemShape.STAND),
		_only(_p("box", "steel", [3.1, 0.7, 6.2], [0, 5.0, 4.0]), HeldItemShape.WALL),
		_only(_p("box", "steel", [0.85, 4.6, 0.85], [0, 2.6, 4.9]), HeldItemShape.WALL),
		_only(_p("cylinder", "steel", [1.9, 1.9, 0.85], [0, -0.4, 4.9]), HeldItemShape.WALL)]
	it.grip = {"position": [0.0, 0.0, 4.0], "rotation": [0.0, 0.0, 0.0]}
	it.raised = true
	it.placed = [HeldItemShape.STAND, HeldItemShape.WALL]
	it.finishes = {"flame": LightSettings.GLOWS, "flame heart": LightSettings.GLOWS}
	it.light = LightSettings.clean({"kind": LightSettings.AROUND, "place": [0, 0, 15], "color": "brown 4", "reach": 5.5,
		"bright": 1.7, "flicker": LightSettings.FLAME})
	return it


static func lamp() -> GarmentItem:
	var it := _item("kerosene_lamp", "Kerosene lamp", {"body": "red 2", "steel": "cool gray 2", "cap": "cool gray 4",
		"flame": "flame 5", "glass": "flame 5"})
	var bail := [[0, 0], [0, 8], [3, 13], [6, 16], [10, 16], [13, 13], [16, 8], [16, 0], [15, 0], [15, 7], [12, 12], [10, 15],
		[6, 15], [4, 12], [1, 7], [1, 0]]
	it.parts = [_p("spin", "body", [4.2, 4.2, 1.7], [0, 0, 0.85], [0, 0, 0], 10, [[15, 0], [16, 2], [16, 9], [12, 14], [6, 16]]),
		_p("cylinder", "cap", [0.8, 0.8, 0.45], [1.25, -0.6, 1.65], [0, 0, 0], 6),
		_p("cylinder", "steel", [1.7, 1.7, 0.7], [0, 0, 2.0]),
		_p("spin", "steel", [2.5, 2.5, 0.25], [0, 0, 2.4], [0, 0, 0], 8, [[16, 0], [16, 16]]),
		_p("spin", "flame", [0.8, 0.8, 1.9], [0, 0, 3.3], [0, 0, 0], 6, DROP),
		_p("spin", "glass", [2.9, 2.9, 3.0], [0, 0, 4.0], [0, 0, 0], 10, [[11, 0], [15, 4], [16, 7], [13, 13], [10, 16]]),
		_p("spin", "body", [2.7, 2.7, 1.6], [0, 0, 6.2], [0, 0, 0], 10, [[13, 0], [16, 2], [9, 7], [8, 12], [8, 16]]),
		_p("spin", "body", [2.0, 2.0, 0.5], [0, 0, 7.2], [0, 0, 0], 10, [[16, 0], [14, 8], [0, 16]]),
		_mirrored(_p("box", "body", [0.34, 0.42, 4.6], [1.95, 0, 3.7])),
		_mirrored(_p("box", "body", [0.34, 0.42, 1.3], [1.52, 0, 6.35], [0, -50, 0])),
		_only(_p("outline", "steel", [4.7, 0.24, 3.7], [0, 0, 7.6], [0, 0, 0], 8, bail), HeldItemShape.HELD, HeldItemShape.HANG),
		_only(_p("outline", "steel", [4.7, 0.24, 3.7], [0, -1.75, 5.0], [-68, 0, 0], 8, bail.duplicate(true)), HeldItemShape.STAND),
		_only(_p("cylinder", "steel", [2.0, 2.0, 0.3], [0, 0, 12.85]), HeldItemShape.HANG),
		_only(_p("cylinder", "steel", [0.3, 0.3, 3.0], [0, 0, 11.3], [0, 0, 0], 6), HeldItemShape.HANG),
		_only(_p("box", "steel", [0.3, 0.9, 0.3], [0, 0.2, 9.35]), HeldItemShape.HANG)]
	it.grip = {"position": [0.0, 0.0, 9.3], "rotation": [0.0, 90.0, 0.0]}
	it.placed = [HeldItemShape.STAND, HeldItemShape.HANG]
	it.finishes = {"flame": LightSettings.GLOWS, "glass": LightSettings.GLASS}
	it.light = LightSettings.clean({"kind": LightSettings.AROUND, "place": [0, 0, 3.6], "color": "brown 5", "reach": 3.5,
		"bright": 0.9, "flicker": LightSettings.SLIGHT})
	return it


static func mantle_torch() -> GarmentItem:
	var it := _item("mantle_torch", "Mantle torch", {"body": "sage 1", "steel": "cool gray 2", "pump": "blue 4",
		"mantle": "olive 5"})
	it.parts = [_p("cylinder", "steel", [1.5, 1.5, 0.4], [0, 0, 0.2]),
		_p("spin", "body", [1.35, 1.35, 4.6], [0, 0, 2.6], [0, 0, 0], 8, [[16, 0], [14, 2], [14, 14], [16, 16]]),
		_p("cylinder", "pump", [0.75, 0.75, 0.35], [0, 0.85, 4.6], [-70, 0, 0], 6),
		_p("cylinder", "steel", [0.4, 0.4, 1.0], [0, 1.0, 4.0], [-40, 0, 0], 6),
		_p("cylinder", "body", [0.75, 0.75, 0.35], [0, 1.4, 4.45], [-40, 0, 0], 6),
		_p("cylinder", "steel", [2.5, 2.5, 0.18], [0, 0, 5.15]),
		_p("cylinder", "steel", [0.7, 0.7, 0.8], [0, 0, 5.5], [0, 0, 0], 6),
		_p("spin", "body", [3.0, 3.0, 2.3], [0, 0, 7.1], [90, 0, 0], 10, [[8, 16], [13, 13], [16, 6], [16, 0]]),
		_p("spin", "steel", [3.4, 3.4, 0.55], [0, -1.3, 7.1], [90, 0, 0], 10, [[16, 0], [16, 16]]),
		_p("cylinder", "mantle", [2.8, 2.8, 0.12], [0, -1.58, 7.1], [90, 0, 0], 10),
		_p("cylinder", "steel", [1.5, 1.5, 0.9], [0, 0.1, 8.8]),
		_p("spin", "body", [2.1, 2.1, 0.55], [0, 0.1, 9.4], [0, 0, 0], 8, [[16, 0], [14, 8], [4, 16]])]
	it.grip = {"position": [0.0, 0.0, 2.7], "rotation": [0.0, 0.0, -90.0]}
	it.raised = true
	it.finishes = {"mantle": LightSettings.GLOWS}
	it.light = LightSettings.clean({"kind": LightSettings.BEAM, "place": [0, -2.0, 7.1], "color": "white", "reach": 14.0,
		"bright": 9.0, "spread": 20.0})
	return it


static func _item(id: String, name: String, colors: Dictionary) -> GarmentItem:
	var it := GarmentItem.create_held(id, name)
	it.category = "tool"
	it.draw_order = GarmentItem.default_draw_order(it.category)
	it.roles.assign(colors.keys())
	it.palettes = {GarmentItem.DEFAULT_PALETTE: colors}
	return it


static func _p(kind: String, role: String, size: Array, at: Array, turned: Array = [0, 0, 0], sides: int = 8,
		points: Array = []) -> Dictionary:
	return HeldItemShape.clean_part({"kind": kind, "role": role, "size": size, "position": at, "rotation": turned,
		"sides": sides, "points": points}, role)


static func _ring(part: Dictionary, n: int) -> Dictionary:
	part["ring"] = n
	return part


static func _mirrored(part: Dictionary) -> Dictionary:
	part["mirror"] = true
	return part


static func _only(part: Dictionary, place: String, or_place: String = "") -> Dictionary:
	part["when"] = [place] if or_place.is_empty() else [place, or_place]
	return part
