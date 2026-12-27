@tool
class_name GameColors
extends RefCounted

## The game's colors, and how the figure's other colors are worked out from them (SPEC.md section 6).
##
## THE LIST is Resurrect 64, by Kerrie Lake (lospec.com/palette-list/resurrect-64; she has said there that it may be
## used in commercial games). Exactly these 64 and no others, the way a 16-bit console had one fixed set (owner,
## 2026-12): nothing adds to the list, takes from it or mixes a color. An item's PALETTES choose from it by name.
##
## A name is a run and a number. The list is made of runs that each go from dark to light, in the maker's order, and
## the number counts from the dark end: "blue 1" is the darkest blue. The names are this project's (the maker gave
## none), and a name is what a file stores, so a name is never changed without converting the files.
##
## Outside the list, on purpose: what belongs to a person and has to look natural. The six skin tones (the list's
## own skin-like run turns red at its dark end), the natural hair colors (the list has no plain brown) and the
## natural eye colors each have values of their own, below; and what is worked out from a skin or a hair color
## (eyelids, brows, stubble) is worked out. Any of the three can instead be one of the 64, by name: the override.

const LIST: Array = [
	["warm gray 1", "2e222f"], ["warm gray 2", "3e3546"], ["warm gray 3", "625565"], ["warm gray 4", "966c6c"],
	["warm gray 5", "ab947a"],
	["cool gray 1", "694f62"], ["cool gray 2", "7f708a"], ["cool gray 3", "9babb2"], ["cool gray 4", "c7dcd0"],
	["white", "ffffff"],
	["red 1", "6e2727"], ["red 2", "b33831"], ["red 3", "ea4f36"], ["red 4", "f57d4a"],
	["flame 1", "ae2334"], ["flame 2", "e83b3b"], ["flame 3", "fb6b1d"], ["flame 4", "f79617"], ["flame 5", "f9c22b"],
	["brown 1", "7a3045"], ["brown 2", "9e4539"], ["brown 3", "cd683d"], ["brown 4", "e6904e"], ["brown 5", "fbb954"],
	["olive 1", "4c3e24"], ["olive 2", "676633"], ["olive 3", "a2a947"], ["olive 4", "d5e04b"], ["olive 5", "fbff86"],
	["green 1", "165a4c"], ["green 2", "239063"], ["green 3", "1ebc73"], ["green 4", "91db69"], ["green 5", "cddf6c"],
	["sage 1", "313638"], ["sage 2", "374e4a"], ["sage 3", "547e64"], ["sage 4", "92a984"], ["sage 5", "b2ba90"],
	["teal 1", "0b5e65"], ["teal 2", "0b8a8f"], ["teal 3", "0eaf9b"], ["teal 4", "30e1b9"], ["teal 5", "8ff8e2"],
	["blue 1", "323353"], ["blue 2", "484a77"], ["blue 3", "4d65b4"], ["blue 4", "4d9be6"], ["blue 5", "8fd3ff"],
	["purple 1", "45293f"], ["purple 2", "6b3e75"], ["purple 3", "905ea9"], ["purple 4", "a884f3"],
	["purple 5", "eaaded"],
	["rose 1", "753c54"], ["rose 2", "a24b6f"], ["rose 3", "cf657f"], ["rose 4", "ed8099"],
	["pink 1", "831c5d"], ["pink 2", "c32454"], ["pink 3", "f04f78"], ["pink 4", "f68181"], ["pink 5", "fca790"],
	["pink 6", "fdcbb0"],
]
const COUNT := 64
## The color a new item, a new palette or a new color role starts in: dark, and plainly not skin.
const DEFAULT := "blue 1"
## The one color with no number: it ends the cool grays.
const WHITE := "white"
const WHITE_RUN := "cool gray"

static var _by_name := {}
static var _names: Array[String] = []
static var _lab := {}


static func _ready_list() -> void:
	if not _by_name.is_empty():
		return
	for entry in LIST:
		var name := String(entry[0])
		_names.append(name)
		_by_name[name] = Color.html(String(entry[1]))


## The 64 names, in the list's order.
static func names() -> Array[String]:
	_ready_list()
	return _names


static func has(name: String) -> bool:
	_ready_list()
	return _by_name.has(name)


