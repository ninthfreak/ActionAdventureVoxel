@tool
class_name CharacterDef
extends RefCounted

## One saved character: who someone is, as the Preview tab puts a character together and the game builds one. Kept
## in the wardrobe file beside the outfits, by id, and refers to the wardrobe's items, eye sets and colors by name.
##
## make_request() turns it into what LowpolyAssembler builds from. The Preview tab makes its request through it too,
## so a saved character is exactly what the Preview showed when it was saved.
##
## What is not here: the pose, the camera and the shading (how it is looked at, not who it is). The eyelids and the
## mouth are the character's resting expression; the game changes them as it goes (GameCharacter.set_expression).

var id: String = ""
var name: String = ""
var body_id: String = "male_average"
var head_shape: String = "round"
## One of the six skin tones (GameColors.SKIN_TONE_NAMES), or, for a skin that is no natural tone, the name of any of
## the game's colors.
var skin_tone: String = GameColors.DEFAULT_SKIN
## Its hair color: one of the natural hair colors (GameColors.HAIR_COLOR_NAMES), or the name of any of the game's
## colors. It belongs to the character, not to how the hair is worn: the hair, the brows, a beard and stubble all
## take it, and a bald character has one too.
var hair_color: String = GameColors.DEFAULT_HAIR
## Its eye color: one of the natural eye colors (GameColors.EYE_COLOR_NAMES), or the name of any of the game's colors.
var eye_color: String = GameColors.DEFAULT_EYE
var eye_set_id: String = ""
var eye_palette: String = ""
## The hair color whose brow to use instead of the character's own (a natural one, or one of the game's colors);
## "" = the brows follow the hair color.
var brow_hair: String = ""
var lids: String = EyeLids.DEFAULT
var mouth: String = Mouths.DEFAULT
## Hair: the character's own values (HairSettings), in its hair color: there is no hair item. The cut is how long
## the hair is on each of four areas of the scalp; then a front, what is behind, and what stands on top. hair_tie is
## the color of a ponytail's tie (one of the game's colors, by name).
var cut_top: String = HairSettings.NONE
var cut_sides: String = HairSettings.NONE
var cut_back: String = HairSettings.NONE
var cut_nape: String = HairSettings.NONE
var hair_front: String = HairSettings.NONE
var hair_back: String = HairSettings.NONE
var hair_on_top: String = HairSettings.NONE
var hair_tie: String = HairSettings.DEFAULT_TIE
## Facial hair: how long the hair is on each of four areas of the face (FacialHairSettings.CHOICES: none, stubble,
## short, medium, long). The character's own values, in its hair color: there is no facial hair item.
var mustache: String = FacialHairSettings.NONE
var sideburns: String = FacialHairSettings.NONE
var goatee: String = FacialHairSettings.NONE
var cheeks: String = FacialHairSettings.NONE
## The face accessory: an item id ("" = none) and its palette ("" = the item's first).
var accessory_id: String = ""
var accessory_palette: String = ""
## Glasses: the character's own values (GlassesSettings): a frame shape ("none" for no glasses), a thickness, lenses,
## and the colors of the frame and of a tinted or solid lens (the game's colors, by name).
var glasses: String = GlassesSettings.NONE
var glasses_thickness: String = GlassesSettings.DEFAULT_THICKNESS
var glasses_lenses: String = GlassesSettings.DEFAULT_LENSES
var glasses_frame: String = GlassesSettings.DEFAULT_FRAME
var glasses_lens: String = GlassesSettings.DEFAULT_LENS
## A mask: the character's own values (MaskSettings): a style ("none" for no mask); for the full-face mask a texture
## (plain, hockey, or one of the wardrobe's painted textures by name) and a color; for a gas mask one of the
## wardrobe's gas mask palettes, by name ("" = the first).
var mask: String = MaskSettings.NONE
var mask_texture: String = MaskSettings.DEFAULT_TEXTURE
var mask_color: String = MaskSettings.DEFAULT_COLOR
var mask_palette: String = ""
## Clothing worn: Array of {"item": id, "palette": name}, in the order put on.
var worn: Array = []
## What it holds in each hand: a held item's id ("" = nothing) and its palette ("" = the item's first).
var right_hand_id: String = ""
var right_hand_palette: String = ""
var left_hand_id: String = ""
var left_hand_palette: String = ""
## What it carries at each carry spot (HeldItemShape.SPOTS): a held item's id ("" = nothing) and its palette.
var left_hip_id: String = ""
var left_hip_palette: String = ""
var right_hip_id: String = ""
var right_hip_palette: String = ""
var back_id: String = ""
var back_palette: String = ""

