extends RefCounted

const PRICE_TIERS := [
	[&"wooden_sword", &"shield", &"worm_whip", &"violin"],
	[&"pizza", &"frying_pan", &"baguette_spear"],
	[&"dynamite", &"fork_staff", &"guitar"],
]
const PRICES := [5, 8, 12]


static func fill(
	stands: Node2D, weapons: Array[WeaponData], price_floor: int = 0, offering_price: int = -1
) -> void:
	var regular: Array[WeaponData] = []
	for item in weapons:
		if item != null and not item.story_only and item.id != GameState.equipped_weapon_id:
			regular.append(item)
	regular.shuffle()
	var balance := GameState.coins
	var potion_slot := stands.get_node("Potion") as ShopWeaponSlot
	var potion: PotionData = GameState.POTIONS.pick_random()
	var potion_price := offering_price if offering_price >= 0 else _percentage_price(balance, 20, 30)
	potion_slot.setup_potion(potion, potion_price)
	for slot_name in ["Weapon", "Alternate"]:
		var weapon_slot := stands.get_node(slot_name) as ShopWeaponSlot
		if regular.is_empty():
			weapon_slot.setup(null, 0)
			continue
		var weapon: WeaponData = regular.pop_back()
		var weapon_price := maxi(_weapon_price(weapon.id), price_floor) if offering_price >= 0 \
			else _percentage_price(balance, 60, 80)
		weapon_slot.setup(weapon, weapon_price)


static func _percentage_price(balance: int, minimum: int, maximum: int) -> int:
	return maxi(ceili(balance * randi_range(minimum, maximum) / 100.0), 1)


static func _weapon_price(id: StringName) -> int:
	for index in range(PRICE_TIERS.size()):
		if id in PRICE_TIERS[index]:
			return PRICES[index]
	return PRICES[0]
