extends CanvasLayer

const Hero := preload("res://entities/hero/hero.gd")
const HudArt := preload("res://ui/player_hud_art.gd")

@export var hero: Hero

@onready var _art: HudArt = $Layout/Art
@onready var _attack_charge: ProgressBar = $Layout/AttackCharge
@onready var _equipment: Label = $Layout/Equipment
@onready var _potion: Label = $Layout/Potion
@onready var _skill_bar: SkillBar = $Layout/SkillBar


func _ready() -> void:
	if not is_instance_valid(hero):
		hide()
		set_process(false)
		push_error("PlayerHUD требует ссылку на героя.")
		return

	_skill_bar.hero = hero
	$CombatInspection.hero = hero
	hero.health_changed.connect(_on_hero_health_changed)
	EventBus.coins_changed.connect(_update_equipment.unbind(1))
	GameState.weapon_changed.connect(_update_equipment.unbind(1))
	GameState.potions_changed.connect(_update_potion)
	KeyBindings.bindings_changed.connect(_update_potion)
	_on_hero_health_changed(hero.hp)
	_update_equipment()
	_update_attack_charge()


func _process(_delta: float) -> void:
	if is_instance_valid(hero):
		_update_attack_charge()


func _on_hero_health_changed(hp: int) -> void:
	_art.health = hp
	_update_potion()


func _update_equipment() -> void:
	var weapon_name := hero.weapon_holder.get_weapon_name()
	_equipment.text = "%d   |   %s" % [GameState.coins, weapon_name if not weapon_name.is_empty() else "—"]


func _update_potion() -> void:
	var next := GameState.get_usable_potion()
	if next != null:
		var count := 0
		for potion in GameState.potions:
			if potion.kind == next.kind:
				count += 1
		_potion.text = "[%s] %s · %d" % [KeyBindings.primary_name(&"use_potion"), next.display_name, count]
	elif not GameState.potions.is_empty():
		_potion.text = "Зелье лечения · %d" % GameState.potions.size()
	else:
		_potion.text = ""


func _update_attack_charge() -> void:
	var charge := hero.get_attack_charge()
	if not is_equal_approx(_attack_charge.value, charge):
		_attack_charge.value = charge