## A color of the list by name. A name not in it is magenta on purpose: a missing color should be obvious, not
## quietly plausible.
static func color(name: String) -> Color:
	_ready_list()
	return _by_name.get(name, Color.MAGENTA)


## The run a name belongs to ("blue 3" -> "blue"), and its place in it counted from the dark end (1 is the darkest).
static func run_of(name: String) -> String:
	if name == WHITE:
		return WHITE_RUN
	return name.substr(0, name.rfind(" "))


## The runs in order, each with its colors from dark to light: [[run name, [names]], ...]. What a color chart shows,
## one run to a row.
static func runs() -> Array:
	var out: Array = []
	for name in names():
		var run := run_of(name)
		if out.is_empty() or String((out[-1] as Array)[0]) != run:
			out.append([run, []])
		((out[-1] as Array)[1] as Array).append(name)
	return out


## The name of the list's color nearest to any color (by distance in OKLab, which follows the eye better than RGB
## does). For game files from before the list, whose colors were free.
## `among`: only these names (all of the list's if empty).
static func nearest(c: Color, among: Array = []) -> String:
	_ready_list()
	var want := _oklab(c)
	var best := ""
	var best_d := INF
	for name in (among if not among.is_empty() else _names):
		if not _by_name.has(name):
			continue
		if not _lab.has(name):
			_lab[name] = _oklab(_by_name[name])
		var d := want.distance_squared_to(_lab[name])
		if d < best_d:
			best_d = d
			best = name
	return best


