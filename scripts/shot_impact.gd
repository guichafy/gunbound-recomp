extends RefCounted
## Thor's Hammer 41da80. Material triples are identical in the pinned DAT.
## The material catalog is also used by JEWEL, which has its own damage rules.
const Materials = preload("res://scripts/jewel_combat.gd")
const Ice = preload("res://scripts/ice_effects.gd")
const Physics = preload("res://scripts/classic_ballistics.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Items = preload("res://scripts/items.gd")

# Divisors passed by MainAction or the child/mine spawner. These only
# divide the attribute additions. ASate SS passes 8 even with six children.
const DIVISORS := {
	3: [1,1,1], 4: [1,2,1], 5: [1,3,1], 7: [3,2,1], 9: [1,1,1],
	10: [1,3,8], 11: [1,1,1], 12: [1,2,1], 14: [1,4,5], 15: [3,5,8],
}

static func active(shell: Dictionary) -> bool:
	var id := int(shell.get("vehicle",0))
	var weapon := int(shell.get("weapon",-1))
	if not DIVISORS.has(id) or weapon < 0 or bool(shell.get("beacon",false)):
		return false
	# Armor T1 and the Ice status shots have their own initializers.
	if id == 4 and weapon == 0 or id == 11 and weapon != 0:
		return false
	if id == 7 and weapon != 0:
		return bool(shell.get("raon_mine",false))
	if id in [10,15] or id == 14 and weapon == 2:
		return bool(shell.get("child",false))
	return true

static func prepare(shell: Dictionary, actor: Dictionary) -> void:
	if not active(shell):
		return
	var id := int(shell.vehicle)
	var weapon := int(shell.weapon)
	var row: Dictionary = Materials.catalog.weapons[str(id)][weapon]
	var divisor: int = DIVISORS[id][weapon]
	var power := int(row.power[0]) + Physics.quot(3 * Attributes.points(actor,Attributes.ATTACK), divisor)
	var dimension := int(row.dimension[0]) + Physics.quot(Physics.quot(Attributes.points(actor,Attributes.DIG),2), divisor)
	if id == 9 and weapon == 2:
		# 490820 only creates the repulsion crystal.
		power = 0
		dimension = 0
	elif id == 12 and weapon == 2 and bool(shell.get("child",false)):
		# 432850 scales all three material cells after initialization.
		power = Physics.quot(power * 70, 100)
		dimension = Physics.quot(dimension * 60, 100)
	if bool(shell.get("raon_mine",false)):
		# 4375f0/437870 ignore Bunge. The wider crater stays as an adaptation.
		shell.impact_crater_percent = 100 + int(Items.dig(str(actor.get("turn_item",""))))
	else:
		dimension = Items.blast_dimension(actor, dimension)
	shell.damage = power
	shell.impact_dimension = dimension
	shell.blast_radius = dimension * 0.5
	shell.impact_percent = Items.percent(actor)

static func parameters(shell: Dictionary, actor: Dictionary) -> Dictionary:
	if not shell.has("impact_dimension"):
		prepare(shell, actor)
	var id := int(shell.vehicle)
	var weapon := int(shell.weapon)
	var row: Dictionary = Materials.catalog.weapons[str(id)][weapon]
	var power := int(shell.damage)
	var dimension := int(shell.impact_dimension)
	var force := int(shell.get("native_force",0))
	if id == 5 and weapon == 2 and bool(shell.get("child",false)):
		# 4acd10 -> 431d90 -> 40ab20. New blast, base/item percent only.
		power = Physics.quot(power,2)
		dimension = Physics.quot(dimension,2)
		force = 0
	return {"power":power, "dimension":dimension, "aspect":int(row.aspect[0]),
		"flags":Ice.attack_mask(id,weapon), "weather_bonus":force, "percent":int(shell.impact_percent)}
