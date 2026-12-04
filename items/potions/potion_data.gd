class_name PotionData
extends Resource

enum Kind { HEALING, SPEED, STRENGTH }

@export var kind: Kind
@export var display_name: String
@export var description: String
@export var texture: Texture2D
@export var price: int = 5
@export var amount: float
@export var duration: float
