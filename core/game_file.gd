@tool
class_name GameFile
extends RefCounted

## The one game file (SPEC.md section 7.1).
##
## Everything a character wears lives here: every clothing item, every feature
## (face accessories), every held item, every eye set, the saved outfits and the
## saved characters (whose hair and facial hair are their own values). Bodies and heads are separate library files.
## The colors are not here: they are the game's one fixed list (GameColors), and
## an item's palettes name colors of it.
##
## Clothing and features are both GarmentItems -- features "work like clothes"
## -- but they are kept in their own sections, because they are used
## differently: clothes are worn in any number, a feature fills a slot.
##
## SPEC section 12 requires that save -> load -> save be identical. That holds
## because JsonIO sorts every key, colors are stored as "#rrggbb" rather than
## floats, free-form numbers are normalized, and nothing here depends on
## dictionary insertion order.
##
## File versions:
##   1  a color list ("palette"), items, outfits. Hair was a clothing category.
##   2  adds "features" (by slot) and "eye_sets"; items may carry several
##      special shapes alongside their regions. Version 1 files load, and hair
##      items move to the hair slot.
##   3  adds "characters" (saved characters).
##   4  adds "held_items" (weapons, shields, tools, potions: built from parts, held in a hand), and a saved character's
##      held items. Older files load with none.
##   5  a clothing item has a "layer" (GarmentItem.LAYERS). In an older file every one is plain clothes, which is
##      how they were worn then, so nothing made before looks different.
##   6  the colors are the game's fixed list (GameColors), so the file has no color list of its own; an item's sets of
##      colors are its "palettes" (before: "colourways"), and a worn entry names a "palette". American spelling in the
##      keys. An older file is brought up to this by GameFileUpgrade as it is read: every color it used becomes the
##      nearest of the list.
##   7  a saved character has a "hair_color" and an "eye_color" of its own (owner, 2026-12: "treat hair like skin"): a
##      natural one by name, or one of the game's colors. The hair and an eye set's iris follow them (the color
##      references "@hair", "@eye"). Nothing is converted, at the owner's word (no files to keep): an older file
##      opens with every character's hair brown and eyes brown.
##   8  the colored part of an eye is its "iris" in an eye set's cells and palettes (it was "pupil"; a black pupil is
##      drawn in the middle of it now, the same in every eye). An older file's "pupil" is read as the iris.
##   9  facial hair is a saved character's own values (owner, 2026-12): "mustache", "sideburns", "goatee", "cheeks",
##      each none, stubble, short, medium or long. There are no facial hair items: an older file's are left out as it
##      is read, and its characters are clean-shaven until set (nothing is converted, at the owner's word).
##  10  a held item may have a "hang" (where it hangs from when carried, and how it turns there), and a saved character
##      carries held items at three spots: "left_hip_id", "right_hip_id", "back_id", each with a palette. An older
##      file opens with nothing carried, and its items hang from their grips.
##  11  a saved character has glasses of its own (GlassesSettings): "glasses" (none, round, square),
##      "glasses_thickness", "glasses_lenses", "glasses_frame", "glasses_lens". An older file opens with none.
##  12  a saved character has a mask of its own (MaskSettings): "mask" (none, full_face), "mask_pattern" (plain,
##      hockey), "mask_color". An older file opens with none.
##  13  the Misc tab's things (owner, 2026-12): "gas_mask_palettes" ({name: {part: color}}, MaskSettings.GAS_ROLES)
##      and "mask_textures" ({name: painted texture}, MaskPaint); a saved character's "mask_pattern" is its
##      "mask_texture" (plain, hockey, or a texture's name), and it has a "mask_palette" for a gas mask. An older file
##      opens with the starter palettes and textures, and its characters' patterns are their textures.
##  14  hair is a saved character's own values (owner, 2026-12; HairSettings): "cut_top", "cut_sides", "cut_back",
##      "cut_nape" (a length for each area of the scalp), "hair_front", "hair_back", "hair_on_top", and "hair_tie" (the
##      color of a ponytail's tie). There are no hair items: an older file's are left out as it is read, and a
##      character that wore one has a stock style in its place (a ponytail or a bun if the item had that shape,
##      otherwise a short cut; bald if it covered nothing, stubble if colored as stubble), keeping the tie's color and
##      a hair color of the item's own. An outfit's entries for hair items are left out too.
##  15  a saved character's body is two values and a switch (owner, 2026-12; LowpolyLibrary): "body_type" (0 feminine
##      to 100 masculine, the androgynous body at 50), "body_build" (0 slim to 100 heavy, the average at 50) and
##      "body_short". It was one of the bodies by name ("body_id": "male_heavy"); an older file's character has
##      that body's values, so it is the same body.
##  16  a saved character has a scale (owner, 2026-12; LowpolyAssembler.scale_of): "scale", a step from -2 to 2, 4% a
##      step, the whole figure drawn that much bigger or smaller. An older file's character is at 0, as it was.
##  17  a saved character has an eye size (owner, 2026-12; LowpolyFace.size_of): "eye_size", a step from -1 to 1, 10%
##      a step, the eyes drawn that much bigger or smaller about their own middles. An older file's character is at
##      0, as it was.
##  18  a saved character has its ears (owner, 2026-12; LowpolyLibrary.ear_kinds): "ears", "usual", "small", "large"
##      or "pointed" (the last two since 2026-12, with no change to the file). An older file's character has the usual
##      ears.
##  19  a saved character can have long lashes (owner, 2026-12; LowpolyFace.LONG_LASH, FLICKS): "long_lashes", yes or
##      no. An older file's character has the usual lashes.
##  20  a saved character's mustache has a shape (owner, 2026-12; FacialHairSettings.MUSTACHE_SHAPES):
##      "mustache_shape", full, toothbrush, pencil or walrus. An older file's character has the full one, as it had.
##  21  a saved character's beard can hang below the chin (owner, 2026-12): "beard_hang", 0 for none or 1 to 5, and
##      "beard_tip", 0 blunt to 3 pointed (4, spreading, since 24). With hair on the cheeks it grows from the whole jaw, otherwise from the
##      chin. There is no long beard item: an older file's face accessories with a long beard are left out as it is
##      read, and a character that wore one has its length as the hang and its point as the tip (its width, its lean
##      and a color of its own are lost; it is the hair color now). A long beard on any other item is left off it.
##  22  hats made of parts (owner, 2026-12; LowpolyHat): a clothing item can be "made_of_parts" (yes), with the
##      "parts" a held item has and a "band", how high on the head it sits. An older file has none, and reads as it
##      did.
##  23  three more special shapes, for a suit (owner, 2026-12; LowpolyFront): "front" (an open front: "depth", "lapels",
##      "cutaway"), "collar" ("style") and "tie" ("kind"), and a skirt's length can be "to_seat" (a tailcoat's tails).
##      An older file has none, and reads as it did.
##  24  a beard's tip can be 4, spreading (owner, 2026-12; FacialHairSettings.SPREADING): from the cheeks it goes out
##      to a broad end, as Karl Marx's does. An older file has none, and reads as it did; an older build does not open a
##      file that has it, rather than draw it pointed.
##  25  a saved character can have age lines (owner, 2026-12; LowpolyAge): "age_lines", "none", "middle_aged",
##      "senior" or "elderly". An older file's character has none.
##  26  a saved character can be a child (owner, 2026-12; SPEC.md section 0, "Children"): "body_child", yes or no. Its
##      body type, build and short are kept under it. An older file's character is not a child.
##  27  archetypes (owner, 2026-12; Archetype, SPEC.md section 7.8): "archetypes", id -> a kind of person the game
##      makes many of, which rolls a character from a number. An older file has none.
##  28  a saved character can have muscle lines (owner, 2026-12; LowpolySkin): "muscle", "none" or "slight"; and an
##      archetype can roll them. An older file's character has none.
##  29  a saved character has genitals (owner, 2026-12; LowpolySkin.GENITALS_CHOICES): "genitals", "body" (the same as
##      its body type), "masculine", "feminine" or "none"; and an archetype rolls them. An older file's character
##      has "body".
##  30  a face mask texture is a finer picture (owner, 2026-12; MaskPaint): 128 by 120 pixels, kept as "runs" (a
##      row's runs of one color: a count and a letter). An older file's texture ("rows": 30 strings of 32 squares) is
##      read as the same drawing, each square 4 by 4 pixels.
##  31  a game file is one file for each game (owner, 2026-12: "This editor is enough to be the source of assets for
##      multiple games, so saving needs to be per game"): a ZIP with its own ending, .chargame, the lightest
##      compression, holding "game.json" (all of the above; format "chargame") and "animations/<id>.json" (the game's
##      animation clips, MotionClips). An older file was the JSON alone (format "voxel_wardrobe", ".vxwardrobe.json"):
##      it opens with the starter clips (STARTER_CLIPS), and is saved as a .chargame beside it.
##  32  "blocks" (owner, 2026-12: the game's blocks are made of parts, on a Blocks tab; BlockShape): {id: {"name",
##      "parts"}}, a shape each and no colors. An older file opens with the starter blocks (BlockShape.STARTERS).
##  33  "materials" (owner, 2026-12: shape and material apart, and the editor owns the materials; BlockMaterial):
##      {id: {"color" or "texture", "world_size", "uv_mode", "pass", "variation", "collides"}}. A texture's picture
##      is a PNG in the .chargame, "textures/<key>.png". An older file opens with the starter materials.
##  34  "objects" (owner, 2026-12: things in the world that are neither blocks nor held; ObjectShape): {id: an item's
##      fields as a held item's ("name", "roles", "palettes", "parts") and "size", in blocks: [across, deep, tall]}.
##      An older file opens with the starter objects.
##  35  An object's "pieces" (owner, 2026-12: moving pieces): [{"name", "on", "pivot", "motion", "axis", "low",
##      "high"}], and a part's "piece", the name of the piece it moves with. Nothing to change in an older file.
##  36  An object's "spots" (owner, 2026-12: where a person stands to use it or sits on it): [{"name", "kind" (stand
##      or seat), "on", "place", "facing"}]. Nothing to change in an older file.
##  37  An object's "clips" (owner, 2026-12: keyed clips; ObjectClips): [{"name", "length" (seconds), "loop", "keys":
##      {piece name: [[time, value], ...]}}]. Nothing to change in an older file.
##  38  "sweep_board" (owner, 2026-12: the sweep board's settings, tried on the Misc tab; SweepSign): {"pixels_per_block"
##      (16, 24 or 32), "carriage_speed" (columns a second), "color_a", "color_b" (color names), "sound"}. An older
##      file has SweepSign's defaults.
##  39  "sweep_icons" (owner, 2026-12: "a roster of possible icons, dozens, maybe a couple hundred"; SweepIcons): {id:
##      {"size" (pixels square), "bits" (base64, eight pixels a byte)}}, each made from a PNG. An older file has the
##      starters (SweepIcons.STARTERS).
##  40  "sign_board" (owner, 2026-12: the static sign; StaticSign): {"ground", "paint" (color names), "look" (stencil or
##      painted)}; and "sign_icons", the static sign's icons: {id: {look: key}}, a drawing a look, each a PNG in the
##      .chargame, "sign_drawings/<key>.png" (SignIcons). An older file has the defaults and the starters.
##  41  A static sign icon's third look, "crude" (crudely painted). Nothing to change in an older file.
##  42  "portraits" (owner, 2026-12: painted portraits hung as blocks; Portrait): {id: {"who": {"character": id} or
##      {"archetype": id, "number": n}, "pose": the portrait's values by name (Portrait.clean)}}. Each is shown by the
##      block material of the same id, its picture a texture (painted when it was kept). An older file has none.
##  43  A portrait's "pictures": its larger shapes' pictures (PortraitBoard), {"1x2": key, "2x2": key}, each a PNG in
##      the .chargame's textures/ as the materials' are. A portrait kept before has none until it is kept again:
##      a larger board shows its one block's picture, cut to fit.
##  44  A portrait's "eyes": for a board that is haunted (PortraitBoard.haunted, the eyes follow the player), the eyes
##      painted at each of Portrait.EYE_LOOKS, a shape each: {shape: {"key": a PNG in textures/, the patches side by
##      side; "rect": [x, y, w, h], where the patch lies in that shape's picture; "face": the face's turn in degrees}}.
##      A portrait kept before has none until it is kept again, and its eyes stay still.
##  45  A held item's "shoulder_end": "bottom" when its bottom end goes back over the shoulder (a broom, made standing
##      on its bristles); not there for its top. Nothing to change in an older file.
##  46  "table" (owner, 2026-12: tables that join; BlockTable): {"top", "frame", "legs"}, each a material's id: what
##      a new table in the game is made of. An older file has the usual ones.
##  47  Items that give light and that are placed (owner, 2026-12: "some new property about light emission"; LightSettings,
##      PlacedItem). A held item or an object may have a "light" ({"kind", "place", "color", "reach", "bright", "flicker",
##      "spread", "on"}) and "finishes" ({role: "glows" or "glass"}); a held item "placed" (["stand", "wall", "hang"]) and
##      "raised" (true: held up in front), and its part "when": the places it is there (["wall"]: a torch's bracket).
##      An older file opens with the three starter lights (StarterLights), but for one whose id it already has.
##  48  A held item may have "aims" (true: it can be aimed in one hand, a pistol; HeldItemShape.pointed). Nothing to change
##      in an older file.
##  49  A held item may have "points" ({"muzzle", "exhaust"}, each {"place", "way"}, an exhaust "both" too; ItemPoints):
##      where a shot leaves it, and its smoke. Nothing to change in an older file.
##  50  An object may have "outlets" ([{"kind" (muzzle or exhaust), "on", "place", "way"}]), "meets" (meters) and
##      "turns_at" (degrees a second; ItemPoints), and its spots "hands" ({"on", "R", "L", "thumbs"}; ObjectShape).
##      Nothing to change in an older file.
##  51  An outlet may be a "hose": where a hose goes on (AirHose). An object's clip may have "runs" (true: the
##      game keeps it going; Running). In an older file the starter door gets its skins that are not wood, and the starter
##      pump jack's clip "Pump" runs.
##  52  Nothing new to hold. In an older file the starter chair and windows get the door's skins that are not wood.
##  53  An object may be an "engine" ({"layout", "cylinders", "bore", "valves", "cooling", "fuel", "feed", "mount"}; EngineShape):
##      its parts, pieces, clip and exhausts are made from those, and are not in the file. Nothing to change in an older file.
##  54  An object may have "engines" in it ([{"engine": its id, "palette", "on", "place", "facing"}]; EngineShape.clean_place).
##      Nothing to change in an older file.
##  55  Those are mounts, each with a "size" and what the engine drives ("clip", "turns"), and "place" is where the end of the
##      engine's shaft is. In an older file it was the middle of its floor: moved to its shaft, the mount as big as the engine.
##  56  A mount has "needs_kw", the power it takes to move what is there (0: any). Nothing to change in an older file.
##  57  An object may be a "vehicle" (its values and its outline's "points"; VehicleShape), with the "engines" in it (one: {"engine",
##      "palette"}): the rest of it is made from those. Nothing to change in an older file.
##  58  A vehicle may have things "bolted" on ([{"object": its id, "palette", "on", "at", "facing"}]; BoltedThings.clean), and a "hitch".
##      Nothing to change in an older file.
##  59  a saved character has "hair_locks": none, chin, shoulder or chest, a lock beside each side of the face
##      (HairSettings). Nothing to change in an older file: its characters have none.
##  60  "hair_styles": the game's own hair styles, name -> {"values", "tags"}; under a stock style's name, its tags alone, where
##      they were changed (HairSettings). An archetype's hair choice may be "any:" and a kind. Nothing to change in an older file.
##  61  (nothing opened with it but tests) policies beside the archetypes.
##  62  archetypes made of policies (owner, 2026-12-31; CharacterPolicy, PersonRoll): "policies", id -> what it sets and its
##      target; "archetypes", id -> {"name", "links": [{"policy", "off"}]}, the top first; "facts", the kinds of thing the
##      game knows of a person (region, city, job). An older file's archetypes, groups under groups with rules, become
##      policies as it opens: the same ids and the same odds, but the person of a number is another person, once.
##  63  A material's "name", what the editor shows (owner, 2026-12-31: "Fix material renaming"): its id stays as it is when it
##      is renamed, as the game's maps point at it. An older file's materials are named as their ids.
##  64  Symbols on clothes (owner, 2026-12-31; ClothSymbols): an item may have "symbols", the places it has for one (back, pocket,
##      shoulder_L, shoulder_R), and something worn "symbols", {place: an icon of sign_icons}. Nothing to change in an older file.
##  65  A policy may set symbols ("symbol.back"...). Nothing to change in an older file.
##  66  What is sewn on clothes (owner, 2027-01; ClothDetails): an item may have a "closing" (zip, buttons) and "pockets" (chest,
##      hip, thigh), with the color roles "closing" and "pocket". Nothing to change in an older file.
##  67  Something worn may have "open", how it is worn (owner, 2027-01; ClothWear): closed, to_chest, to_belly, to_waist. A policy may
##      set it ("open"). Nothing to change in an older file.
##  68  A garment may have "versions" (owner, 2027-01; GarmentItem.versions), {name: {"closing", "pockets"}}, beside its own, "version";
##      something worn, and a policy ("versions"), may say which. Nothing to change in an older file.
##  69  Policies, archetypes and facts are in a file of their own, "people.json" (owner, 2027-01; SharedPeople), no longer in "game.json":
##      the game saves them too. An older file has them in "game.json", and they are read from there.
##  70  Something worn may be open "to_hem", unzipped, and so may an open front (owner, 2027-01; ClothWear, LowpolyFront).
##      In a policy each garment is open or closed on its own, "open.<its id>"; the one "open" for all of 67 is no longer read (no file had it).
##      Nothing to change in an older file.
##  71  A hat made of parts may be a "helmet" (owner, 2027-01; LowpolyHelmet), its shell's values. Nothing to change in an older file.
##  72  A helmet may have "versions", {name: {"helmet"}}, and who wears it its visor "visor_up" or "visor_down", in "open" (ClothWear).
##      Nothing to change in an older file.
##
## The game's name is its file's name ("Action Adventure.chargame" is Action Adventure): one way to name it.

