@tool
class_name CharacterRequest
extends RefCounted

## What a character is made of: a body, a head, a skin tone, the wardrobe, the clothes worn, its hair and facial
## hair, a face accessory, what it holds, the eyes and their lid state, and a mouth. LowpolyAssembler builds the figure from
## it; every editor tab makes one.
##
## Also here: the colors a request resolves to, which the game works out per character rather than per item (the
## brow from the hair, "@hair" and "@stubble" in a palette).

var body_id: String = "male_average"
var head_shape: String = "round"
var wardrobe: Wardrobe = null
## Clothing: Array of {"item": id, "palette": name}
var worn: Array = []
## Features filling slots -- a face accessory: the same shape as `worn`. Kept apart because they come from a
## character's chosen features, not an outfit; dressed exactly like clothing.
var features: Array = []
## Hair: the character's own values (HairSettings: cut_top, cut_sides, cut_back, cut_nape, hair_front, hair_back,
## hair_on_top), {} for a bald head. There is no hair item.
var hair: Dictionary = {}
## The color of a ponytail's tie: one of the game's colors, by name.
var hair_tie: String = HairSettings.DEFAULT_TIE
## Facial hair: {area: length} for the areas of the face that have any (FacialHairSettings: mustache, sideburns,
## goatee, cheeks; stubble, short, medium, long). The character's own values: there is no facial hair item.
var facial: Dictionary = {}
## Glasses: the character's own values (GlassesSettings.clean: style, thickness, lenses, frame, lens), {} for none.
## Drawn with the face (LowpolyGlasses), so a change of glasses does not dress the figure again.
var glasses: Dictionary = {}
## A mask: the character's own values (MaskSettings.clean: style, pattern, color), {} for none. Drawn with the face;
## a full-face mask hides the glasses.
var mask: Dictionary = {}
## Held items: Array of {"item": id, "palette": name, "side": "R" or "L"} (RegionMap's sides; "R" the figure's
## right hand). Drawn with the face, after everything worn (LowpolyAssembler.face_on), so a change of what is held
## does not dress the figure again.
var held: Array = []
## Carried items, hanging at a spot on the body: Array of {"item": id, "palette": name, "spot": "hip_L", "hip_R" or
## "back"} (HeldItemShape.SPOTS). Held items, hung by their hang point; drawn with them.
var carried: Array = []
## The eye set to draw, by id in the wardrobe, and its palette. With none (or one the wardrobe does not have) the
## wardrobe's first eye set is drawn.
var eye_set_id: String = ""
var eye_palette: String = ""
## The lid state over the eyes, by name (EyeLids.STATES). EyeLids.OFF draws the eye as drawn: no lids, no brow.
var lids: String = EyeLids.DEFAULT
## The mouth, by name (Mouths.STATES); Mouths.OFF for none.
var mouth: String = Mouths.DEFAULT
## The character's skin: one of the six tones (GameColors.SKIN_TONE_NAMES), or the name of any of the game's colors.
var skin_tone: String = GameColors.DEFAULT_SKIN
## The brow color. Transparent (the default) means "follow the hair": the hair color one shade darker.
var brow_color: Color = Color(0, 0, 0, 0)
## The character's hair color: one of the natural hair colors (GameColors.HAIR_COLOR_NAMES), or the name of any of
## the game's colors. The hair worn, the brows, a beard and stubble come from it.
var hair_color: String = GameColors.DEFAULT_HAIR
## The character's eye color: one of the natural eye colors (GameColors.EYE_COLOR_NAMES), or the name of any of the
## game's colors. The iris of an eye set takes it.
var eye_color: String = GameColors.DEFAULT_EYE
## Only this item of the clothes is worn, for the editor's "solo an item"; hair and facial hair stay. "" = all.
var solo_item: String = ""


static func make(p_body: String, p_head: String, p_wardrobe: Wardrobe = null) -> CharacterRequest:
	var r := CharacterRequest.new()
	r.body_id = p_body
	r.head_shape = p_head
	r.wardrobe = p_wardrobe
	return r


## The brow color a request resolves to: set explicitly, or the hair color one shade darker.
static func brow_color_of(req: CharacterRequest) -> Color:
	if req.brow_color.a > 0.0:
		return req.brow_color
	return hair_tones(req)[2]


## The light/mid/dark of the character's hair color. What "@hair" resolves to: the hair worn, a beard, and (the dark
## one) the brows, whether any hair is worn or none.
static func hair_tones(req: CharacterRequest) -> Array[Color]:
	return GameColors.garment_tones(GameColors.hair_color(req.hair_color))


## An item role's tones, resolving color references against the request.
static func role_tones(req: CharacterRequest, item_id: String, palette: String, role: String) -> Array[Color]:
	var it := req.wardrobe.item(item_id)
	var key := it.color_name_for(palette, role) if it != null else ""
	match key:
		GameColors.REF_HAIR:
			return hair_tones(req)
		GameColors.REF_STUBBLE:
			return GameColors.skin_like_tones(GameColors.stubble_color(req.skin_tone, hair_tones(req)[1]))
		GameColors.REF_EYE:
			return GameColors.garment_tones(GameColors.eye_color(req.eye_color))
	return req.wardrobe.tones_for(item_id, palette, role)
