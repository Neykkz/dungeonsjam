extends HealthComponent


func take_damage(amount: float, source: Node = null) -> void:
	if amount > 0.0:
		super.take_damage(health, source)