## The format name of game.json in a .chargame (lowpoly/ checks it too).
const FORMAT := "chargame"
## Before version 31 the file was its JSON alone, under this format name, from when the characters were voxels.
const OLD_FORMAT := "voxel_wardrobe"
const VERSION := 75                 ## 75: spots to lie on; 74: body armor; 73: engines of 45 and 60 cm, and their size; the power an object needs; 72: a helmet's versions, and its visor up or down by who wears it; 71: helmets; 70: clothes worn unzipped; 69: people.json; 68: versions of a garment; 67: clothes worn open or closed; 66: zips, buttons and pockets on clothes; 65: symbols in policies; 64: symbols on clothes; 63: materials' names; 62: archetypes of policies; 60: hair styles of its own; 59: locks beside the face; 58: things bolted on vehicles; 57: vehicles; 56: what a mount needs in power; 55: engine mounts; 54: engines in objects; 53: engines; 52: the chair and windows' skins; 51: hose ends, clips that run by themselves; 50: objects' muzzles, hands at spots; 49: muzzle and exhaust points; 48: items aimed in one hand; 47: lights, placed items; 46: the table's materials; 45: which end goes over the shoulder; 44: haunted portraits' eyes; 43: portraits in three shapes; 42: portraits; 41: crudely painted sign icons; 40: static sign (39: sweep icons; 38: sweep board; 37: object clips; 36: spots; 35: moving pieces; ...)
const EXTENSION := "chargame"
## The file within a .chargame that holds the game file's JSON; and the folder that holds its clips.
const GAME_JSON := "game.json"
const CLIPS_IN := "animations/"
## The file with what the game saves too: policies, archetypes and facts (SharedPeople).
const PEOPLE_JSON := "people.json"
## The folder of a .chargame that holds the block materials' pictures (GameFile.textures).
const TEXTURES_IN := "textures/"
## The folder of a .chargame that holds the static sign's drawings (GameFile.sign_drawings).
const SIGN_DRAWINGS_IN := "sign_drawings/"
## The folder of a .chargame that is the game's, not the editor's: its maps (docs/SHARED_FILE.md). Never read into here;
## a save copies it, byte for byte, from the file as it is on disk at that moment.
const WORLD_IN := "world/"
const WORLD_INDEX := "world/world.json"
## What save_to answers when another editor has saved the file since.
const NEWER := "another editor has saved this file since it was opened here, and saving now would lose that work"
## What a save writes beside the file before it takes its place. The game has endings of its own.
const PART := ".editor.part"
const ASIDE := ".editor.old"
const PEOPLE_PART := ".people.part"  ## the same, of save_people
## What a save answers when the same policy, archetype or fact was changed here and in the file, each its own way: `clashes` has which.
const CLASH := "the same policy, archetype or fact was changed here and by the game, each its own way"
## How often a save begins again when the other program saved while it was being written.
const TRIES := 5
## The clips a new game starts with, and an older file opens with (they were the editor's own until version 31).
const STARTER_CLIPS := "res://assets/lowpoly/animations"
## ZIPPacker's lightest compression (owner, 2026-12: "Lightest compression"): a third of the size for milliseconds.
const COMPRESSION := 1

signal changed

## item id -> GarmentItem, clothing, features AND held items. One namespace, so an id is
## unique across them all and the assembler finds any the same way.
var items: Dictionary = {}

## eye set id -> EyeSet
var eye_sets: Dictionary = {}

## outfit name -> Array of {"item": id, "palette": name}
var outfits: Dictionary = {}

## The game's own hair styles, saved on the Character tab, and the tags of a stock one where they were changed:
## name -> {"values", "tags"} (HairSettings.clean_own). Not to be changed while a person is being rolled.
var hair_styles: Dictionary = {}

## character id -> CharacterDef: saved characters, made in the Preview tab and built by the game (GameCharacter)
var characters: Dictionary = {}

## archetype id -> {"name", "links": [{"policy": id, "off": true}]}, the top of the list first: kinds of person the game makes
## many of (PersonRoll). Policy id -> CharacterPolicy: one is kept once, and may be linked in several archetypes. And the
## kinds of fact the game may know of a person, in order (PersonRoll.clean_facts).
var archetypes: Dictionary = {}
var policies: Dictionary = {}
var facts: Array = []

## The gas mask's palettes, made on the Misc tab: name -> {part: color name} (MaskSettings.GAS_ROLES). A character
## with a gas mask names one.
var gas_palettes: Dictionary = {}

## The full-face mask's painted textures, made on the Misc tab: name -> {"colors", "rows"} (MaskPaint). A character
## with a full-face mask names one, or a built-in texture (MaskSettings.BUILT_IN_TEXTURES), whose names are not used.
var mask_textures: Dictionary = {}

## The game's animation clips: id -> the clip's file text (MotionClips.to_text). Not in the JSON: each is a file of its
## own in the .chargame. Not undone by Ctrl+Z (MotionClips.write and remove change it at once and mark it unsaved).
var clips: Dictionary = {}

## The block materials (BlockMaterial), made on the Blocks tab: id -> BlockMaterial. The game puts one on a block where
## it places it.
var materials: Dictionary = {}

## The sweep board's settings (SweepSign; owner, 2026-12), tried on the Misc tab: what of SweepSign.DEFAULTS is the
## game's choice (SWEEP_KEYS), the colors by name. Exported as sweep_board.json (export_sweep).
var sweep_board: Dictionary = clean_sweep({})
## The sweep board's icons, made on the Misc tab from PNGs: id -> {"size", "bits"} (SweepIcons.roster's form). Exported
## as sweep_icons.json, which the game loads (SweepIcons.load_roster).
var sweep_icons: Dictionary = {}

## The static sign's settings (StaticSign; owner, 2026-12), tried on the Misc tab: its ground and paint colors by name
## and its look. Exported as sign_board.json (export_sign).
var sign_board: Dictionary = clean_sign({})
## What a new table in the game is made of (BlockTable; owner, 2026-12): "top", "frame" and "legs", each a material's
## id. Chosen on the Misc tab, exported as table.json (export_table).
var table: Dictionary = clean_table({})
## The static sign's icons, made on the Misc tab from PNGs: id -> {look: key of its drawing in sign_drawings}, a
## drawing for each look it has (SignIcons.LOOKS). Exported, with the drawings, for SignIcons.load_roster.
var sign_icons: Dictionary = {}
## The static sign's drawings: key (BlockMaterial.key_of) -> the PNG's bytes. Not in the JSON: each is a file in the
## .chargame. Kept whole through Ctrl+Z, as the materials' pictures are; only those an icon names are saved.
var sign_drawings: Dictionary = {}

## The portraits (Portrait), made on the Character tab's Portrait page: id -> {"who": {...}, "pose": {...}}
## (Portrait.clean_who, Portrait.clean). Each hangs in the world as the block material of the same id (its picture,
## painted when it was kept, is a texture) on the picture panel (BlockShape.PICTURE_PANEL).
var portraits: Dictionary = {}

## The pictures of the materials that are textures: key (BlockMaterial.key_of) -> the PNG's bytes. Not in the JSON:
## each is a file in the .chargame. Kept whole through Ctrl+Z (a picture is only ever added under a new key, and the
## materials name theirs), and only those a material names are saved.
var textures: Dictionary = {}
## What could not be read when it was opened, and was left out ("items/door"): the editor says so.
var left_out: Array[String] = []

## Where it is saved to (a .chargame); and the file it was last read from or saved to, which for an older file opened
## and not yet saved is that file (the editor reopens it).
var path: String = ""
var on_disk: String = ""
## Whether the file had something of the game's (WORLD_IN) when it was last opened or saved: then it must not go missing.
var had_world := false
## What the editor's part of that file was then (_part_of): another, and a second editor has saved since.
var had_part := ""
## The policies, archetypes and facts as the file had them when last read or saved (SharedPeople.pieces); what a CLASH was about; and
## what the last save or take_in took from the file (SharedPeople.merge, "took").
var had_people: Dictionary = {}
var clashes: Array = []
var took: Dictionary = {}
## The ids of materials the game can have seen: in the file when it was opened or saved, or exported. They never change
## (rename_material). Not in the JSON.
var settled_materials: Dictionary = {}
## Called just before a save takes its place: the tests save as the other program there.
var before_swap := Callable()
var dirty: bool = false


## A game file with starter content, the game's standard open eye among it.
static func create_default() -> GameFile:
	var w := GameFile.new()
	w._add_starter_clothes()
	w._add_starter_features()
	var standard := EyeSet.standard()
	w.eye_sets[standard.id] = standard
	w._add_starter_characters()
	w._add_starter_masks()
	w.policies = CharacterPolicy.all_from_json(CharacterPolicy.STARTERS)
	w.archetypes = PersonRoll.clean_archetypes(CharacterPolicy.STARTER_ARCHETYPES)
	w.facts = PersonRoll.clean_facts(PersonRoll.STARTER_FACTS)
	w.clips = starter_clips()
	w._add_starter_blocks()
	w._add_starter_materials()
	w._add_starter_objects()
	w._add_starter_lights()
	w.sweep_icons = SweepIcons.starters()
	w._add_starter_sign_icons()
	w.dirty = false
	return w


## The static sign's starters (SignIcons.starters), each drawn stenciled and hand painted.
func _add_starter_sign_icons() -> void:
	sign_icons = {}
	var st := SignIcons.starters()
	for id in st:
		for look in st[id]:
			set_sign_drawing(String(id), String(look), st[id][look])


## The starter objects (ObjectShape.STARTERS). (An id an older file's item already has keeps that item.)
func _add_starter_objects() -> void:
	for it: GarmentItem in ObjectShape.starters() + ([StarterWorks.engine()] as Array[GarmentItem]):
		if not items.has(it.id):
			items[it.id] = it


## The three lights (StarterLights). (An id an older file's item already has keeps that item.)
func _add_starter_lights() -> void:
	for it in StarterLights.items():
		if not items.has(it.id):
			items[it.id] = it


func _add_starter_materials() -> void:
	for m in BlockMaterial.starters(self):
		materials[m.id] = m


func material_ids() -> Array[String]:
	var out: Array[String] = []
	for id in materials.keys():
		out.append(String(id))
	out.sort()
	return out


func material(material_id: String) -> BlockMaterial:
	return materials.get(material_id) as BlockMaterial


## The materials' ids, by the names they are shown with.
func material_ids_by_name() -> Array[String]:
	var out := material_ids()
	out.sort_custom(func(a: String, b: String) -> bool: return material(a).name.naturalnocasecmp_to(material(b).name) < 0)
	return out


## The id of the material of this name, as a PNG's file name has it too ("Blue Tile" and "blue-tile" are one name); "" if none.
func material_named(text: String) -> String:
	var clean := BlockMaterial.clean_id(text)
	for id in materials:
		if BlockMaterial.clean_id(material(id).name) == clean:
			return String(id)
	return ""


## A free material id from a name ("stone", "stone-2", ...), which is no other material's name either.
func unique_material_id(base: String) -> String:
	var clean := BlockMaterial.clean_id(base)
	if clean.is_empty():
		clean = "material"
	var out := clean
	var n := 2
	while materials.has(out) or not material_named(out).is_empty():
		out = "%s-%d" % [clean, n]
		n += 1
	return out


## The materials there are now keep their ids from here on: the game can have them.
func settle_materials() -> void:
	for id in materials:
		settled_materials[id] = true