static func _oklab(c: Color) -> Vector3:
	var k := c.srgb_to_linear()
	var l := pow(0.4122214708 * k.r + 0.5363325363 * k.g + 0.0514459929 * k.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * k.r + 0.6806995451 * k.g + 0.1073969566 * k.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * k.r + 0.2817188376 * k.g + 0.6299787005 * k.b, 1.0 / 3.0)
	return Vector3(
		0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


# ------------------------------------------------------------------- tones --
#
# Every color in the figure resolves to a light/mid/dark triple. Skin uses fixed tones; a garment color derives its
# triple from one color of the list. (The low-poly figure shows the mid; the dark one is the brow of a hair color.)

## Skin: light, mid, dark.
const SKIN_LIGHT := Color8(255, 214, 172)
const SKIN_MID := Color8(236, 178, 134)
const SKIN_DARK := Color8(190, 128, 92)

## Garment derivation from a base color c:
##   light = c + (255 - c) * 0.28      mid = c      dark = c * 0.68
const GARMENT_LIGHT_LIFT := 0.28
const GARMENT_DARK_SCALE := 0.68

## Optional extra legibility: multiply by face orientation. The prototypes used
## this and it reads well, so it is on by default; AssembledCharacter carries
## the flag so it can be turned off without touching the mesher.
const FACE_MUL_TOP := 1.0
const FACE_MUL_FRONT := 0.97
const FACE_MUL_SIDE := 0.9
const FACE_MUL_BACK := 0.84
const FACE_MUL_BOTTOM := 0.74


## Skin is a choice of tone (owner): a short named list, each a mid color.
## "light" is the original skin exactly; every other tone takes its light and
## dark shades in the same proportions to its mid, so all tones shade alike.
const DEFAULT_SKIN := "light"
const SKIN_TONE_NAMES: Array[String] = ["pale", "light", "tan", "medium", "brown", "deep"]
const SKIN_TONE_MIDS := {
	"pale": Color8(244, 200, 164),
	"light": SKIN_MID,
	"tan": Color8(214, 156, 108),
	"medium": Color8(190, 132, 92),
	"brown": Color8(150, 98, 66),
	"deep": Color8(112, 72, 50),
}

## Hair is a choice of color on the character, as skin is (owner, 2026-12: "treat hair like skin, providing an array
## covering most of the natural colors that exist in the real world, with an override to go to any color in the
## palette"). The hair, the brows (one shade darker), a beard and stubble all come from it; a way of wearing the
## hair has no color of its own. A name here is what a file stores, so a value can be tuned without converting anything.
const DEFAULT_HAIR := "brown"
const HAIR_COLOR_NAMES: Array[String] = ["black", "dark brown", "brown", "light brown", "dark blond", "blond",
	"platinum", "strawberry blond", "red", "auburn", "gray", "white"]
const HAIR_COLORS := {
	"black": Color8(34, 30, 34),
	"dark brown": Color8(62, 44, 34),
	"brown": Color8(98, 66, 44),
	"light brown": Color8(140, 100, 66),
	"dark blond": Color8(170, 134, 84),
	"blond": Color8(214, 184, 120),
	"platinum": Color8(236, 224, 188),
	"strawberry blond": Color8(222, 150, 96),
	"red": Color8(184, 84, 40),
	"auburn": Color8(140, 70, 40),
	"gray": Color8(160, 160, 164),
	"white": Color8(232, 232, 228),
}

## Eye color is a choice on the character too: the color of the iris. Natural colors with values of their own, or
## any of the 64. (There were eight; the owner dropped black and dark brown once the iris had a black pupil in it:
## either would have been lost against it. An eye that is all dark is still to be had: the darkest of the 64.)
const DEFAULT_EYE := "brown"
const EYE_COLOR_NAMES: Array[String] = ["brown", "hazel", "amber", "green", "blue", "gray"]
## The pupil: the black middle of the iris, the same in every eye.
const PUPIL := Color8(20, 20, 26)
const EYE_COLORS := {
	"brown": Color8(107, 68, 35),
	"hazel": Color8(122, 106, 50),
	"amber": Color8(176, 120, 40),
	"green": Color8(74, 122, 74),
	"blue": Color8(58, 104, 170),
	"gray": Color8(111, 127, 143),
}


## Whether a name is a hair color a character can have: one of the natural ones, or any of the 64. (Where a name is
## both -- "white" -- it is the natural one: hair that is white, not paper white.)
static func is_hair(name: String) -> bool:
	return HAIR_COLORS.has(name) or has(name)


## A hair color by name; a name that is neither natural nor one of the 64 is the default.
static func hair_color(name: String = DEFAULT_HAIR) -> Color:
	if HAIR_COLORS.has(name):
		return HAIR_COLORS[name]
	return color(name) if has(name) else HAIR_COLORS[DEFAULT_HAIR]


static func is_eye(name: String) -> bool:
	return EYE_COLORS.has(name) or has(name)


## An eye color by name; a name that is neither natural nor one of the 64 is the default.
static func eye_color(name: String = DEFAULT_EYE) -> Color:
	if EYE_COLORS.has(name):
		return EYE_COLORS[name]
	return color(name) if has(name) else EYE_COLORS[DEFAULT_EYE]


## Whether a name is a skin a character can have: one of the six tones, or (the override, owner 2026-12) any color
## of the list by its name, for a character whose skin is no natural tone: green, blue, gray.
static func is_skin(tone: String) -> bool:
	return SKIN_TONE_MIDS.has(tone) or has(tone)


## Light, mid and dark for a skin: a tone's, or a color of the list shaded as the tones are. An unknown name is the
## default tone.
static func skin_tones(tone: String = DEFAULT_SKIN) -> Array[Color]:
	if tone == DEFAULT_SKIN or not is_skin(tone):
		return [SKIN_LIGHT, SKIN_MID, SKIN_DARK]
	var mid: Color = SKIN_TONE_MIDS[tone] if SKIN_TONE_MIDS.has(tone) else color(tone)
	return [_scaled(mid, SKIN_LIGHT, SKIN_MID), mid, _scaled(mid, SKIN_DARK, SKIN_MID)]


static func _scaled(mid: Color, shade: Color, reference: Color) -> Color:
	return Color(
		clampf(mid.r * shade.r / reference.r, 0.0, 1.0),
		clampf(mid.g * shade.g / reference.g, 0.0, 1.0),
		clampf(mid.b * shade.b / reference.b, 0.0, 1.0))


## The eyelid: the skin tone half a shade darker (halfway from mid to dark).
static func lid_color(tone: String = DEFAULT_SKIN) -> Color:
	var t := skin_tones(tone)
	return t[1].lerp(t[2], 0.5)


## A brow from a hair color: one shade darker (its garment "dark" tone).
static func brow_from_hair(hair: Color) -> Color:
	return garment_tones(hair)[2]


## Color REFERENCES: a role can use one of these instead of a color of the list, and it is resolved per character
## at assembly. Hair and facial hair use them, so hair is the character's hair color whatever its style, a beard
## always matches it, and stubble always suits the skin; an eye set's iris uses one, so it is the character's eye
## color.
const REF_HAIR := "@hair"
const REF_STUBBLE := "@stubble"
const REF_EYE := "@eye"
const COLOR_REFERENCES := {
	REF_HAIR: "follows the hair color",
	REF_STUBBLE: "stubble (from the skin and hair)",
	REF_EYE: "follows the eye color",
}


static func is_reference(color_name: String) -> bool:
	return color_name.begins_with("@")


## Light, mid and dark shaded the way skin is, for a color that sits on skin.
static func skin_like_tones(mid: Color) -> Array[Color]:
	return [_scaled(mid, SKIN_LIGHT, SKIN_MID), mid, _scaled(mid, SKIN_DARK, SKIN_MID)]


## Stubble: always darker than the skin (owner). Start from the skin half a
## shade darker, lean a third toward the hair, and if that came out lighter
## than the half-shade skin -- fair hair on deep skin -- darken it until not.
static func stubble_color(skin_tone: String, hair: Color) -> Color:
	var half := lid_color(skin_tone)
	var c := half.lerp(hair, 0.35)
	var guard := 0
	while c.get_luminance() > half.get_luminance() and guard < 60:
		c = Color(c.r * 0.95, c.g * 0.95, c.b * 0.95)
		guard += 1
	return c


## The light/mid/dark triple for a garment color.
static func garment_tones(base: Color) -> Array[Color]:
	var light := Color(
		base.r + (1.0 - base.r) * GARMENT_LIGHT_LIFT,
		base.g + (1.0 - base.g) * GARMENT_LIGHT_LIFT,
		base.b + (1.0 - base.b) * GARMENT_LIGHT_LIFT,
		base.a,
	)
	var dark := Color(
		base.r * GARMENT_DARK_SCALE,
		base.g * GARMENT_DARK_SCALE,
		base.b * GARMENT_DARK_SCALE,
		base.a,
	)
	return [light, base, dark]


## Pick a tone out of a triple.
static func apply_tone(tones: Array[Color], tone: int) -> Color:
	if tones.is_empty():
		return Color.MAGENTA
	return tones[clampi(tone, 0, tones.size() - 1)]


## Orientation multiplier for a face whose outward normal is an asset-space
## axis direction. Asset space: +z up, -y front, +y back, +/-x sides.
static func face_multiplier(normal: Vector3i) -> float:
	if normal.z > 0:
		return FACE_MUL_TOP
	if normal.z < 0:
		return FACE_MUL_BOTTOM
	if normal.y < 0:
		return FACE_MUL_FRONT
	if normal.y > 0:
		return FACE_MUL_BACK
	return FACE_MUL_SIDE


static func multiply_rgb(c: Color, m: float) -> Color:
	return Color(c.r * m, c.g * m, c.b * m, c.a)


# ---------------------------------------------------------------------------
# Color-blind-safe UI colors.
#
# The owner is red/green color blind. Nothing in the editor may encode meaning
# in red vs green alone -- every state carries a label or a shape as well. These
# are the Okabe-Ito eight, which stay distinguishable under all common forms of
# color blindness (SPEC section 8, Accessibility).
# ---------------------------------------------------------------------------

const UI_BLACK := Color8(0, 0, 0)
const UI_ORANGE := Color8(230, 159, 0)
const UI_SKY := Color8(86, 180, 233)
const UI_GREEN := Color8(0, 158, 115)
const UI_YELLOW := Color8(240, 228, 66)
const UI_BLUE := Color8(0, 114, 178)
const UI_VERMILLION := Color8(213, 94, 0)
const UI_PURPLE := Color8(204, 121, 167)


static func ui_colors() -> Array[Color]:
	return [UI_BLUE, UI_ORANGE, UI_SKY, UI_GREEN, UI_YELLOW, UI_VERMILLION, UI_PURPLE, UI_BLACK]


## A distinct UI color per index, for role swatches and region highlights.
static func ui_color(index: int) -> Color:
	var p := ui_colors()
	return p[posmod(index, p.size())]
