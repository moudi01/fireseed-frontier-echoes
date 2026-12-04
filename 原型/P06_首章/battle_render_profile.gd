extends RefCounted

const BASE_AMBIENT := Color("aabec3")
const BASE_KEY := Color("ffe6bb")
const BATTLE_AMBIENT := Color("a3b9c4")
const BATTLE_KEY := Color("ffdfb5")
const BATTLE_RIM := Color("b8d9fc")


static func configure(environment: Environment, key: DirectionalLight3D, rim: DirectionalLight3D,
		active: bool) -> void:
	environment.ambient_light_color = BATTLE_AMBIENT if active else BASE_AMBIENT
	environment.ambient_light_energy = 0.52 if active else 0.65
	key.rotation_degrees = Vector3(-51, -42, 0) if active else Vector3(-54, -37, 0)
	key.light_color = BATTLE_KEY if active else BASE_KEY
	key.light_energy = 1.06 if active else 0.95
	rim.rotation_degrees = Vector3(-24, 144, 0)
	rim.light_color = BATTLE_RIM
	rim.light_energy = 0.30
	rim.light_specular = 0.30
	rim.visible = active