## Give a material another name. Its id stays, unless the game cannot have seen it yet (settled_materials): then it
## follows the name, so that a new one is not "material" to the game forever. Returns "" or what is wrong with the name.
func rename_material(id: String, text: String) -> String:
	var m := material(id)
	var name := text.strip_edges()
	if m == null:
		return "there is no such material"
	if BlockMaterial.clean_id(name).is_empty():
		return "a name needs a letter (a to z) or a digit"
	var other := material_named(name)
	if not other.is_empty() and other != id:
		return "there is a material named %s already" % material(other).name
	m.name = name
	if not settled_materials.has(id) and BlockMaterial.clean_id(name) != id:
		materials.erase(id)
		m.name = ""                                          # (so that its own name is not in the way)
		m.id = unique_material_id(name)
		m.name = name
		materials[m.id] = m
		for piece in table:                                  # a table made of it follows
			if table[piece] == id:
				table[piece] = m.id
	mark_dirty()
	return ""


# ---------------------------------------------------------------------------------------------- portraits ---

func portrait_ids() -> Array[String]:
	var out: Array[String] = []
	for id in portraits.keys():
		out.append(String(id))
	out.sort()
	return out


## Keep a portrait: who and its values, and its picture (a PNG, Portrait.SIZE square) as the block material of the
## same id, laid on by the block a meter a repeat (so one picture covers a picture panel's front), solid, with no
## jitter; its larger shapes' pictures (`larger`: shape -> PNG, for a PortraitBoard joined of several); and its eyes
## for a haunted board (`eyes`: shape -> {"png": the patches (Portrait.paint_haunted's "eyes"), "rect": Rect2i,
## "face": degrees}). `id` ""
## makes a new one from the name (a material's id: unique_material_id); a portrait kept again keeps its id and its
## material's other settings. The picture panel is added to the blocks if the game file has none. Returns the
## portrait's id.
func keep_portrait(id: String, name: String, who: Dictionary, values: Dictionary, png: PackedByteArray,
		larger: Dictionary = {}, eyes: Dictionary = {}) -> String:
	if id.is_empty() or not portraits.has(id):
		id = unique_material_id(name if not name.strip_edges().is_empty() else "portrait")
	var key := BlockMaterial.key_of(png)
	textures[key] = png
	var m := material(id)
	if m == null:
		m = BlockMaterial.make(id, "")
		m.by_block = true
		m.world_size = 1
		m.variation = 0.0
		materials[id] = m
	m.color = ""
	m.texture = key
	var pictures := {}
	for shape in Portrait.SHAPES:
		if shape != "1x1" and larger.get(shape) is PackedByteArray and not (larger[shape] as PackedByteArray).is_empty():
			var k := BlockMaterial.key_of(larger[shape])
			textures[k] = larger[shape]
			pictures[shape] = k
	var kept_eyes := {}
	for shape in Portrait.SHAPES:
		var e: Variant = eyes.get(shape)
		if e is Dictionary and e.get("png") is PackedByteArray and not (e["png"] as PackedByteArray).is_empty() \
				and e.get("rect") is Rect2i:
			var k := BlockMaterial.key_of(e["png"])
			textures[k] = e["png"]
			var r: Rect2i = e["rect"]
			kept_eyes[shape] = {"key": k, "rect": [r.position.x, r.position.y, r.size.x, r.size.y],
				"face": float(e.get("face", 0.0))}
	portraits[id] = {"who": Portrait.clean_who(who), "pose": Portrait.clean(values), "pictures": pictures,
		"eyes": _clean_eyes(kept_eyes)}
	if item(BlockShape.PICTURE_PANEL) == null:
		add_item(BlockShape.starter(BlockShape.PICTURE_PANEL))
	mark_dirty()
	return id


## Every portrait's pictures, as PortraitBoard.use takes them: id -> {shape: PNG}, the one block's from its material.
func portrait_roster() -> Dictionary:
	var out := {}
	for id in portraits:
		var entry := {}
		var m := material(String(id))
		if m != null and textures.has(m.texture):
			entry["1x1"] = textures[m.texture]
		var pictures: Dictionary = (portraits[id] as Dictionary).get("pictures", {})
		for shape in pictures:
			if textures.has(String(pictures[shape])):
				entry[String(shape)] = textures[pictures[shape]]
		if not entry.is_empty():
			out[String(id)] = entry
	return out


## Every portrait's eyes for a haunted board, as PortraitBoard.use takes them: id -> {shape: {"strip": PNG, "rect":
## Rect2i, "face": degrees}}; a portrait kept before version 44 has none.
func portrait_eyes() -> Dictionary:
	var out := {}
	for id in portraits:
		var entry := {}
		var eyes: Dictionary = (portraits[id] as Dictionary).get("eyes", {})
		for shape in eyes:
			var e: Dictionary = eyes[shape]
			if textures.has(String(e["key"])):
				var r: Array = e["rect"]
				entry[String(shape)] = {"strip": textures[e["key"]], "rect": Rect2i(r[0], r[1], r[2], r[3]),
					"face": float(e["face"])}
		if not entry.is_empty():
			out[String(id)] = entry
	return out


## Take a portrait away, and its material with it.
func remove_portrait(id: String) -> void:
	portraits.erase(id)
	materials.erase(id)
	mark_dirty()


## The starter blocks (BlockShape.STARTERS), made of parts. (An id an older file's item
## already has keeps that item: blocks and items share their ids.)
func _add_starter_blocks() -> void:
	for block in BlockShape.starters():
		if not items.has(block.id):
			items[block.id] = block


## The starter clips: id -> file text.
static func starter_clips() -> Dictionary:
	var out := {}
	var d := DirAccess.open(STARTER_CLIPS)
	if d == null:
		return out
	for file in d.get_files():
		if file.ends_with(".json"):
			out[file.get_basename()] = FileAccess.get_file_as_string(STARTER_CLIPS.path_join(file))
	return out


## The Misc tab's starters: four gas mask palettes, two painted textures.
func _add_starter_masks() -> void:
	for name in MaskSettings.STARTER_GAS_PALETTES:
		gas_palettes[name] = MaskSettings.clean_palette(MaskSettings.STARTER_GAS_PALETTES[name])
	mask_textures = MaskPaint.starters()


func _add_starter_clothes() -> void:
	var tunic := GarmentItem.create("tunic", "Tunic", "top")
	tunic.roles = ["cloth", "trim"]
	tunic.palettes = {
		"default": {"cloth": "teal 2", "trim": "cool gray 4"},
		"rust": {"cloth": "brown 2", "trim": "brown 5"},
	}
	# Left side only: mirror is on, so the right side follows.
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B"]:
		tunic.set_region(key, "cloth", 1)
	tunic.set_region("collar.L.F", "trim", 1)
	tunic.set_region("collar.L.B", "trim", 1)
	tunic.set_region("shoulder.L", "cloth", 1)
	tunic.set_region("upper_arm.L", "cloth", 1)
	tunic.set_region("waist.L.F", "trim", 1)
	tunic.set_region("waist.L.B", "trim", 1)
	add_item(tunic)

	# Skin-tight (bulk 0) is the norm for trousers (owner): slender legs, the
	# classic sprite look, and a top's hem then reads as worn over them. Bulk
	# is for legwear meant to look thick; rule 8 keeps the legs apart either way.
	# The waist is theirs too (a waistband), so under a top that stops short
	# (the shirt) no skin shows; a top that covers the waist stands over it.
	# Knee and ankle are a trim role in the cloth's own color: in a dark one
	# they read as garters (owner's review); a palette can still set them apart.
	var trousers := GarmentItem.create("trousers", "Trousers", "bottom")
	trousers.roles = ["cloth", "trim"]
	trousers.palettes = {
		"default": {"cloth": "warm gray 3", "trim": "warm gray 3"},
		"denim": {"cloth": "blue 3", "trim": "blue 3"},
		"charcoal": {"cloth": "sage 1", "trim": "sage 1"},
		"black": {"cloth": "warm gray 1", "trim": "warm gray 1"},
	}
	for key in ["waist.L.F", "waist.L.B", "hips.L.F", "hips.L.B", "upper_thigh.L", "lower_thigh.L", "shin.L"]:
		trousers.set_region(key, "cloth", 0)
	trousers.set_region("knee.L", "trim", 0)
	trousers.set_region("ankle.L", "trim", 0)
	add_item(trousers)

	var boots := GarmentItem.create("boots", "Boots", "feet")
	boots.edge_style = GarmentItem.EdgeStyle.HARD
	boots.roles = ["leather"]
	boots.palettes = {"default": {"leather": "blue 1"}}
	boots.set_region("foot.L", "leather", 1)
	boots.set_region("ankle.L", "leather", 1)
	add_item(boots)

	# A plain shirt, skin-tight like the trousers: what a bib or straps go over.
	var shirt := GarmentItem.create("shirt", "Shirt", "top")
	shirt.roles = ["cloth"]
	shirt.palettes = {"default": {"cloth": "cool gray 4"}, "rust": {"cloth": "brown 2"}}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F", "lower_chest.L.B",
			"belly.L.F", "belly.L.B", "collar.L.F", "collar.L.B", "shoulder.L", "upper_arm.L"]:
		shirt.set_region(key, "cloth", 0)
	add_item(shirt)

	# Overalls are not a garment but an outfit of three pieces in one color
	# (owner's idea): trousers, this bib, and the suspenders. Each is useful on
	# its own. The bib is zones only -- waist, belly and the front of the lower
	# chest -- and draws above tops so it shows over a shirt. Skin-tight, so
	# under a thick top it is hidden: raise its bulk to wear it over one.
	var bib := GarmentItem.create("bib", "Bib", "other")
	bib.roles = ["cloth"]
	bib.palettes = {"default": {"cloth": "blue 3"}, "bone": {"cloth": "cool gray 4"}}
	for key in ["waist.L.F", "waist.L.B", "belly.L.F", "belly.L.B", "lower_chest.L.F"]:
		bib.set_region(key, "cloth", 0)
	add_item(bib)

	# Suspenders: a pair of shoulder straps, placed on each chest by the strap
	# generator. An accessory, so they draw over tops and under a thick coat.
	var suspenders := GarmentItem.create("suspenders", "Suspenders", "accessory")
	suspenders.roles = ["strap"]
	suspenders.palettes = {"default": {"strap": "brown 2"}, "denim": {"strap": "blue 3"}}
	suspenders.add_special("straps")
	add_item(suspenders)

	# A dress is not a garment but an outfit (owner): a top and a skirt in one
	# color, which assemble into exactly the figure a one-piece dress would.
	# Skirts are always their own items, so each also goes with any other top.
	#
	# The bodice is the top half: it ends at the waist with a trim line.
	var bodice := GarmentItem.create("bodice", "Bodice", "top")
	bodice.roles = ["cloth", "trim"]
	bodice.palettes = {
		"default": {"cloth": "purple 2", "trim": "cool gray 4"},
		"moss": {"cloth": "olive 2", "trim": "cool gray 4"},
	}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "shoulder.L"]:
		bodice.set_region(key, "cloth", 1)
	for key in ["collar.L.F", "collar.L.B", "waist.L.F", "waist.L.B"]:
		bodice.set_region(key, "trim", 1)
	add_item(bodice)

	# A skirt item is the hips in cloth plus the skirt shape. Its waistband is
	# on, so under a top that stops short (the shirt) no skin shows at the waist
	# (the trousers' waist does the same).
	var skirt := _skirt_item("skirt", "Skirt", {"length": "to_shin"})
	skirt.palettes = {
		"default": {"cloth": "purple 2", "hem": "brown 5"},
		"moss": {"cloth": "olive 2", "hem": "blue 1"},
		"ink": {"cloth": "blue 1", "hem": "brown 2"},
	}

	# The asymmetric skirt: hem slanted up to the character's left, and the
	# front wrapped open on that side so the leg shows. The lower half of a
	# toga, or of a dress cut that way.
	var wrap := _skirt_item("wrap_skirt", "Wrap skirt",
		{"length": "to_ankle", "slant": 4, "opening": "wrap", "side": "left"})
	wrap.palettes = {
		"default": {"cloth": "cool gray 4", "hem": "brown 5"},
		"plum": {"cloth": "purple 2", "hem": "brown 5"},
	}

	# One shoulder covered, the other bare: mirror is off and each side has
	# its own regions. With the wrap skirt in the same color it is a toga.
	var drape := GarmentItem.create("one_shoulder_top", "One-shoulder top", "top")
	drape.mirror = false
	drape.roles = ["cloth"]
	drape.palettes = {"default": {"cloth": "cool gray 4"}, "plum": {"cloth": "purple 2"}}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "shoulder.L",
			"lower_chest.L.F", "lower_chest.L.B", "belly.L.F", "belly.L.B",
			"waist.L.F", "waist.L.B",
			"lower_chest.R.F", "lower_chest.R.B", "belly.R.F", "belly.R.B",
			"waist.R.F", "waist.R.B"]:
		drape.set_region(key, "cloth", 1)
	add_item(drape)

	# A robe, again as two pieces: a long-sleeved top with a sash at the
	# waist, and a long skirt open down the front over whatever is worn below.
	var robe_top := GarmentItem.create("robe_top", "Robe top", "top")
	robe_top.roles = ["cloth", "trim"]
	robe_top.palettes = {
		"default": {"cloth": "blue 1", "trim": "brown 2"},
		"moss": {"cloth": "olive 2", "trim": "brown 5"},
	}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "shoulder.L",
			"upper_arm.L", "elbow.L", "forearm.L"]:
		robe_top.set_region(key, "cloth", 1)
	for key in ["collar.L.F", "collar.L.B", "waist.L.F", "waist.L.B"]:
		robe_top.set_region(key, "trim", 1)
	add_item(robe_top)

	var robe_skirt := _skirt_item("robe_skirt", "Robe skirt",
		{"length": "to_ankle", "opening": "front"})
	robe_skirt.palettes = {
		"default": {"cloth": "blue 1", "hem": "brown 2"},
		"moss": {"cloth": "olive 2", "hem": "brown 5"},
	}

	# A cloak: a hood and a cape, both anchored, plus a collar of regions.
	var cloak := GarmentItem.create("cloak", "Hooded cloak", "back")              # outerwear, as anything worn on the back
	cloak.roles = ["cloth", "lining", "hem"]
	cloak.palettes = {"default": {"cloth": "blue 1", "lining": "brown 2", "hem": "warm gray 3"}}
	cloak.set_region("collar.L.F", "cloth", 1)
	cloak.set_region("collar.L.B", "cloth", 1)
	cloak.add_special("cape")
	var hood_at := cloak.add_special("hood")
	cloak.set_special_param(hood_at, "raised", false)
	add_item(cloak)

	# A suit (owner, 2026-12): a shirt with a collar, a tie, and a jacket with an open front, its lapels rolled back and
	# its fronts parted below the button; a waistcoat and a tailcoat for evening wear. Each is its own item, as a dress
	# is, so a jacket goes over any shirt. The tie is an accessory worn under the waistcoat and the jacket (in the
	# clothes layer, not over everything as an accessory usually is).
	var dress_shirt := GarmentItem.create("dress_shirt", "Dress shirt", "top")
	dress_shirt.roles = ["cloth"]
	dress_shirt.palettes = {"white": {"cloth": "white"}, "blue": {"cloth": "blue 5"}}
	for key in ["collar.L.F", "collar.L.B", "upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "waist.L.F", "waist.L.B",
			"shoulder.L", "upper_arm.L", "elbow.L", "forearm.L", "wrist.L"]:
		dress_shirt.set_region(key, "cloth", 0)
	dress_shirt.add_special("collar")
	add_item(dress_shirt)

	for tie in [["necktie", "Necktie", "necktie"], ["bow_tie", "Bow tie", "bow"]]:
		var t := GarmentItem.create(String(tie[0]), String(tie[1]), "accessory")
		t.layer = GarmentItem.DEFAULT_LAYER
		t.roles = ["tie"]
		t.palettes = {"red": {"tie": "red 2"}, "black": {"tie": "warm gray 1"}, "blue": {"tie": "blue 3"},
			"white": {"tie": "white"}}
		var at := t.add_special("tie")
		t.set_special_param(at, "kind", String(tie[2]))
		add_item(t)

	var waistcoat := GarmentItem.create("waistcoat", "Waistcoat", "top")
	waistcoat.roles = ["cloth"]
	waistcoat.palettes = {"charcoal": {"cloth": "sage 1"}, "white": {"cloth": "white"}, "black": {"cloth": "warm gray 1"}}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F", "lower_chest.L.B",
			"belly.L.F", "belly.L.B", "waist.L.F", "waist.L.B"]:
		waistcoat.set_region(key, "cloth", 1)
	var vest_front := waistcoat.add_special("front")
	waistcoat.set_special_param(vest_front, "depth", "to_chest")
	waistcoat.set_special_param(vest_front, "lapels", 0)
	waistcoat.set_special_param(vest_front, "cutaway", 0)
	add_item(waistcoat)

	var jacket := GarmentItem.create("suit_jacket", "Suit jacket", "top")
	jacket.layer = "outer"
	jacket.roles = ["cloth"]
	jacket.palettes = {"charcoal": {"cloth": "sage 1"}, "navy": {"cloth": "blue 1"}, "tan": {"cloth": "warm gray 5"}}
	for key in ["collar.L.F", "collar.L.B", "upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "waist.L.F", "waist.L.B", "hips.L.F", "hips.L.B",
			"shoulder.L", "upper_arm.L", "elbow.L", "forearm.L", "wrist.L"]:
		jacket.set_region(key, "cloth", 1)
	jacket.add_special("front")
	add_item(jacket)

	# Tails: the jacket stops at the waist, its front cut away wide, and a skirt to the seat parts as far behind it.
	var tailcoat := GarmentItem.create("tailcoat", "Tailcoat", "top")
	tailcoat.layer = "outer"
	tailcoat.roles = ["cloth"]
	tailcoat.palettes = {"black": {"cloth": "warm gray 1"}, "navy": {"cloth": "blue 1"}}
	for key in ["collar.L.F", "collar.L.B", "upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "waist.L.F", "waist.L.B",
			"shoulder.L", "upper_arm.L", "elbow.L", "forearm.L", "wrist.L"]:
		tailcoat.set_region(key, "cloth", 1)
	var tails_front := tailcoat.add_special("front")
	tailcoat.set_special_param(tails_front, "lapels", 3)
	tailcoat.set_special_param(tails_front, "cutaway", 3)
	tailcoat.palettes["black"]["lapel"] = "warm gray 2"
	var tails := tailcoat.add_special("skirt")
	var tail_settings := {"length": "to_seat", "flare": 0, "panels": "four", "opening": "front", "waistband": false,
		"hem_trim": false}
	for key in tail_settings.keys():
		tailcoat.set_special_param(tails, String(key), tail_settings[key])
	for palette in tailcoat.palettes.values():
		(palette as Dictionary)["hem"] = (palette as Dictionary)["cloth"]      # no trim: the hem in the cloth's color
	add_item(tailcoat)

	outfits["everyday"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "tunic", "palette": "default"},
	]
	outfits["traveling"] = [
		{"item": "boots", "palette": "default"},
		{"item": "cloak", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "tunic", "palette": "rust"},
	]
	outfits["dress"] = [
		{"item": "boots", "palette": "default"},
		{"item": "bodice", "palette": "default"},
		{"item": "skirt", "palette": "default"},
	]
	outfits["toga"] = [
		{"item": "one_shoulder_top", "palette": "default"},
		{"item": "wrap_skirt", "palette": "default"},
	]
	outfits["robe"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "robe_top", "palette": "default"},
		{"item": "robe_skirt", "palette": "default"},
	]
	outfits["shirt and suspenders"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "shirt", "palette": "default"},
		{"item": "suspenders", "palette": "default"},
	]
	outfits["suit"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "charcoal"},
		{"item": "dress_shirt", "palette": "white"},
		{"item": "necktie", "palette": "red"},
		{"item": "suit_jacket", "palette": "charcoal"},
	]
	outfits["white tie"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "black"},
		{"item": "dress_shirt", "palette": "white"},
		{"item": "bow_tie", "palette": "white"},
		{"item": "waistcoat", "palette": "white"},
		{"item": "tailcoat", "palette": "black"},
	]
	outfits["overalls"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "denim"},
		{"item": "shirt", "palette": "default"},
		{"item": "bib", "palette": "default"},
		{"item": "suspenders", "palette": "denim"},
	]


