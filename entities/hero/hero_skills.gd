extends RefCounted

enum Skill { DASH, GUARD, RAGE }

const ACTIONS: Array[StringName] = [&"skill_first", &"skill_second", &"skill_third"]
const COOLDOWNS: Array[float] = [5.0, 8.0, 9.0]
const TITLES: Array[String] = ["Рывок", "Щит", "Ярость"]
const DESCRIPTIONS: Array[String] = [
	"Резкий бросок по направлению движения или взгляда.",
	"Блокирует урон и мороз на 1,5 секунды.",
	"На 3 секунды даёт +1 к урону. Оружие, рывок и щит восстанавливаются в 1,5 раза быстрее.",
]
const ICONS: Array[Texture2D] = [
	preload("res://assets/ui/skills/arrows.png"),
	preload("res://assets/ui/skills/shield.png"),
	preload("res://assets/ui/skills/rage.png"),
]


static func key_label(index: int) -> String:
	for event in InputMap.action_get_events(ACTIONS[index]):
		if event is InputEventKey:
			var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
			return OS.get_keycode_string(code)
	return "—"
