class_name GameWindow
extends PopupPanel
## What the game's windows share: how they look, the keys that close them, that the player waits while one is
## open, and that the click beside one only closes it. Each fills itself in.

## The mode manager. Given one, the player stands still while the window is open, and the mouse is free.
var modes: Node
var _closed_by: Array[StringName] = []               ## the keys that close it, as well as Esc
var _shade := 0.0                                    ## how dark the rest of the screen is while it is open

func _init() -> void:
	theme_type_variation = "BlocksPanel"
	about_to_popup.connect(_on_opening)
	popup_hide.connect(_on_closed)

## Godot passes the click that closes a window on, and it would paint or build: so there is something over all the
## rest that takes it.
func _on_opening() -> void:
	var over := CanvasLayer.new()
	over.layer = 10
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, _shade)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.add_child(shade)
	get_parent().add_child(over)
	popup_hide.connect(over.queue_free, CONNECT_ONE_SHOT)
	if modes:
		modes.set_frozen(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_closed() -> void:
	if modes:
		modes.set_frozen(false)
		if modes.mode == modes.Mode.BUILD:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if _closed_by.any(func(key: StringName) -> bool: return event.is_action_pressed(key)):
		hide()
		set_input_as_handled()

# --- What they are made of ----------------------------------------------------

static func rows_in(window: Window, apart := 8) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", apart)
	window.add_child(rows)
	return rows

static func new_label(text: String, look: String) -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = look
	return out

static func new_button(text: String, look := "BlockButton") -> Button:
	var out := Button.new()
	out.text = text
	out.theme_type_variation = look
	out.focus_mode = Control.FOCUS_NONE
	return out

## A tile of a grid ("BlockButton"), with its name under its picture, or a box that things are put in ("SlotButton").
static func square(at_least: Vector2, look: String, picture: int) -> Button:
	var out := new_button("", look)
	out.custom_minimum_size = at_least
	out.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if look == "SlotButton" else VERTICAL_ALIGNMENT_TOP
	out.add_theme_constant_override("icon_max_width", picture)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return out

## A grid that scrolls up and down; its parent is what scrolls.
static func grid_in(parent: Node, columns: int, at_least: Vector2, apart := 4) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = at_least
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", apart)
	grid.add_theme_constant_override("v_separation", apart)
	scroll.add_child(grid)
	return grid

## What is seen at the mouse while something is dragged.
static func dragged(picture: Texture2D, side: float) -> Control:
	var its := TextureRect.new()
	its.texture = picture
	its.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	its.size = Vector2(side, side)
	its.position = -its.size * 0.5
	var middle := Control.new()
	middle.add_child(its)
	return middle