## A skirt-only item: the hips in cloth, and the skirt shape with these
## settings (anything left out keeps the generator's default).
func _skirt_item(id: String, label: String, settings: Dictionary) -> GarmentItem:
	var item := GarmentItem.create(id, label, "bottom")
	item.roles = ["cloth", "hem"]
	item.set_region("hips.L.F", "cloth", 1)
	item.set_region("hips.L.B", "cloth", 1)
	var at := item.add_special("skirt")
	for key in settings.keys():
		item.set_special_param(at, String(key), settings[key])
	add_item(item)
	return item


func _add_starter_features() -> void:
	# None: hair and facial hair, a beard that hangs among them, are no items (a character has a few values for each,
	# HairSettings and FacialHairSettings). The face accessory slot is kept for what may come; the long beard was in it
	# until 2026-12.
	pass


# -------------------------------------------------------------------- items --

func add_item(item: GarmentItem) -> void:
	items[item.id] = item
	mark_dirty()


func remove_item(item_id: String) -> void:
	items.erase(item_id)
	_empty_places()
	for outfit in outfits.keys():
		var worn: Array = outfits[outfit]
		for i in range(worn.size() - 1, -1, -1):
			if String((worn[i] as Dictionary)["item"]) == item_id:
				worn.remove_at(i)
	for character_id in characters.keys():
		(characters[character_id] as CharacterDef).drop_item(item_id)
	for policy in policies.values():
		(policy as CharacterPolicy).drop_item(item_id)
	mark_dirty()


## The objects and vehicles an engine is in, and the vehicles an object is bolted on, by name.
func objects_with(id_in_it: String) -> Array[String]:
	var out: Array[String] = []
	for id in item_ids_made_on(GarmentItem.OBJECT) + item_ids_made_on(GarmentItem.VEHICLE):
		if item(id).links().any(func(link: Array) -> bool: return String(link[0][link[1]]) == id_in_it):
			out.append(id)
	return out


## Where an object had an engine that is not here: an empty place.
func _empty_places() -> void:
	for it: GarmentItem in items.values():
		for place: Dictionary in it.engines:
			var engine := item(String(place["engine"]))
			if engine == null or not engine.is_engine():
				place["engine"] = ""
				place["palette"] = ""
		for place: Dictionary in it.bolted:
			if item(String(place["object"])) == null or item(String(place["object"])).made_on() != GarmentItem.OBJECT:
				place["object"] = ""
				place["palette"] = ""


func item(item_id: String) -> GarmentItem:
	return items.get(item_id, null) as GarmentItem


## Ids of the items in one section -- clothing ("") or a feature slot -- by layer (clothing), draw
## order, then name, so lists are stable and read the same way every time.
func item_ids_by_draw_order(p_slot: String = GarmentItem.CLOTHES) -> Array[String]:
	var ids: Array[String] = []
	for k in items.keys():
		if (items[k] as GarmentItem).slot == p_slot:
			ids.append(String(k))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ia: GarmentItem = items[a]
		var ib: GarmentItem = items[b]
		if ia.stack_order() != ib.stack_order():           # layer, then the kind's own order
			return ia.stack_order() < ib.stack_order()
		return ia.name.naturalnocasecmp_to(ib.name) < 0)
	return ids


## Ids of the items one tab of the editor makes (GarmentItem.made_on: HELD for the Items tab, held items and hats
## made of parts; CLOTHES for the Clothes tab, clothing of regions), in the same order.
func item_ids_made_on(p_maker: String) -> Array[String]:
	var pool: Array[String] = item_ids_by_draw_order(GarmentItem.OBJECT if p_maker in [GarmentItem.ENGINE, GarmentItem.VEHICLE] else p_maker)
	if p_maker in [GarmentItem.HELD, GarmentItem.CLOTHES]:
		pool = item_ids_by_draw_order(GarmentItem.HELD)
		pool.append_array(item_ids_by_draw_order(GarmentItem.CLOTHES))
	var ids: Array[String] = []
	for k in pool:
		if (items[k] as GarmentItem).made_on() == p_maker:
			ids.append(k)
	return ids


## Every item worn as clothing (hats made of parts too): what a character can wear.
func clothing_ids() -> Array[String]:
	return item_ids_by_draw_order(GarmentItem.CLOTHES)


func feature_ids(p_slot: String) -> Array[String]:
	return item_ids_by_draw_order(p_slot)


## The held items, by name.
func held_ids() -> Array[String]:
	return item_ids_by_draw_order(GarmentItem.HELD)


## The garment of a worn entry, in the version it is worn in (GarmentItem.in_version), a helmet's visor as its wearer has it: to be
## read, never changed.
func worn_item(entry: Dictionary) -> GarmentItem:
	var it := item(String(entry.get("item", "")))
	return ClothWear.with_visor(it.in_version(String(entry.get("version", ""))), entry.get("open")) if it != null else null


func unique_item_id(base: String) -> String:
	return _unique(base, items, "item")


func _unique(base: String, taken: Dictionary, fallback: String) -> String:
	var stem := base.replace("'", "").replace("\u2019", "").to_snake_case()     # "Workman's coveralls": workmans_coveralls
	if not safe_id(stem):                            # "Jacket / coat": an id is a file's name too (safe_id), or opening drops it
		stem = BlockMaterial.clean_id(stem).replace("-", "_")
	if stem.is_empty():
		stem = fallback
	if not taken.has(stem):
		return stem
	var n := 2
	while taken.has("%s_%d" % [stem, n]):
		n += 1
	return "%s_%d" % [stem, n]


# ----------------------------------------------------------------- eye sets --

func add_eye_set(eyes: EyeSet) -> void:
	eye_sets[eyes.id] = eyes
	mark_dirty()


func remove_eye_set(eye_set_id: String) -> void:
	eye_sets.erase(eye_set_id)
	mark_dirty()


func eye_set(eye_set_id: String) -> EyeSet:
	return eye_sets.get(eye_set_id, null) as EyeSet


func eye_set_ids() -> Array[String]:
	var out: Array[String] = []
	for k in eye_sets.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool:
		return (eye_sets[a] as EyeSet).name.naturalnocasecmp_to(
			(eye_sets[b] as EyeSet).name) < 0)
	return out


func first_eye_set_id() -> String:
	var ids := eye_set_ids()
	return ids[0] if not ids.is_empty() else ""


func unique_eye_set_id(base: String) -> String:
	return _unique(base, eye_sets, "eyes")


# ------------------------------------------------------------------- colors --

## The light/mid/dark triple an item role resolves to in a palette.
func tones_for(item_id: String, palette: String, role: String) -> Array[Color]:
	var it := item(item_id)
	if it == null:
		return GameColors.garment_tones(Color.MAGENTA)
	return GameColors.garment_tones(GameColors.color(it.color_name_for(palette, role)))


## An eye role's flat color in an eye set's palette, for a character with this eye color (a role that follows the
## eye color takes it). Eyes are not toned: shading so small a feature would only muddy it.
func eye_role_color(eye_set_id: String, palette: String, role: String, eye_color: String = GameColors.DEFAULT_EYE) -> Color:
	var eyes := eye_set(eye_set_id)
	if eyes == null:
		return Color.MAGENTA
	var used := palette if eyes.palettes.has(palette) else eyes.first_palette()
	var named := eyes.color_name_for(used, role)
	return GameColors.eye_color(eye_color) if named == GameColors.REF_EYE else GameColors.color(named)


## Rename one of an item's palettes, and with it every mention of it: in the saved outfits, on the saved characters
## and in the archetypes' kit, so that whatever wore it still does. False (and nothing changed) if it cannot be: no such item or
## palette, or the new name is empty or taken.
func rename_palette(item_id: String, old_name: String, new_name: String) -> bool:
	var it := item(item_id)
	if it == null or new_name.is_empty() or not it.palettes.has(old_name) or it.palettes.has(new_name):
		return false
	var was_first := it.first_palette() == old_name     # what a wearer that names no palette is drawn in
	it.palettes[new_name] = it.palettes[old_name]
	it.palettes.erase(old_name)
	for name in outfits.keys():
		for entry in (outfits[name] as Array):
			var e: Dictionary = entry
			if String(e.get("item", "")) == item_id and String(e.get("palette", "")) == old_name:
				e["palette"] = new_name
	for character_id in characters.keys():
		(characters[character_id] as CharacterDef).rename_palette(item_id, old_name, new_name, was_first)
	for policy in policies.values():
		(policy as CharacterPolicy).rename_palette(item_id, old_name, new_name)
	for object_id in objects_with(item_id):
		for link: Array in item(object_id).links():
			if String(link[0][link[1]]) == item_id and String(link[0]["palette"]) == old_name:
				link[0]["palette"] = new_name
	mark_dirty()
	return true


## Rename one of a garment's versions, and every mention of it in the outfits and on the characters. False if it cannot be. (A
## policy's versions are names any garment may have, as its palettes are, and are left as they are.)
func rename_version(item_id: String, old_name: String, new_name: String) -> bool:
	var it := item(item_id)
	if it == null or new_name.is_empty() or not it.has_version(old_name) or it.has_version(new_name):
		return false
	if it.version == old_name:
		it.version = new_name
	else:
		var all := {}                                  # in the order they were in
		for name in it.versions:
			all[new_name if name == old_name else name] = it.versions[name]
		it.versions = all
	var lists: Array = outfits.values()
	for c: CharacterDef in characters.values():
		lists.append(c.worn)
	for list: Array in lists:
		for e: Dictionary in list:
			if e.get("item") == item_id and e.get("version") == old_name:
				e["version"] = new_name
	mark_dirty()
	return true


# ------------------------------------------------------------------ outfits --

func outfit_names() -> Array[String]:
	var out: Array[String] = []
	for k in outfits.keys():
		out.append(String(k))
	out.sort()
	return out


