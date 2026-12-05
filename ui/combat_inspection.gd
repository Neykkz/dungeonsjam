extends PanelContainer

const WEAPON_RANGE := 64.0
const ENEMY_RANGE := 104.0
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
const ENEMIES := {
	"slime": ["Слизень", "1", "Кусает вблизи.", "Перед укусом замирает, затем делает короткий выпад."],
	"ghost": ["Призрак", "1", "Налетает сквозь препятствия.", "Уязвим после атаки. Используйте паузу, пока он восстанавливается."],
	"fire_mage": ["Огненный маг", "2", "Бросает огненный шар.", "Долго заряжает бросок. Огненный шар можно отбить щитом."],
	"red_mage": ["Ледяной маг", "1", "Бросает замедляющие сосульки.", "Повторное попадание замораживает. Между атаками можно сблизиться."],
	"spider": ["Паук", "1", "Кусает и стреляет паутиной.", "Уязвим на полу. Паутина замедляет героя."],
	"thread_spider": ["Паук-ткач", "1", "Натягивает нить и делает рывок.", "Отойдите с линии нити, когда паук готовится к рывку."],
	"excalibur_knight": ["Рыцарь Экскалибура", "1", "Атакует выпадами и волной.", "Готовится перед выпадом. Уходите в сторону от линии атаки."],
	"eye_boss": ["Глаз", "2", "Бьёт, делает рывки и призывает глаза.", "Удар и рывок наносят 2 урона. Призванные глаза атакуют отдельно."],
	"skull_boss": ["Череп", "2", "Бьёт по площади и выпускает снаряды.", "В начале боя неуязвим. Покидайте область удара и уклоняйтесь от залпов."],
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
	var target := _nearest(&"weapon_pickup", WEAPON_RANGE)
	if target == null:
		target = _nearest(&"enemies", ENEMY_RANGE)
	if target == null:
		hide()
		return
	var detailed := Input.is_physical_key_pressed(KEY_ALT)
	var info := _weapon_info(target.weapon_data, detailed) if target is WeaponPickup else _enemy_info(target, detailed)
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


func _nearest(group: StringName, distance_limit: float) -> Node2D:
	var closest: Node2D
	var distance_squared := distance_limit * distance_limit
	for node in get_tree().get_nodes_in_group(group):
		var candidate := node as Node2D
		if candidate == null or not candidate.is_visible_in_tree() or candidate.is_queued_for_deletion():
			continue
		var distance := hero.global_position.distance_squared_to(candidate.global_position)
		if distance > distance_squared:
			continue
		if candidate is WeaponPickup:
			if not candidate.can_inspect():
				continue
		else:
			var health := candidate.get_node_or_null("HealthComponent") as HealthComponent
			if health == null or health.is_dead or not ENEMIES.has(candidate.scene_file_path.get_file().get_basename()):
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


func _enemy_info(target: Node2D, detailed: bool) -> Array[String]:
	var entry: Array = ENEMIES[target.scene_file_path.get_file().get_basename()]
	if target.get("is_boss") == true and entry[0] == "Слизень":
		entry = ["Король слизней", "2", "Бьёт по площади.", "Перед ударом долго замахивается. Отойдите от него до удара."]
	var summary := "Урон: %s · %s" % [entry[1], entry[2]]
	if detailed:
		var health := target.get_node("HealthComponent") as HealthComponent
		return [entry[0], "%s\n%s\nЗдоровье: %s / %s" % [
			summary, entry[3], _number(health.health), _number(health.max_health),
		]]
	return [entry[0], "%s\nAlt — подробнее" % summary]


func _number(value: float) -> String:
	return str(snappedf(value, 0.01)).replace(".", ",")
