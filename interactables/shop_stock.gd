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

	var potion_slot := stands.get_node("Potion") as ShopWeaponSlot
	var potion: PotionData = GameState.POTIONS.pick_random()
	var potion_price := offering_price if offering_price >= 0 else maxi(potion.price, price_floor)
	potion_slot.setup_potion(potion, potion_price)
	var weapon_slot := stands.get_node("Weapon") as ShopWeaponSlot
	if not regular.is_empty():
		var weapon: WeaponData = regular.pop_back()
		weapon_slot.setup(weapon, maxi(_weapon_price(weapon.id), price_floor))
	var other_slot := stands.get_node("Alternate") as ShopWeaponSlot
	if not regular.is_empty():
		var alternate: WeaponData = regular.pop_back()
		other_slot.setup(alternate, maxi(_weapon_price(alternate.id), price_floor))


static func _weapon_price(id: StringName) -> int:
	for index in range(PRICE_TIERS.size()):
		if id in PRICE_TIERS[index]:
			return PRICES[index]
	return PRICES[0]