## An outfit as a list of {"item": id, "palette": name}, items missing from
## the game file dropped.
func outfit(name: String) -> Array:
	var out: Array = []
	for entry in (outfits.get(name, []) as Array):
		var e: Dictionary = entry
		var item_id := String(e["item"])
		if not items.has(item_id):
			continue
		var it: GarmentItem = items[item_id]
		var palette := String(e.get("palette", it.first_palette()))
		if not it.has_palette(palette):
			palette = it.first_palette()
		out.append(ClothSymbols.entry(item_id, palette, ClothSymbols.placed_on(it, e.get("symbols")), ClothWear.way_of(it.in_version(String(e.get("version", ""))), e.get("open")),
			it.version_worn(e)))
	return out


func save_outfit(name: String, worn: Array) -> void:
	var copy: Array = []
	for entry in worn:
		var e: Dictionary = entry
		copy.append(ClothSymbols.entry(String(e["item"]), String(e["palette"]), e.get("symbols"), e.get("open"), e.get("version")))
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["item"]) < String(b["item"]))
	outfits[name] = copy
	mark_dirty()


func remove_outfit(name: String) -> void:
	outfits.erase(name)
	for policy in policies.values():
		(policy as CharacterPolicy).drop_outfit(name)
	mark_dirty()


# -------------------------------------------------------------- hair styles --

## Keep hair as a style of the game's own; of a stock style, its tags alone.
func save_hair_style(name: String, values: Dictionary, tags: Array) -> void:
	hair_styles.merge(HairSettings.clean_own({name: {"values": values, "tags": tags}}), true)
	mark_dirty()


## Take out a style of the game's own, from the archetypes' lists and rules too. Characters keep their hair: it is theirs.
func remove_hair_style(name: String) -> void:
	hair_styles.erase(name)
	for policy in policies.values():
		(policy as CharacterPolicy).drop_hair_style(name)
	mark_dirty()


# --------------------------------------------------------------- characters --

func add_character(who: CharacterDef) -> void:
	characters[who.id] = who
	mark_dirty()


func remove_character(character_id: String) -> void:
	characters.erase(character_id)
	mark_dirty()


func character(character_id: String) -> CharacterDef:
	return characters.get(character_id, null) as CharacterDef


## Ids of the saved characters, by name.
func character_ids() -> Array[String]:
	var out: Array[String] = []
	for k in characters.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool:
		return (characters[a] as CharacterDef).name.naturalnocasecmp_to((characters[b] as CharacterDef).name) < 0)
	return out


func unique_character_id(base: String) -> String:
	return _unique(base, characters, "character")


## A few characters to start from, one in each starter outfit that makes a whole look: examples of what a saved
## character holds, and something for the game to build by id from the first run.
func _add_starter_characters() -> void:
	var traveler := CharacterDef.create("traveler", "Traveler")
	traveler.body_id = "female_average"
	traveler.head_shape = "diamond"
	traveler.skin_tone = "tan"
	traveler.hair_color = "black"
	traveler.set_hair(HairSettings.style_values("Ponytail"))
	traveler.worn = outfit("traveling")
	add_character(traveler)

	var farmer := CharacterDef.create("farmer", "Farmer")
	farmer.body_id = "male_heavy"
	farmer.head_shape = "round"
	farmer.skin_tone = "light"
	farmer.hair_color = "brown"
	farmer.set_hair(HairSettings.style_values("Short back and sides"))
	for area in FacialHairSettings.PARTS:                # a full beard: every area, grown out half a step
		farmer.set(area, "medium")
	farmer.worn = outfit("overalls")
	add_character(farmer)

	var elder := CharacterDef.create("elder", "Elder")
	elder.body_id = "male_short"
	elder.head_shape = "strong"
	elder.skin_tone = "brown"
	elder.hair_color = "gray"                            # balding: gray round the sides, and his beard and his brows
	elder.set_hair(HairSettings.style_values("Balding"))
	elder.beard_hang = 3                                 # from the chin: he has no hair on his cheeks
	elder.worn = outfit("robe")
	add_character(elder)

	var villager := CharacterDef.create("villager", "Villager")
	villager.body_id = "female_slim"
	villager.head_shape = "heart"
	villager.skin_tone = "pale"
	villager.set_hair(HairSettings.style_values("Bob with bangs"))
	villager.hair_color = "auburn"
	villager.worn = outfit("dress")
	add_character(villager)


# --------------------------------------------------------------- archetypes --

## Add an archetype, or put one in the place of the one with its id. `links` as PersonRoll.clean_archetypes reads them.
func add_archetype(id: String, name: String, links: Array = []) -> void:
	archetypes.merge(PersonRoll.clean_archetypes({id: {"name": name, "links": links}}), true)
	mark_dirty()


## Take an archetype out. Its policies stay: another may link them.
func remove_archetype(archetype_id: String) -> void:
	if archetypes.erase(archetype_id):
		mark_dirty()


## {"name", "links"}, or {} if there is none.
func archetype(archetype_id: String) -> Dictionary:
	return archetypes.get(archetype_id, {})


## Ids of the archetypes, by name.
func archetype_ids() -> Array[String]:
	return _by_name(archetypes, func(id: String) -> String: return archetypes[id]["name"])


func unique_archetype_id(base: String) -> String:
	return _unique(base, archetypes, "archetype")


## Give an archetype another id. Returns the id it has afterwards (the old one, if the new one is taken or there is no such
## archetype). For one nobody uses yet: the game's code asks for it by this.
func reid_archetype(old_id: String, new_id: String) -> String:
	if not archetypes.has(old_id) or new_id.is_empty() or archetypes.has(new_id):
		return old_id
	archetypes[new_id] = archetypes[old_id]
	archetypes.erase(old_id)
	mark_dirty()
	return new_id


## A person of an archetype: a character of its own, not added to the game file; the same number and the same `known`
## facts give the same person (PersonRoll.roll). Null if there is no such archetype.
func roll(archetype_id: String, number: int, known: Dictionary = {}) -> CharacterDef:
	return PersonRoll.roll(self, archetype_id, number, known).get("who")


# ---------------------------------------------------------------- policies --

func policy(policy_id: String) -> CharacterPolicy:
	return policies.get(policy_id) as CharacterPolicy


func policy_ids() -> Array[String]:
	return _by_name(policies, func(id: String) -> String: return policies[id].name)


func add_policy(p: CharacterPolicy) -> void:
	policies[p.id] = p
	mark_dirty()


func unique_policy_id(base: String) -> String:
	return _unique(base, policies, "policy")


## The names of the archetypes a policy is linked in.
func archetypes_with(policy_id: String) -> Array[String]:
	var out: Array[String] = []
	for id in archetype_ids():
		if archetypes[id]["links"].any(func(link: Dictionary) -> bool: return link["policy"] == policy_id):
			out.append(archetypes[id]["name"])
	return out


## Take a policy out, and out of every archetype that links it.
func remove_policy(policy_id: String) -> void:
	policies.erase(policy_id)
	for kind in archetypes.values():
		kind["links"] = (kind["links"] as Array).filter(func(link: Dictionary) -> bool: return link["policy"] != policy_id)
	mark_dirty()


## Give a policy another id, in the archetypes that link it too. Returns the id it has afterwards.
func reid_policy(old_id: String, new_id: String) -> String:
	if not policies.has(old_id) or new_id.is_empty() or policies.has(new_id):
		return old_id
	policies[new_id] = policies[old_id]
	policies[new_id].id = new_id
	policies.erase(old_id)
	for kind in archetypes.values():
		for link in kind["links"]:
			if link["policy"] == old_id:
				link["policy"] = new_id
	mark_dirty()
	return new_id


static func _by_name(of: Dictionary, name_of: Callable) -> Array[String]:
	var out: Array[String] = []
	out.assign(of.keys())
	out.sort_custom(func(a: String, b: String) -> bool:
		var by := String(name_of.call(a)).naturalnocasecmp_to(name_of.call(b))
		return by < 0 or (by == 0 and a < b))
	return out


# ------------------------------------------------------------- masks (Misc) --

## The gas mask palettes' names, in order.
func gas_palette_names() -> Array[String]:
	var out: Array[String] = []
	for k in gas_palettes.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


## The palette a gas mask naming `wanted` is drawn in: that one, or the first ("" with none at all).
func gas_palette_for(wanted: String) -> String:
	if gas_palettes.has(wanted):
		return wanted
	var names := gas_palette_names()
	return names[0] if not names.is_empty() else ""


## The painted textures' names, in order (the built-in ones are not among them).
func mask_texture_names() -> Array[String]:
	var out: Array[String] = []
	for k in mask_textures.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


## A name that a new gas mask palette or painted texture may take: not empty, not taken in `taken`, and for a texture
## not a built-in one's. "" if it may.
func why_not_name(name: String, taken: Dictionary, texture: bool) -> String:
	if name.is_empty():
		return "Type a name first."
	if taken.has(name) or (texture and (name.to_lower() in MaskSettings.BUILT_IN_TEXTURES)):
		return "There is already one named %s." % name
	return ""


## Rename a gas mask palette, and every character's mention of it. False if it cannot be (why_not_name).
func rename_gas_palette(old_name: String, new_name: String) -> bool:
	if not gas_palettes.has(old_name) or not why_not_name(new_name, gas_palettes, false).is_empty():
		return false
	var was_first := gas_palette_for("") == old_name
	gas_palettes[new_name] = gas_palettes[old_name]
	gas_palettes.erase(old_name)
	for character_id in characters.keys():
		var c: CharacterDef = characters[character_id]
		if c.mask_palette == old_name or (was_first and c.mask_palette.is_empty()):
			c.mask_palette = new_name
	mark_dirty()
	return true


## Rename a painted texture, and every character's mention of it. False if it cannot be (why_not_name).
func rename_mask_texture(old_name: String, new_name: String) -> bool:
	if not mask_textures.has(old_name) or not why_not_name(new_name, mask_textures, true).is_empty():
		return false
	mask_textures[new_name] = mask_textures[old_name]
	mask_textures.erase(old_name)
	for character_id in characters.keys():
		var c: CharacterDef = characters[character_id]
		if c.mask_texture == old_name:
			c.mask_texture = new_name
	mark_dirty()
	return true


# --------------------------------------------------------------- JSON I/O ---

func to_json() -> Dictionary:
	var clothes_out := {}
	var held_out := {}
	var blocks_out := {}
	var objects_out := {}
	var features_out := {}
	for slot in GarmentItem.FEATURE_SLOTS:
		features_out[slot] = {}
	for item_id in items.keys():
		var it: GarmentItem = items[item_id]
		if it.is_block():
			blocks_out[String(item_id)] = BlockShape.to_json(it)
		elif it.is_object():
			objects_out[String(item_id)] = it.to_json()
		elif it.is_held():
			held_out[String(item_id)] = it.to_json()
		elif it.is_feature():
			if not features_out.has(it.slot):
				features_out[it.slot] = {}
			(features_out[it.slot] as Dictionary)[String(item_id)] = it.to_json()
		else:
			clothes_out[String(item_id)] = it.to_json()

	var eyes_out := {}
	for set_id in eye_sets.keys():
		eyes_out[String(set_id)] = (eye_sets[set_id] as EyeSet).to_json()

	var outfits_out := {}
	for name in outfits.keys():
		var worn: Array = []
		for entry in (outfits[name] as Array):
			var e: Dictionary = entry
			worn.append(ClothSymbols.entry(String(e["item"]), String(e["palette"]), e.get("symbols"), e.get("open"), e.get("version")))
		outfits_out[String(name)] = worn

	var characters_out := {}
	for character_id in characters.keys():
		characters_out[String(character_id)] = (characters[character_id] as CharacterDef).to_json()


	var policies_out := {}
	for policy_id in policies:
		policies_out[String(policy_id)] = (policies[policy_id] as CharacterPolicy).to_json()

	var gas_out := {}
	for name in gas_palettes.keys():
		gas_out[String(name)] = MaskSettings.clean_palette(gas_palettes[name])
	var textures_out := {}
	for name in mask_textures.keys():
		textures_out[String(name)] = MaskPaint.clean(mask_textures[name])

	var materials_out := {}
	for material_id in materials.keys():
		materials_out[String(material_id)] = (materials[material_id] as BlockMaterial).to_json()

	return {
		"format": FORMAT,
		"version": VERSION,
		"items": clothes_out,
		"features": features_out,
		"held_items": held_out,
		"blocks": blocks_out,
		"objects": objects_out,
		"materials": materials_out,
		"eye_sets": eyes_out,
		"outfits": outfits_out,
		"hair_styles": hair_styles.duplicate(true),
		"characters": characters_out,
		"archetypes": archetypes.duplicate(true),
		"policies": policies_out,
		"facts": facts.duplicate(true),
		"gas_mask_palettes": gas_out,
		"mask_textures": textures_out,
		"sweep_board": clean_sweep(sweep_board),
		"sweep_icons": SweepIcons.roster_to_json(sweep_icons)["icons"],
		"sign_board": clean_sign(sign_board),
		"table": clean_table(table),
		"sign_icons": _sign_icons_out(),
		"portraits": _portraits_out(),
	}


func _portraits_out() -> Dictionary:
	var out := {}
	for id in portraits:
		var entry: Dictionary = portraits[id]
		out[String(id)] = {"who": Portrait.clean_who(entry.get("who", {})), "pose": Portrait.clean(entry.get("pose", {})),
			"pictures": _clean_pictures(entry.get("pictures", {})), "eyes": _clean_eyes(entry.get("eyes", {}))}
	return out


