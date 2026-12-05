extends CanvasLayer

const Skills := preload("res://entities/hero/hero_skills.gd")
const FONT := preload("res://ui/readable_font.tres")
const PANEL := preload("res://ui/dialogue_panel.tres")

@onready var _title: Label = $Overlay/Center/Panel/Content/Title
@onready var _instruction: Label = $Overlay/Center/Panel/Content/Instruction
@onready var _cards: HBoxContainer = $Overlay/Center/Panel/Content/Cards
@onready var _continue: Button = $Overlay/Center/Panel/Content/Continue

var _options: Array[int] = []
var _selected := -1
var _card_group := ButtonGroup.new()


func setup(options: Array[int]) -> void:
	_options = options


func _ready() -> void:
	for index in _options:
		_cards.add_child(_make_card(index))
	_continue.pressed.connect(_confirm)
	if _options.size() == 1:
		_title.text = "Последняя способность"
		_instruction.text = "Оставшаяся способность откроется в следующей попытке."
		_select(_options[0])
		_continue.grab_focus()
	else:
		_cards.get_child(0).grab_focus()


func _make_card(index: int) -> Button:
	var card := Button.new()
	card.name = "Skill%d" % index
	card.custom_minimum_size = Vector2(212, 185)
	card.toggle_mode = true
	card.button_group = _card_group
	card.add_theme_stylebox_override("normal", _card_style(Color("#21192c"), Color("#725875")))
	card.add_theme_stylebox_override("hover", _card_style(Color("#33253b"), Color("#c79c65")))
	card.add_theme_stylebox_override("pressed", _card_style(Color("#412d37"), Color("#f0b872")))
	card.add_theme_stylebox_override("hover_pressed", card.get_theme_stylebox("pressed"))
	var focus := _card_style(Color.TRANSPARENT, Color("#ffe1a5"))
	card.add_theme_stylebox_override("focus", focus)
	card.pressed.connect(_select.bind(index))

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 13
	content.offset_right = -13
	content.offset_top = 13
	content.offset_bottom = -12

	var icon := TextureRect.new()
	icon.texture = Skills.ICONS[index]
	icon.custom_minimum_size.y = 42
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	content.add_child(_make_label(Skills.TITLES[index], 20, Color("#ffdfaa")))
	var detail := _make_label(Skills.DESCRIPTIONS[index], 13, Color("#e1d5e8"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(detail)
	content.add_child(_make_label("%s  ·  %d сек. перезарядки" % [
		Skills.key_label(index), int(Skills.COOLDOWNS[index]),
	], 12, Color("#c8a378")))
	return card


func _make_label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _card_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := PANEL.duplicate() as StyleBoxFlat
	style.bg_color = fill
	style.border_color = border
	style.shadow_size = 0
	return style


func _select(index: int) -> void:
	_selected = index
	_cards.get_node("Skill%d" % index).set_pressed_no_signal(true)
	_continue.disabled = false
	_continue.grab_focus()


func _confirm() -> void:
	_continue.disabled = true
	var error := GameState.continue_after_death(_selected)
	if error != OK:
		_instruction.text = "Не удалось продолжить. Попробуйте ещё раз."
		_continue.disabled = false