## The fields kept in the file, in this order: the fields above but id, which is the file's key.
const FIELDS: Array[String] = ["name", "body_id", "head_shape", "skin_tone", "hair_color", "eye_color", "eye_set_id", "eye_palette",
	"brow_hair", "lids", "mouth", "cut_top", "cut_sides", "cut_back", "cut_nape", "hair_front", "hair_back", "hair_on_top",
	"hair_tie", "mustache", "sideburns", "goatee", "cheeks", "accessory_id",
	"accessory_palette", "right_hand_id", "right_hand_palette", "left_hand_id", "left_hand_palette", "left_hip_id",
	"left_hip_palette", "right_hip_id", "right_hip_palette", "back_id", "back_palette", "glasses", "glasses_thickness",
	"glasses_lenses", "glasses_frame", "glasses_lens", "mask", "mask_texture", "mask_color", "mask_palette"]

## The hands, as [id field, palette field, side] (RegionMap's sides: "R" the figure's right).
const HANDS := [["right_hand_id", "right_hand_palette", "R"], ["left_hand_id", "left_hand_palette", "L"]]
## The carry spots, as [id field, palette field, spot] (HeldItemShape.SPOTS).
const CARRIED := [["left_hip_id", "left_hip_palette", "hip_L"], ["right_hip_id", "right_hip_palette", "hip_R"],
	["back_id", "back_palette", "back"]]


static func create(p_id: String, p_name: String) -> CharacterDef:
	var c := CharacterDef.new()
	c.id = p_id
	c.name = p_name
	return c


## What the assembler builds this character from, against a wardrobe. Anything the wardrobe no longer has is left
## out (an item) or falls back (a palette to the item's first; an eye set to the wardrobe's first, by the
## assembler), so a character never fails to build because something it wore was deleted.
func make_request(wardrobe: Wardrobe) -> CharacterRequest:
	var request := CharacterRequest.make(body_id, head_shape, wardrobe)
	request.skin_tone = skin_tone
	request.hair_color = hair_color
	request.eye_color = eye_color
	var eyes := _eyes(wardrobe)
	request.eye_set_id = eyes.id if eyes != null else ""
	request.eye_palette = (eye_palette if eyes.palettes.has(eye_palette) else eyes.first_palette()) \
		if eyes != null else ""
	request.lids = lids
	request.mouth = mouth
	if GameColors.is_hair(brow_hair):
		request.brow_color = GameColors.brow_from_hair(GameColors.hair_color(brow_hair))
	request.worn = live_worn(wardrobe)
	var features: Array = []
	request.hair = hair()
	request.hair_tie = hair_tie if GameColors.has(hair_tie) else HairSettings.DEFAULT_TIE    # not magenta
	request.facial = facial()
	request.glasses = glasses_settings()
	request.mask = mask_settings(wardrobe)
	if not request.mask.is_empty():
		request.hair = HairSettings.clean(request.hair, true)    # no bangs under a mask
	for pair in [[accessory_id, accessory_palette]]:
		var it := wardrobe.item(String(pair[0])) if not String(pair[0]).is_empty() else null
		if it != null and it.is_feature():
			var wanted := String(pair[1])
			features.append({"item": it.id, "palette": wanted if it.has_palette(wanted) else it.first_palette()})
	request.features = features
	var held: Array = []
	for hand in HANDS:
		var it2 := wardrobe.item(String(get(hand[0]))) if not String(get(hand[0])).is_empty() else null
		if it2 != null and it2.is_held():
			var wanted2 := String(get(hand[1]))
			held.append({"item": it2.id, "palette": wanted2 if it2.has_palette(wanted2) else it2.first_palette(),
				"side": String(hand[2])})
	request.held = held
	var carried: Array = []
	for spot in CARRIED:
		var it3 := wardrobe.item(String(get(spot[0]))) if not String(get(spot[0])).is_empty() else null
		if it3 != null and it3.is_held():
			var wanted3 := String(get(spot[1]))
			carried.append({"item": it3.id, "palette": wanted3 if it3.has_palette(wanted3) else it3.first_palette(),
				"spot": String(spot[2])})
	request.carried = carried
	return request


## Its glasses as the figure is asked for them (GlassesSettings.clean): {} for none.
func glasses_settings() -> Dictionary:
	return GlassesSettings.clean({"style": glasses, "thickness": glasses_thickness, "lenses": glasses_lenses,
		"frame": glasses_frame, "lens": glasses_lens})