## A portrait's larger pictures: shape -> texture key, the shapes it may have only.
static func _clean_pictures(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for shape in Portrait.SHAPES:
			if shape != "1x1" and raw.get(shape) is String and not String(raw[shape]).is_empty():
				out[shape] = String(raw[shape])
	return out


## A portrait's eyes: shape -> {"key", "rect": [x, y, w, h] (whole, w and h above 0), "face"}, the whole ones only.
static func _clean_eyes(raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for shape in Portrait.SHAPES:
		var e: Variant = raw.get(shape)
		if not e is Dictionary or not e.get("key") is String or String(e["key"]).is_empty():
			continue
		var r: Variant = e.get("rect")
		if not r is Array or (r as Array).size() != 4:
			continue
		var ok := true
		for n in r:
			ok = ok and (n is int or n is float)
		if not ok or int(r[2]) <= 0 or int(r[3]) <= 0:
			continue
		var face: Variant = e.get("face", 0.0)
		out[shape] = {"key": String(e["key"]), "rect": [int(r[0]), int(r[1]), int(r[2]), int(r[3])],
			"face": float(face) if face is int or face is float else 0.0}
	return out


func _sign_icons_out() -> Dictionary:
	var out := {}
	var ids := sign_icons.keys()
	ids.sort()
	for id in ids:
		var looks := {}
		for look in SignIcons.LOOKS:
			if (sign_icons[id] as Dictionary).has(look):
				looks[look] = String(sign_icons[id][look])
		out[id] = looks
	return out


## A character of a file from before version 14 wore a hair item: values stand for it (HairSettings.from_old_item),
## and what its colors said is kept. The tie keeps its color. Hair in a color of its own (not the character's hair
## color) makes that the character's hair color; the brows stay as they were (from version 7 they took the
## character's color; before, there was none but the item's). Hair colored as stubble is stubble.
static func _from_old_hair(c: CharacterDef, it: GarmentItem, palette: String, version: int) -> void:
	if not it.has_palette(palette):
		palette = it.first_palette()
	var kinds: Array = []
	for sp in it.specials:
		kinds.append(String((sp as Dictionary).get("type", "")))
	var hair_color := ""
	for key in it.coverage.keys():
		hair_color = it.color_name_for(palette, String((it.coverage[key] as Dictionary)["role"]))
		break
	c.set_hair(HairSettings.from_old_item(kinds, not it.coverage.is_empty(), hair_color == GameColors.REF_STUBBLE))
	var tie := it.color_name_for(palette, "tie")
	if GameColors.has(tie):
		c.hair_tie = tie
	if not GameColors.is_reference(hair_color) and GameColors.is_hair(hair_color) and hair_color != c.hair_color:
		if version >= 7 and c.brow_hair.is_empty():
			c.brow_hair = c.hair_color
		c.hair_color = hair_color


static func from_json(data: Dictionary) -> GameFile:
	if not (String(data.get("format", "")) in [FORMAT, OLD_FORMAT]):
		push_error("not a game file (format is '%s')" % data.get("format", ""))
		return null
	var version := int(data.get("version", 0))
	if version > VERSION:
		push_error("game file version %d is newer than this build understands (%d)"
			% [version, VERSION])
		return null

	if version < GameFileUpgrade.VERSION:
		data = GameFileUpgrade.to_current(data)

	var w := GameFile.new()
	var bad: Array[String] = []                          ## what is of the wrong kind (a hand-edited file): left out
	var dropped := {}                                    ## hair items of an older file: hair is no item now (version 14)
	var raw_items := _table(data, "items", bad)
	for item_id in raw_items.keys():
		if not _entry(raw_items, item_id, "items", bad):
			continue
		var raw: Dictionary = raw_items[item_id]
		# Version 1 kept hair among the clothes: those are left out, and so are an outfit's entries for them.
		if version < 2 and String(raw.get("category", "")) == "hair":
			dropped[String(item_id)] = true
			continue
		w.items[String(item_id)] = GarmentItem.from_json(String(item_id), raw, GarmentItem.CLOTHES)

	var raw_features := _table(data, "features", bad)
	var old_hair := {}                                   ## before version 14: hair item id -> the item, as it was read
	if raw_features.get("hair") is Dictionary:
		for hair_id in (raw_features["hair"] as Dictionary).keys():
			dropped[String(hair_id)] = true
			if raw_features["hair"][hair_id] is Dictionary:
				old_hair[String(hair_id)] = GarmentItem.from_json(String(hair_id), raw_features["hair"][hair_id], "hair")
	for slot_name in raw_features.keys():
		if not GarmentItem.FEATURE_SLOTS.has(String(slot_name)):
			continue                                     # facial hair items (before version 9), hair items (before 14)
		var section := _table(raw_features, slot_name, bad, "features/")
		for item_id2 in section.keys():
			if _entry(section, item_id2, "features/" + String(slot_name), bad):
				w.items[String(item_id2)] = GarmentItem.from_json(
				String(item_id2), section[item_id2], String(slot_name))

	var raw_held := _table(data, "held_items", bad)              # version 4
	for item_id3 in raw_held.keys():
		if _entry(raw_held, item_id3, "held_items", bad):
			w.items[String(item_id3)] = GarmentItem.from_json(String(item_id3), raw_held[item_id3], GarmentItem.HELD)

	# Before version 21 a long beard was a face accessory: it is the character's own now (beard_hang, beard_tip).
	var old_beards := {}                                 ## a long beard item's id -> its settings
	if version < 21:
		for item_id4 in w.items.keys():
			var it4: GarmentItem = w.items[item_id4]
			var kept: Array = []
			for sp in it4.specials:
				if String((sp as Dictionary).get("type", "")) != SpecialItem.OLD_BEARD:
					kept.append(sp)
				elif it4.is_feature() and not old_beards.has(item_id4):
					old_beards[item_id4] = (sp as Dictionary).get("params", {})
			it4.specials = kept
			if old_beards.has(item_id4):
				w.items.erase(item_id4)

	var raw_eyes := _table(data, "eye_sets", bad)
	for set_id in raw_eyes.keys():
		if _entry(raw_eyes, set_id, "eye_sets", bad):
			w.eye_sets[String(set_id)] = EyeSet.from_json(String(set_id), raw_eyes[set_id])

	var raw_outfits := _table(data, "outfits", bad)
	for name in raw_outfits.keys():
		if not raw_outfits[name] is Array:
			bad.append("outfits/%s" % name)
			continue
		var worn: Array = []
		for entry in (raw_outfits[name] as Array):
			if not entry is Dictionary:
				continue                                 # what is no item worn: the rest of the outfit stays
			var e: Dictionary = entry
			if dropped.has(String(e.get("item", ""))):
				continue
			worn.append(ClothSymbols.entry(String(e.get("item", "")), String(e.get("palette", GarmentItem.DEFAULT_PALETTE)), e.get("symbols"), e.get("open"), e.get("version")))
		w.outfits[String(name)] = worn

	var raw_characters := _table(data, "characters", bad)          # version 3
	for character_id in raw_characters.keys():
		var raw_one: Variant = raw_characters[character_id]
		if _entry(raw_characters, character_id, "characters", bad):
			var c := CharacterDef.from_json(String(character_id), raw_one)
			var wore := String((raw_one as Dictionary).get("hair_id", ""))
			if version < 14 and old_hair.has(wore):
				_from_old_hair(c, old_hair[wore], String((raw_one as Dictionary).get("hair_palette", "")), version)
			if old_beards.has(c.accessory_id):
				var p: Dictionary = old_beards[c.accessory_id]
				c.beard_hang = clampi(LowpolyShapes._whole(p.get("length", 3), 3), 1, FacialHairSettings.HANG_MAX)
				c.beard_tip = clampi(LowpolyShapes._whole(p.get("point", 2), 2), 0, FacialHairSettings.TIP_MAX)
				c.accessory_id = ""
				c.accessory_palette = ""
			w.characters[String(character_id)] = c

	w.hair_styles = HairSettings.clean_own(_table(data, "hair_styles", bad))    # version 60

	var raw_archetypes := _table(data, "archetypes", bad)        # version 27
	for archetype_id in raw_archetypes.keys():
		if not raw_archetypes[archetype_id] is Dictionary:      # all_from_json passes it by
			bad.append("archetypes/%s" % archetype_id)
	w.policies = CharacterPolicy.all_from_json(_table(data, "policies", bad))
	w.facts = PersonRoll.clean_facts(data.get("facts", []))
	if int(data.get("version", 0)) >= 62:
		w.archetypes = PersonRoll.clean_archetypes(raw_archetypes)
	else:                                                # groups under groups, with rules
		var made := PersonRoll.from_archetypes(Archetype.all_from_json(raw_archetypes))
		w.policies = CharacterPolicy.all_from_json(made["policies"])
		w.archetypes = PersonRoll.clean_archetypes(made["archetypes"])
		w.facts = PersonRoll.clean_facts(made["facts"] + PersonRoll.STARTER_FACTS)

	# Version 13. An older file has neither: it opens with the starters (as one with either of the wrong kind does).
	var has_palettes := _has_table(data, "gas_mask_palettes", bad)
	var has_textures := _has_table(data, "mask_textures", bad)
	if has_palettes and has_textures:
		for name in (data["gas_mask_palettes"] as Dictionary).keys():
			w.gas_palettes[String(name)] = MaskSettings.clean_palette(data["gas_mask_palettes"][name])
		for name in (data["mask_textures"] as Dictionary).keys():
			if not (String(name).to_lower() in MaskSettings.BUILT_IN_TEXTURES):
				w.mask_textures[String(name)] = MaskPaint.clean(data["mask_textures"][name])
	else:
		w._add_starter_masks()

	# An older file has none of the sections below; a section of the wrong kind is left out, as if it were older.
	if _has_table(data, "blocks", bad):                       # version 32; an older file has the starters
		for block_id in (data["blocks"] as Dictionary).keys():
			if _entry(data["blocks"], block_id, "blocks", bad) and not w.items.has(String(block_id)):
				w.items[String(block_id)] = BlockShape.from_json(String(block_id), data["blocks"][block_id])
	else:
		w._add_starter_blocks()

	if _has_table(data, "objects", bad):                      # version 34; an older file has the starters
		for object_id in (data["objects"] as Dictionary).keys():
			if _entry(data["objects"], object_id, "objects", bad) and not w.items.has(String(object_id)):
				w.items[String(object_id)] = GarmentItem.from_json(String(object_id), data["objects"][object_id],
					GarmentItem.OBJECT)
	else:
		w._add_starter_objects()

	if _has_table(data, "materials", bad):                    # version 33; an older file has the starters
		for material_id in (data["materials"] as Dictionary).keys():
			if _entry(data["materials"], material_id, "materials", bad):
				w.materials[String(material_id)] = BlockMaterial.from_json(String(material_id),
					data["materials"][material_id])
	else:
		w._add_starter_materials()

	if _has_table(data, "sweep_board", bad):                  # version 38; an older file has the defaults
		w.sweep_board = clean_sweep(data["sweep_board"])
	if _has_table(data, "sweep_icons", bad):                  # version 39; an older file has the starters
		w.sweep_icons = SweepIcons.roster_from_json({"icons": data["sweep_icons"]})
	else:
		w.sweep_icons = SweepIcons.starters()
	if _has_table(data, "sign_board", bad):                   # version 40; an older file has the defaults
		w.sign_board = clean_sign(data["sign_board"])
	if _has_table(data, "table", bad):                        # version 46; an older file has the usual materials
		w.table = clean_table(data["table"])
	if _has_table(data, "sign_icons", bad):                   # version 40; an older file has the starters
		for id in data["sign_icons"]:
			var looks: Variant = data["sign_icons"][id]
			if not SignIcons.valid_id(String(id)) or not _entry(data["sign_icons"], id, "sign_icons", bad):
				continue
			var entry := {}
			for look in SignIcons.LOOKS:
				if looks.get(look) is String and not String(looks[look]).is_empty():
					entry[look] = String(looks[look])
			if not entry.is_empty():
				w.sign_icons[String(id)] = entry
	else:
		w._add_starter_sign_icons()
	if _has_table(data, "portraits", bad):                    # version 42; an older file has none
		for id in data["portraits"]:
			var raw: Variant = data["portraits"][id]
			if _entry(data["portraits"], id, "portraits", bad) and (raw as Dictionary).get("who") is Dictionary:
				var who := Portrait.clean_who(raw["who"])
				if not who.is_empty():
					var pose: Variant = (raw as Dictionary).get("pose", {})
					w.portraits[String(id)] = {"who": who, "pose": Portrait.clean(pose if pose is Dictionary else {}),
						"pictures": _clean_pictures((raw as Dictionary).get("pictures", {})),    # 43
						"eyes": _clean_eyes((raw as Dictionary).get("eyes", {}))}                 # 44

	if version < 47:
		w._add_starter_lights()
	if version < 51:                                     # the starter door's skins, and the pump jack runs
		if w.items.has("door"):
			ObjectShape.add_skins(w.item("door"))
		if w.items.has("pump_jack") and w.item("pump_jack").engines.is_empty():
			for clip in w.item("pump_jack").clips:
				clip["runs"] = String(clip["name"]) == "Pump" and bool(clip["loop"])
	if version < 52:
		for id in ["chair", "window", "window_four_pane"]:
			if w.items.has(id):
				ObjectShape.add_skins(w.item(id))

	w._empty_places()
	if version == 54:                                    # none had any before; a starter added just now is right as it is
		for it: GarmentItem in w.items.values():
			for mount: Dictionary in it.engines:
				var engine := w.item(String(mount["engine"]))
				if engine != null:
					var at := ObjectShape.place_of(mount) + EngineShape.shaft_of(engine).rotated(Vector3(0, 0, 1), deg_to_rad(float(mount["facing"])))
					mount["place"] = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]
					mount["size"] = EngineShape.size_of(engine) if not EngineShape.size_of(engine).is_empty() else "huge"
	w.left_out = bad + _drop_unread(w)
	if not bad.is_empty():
		push_warning("left out, as they were not what they should be: %s" % ", ".join(bad))
	w.dirty = false
	return w


## A section of the file, a table: one of another kind (a list where a table belongs, in a hand-edited file) is left
## out by name (`bad` gets "<prefix><key>") and an empty table stands for it, as for a section not there.
static func _table(data: Dictionary, key: Variant, bad: Array[String], prefix := "") -> Dictionary:
	return data[key] if _has_table(data, key, bad, prefix) else {}


## Whether the file has this section as a table; one of another kind is left out by name, as above.
static func _has_table(data: Dictionary, key: Variant, bad: Array[String], prefix := "") -> bool:
	var found: Variant = data.get(key)
	if found != null and not found is Dictionary:
		bad.append(prefix + String(key))
	return found is Dictionary


## Whether a section's entry is a table, as every entry is; one of another kind is left out, by name.
static func _entry(section: Dictionary, id: Variant, section_name: String, bad: Array[String]) -> bool:
	if section[id] is Dictionary:
		return true
	bad.append("%s/%s" % [section_name, id])
	return false


## Take out the entries a loader could not make (a value of the wrong kind in a hand-edited file leaves null): a save
## would stop at them and write nothing (it refuses: save_to). Returns their names, "items/door", for the person.
static func _drop_unread(w: GameFile) -> Array[String]:
	var out: Array[String] = []
	for section in ["items", "eye_sets", "characters", "archetypes", "materials"]:
		var d: Dictionary = w.get(section)
		for id in d.keys():
			if d[id] == null:
				d.erase(id)
				out.append("%s/%s" % [section, id])
	# What is written out under its id as a file's name must be one: the editor never makes another, a hand-edited
	# file might ("../x" would write outside the game's folder).
	for section in ["items", "materials", "sweep_icons", "sign_icons", "portraits", "clips"]:
		var d: Dictionary = w.get(section)
		for id in d.keys():
			if not safe_id(String(id)):
				d.erase(id)
				out.append("%s/%s" % [section, id])
	if not out.is_empty():
		push_warning("left out, as they could not be read: %s" % ", ".join(out))
	return out


## Whether an id can be a file's name in the game's folder: no slashes, no "..", not hidden.
static func safe_id(id: String) -> bool:
	return not id.is_empty() and id.is_valid_filename() and not id.contains("..") and not id.begins_with(".")


# ----------------------------------------------------------------------------------------------- the sweep board --

## The sweep board's settings a game file keeps; the rest of SweepSign.DEFAULTS are the runtime's.
const SWEEP_KEYS: Array[String] = ["pixels_per_block", "carriage_speed", "color_a", "color_b", "sound"]
## The sizes of a block's face, in pixels, and the carriage's speeds (columns a second), offered.
const SWEEP_PIXELS: Array[int] = [16, 24, 32]
const SWEEP_SPEEDS := {"Slow": 20.0, "Usual": 40.0, "Fast": 60.0}
## The file export_sweep writes.
const SWEEP_FILE := "sweep_board.json"


## The sweep board's settings made sound: every key of SWEEP_KEYS, each as SweepSign.DEFAULTS has it where `raw`'s
## is missing or no good (a size not offered, a color not among the 64).
static func clean_sweep(raw: Dictionary) -> Dictionary:
	var out := {}
	for key in SWEEP_KEYS:
		out[key] = SweepSign.DEFAULTS[key]
	var px := int(raw.get("pixels_per_block", 0))
	if px in SWEEP_PIXELS:
		out["pixels_per_block"] = px
	var speed := float(raw.get("carriage_speed", 0.0))
	if speed >= 5.0 and speed <= 200.0:
		out["carriage_speed"] = speed
	for key in ["color_a", "color_b"]:
		if GameColors.has(String(raw.get(key, ""))):
			out[key] = String(raw[key])
	if raw.get("sound") is bool:
		out["sound"] = raw["sound"]
	return out


## The sweep board's icons as the game loads them (SweepIcons.load_roster): into `<folder>/sweep_icons.json`. The
## file's path, or "" if it could not be written.
func export_sweep_icons(folder: String) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var target := folder.path_join(SweepIcons.ROSTER_FILE)
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(SweepIcons.roster_to_json(sweep_icons), "\t", true) + "\n")
	file.close()
	return target


