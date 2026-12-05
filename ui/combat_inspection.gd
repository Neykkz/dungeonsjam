extends PanelContainer

const WEAPON_RANGE := 64.0
const WEAPON_EFFECTS := {
	&"wooden_sword": "Взмах перед собой.",
	&"pizza": "Рикошеты от стен и врагов.",
	&"frying_pan": "Круговой удар с отбрасыванием.",
	&"guitar": "Звуковая волна пробивает две цели.",
	&"violin": "Заряжаемый выстрел.",
	&"worm_whip": "Хлыст отбрасывает и оглушает.",
	&"shield": "Толкает врагов и отражает снаряды.",
	&"fork_staff": "Три снаряда веером.",
	&"dynamite": "Взрыв по площади.",
	&"baguette_spear": "Усиливает выпад с разбега.",
	&"excalibur": "Взмах и волна. Каждая третья волна священная.",
}

@onready var _title: Label = $Text/Title
@onready var _body: Label = $Text/Body

var hero: Node2D
var _target: Node2D
var _detailed := false
var _text := ""


func _process(_delta: float) -> void:
	if not is_instance_valid(hero) or hero.get("hp") <= 0 or not hero.is_physics_processing():
		hide()
		return
	var target := _nearest_weapon()
	if target == null:
		hide()
		return
	var detailed := Input.is_physical_key_pressed(KEY_ALT)
	var info := _weapon_info(target.weapon_data, detailed)
	if target != _target or detailed != _detailed or _text != info[1]:
		_target = target
		_detailed = detailed
		_text = info[1]
		_title.text = info[0]
		_body.text = info[1]
		reset_size()
	show()
	var viewport_size := get_viewport_rect().size
	var anchor := target.get_global_transform_with_canvas().origin
	var left := anchor.x + 20.0
	if left + size.x > viewport_size.x - 8.0:
		left = anchor.x - size.x - 20.0
	position = Vector2(
		clampf(left, 8.0, maxf(8.0, viewport_size.x - size.x - 8.0)),
		clampf(anchor.y - size.y - 12.0, 88.0, maxf(88.0, viewport_size.y - size.y - 12.0))
	).round()


func _nearest_weapon() -> WeaponPickup:
	var closest: WeaponPickup
	var distance_squared := WEAPON_RANGE * WEAPON_RANGE
	for node in get_tree().get_nodes_in_group(&"weapon_pickup"):
		var candidate := node as WeaponPickup
		if candidate == null or not candidate.is_visible_in_tree() or candidate.is_queued_for_deletion() or not candidate.can_inspect():
			continue
		var distance := hero.global_position.distance_squared_to(candidate.global_position)
		if distance > distance_squared:
			continue
		closest = candidate
		distance_squared = distance
	return closest


func _weapon_info(data: WeaponData, detailed: bool) -> Array[String]:
	var damage := _number(data.damage)
	var extra := data.description
	match data.id:
		&"violin":
			damage = "0,5–2"
		&"baguette_spear":
			damage = "%s–%s" % [damage, _number(data.damage * 1.5)]
		&"excalibur":
			extra = "Взмах: 1,5. Обычная волна: 1,2. Каждая третья волна: 2,5."
		&"shield":
			extra += " Отражённые снаряды обычно наносят 50% исходного урона."
	var summary := "Урон: %s · %s" % [damage, WEAPON_EFFECTS.get(data.id, "")]
	if detailed:
		return [data.display_name, "%s\n%s\nПерезарядка: %s с." % [summary, extra, _number(data.cooldown)]]
	return [data.display_name, "%s\nAlt — подробнее" % summary]


func _number(value: float) -> String:
	return str(snappedf(value, 0.01)).replace(".", ",")