## Its mask as the figure is asked for it (MaskSettings.clean): {} for none. Against a wardrobe, a painted texture
## comes with its paint and a gas mask with its palette's colors (a texture the wardrobe does not have is plain; a
## palette it does not have, its first); without one, as if the wardrobe had neither.
func mask_settings(wardrobe: Wardrobe = null) -> Dictionary:
	var raw := {"style": mask, "texture": mask_texture, "color": mask_color}
	if wardrobe != null:
		if wardrobe.mask_textures.has(mask_texture):
			raw["paint"] = wardrobe.mask_textures[mask_texture]
		var palette := wardrobe.gas_palette_for(mask_palette)
		if not palette.is_empty():
			raw["palette"] = wardrobe.gas_palettes[palette]
	return MaskSettings.clean(raw)


## The gas mask palette it is drawn in against a wardrobe: its own, or the wardrobe's first ("" with none at all).
func used_gas_palette(wardrobe: Wardrobe) -> String:
	return wardrobe.gas_palette_for(mask_palette)


## The texture it is drawn in against a wardrobe: its own, or plain if it is neither built in nor the wardrobe's.
func used_mask_texture(wardrobe: Wardrobe) -> String:
	return mask_texture if mask_texture in MaskSettings.BUILT_IN_TEXTURES or wardrobe.mask_textures.has(mask_texture) \
		else MaskSettings.DEFAULT_TEXTURE


## Its hair as it was chosen (HairSettings.chosen): every value, whether or not it applies.
func hair_chosen() -> Dictionary:
	var out := {}
	for key in HairSettings.KEYS:
		out[key] = String(get(key))
	return HairSettings.chosen(out)


## Its hair as the figure is asked for it (HairSettings.clean): every value, what does not apply left out.
func hair() -> Dictionary:
	return HairSettings.clean(hair_chosen())


## Set its hair to these values (a stock style's, say); a value not given is "none".
func set_hair(values: Dictionary) -> void:
	var v := HairSettings.chosen(values)
	for key in HairSettings.KEYS:
		set(key, String(v[key]))


## Its facial hair as the figure is asked for it: {area: length}, the areas that have none left out.
func facial() -> Dictionary:
	return FacialHairSettings.clean({"mustache": mustache, "sideburns": sideburns, "goatee": goatee, "cheeks": cheeks})


## The eye set it is drawn with: its own, or the wardrobe's first if the wardrobe lacks it (null with none at all).
func _eyes(wardrobe: Wardrobe) -> EyeSet:
	var eyes := wardrobe.eye_set(eye_set_id)
	return eyes if eyes != null else wardrobe.eye_set(wardrobe.first_eye_set_id())


## The same character with every choice as it resolves against the wardrobe: the eye set and palettes it is
## drawn in, and only the items the wardrobe has. Two characters that resolve the same look the same.
func resolved(wardrobe: Wardrobe) -> CharacterDef:
	var r := duplicate_as(id, name)
	var request := make_request(wardrobe)
	r.eye_set_id = request.eye_set_id
	r.eye_palette = request.eye_palette
	r.worn = request.worn
	for part in FacialHairSettings.PARTS:
		r.set(part, String(request.facial.get(part, FacialHairSettings.NONE)))
	for key in HairSettings.KEYS:                        # the hair as built: what does not apply is not there
		r.set(key, String(request.hair[key]))
	if request.hair["hair_back"] != "ponytail" or not GameColors.has(r.hair_tie):
		r.hair_tie = HairSettings.DEFAULT_TIE              # a tie that is not worn, or in no color of the game's
	for slot in [["accessory_id", "accessory_palette"]]:
		var found := false
		for f in request.features:
			if String((f as Dictionary)["item"]) == String(r.get(slot[0])):
				r.set(slot[1], String((f as Dictionary)["palette"]))
				found = true
		if not found:
			r.set(slot[0], "")
			r.set(slot[1], "")
	for hand in HANDS:
		var found2 := false
		for h in request.held:
			if String((h as Dictionary)["side"]) == String(hand[2]):
				r.set(hand[1], String((h as Dictionary)["palette"]))
				found2 = true
		if not found2:
			r.set(hand[0], "")
			r.set(hand[1], "")
	for spot in CARRIED:
		var found3 := false
		for c in request.carried:
			if String((c as Dictionary)["spot"]) == String(spot[2]):
				r.set(spot[1], String((c as Dictionary)["palette"]))
				found3 = true
		if not found3:
			r.set(spot[0], "")
			r.set(spot[1], "")
	if not GameColors.is_hair(r.brow_hair):
		r.brow_hair = ""
	r.mask_texture = used_mask_texture(wardrobe)
	r.mask_palette = used_gas_palette(wardrobe)
	return r