## The ids of the sweep board's icons, in order.
func sweep_icon_ids() -> Array[String]:
	var out: Array[String] = []
	for id in sweep_icons:
		out.append(String(id))
	out.sort()
	return out


## The sweep board's settings as the game reads them: into `<folder>/sweep_board.json`, SweepSign's settings (the
## game file's over the defaults; a sign takes them as SweepSign.make(blocks, settings)), with the two colors' values
## beside their names ("color_a_value", "#rrggbb"). The file's path, or "" if it could not be written.
func export_sweep(folder: String) -> String:
	var out := {}
	for key in SweepSign.DEFAULTS:
		out[key] = SweepSign.DEFAULTS[key]
	var mine := clean_sweep(sweep_board)
	for key in mine:
		out[key] = mine[key]
	for key in ["color_a", "color_b"]:
		out[key + "_value"] = "#" + GameColors.color(String(out[key])).to_html(false)
	out["version"] = SweepSign.VERSION
	DirAccess.make_dir_recursive_absolute(folder)
	var target := folder.path_join(SWEEP_FILE)
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(out, "\t", true) + "\n")
	file.close()
	return target


## The static sign's settings the game file holds, and the looks offered.
const SIGN_KEYS: Array[String] = ["ground", "paint", "look"]
## The files export_sign writes (beside them, the drawings: sign_icons/<look>/<id>.png).
const SIGN_FILE := "sign_board.json"


## The static sign's settings made sound: every key of SIGN_KEYS, each as StaticSign.DEFAULTS has it where `raw`'s is
## missing or no good.
static func clean_sign(raw: Dictionary) -> Dictionary:
	var out := {}
	for key in SIGN_KEYS:
		out[key] = StaticSign.DEFAULTS[key]
	for key in ["ground", "paint"]:
		if GameColors.has(String(raw.get(key, ""))):
			out[key] = String(raw[key])
	if String(raw.get("look", "")) in SignIcons.LOOKS:
		out["look"] = String(raw["look"])
	return out


## A table's materials made sound: each piece's, as BlockTable.DEFAULTS has it where `raw`'s is missing. A material
## that is not in the game file is kept by name: it may come back (undo, an import), and the Misc tab says so.
static func clean_table(raw: Dictionary) -> Dictionary:
	var out := {}
	for piece in BlockTable.PIECES:
		var id := BlockMaterial.clean_id(str(raw.get(piece, "")))
		out[piece] = id if not id.is_empty() else BlockTable.DEFAULTS[piece]
	return out


## What a new table is made of, as the game reads it: `<folder>/table.json`, which BlockTable.make takes as it is
## (its materials are in materials/). The file's path, or "" if it could not be written.
func export_table(folder: String) -> String:
	var out := clean_table(table)
	out["version"] = BlockTable.VERSION
	DirAccess.make_dir_recursive_absolute(folder)
	var target := folder.path_join(BlockTable.FILE)
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(out, "\t", true) + "\n")
	file.close()
	return target


## Keep a drawing (its PNG's bytes) as an icon's drawing for a look.
func set_sign_drawing(id: String, look: String, png: PackedByteArray) -> void:
	var key := BlockMaterial.key_of(png)
	sign_drawings[key] = png
	var entry: Dictionary = sign_icons.get(id, {})
	entry[look] = key
	sign_icons[id] = entry


## An icon is deleted: nobody wears it as a symbol any more.
func remove_sign_icon(id: String) -> void:
	sign_icons.erase(id)
	var lists: Array = outfits.values()
	for c: CharacterDef in characters.values():
		lists.append(c.worn)
	for list: Array in lists:
		for e: Dictionary in list:
			var left := ClothSymbols.clean(e.get("symbols"))
			for place in left.keys():
				if left[place] == id:
					left.erase(place)
			e.erase("symbols")
			if not left.is_empty():
				e["symbols"] = left
	for p: CharacterPolicy in policies.values():
		p.drop_symbol(id)
	mark_dirty()


## The static sign's icons as SignIcons takes them: id -> {look: the drawing's PNG bytes}, those that are here.
func sign_roster() -> Dictionary:
	var out := {}
	for id in sign_icons:
		var entry := {}
		for look in sign_icons[id]:
			var key := String(sign_icons[id][look])
			if sign_drawings.has(key):
				entry[look] = sign_drawings[key]
		if not entry.is_empty():
			out[id] = entry
	return out


## The ids of the static sign's icons, in order.
func sign_icon_ids() -> Array[String]:
	var out: Array[String] = []
	for id in sign_icons:
		out.append(String(id))
	out.sort()
	return out


## The static sign as the game reads it, into `folder`: sign_board.json (StaticSign's settings, the game file's over
## the defaults, the colors' values beside their names), sign_icons.json (each id and the looks it has) and the
## drawings, sign_icons/<look>/<id>.png. The drawing of an icon deleted in the editor goes from the game too, and only
## what an export wrote is taken away (ExportLedger). The paths written, or [] if something could not be written.
func export_sign(folder: String) -> Array[String]:
	var written: Array[String] = []
	var settings := {}
	for key in StaticSign.DEFAULTS:
		settings[key] = StaticSign.DEFAULTS[key]
	var mine := clean_sign(sign_board)
	for key in mine:
		settings[key] = mine[key]
	for key in ["ground", "paint"]:
		settings[key + "_value"] = "#" + GameColors.color(String(settings[key])).to_html(false)
	settings["version"] = StaticSign.VERSION
	DirAccess.make_dir_recursive_absolute(folder)
	var roster := sign_roster()
	var files := {SIGN_FILE: settings, SignIcons.INDEX_FILE: SignIcons.index_of(roster)}
	for name in files:
		var target := folder.path_join(name)
		var file := FileAccess.open(target, FileAccess.WRITE)
		if file == null:
			return []
		file.store_string(JSON.stringify(files[name], "\t", true) + "\n")
		file.close()
		written.append(target)
	var drawings := folder.path_join(SignIcons.FOLDER)
	var drawn: Array[String] = []
	for look in SignIcons.LOOKS:
		var dir := drawings.path_join(look)
		DirAccess.make_dir_recursive_absolute(dir)
		for id in roster:
			if not (roster[id] as Dictionary).has(look):
				continue
			var target := dir.path_join(String(id) + ".png")
			var file := FileAccess.open(target, FileAccess.WRITE)
			if file == null:
				return []
			file.store_buffer(roster[id][look])
			file.close()
			written.append(target)
			drawn.append(look.path_join(String(id) + ".png"))
	ExportLedger.prune(drawings, drawn, drawn)
	return written


## The portraits as the game reads them (PortraitBoard.load_roster), into `folder`: portraits.json (each id and the
## shapes it has, and where its eyes are for a haunted board) and portraits/<id>/<shape>.png, with <shape>_eyes.png
## beside each that has eyes. A portrait deleted in the editor goes from the game too, and only what an export wrote
## is taken away (ExportLedger). (Each one-block picture is also its material's, in materials/.) The paths written,
## or [] if something could not be written.
func export_portraits(folder: String) -> Array[String]:
	var written: Array[String] = []
	var roster := portrait_roster()
	var eyes := portrait_eyes()
	DirAccess.make_dir_recursive_absolute(folder)
	var index := folder.path_join(PortraitBoard.INDEX_FILE)
	var file := FileAccess.open(index, FileAccess.WRITE)
	if file == null:
		return []
	file.store_string(JSON.stringify(PortraitBoard.index_of(roster, eyes), "\t", true) + "\n")
	file.close()
	written.append(index)
	var dir := folder.path_join(PortraitBoard.FOLDER)
	DirAccess.make_dir_recursive_absolute(dir)
	var mine: Array[String] = []
	for id in roster:
		DirAccess.make_dir_recursive_absolute(dir.path_join(String(id)))
		for shape in roster[id]:
			var target := dir.path_join(String(id)).path_join(String(shape) + ".png")
			var out := FileAccess.open(target, FileAccess.WRITE)
			if out == null:
				return []
			out.store_buffer(roster[id][shape])
			out.close()
			written.append(target)
			mine.append(String(id).path_join(String(shape) + ".png"))
		for shape in eyes.get(id, {}):
			var target := dir.path_join(String(id)).path_join(String(shape) + PortraitBoard.EYES_SUFFIX + ".png")
			var out := FileAccess.open(target, FileAccess.WRITE)
			if out == null:
				return []
			out.store_buffer(eyes[id][shape]["strip"])
			out.close()
			written.append(target)
			mine.append(String(id).path_join(String(shape) + PortraitBoard.EYES_SUFFIX + ".png"))
	ExportLedger.prune(dir, mine, mine)
	return written


static var _last_error := ""


## What went wrong with the last load_from, for the person.
static func last_error() -> String:
	return _last_error


## A .chargame by its path; or an older file (its JSON alone), which comes with the starter clips, its path set to a
## .chargame beside it and marked unsaved, so that Save writes the new file and leaves the old one as it was. Null if
## it cannot be read (last_error says why).
static func load_from(p_path: String) -> GameFile:
	_last_error = ""
	if not p_path.ends_with("." + EXTENSION):
		var data := JsonIO.read_dict(p_path)
		if data.is_empty():
			_last_error = JsonIO.last_error()
			return null
		var old := GameFile.from_json(data)
		if old == null:
			_last_error = "not a game file"
			return null
		old.clips = starter_clips()
		old.settle_materials()
		old.path = _free_path(as_chargame(p_path))     # never over a .chargame already made from it
		old.on_disk = p_path
		old.dirty = true
		return old
	var part := _part_of(p_path)                     # before the rest is read: a save in between is then noticed
	var zip := ZIPReader.new()
	if zip.open(p_path) != OK:
		_last_error = "not found, or not a .chargame (a ZIP)"
		return null
	var text := zip.read_file(GAME_JSON).get_string_from_utf8() if zip.file_exists(GAME_JSON) else ""
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not (parsed is Dictionary):
		zip.close()
		_last_error = "it has no %s, or it is not JSON" % GAME_JSON
		return null
	if zip.file_exists(PEOPLE_JSON):                 # version 69
		var people := _people_in(zip)
		if people.has("error"):
			zip.close()
			_last_error = people["error"]
			return null
		for section in SharedPeople.SECTIONS:
			parsed[section] = people["people"][section]
	var w := GameFile.from_json(parsed)
	if w == null:
		zip.close()
		var version: Variant = (parsed as Dictionary).get("version", 0)
		if (version is int or version is float) and int(version) > VERSION:
			_last_error = "it was saved by a newer editor (game file version %d; this one reads up to %d)" \
				% [int(version), VERSION]
		else:
			_last_error = "its %s is not a game file this version reads" % GAME_JSON
		return null
	for name in zip.get_files():
		if name.begins_with(CLIPS_IN) and name.ends_with(".json"):
			var clip := name.trim_prefix(CLIPS_IN).get_basename()
			if safe_id(clip):
				w.clips[clip] = zip.read_file(name).get_string_from_utf8()
			else:
				w.left_out.append("clips/" + clip)
		elif name.begins_with(TEXTURES_IN) and name.ends_with(".png"):
			w.textures[name.trim_prefix(TEXTURES_IN).get_basename()] = zip.read_file(name)
		elif name.begins_with(SIGN_DRAWINGS_IN) and name.ends_with(".png"):
			w.sign_drawings[name.trim_prefix(SIGN_DRAWINGS_IN).get_basename()] = zip.read_file(name)
		elif name.begins_with(WORLD_IN):
			w.had_world = true
	zip.close()
	w.path = p_path
	w.on_disk = p_path
	w.had_part = part
	w.had_people = SharedPeople.pieces(w.people())
	w.settle_materials()
	w.dirty = false
	return w


## This path, or with " 2", " 3"... before its ending if a file is there already.
static func _free_path(p_path: String) -> String:
	var out := p_path
	var n := 2
	while FileAccess.file_exists(out):
		out = "%s %d.%s" % [p_path.get_basename(), n, p_path.get_extension()]
		n += 1
	return out


## An older file's path as a .chargame beside it: "heroes.vxwardrobe.json" is "heroes.chargame".
static func as_chargame(p_path: String) -> String:
	var base := p_path.get_file()
	for ending in [".vxwardrobe.json", ".json"]:
		if base.ends_with(ending):
			base = base.trim_suffix(ending)
			break
	return p_path.get_base_dir().path_join(base + "." + EXTENSION)


## Save to `path`, or to a new path (".chargame" added if it has another ending). Returns "" on success, else the
## error. Written to a file beside it first, which then takes its place: a failed save leaves the last one whole.
##
## The file is shared with the game, whose part is WORLD_IN (docs/SHARED_FILE.md). It is copied from the file on disk now,
## not as it was when opened, and if the file changes while this is written the save begins again. Saved to another
## path, the maps come along; a file that holds maps of its own is not written over with others.
##
## If another editor has saved the file since it was opened here, nothing is saved (NEWER), unless `over` says so: this
## save would take the other's work out of it.
##
## Policies, archetypes and facts the game saved since are taken in (`took`). Where both changed the same one, nothing is saved (CLASH;
## `clashes`), until `picks` says whose to keep (SharedPeople.merge).
func save_to(p_path: String = "", over: bool = false, picks: Dictionary = {}) -> String:
	var target := p_path if not p_path.is_empty() else path
	if target.is_empty():
		return "no path to save to"
	if not target.ends_with("." + EXTENSION):
		target += "." + EXTENSION
	var data := to_json()
	if String(data.get("format", "")) != FORMAT or not data.has("items"):
		return "the game could not be written out whole, so nothing was saved (the file on disk is as it was)"
	for section in SharedPeople.SECTIONS:                # in a file of their own
		data.erase(section)
	var text := JsonIO.to_text(data)
	for i in TRIES:
		var stamps := _stamps(target)
		var world := _world_for(target)
		if world.has("error"):
			return world["error"]
		if not over and _same_file(target, on_disk) and changed_by_another():
			return NEWER
		var together := _with_theirs(picks)
		if together.has("error"):
			return together["error"]
		var wrong := _write(target + PART, text, _people_text(together["pieces"]), world["files"])
		if not wrong.is_empty():
			return wrong
		var part := _part_of(target + PART)
		if before_swap.is_valid():
			before_swap.call()
		if _stamps(target) != stamps:      # the other program saved: take its part as it is now
			DirAccess.remove_absolute(target + PART)
			continue
		wrong = _swap(target + PART, target)
		if not wrong.is_empty():
			return wrong
		path = target
		on_disk = target
		had_world = not world["files"].is_empty()
		had_part = part
		_take(together, true)
		settle_materials()
		dirty = false
		changed.emit()
		return ""
	return "%s kept changing while it was being saved. Nothing was saved; try again" % target.get_file()


# ------------------------------------------------------------------- people --

## The policies, archetypes and facts, as people.json has them.
func people() -> Dictionary:
	var out := {"policies": {}, "archetypes": archetypes.duplicate(true), "facts": facts.duplicate(true)}
	for id in policies:
		out["policies"][id] = (policies[id] as CharacterPolicy).to_json()
	return out


static func _people_text(pieces: Dictionary) -> String:
	var data := SharedPeople.whole(pieces)
	data["format"] = "people"
	data["version"] = VERSION
	return JsonIO.to_text(data)


## A .chargame's people.json: {"people": {"policies", "archetypes", "facts"}}, or {"error": why not}.
static func _people_in(zip: ZIPReader) -> Dictionary:
	var data: Variant = JSON.parse_string(zip.read_file(PEOPLE_JSON).get_string_from_utf8())
	if not data is Dictionary or not data.get("policies") is Dictionary or not data.get("archetypes") is Dictionary or not data.get("facts") is Array:
		return {"error": "its %s (the policies) is damaged" % PEOPLE_JSON}
	var version: Variant = data.get("version", 0)
	if not (version is float or version is int) or int(version) > VERSION:
		return {"error": "its policies were saved by a newer version (%s; this one reads up to %d)" % [version, VERSION]}
	return {"people": data}


## Ours and what the file this came from has now, together (SharedPeople.merge), or {"error"}. A file with none, or that is gone or was
## never there, has nothing new.
func _with_theirs(picks: Dictionary = {}) -> Dictionary:
	clashes = []
	var theirs := had_people
	var zip := ZIPReader.new()
	if on_disk.ends_with("." + EXTENSION) and FileAccess.file_exists(on_disk) and zip.open(on_disk) == OK:
		if zip.file_exists(PEOPLE_JSON):
			var found := _people_in(zip)
			if found.has("error"):
				zip.close()
				return {"error": "%s: %s, and would be lost. Nothing was saved" % [on_disk.get_file(), found["error"]]}
			theirs = SharedPeople.pieces(found["people"])
		zip.close()
	var out := SharedPeople.merge(had_people, SharedPeople.pieces(people()), theirs, picks)
	if not out["clashes"].is_empty():
		clashes = out["clashes"]
		out["error"] = CLASH
	return out


## Go on from what was put together. `saved`: it is in the file now; else the file still has only theirs.
func _take(together: Dictionary, saved: bool) -> void:
	took = together["took"]
	had_people = together["pieces"] if saved else together["base"]
	if took.is_empty() and together["pieces"].keys() == SharedPeople.pieces(people()).keys():
		return
	var all := SharedPeople.whole(together["pieces"])
	policies = CharacterPolicy.all_from_json(all["policies"])
	archetypes = all["archetypes"]
	facts = all["facts"]


## Take in the policies, archetypes and facts the other program has saved since, all but those that clash with ours (`clashes`): those
## stay ours until a save asks. Whether anything came in; `took` has what. A file that cannot be read now is left for a save to say.
func take_in() -> bool:
	var together := _with_theirs()
	took = {}
	if not together.has("pieces"):
		return false
	_take(together, false)
	return not took.is_empty()


## Save the policies, archetypes and facts alone, and leave everything else in the file as it is, byte for byte: how the game saves them
## (docs/SHARED_FILE.md). "" on success, else the error; CLASH as save_to has it. What the editor saved since is taken in.
func save_people(picks: Dictionary = {}) -> String:
	if not on_disk.ends_with("." + EXTENSION) or not FileAccess.file_exists(on_disk):
		return "there is no game file to save them in"
	for i in TRIES:
		var stamps := _stamps(on_disk)
		var zip := ZIPReader.new()
		if zip.open(on_disk) != OK:
			return "%s cannot be read. Nothing was saved" % on_disk.get_file()
		if not zip.file_exists(PEOPLE_JSON):
			zip.close()
			return "%s is from an older editor: save it once in Character Maker first" % on_disk.get_file()
		var rest := {}
		for name in zip.get_files():
			if name != PEOPLE_JSON and not name.ends_with("/"):
				rest[name] = zip.read_file(name)
				if (rest[name] as PackedByteArray).is_empty():     # what ZIPReader gives for a damaged one
					zip.close()
					return "%s in %s is damaged or empty, and would be lost. Nothing was saved" % [name, on_disk.get_file()]
		zip.close()
		var together := _with_theirs(picks)
		if together.has("error"):
			return together["error"]
		var part := on_disk + PEOPLE_PART
		var packer := ZIPPacker.new()
		packer.compression_level = COMPRESSION
		if packer.open(part) != OK:
			return "could not write %s" % part
		var ok := _add(packer, PEOPLE_JSON, _people_text(together["pieces"]).to_utf8_buffer())
		for name: String in rest:
			packer.compression_level = ZIPPacker.COMPRESSION_NONE if name.ends_with(".png") else COMPRESSION
			ok = _add(packer, name, rest[name]) and ok
		if packer.close() != OK or not ok:
			DirAccess.remove_absolute(part)
			return "could not finish writing %s" % part
		if before_swap.is_valid():
			before_swap.call()
		if _stamps(on_disk) != stamps:
			DirAccess.remove_absolute(part)
			continue
		var wrong := _swap(part, on_disk)
		if wrong.is_empty():
			_take(together, true)
		return wrong
	return "%s kept changing while it was being saved. Nothing was saved; try again" % on_disk.get_file()


## Whether another editor has saved the file since it was opened or saved here. (The game's saves do not count: they
## leave the editor's part as it is.)
func changed_by_another() -> bool:
	return not had_part.is_empty() and FileAccess.file_exists(on_disk) and _part_of(on_disk) != had_part


## What the editor's part of a .chargame is, as a short text: another one once an editor has changed anything in it. The
## pictures are not read: game.json names each by what is in it.
static func _part_of(p_path: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(p_path) != OK:
		return ""
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_MD5)
	var names := Array(zip.get_files()).filter(func(name: String) -> bool:
		return name == GAME_JSON or (name.begins_with(CLIPS_IN) and not name.ends_with("/")))
	names.sort()
	for name: String in names:
		hashing.update(name.to_utf8_buffer())
		var bytes := zip.read_file(name)
		if not bytes.is_empty():
			hashing.update(bytes)
	zip.close()
	return hashing.finish().hex_encode()


## The names of the game's maps that use this, as the file on disk says now (each map's "uses" in world/world.json,
## docs/SHARED_FILE.md), sorted. `kind`: "item" (a block, an object, a placed item), "material", "character", "archetype"
## or "fact" (then `id` is the kind of fact, and `value` one of its values, or "" for any).
func maps_using(kind: String, id: String, value: String = "") -> Array[String]:
	var out: Array[String] = []
	var zip := ZIPReader.new()
	if not on_disk.ends_with("." + EXTENSION) or not FileAccess.file_exists(on_disk) or zip.open(on_disk) != OK:
		return out
	var index: Variant = JSON.parse_string(zip.read_file(WORLD_INDEX).get_string_from_utf8()) if zip.file_exists(WORLD_INDEX) else null
	zip.close()
	var maps: Variant = (index as Dictionary).get("maps") if index is Dictionary else null
	if not maps is Dictionary:
		return out
	for map_id: String in maps:
		var map: Variant = maps[map_id]
		var uses: Variant = map.get("uses") if map is Dictionary else null
		if uses is Dictionary and _is_used(uses, kind, id, value):
			out.append(map["name"] if map.get("name") is String else map_id)
	out.sort()
	return out


## The game writes `uses`, perhaps a later version of it: what is not as expected here counts as no use.
static func _is_used(uses: Dictionary, kind: String, id: String, value: String) -> bool:
	var listed := func(list: String) -> bool: return uses.get(list) is Array and id in uses[list]
	match kind:
		"item":
			return listed.call("blocks") or listed.call("objects") or (uses.get("placed") is Array
				and uses["placed"].any(func(one: Variant) -> bool: return one is Array and not one.is_empty() and one[0] is String and one[0] == id))
		"fact":
			var values: Variant = uses["facts"].get(id) if uses.get("facts") is Dictionary else null
			return values is Array and (value in values if not value.is_empty() else not values.is_empty())
	return listed.call(kind + "s")


## What the files a save copies from hold, as a short text each: another one once anything in it has changed, "" for no
## file. The one to be replaced is looked at last, so that as little time as can be is between that and the swap.
func _stamps(target: String) -> Array[String]:
	var out: Array[String] = []
	for p in ([target] if _same_file(target, on_disk) else [on_disk, target]):
		out.append(FileAccess.get_md5(p) if FileAccess.file_exists(p) else "")
	return out


static func _same_file(a: String, b: String) -> bool:
	return ProjectSettings.globalize_path(a).simplify_path() == ProjectSettings.globalize_path(b).simplify_path()


## The game's part, to go into a save to `target`: {"files": {name: bytes}}, or {"error": why there can be no save}.
func _world_for(target: String) -> Dictionary:
	var own := _same_file(target, on_disk) if not on_disk.is_empty() else false
	if own and had_world and not FileAccess.file_exists(target):
		return {"error": "%s is gone, and the game's maps were in it. Put it back; or Save As makes a new file, without the maps" % target.get_file()}
	var there := _world_of(target)
	if there.has("error"):
		return there if own else {"files": {}}               # (not a ZIP: nothing of the game's to lose)
	if own or not on_disk.ends_with("." + EXTENSION):
		return there
	var ours := _world_of(on_disk)
	if ours.has("error") or ours["files"].is_empty():
		return ours if ours.has("error") else there
	if not there["files"].is_empty():
		return {"error": "%s holds maps already, and so does this game. Save under another name" % target.get_file()}
	return ours


## The files under WORLD_IN of a .chargame on disk: {"files": {name: bytes}}, none if there is no such file; or {"error": why}.
static func _world_of(p_path: String) -> Dictionary:
	if not FileAccess.file_exists(p_path):
		return {"files": {}}
	var zip := ZIPReader.new()
	if zip.open(p_path) != OK:
		return {"error": "%s cannot be read, so the game's maps in it could not be kept. Nothing was saved" % p_path.get_file()}
	var files := {}
	for name in zip.get_files():
		if name.begins_with(WORLD_IN) and not name.ends_with("/"):       # (a folder's own entry holds nothing)
			files[name] = zip.read_file(name)
			if (files[name] as PackedByteArray).is_empty():  # what ZIPReader gives for a damaged one
				zip.close()
				return {"error": "%s in %s is damaged or empty, and would be lost. Nothing was saved" % [name, p_path.get_file()]}
	zip.close()
	return {"files": files}


func _write(part: String, text: String, people_text: String, world: Dictionary) -> String:
	var zip := ZIPPacker.new()
	zip.compression_level = COMPRESSION
	if zip.open(part) != OK:
		return "could not write %s" % part
	var ok := _add(zip, GAME_JSON, text.to_utf8_buffer())
	ok = _add(zip, PEOPLE_JSON, people_text.to_utf8_buffer()) and ok
	var ids := clips.keys()
	ids.sort()
	for id in ids:
		ok = _add(zip, CLIPS_IN + String(id) + ".json", String(clips[id]).to_utf8_buffer()) and ok
	for name in world:
		ok = _add(zip, name, world[name]) and ok
	zip.compression_level = ZIPPacker.COMPRESSION_NONE   # a PNG is deflated already: again only costs time
	for key in used_textures():
		ok = _add(zip, TEXTURES_IN + key + ".png", textures[key]) and ok
	for key in used_sign_drawings():
		ok = _add(zip, SIGN_DRAWINGS_IN + key + ".png", sign_drawings[key]) and ok
	if zip.close() != OK or not ok:
		DirAccess.remove_absolute(part)
		return "could not finish writing %s" % part
	return ""


## Put a finished file in the place of the last one. In one step, so that the other program never finds none there;
## on Windows, where this is not tried, the last one is moved aside until the new one is in its place.
static func _swap(part: String, target: String) -> String:
	var aside := target + ASIDE
	var had := OS.get_name() == "Windows" and FileAccess.file_exists(target)
	if had:
		DirAccess.remove_absolute(aside)
		if DirAccess.rename_absolute(target, aside) != OK:
			DirAccess.remove_absolute(part)
			return "could not replace %s" % target.get_file()
	var err := DirAccess.rename_absolute(part, target)
	if err != OK:
		if had:
			DirAccess.rename_absolute(aside, target)
		DirAccess.remove_absolute(part)
		return "could not put %s in place (error %d)" % [target.get_file(), err]
	if had:
		DirAccess.remove_absolute(aside)
	return ""


## The keys of the pictures the materials name (those that are here), sorted: what a save keeps.
func used_textures() -> Array[String]:
	var out: Array[String] = []
	var keys: Array = []
	for m in materials.values():
		keys.append((m as BlockMaterial).texture)
	for entry in portraits.values():
		keys.append_array(((entry as Dictionary).get("pictures", {}) as Dictionary).values())
		for e in ((entry as Dictionary).get("eyes", {}) as Dictionary).values():
			keys.append((e as Dictionary)["key"])
	for key in keys:
		if not String(key).is_empty() and textures.has(key) and not out.has(String(key)):
			out.append(String(key))
	out.sort()
	return out


## The keys of the drawings the static sign's icons name (those that are here), sorted: what a save keeps.
func used_sign_drawings() -> Array[String]:
	var out: Array[String] = []
	for entry in sign_icons.values():
		for look in entry:
			var key := String(entry[look])
			if sign_drawings.has(key) and not out.has(key):
				out.append(key)
	out.sort()
	return out


static func _add(zip: ZIPPacker, name: String, bytes: PackedByteArray) -> bool:
	return zip.start_file(name) == OK and zip.write_file(bytes) == OK and zip.close_file() == OK


## The serialized text, for the unsaved-changes check and the round-trip test.
func to_text() -> String:
	return JsonIO.to_text(to_json())


func mark_dirty() -> void:
	dirty = true
	changed.emit()


## The game's name: its file's, without the ending.
func display_path() -> String:
	if path.is_empty():
		return "(a new game, not saved)"
	return path.get_file().trim_suffix("." + EXTENSION)