## Whether two characters look the same against a wardrobe (the id and name aside).
func looks_like(other: CharacterDef, wardrobe: Wardrobe) -> bool:
	if other == null:
		return false
	var a := resolved(wardrobe).to_json()
	var b := other.resolved(wardrobe).to_json()
	a.erase("name")
	b.erase("name")
	return a == b


## The clothing worn that the wardrobe still has, each in a palette it has.
func live_worn(wardrobe: Wardrobe) -> Array:
	var out: Array = []
	for entry in worn:
		var e: Dictionary = entry
		var it := wardrobe.item(String(e.get("item", "")))
		if it == null or it.is_feature():
			continue
		var wanted := String(e.get("palette", ""))
		out.append({"item": it.id, "palette": wanted if it.has_palette(wanted) else it.first_palette()})
	return out


## Whether it wears, has, holds or carries this item: as clothing, as a feature, in a hand or at a carry spot.
func uses_item(item_id: String) -> bool:
	if item_id in [accessory_id, right_hand_id, left_hand_id, left_hip_id, right_hip_id, back_id]:
		return true
	for entry in worn:
		if String((entry as Dictionary).get("item", "")) == item_id:
			return true
	return false


## Take an item off: out of the clothes, out of its feature slot, out of its hand, or off its carry spot.
func drop_item(item_id: String) -> void:
	for i in range(worn.size() - 1, -1, -1):
		if String((worn[i] as Dictionary).get("item", "")) == item_id:
			worn.remove_at(i)
	if accessory_id == item_id:
		accessory_id = ""
		accessory_palette = ""
	if right_hand_id == item_id:
		right_hand_id = ""
		right_hand_palette = ""
	if left_hand_id == item_id:
		left_hand_id = ""
		left_hand_palette = ""
	for spot in CARRIED:
		if String(get(spot[0])) == item_id:
			set(spot[0], "")
			set(spot[1], "")


## The slots that hold one item and its palette, as [id field, palette field].
const SLOTS := [["accessory_id", "accessory_palette"],
	["right_hand_id", "right_hand_palette"], ["left_hand_id", "left_hand_palette"], ["left_hip_id", "left_hip_palette"],
	["right_hip_id", "right_hip_palette"], ["back_id", "back_palette"]]


## One of an item's palettes has a new name: whatever of this character's was in it still is. `was_first`: it was the
## palette a wearer that names none is drawn in, so those name the new one too.
func rename_palette(item_id: String, old_name: String, new_name: String, was_first: bool = false) -> void:
	for entry in worn:
		var e: Dictionary = entry
		if String(e.get("item", "")) == item_id:
			var now := String(e.get("palette", ""))
			if now == old_name or (was_first and now.is_empty()):
				e["palette"] = new_name
	for slot in SLOTS:
		if String(get(slot[0])) == item_id:
			var now2 := String(get(slot[1]))
			if now2 == old_name or (was_first and now2.is_empty()):
				set(slot[1], new_name)


func to_json() -> Dictionary:
	var out := {}
	for field in FIELDS:
		out[field] = String(get(field))
	var clothes: Array = []
	for entry in worn:
		var e: Dictionary = entry
		clothes.append({"item": String(e.get("item", "")), "palette": String(e.get("palette", ""))})
	out["worn"] = clothes
	return out


static func from_json(p_id: String, data: Dictionary) -> CharacterDef:
	var c := CharacterDef.new()
	c.id = p_id
	for field in FIELDS:
		if data.has(field) and data[field] is String:
			c.set(field, String(data[field]))
	if not data.has("mask_texture") and data.get("mask_pattern") is String:      # before version 13: its "pattern"
		c.mask_texture = String(data["mask_pattern"])
	if c.name.is_empty():
		c.name = p_id
	var clothes: Variant = data.get("worn", [])
	if clothes is Array:
		for entry in clothes:
			if entry is Dictionary:
				c.worn.append({"item": String((entry as Dictionary).get("item", "")),
					"palette": String((entry as Dictionary).get("palette", ""))})
	return c


func duplicate_as(p_id: String, p_name: String) -> CharacterDef:
	var c := CharacterDef.from_json(p_id, to_json())
	c.name = p_name
	return c


## Whether two characters are the same character, the id aside.
func same_as(other: CharacterDef) -> bool:
	return other != null and to_json() == other.to_json()
