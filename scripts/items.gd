extends RefCounted
## OpenBound battle items (Item.cs, NetworkObjectParameters.cs, Language.cs).
## Catalog only: match.gd applies the rules, the HUD and the menu read it.
## Copyright (C) 2020, Carlos H.M.S.; reference logic GPL-3.0-or-later.

# Item.ItemPresets order: 2-slot items first, then 1-slot items.
const ORDER := ["dual", "dual_plus", "thunder", "energy_up_2", "team_teleport", "teleport",
	"blood", "bunge_shot", "power_up", "change_wind", "energy_up_1"]
const MAX_SLOTS := 6
# Costs are the delay column of the original itemdata.dat (ADR-076); Teleport,
# Dual+, Energy Up 2, Change Wind and Bunge Shot differ from the C# constants.
# Delay = cost ÷ 7.5, converted once in delay_units.gd.
const DelayUnits = preload("res://scripts/delay_units.gd")
# Parameter.TextColorItem*.
const CATEGORY_COLORS := {"red": Color8(156, 56, 16), "green": Color8(98, 149, 74),
	"blue": Color8(82, 121, 164), "purple": Color8(131, 105, 131)}
const DEFAULT_LOADOUT := ["dual", "teleport", "power_up", "energy_up_1"]
# Client values (ADR-186): 4cc5c0 heals 15/25%, +5% on organic bodies;
# 45f840 adds 20% for Blood or Power Up.
const ENERGY_UP_1 := 15.0
const ENERGY_UP_2 := 25.0
const ENERGY_UP_EXTRA := 5.0
const BLOOD_ATTACK := 20.0
const BLOOD_HEALTH := 8.0
const POWER_UP_ATTACK := 20.0
# 45f840: share of the damage outside the bright arc of the crosshair.
const OFF_ZONE_PERCENT := 80
const BUNGE_SHOT_DIG := 25.0
const CHANGE_WIND_DEGREES := 180
# TeleportationBeacon: mass 10 against the 14 of every shell (Combat.SHELL_MASS;
# speed is force × 100 / mass) and wind influence 0.
const BEACON_SPEED := 14.0 / 10.0
const BEACON_WIND := 0.0
# Mobile.ShootWithModifiers: the second shot starts 1 s after the last spawn.
const DUAL_WAIT := 1.0

# Descriptions follow the I18n rule: Portuguese source, English in locales/en.gd.
# Behaviour is data: "effect" (instant: heal, health_cost, turn_wind) and "shot"
# (second_volley, beacon, electric) are applied by item_effects.gd; "attack" and
# "dig" add to the owner for this turn's shot.
const DEFINITIONS := {
	"dual": {"name": "Dual", "file": "Dual", "slots": 2, "category": "red", "cost": 600, "turn": true, "shot": "second_volley",
		"description": "O mobile dispara dois projéteis iguais. Não é possível\nusar o SS neste turno. O efeito acaba com o turno."},
	"dual_plus": {"name": "Dual+", "file": "DualPlus", "slots": 2, "category": "red", "cost": 250, "turn": true, "shot": "second_volley", "mixed": true,
		"description": "O mobile dispara dois projéteis diferentes; o primeiro\né sempre o selecionado. Não é possível usar o SS neste\nturno. O efeito acaba com o turno."},
	"thunder": {"name": "Thunder", "file": "Thunder", "slots": 2, "category": "red", "cost": 200, "turn": true, "shot": "electric",
		"description": "Dá a cada tiro a propriedade do trovão. Não acumula com\no trovão do clima. Não é possível usar o SS neste\nturno. O efeito acaba com o turno."},
	"energy_up_2": {"name": "Energy Up 2", "file": "EnergyUp2", "slots": 2, "category": "green", "cost": 300, "turn": false, "effect": "heal", "heal_percent": ENERGY_UP_2,
		"description": "Recupera 25% da energia máxima do mobile, ou 30% no\nTrico, Boomer, Ice, Turtle, Grub e Dragon. Não repõe o\nescudo."},
	# Without a standing ally (always so in the 1×1): only the delay, flames and sound.
	"team_teleport": {"name": "Team Teleport", "file": "TeamTeleport", "slots": 2, "category": "purple", "cost": 50, "turn": false, "effect": "ally_swap",
		"description": "Troca de posição com o aliado mais ferido (energia\nrestante), exceto você. Escudos não contam."},
	"teleport": {"name": "Teleport", "file": "Teleport", "slots": 2, "category": "purple", "cost": 100, "turn": true, "shot": "beacon",
		"description": "Transforma o projétil em um sinalizador. O mobile é\nteleportado para o ponto em que ele tocar o chão. O\nefeito acaba com o turno."},
	"blood": {"name": "Blood", "file": "Blood", "slots": 1, "category": "red", "cost": 0, "turn": true, "effect": "health_cost", "health_cost": BLOOD_HEALTH, "attack": BLOOD_ATTACK,
		"description": "Troca 8% da energia do mobile por 20% a mais de força no\nprojétil. Não pode zerar a energia. Não é possível usar\no SS neste turno. O efeito acaba com o turno."},
	"bunge_shot": {"name": "Bunge Shot", "file": "BungeShot", "slots": 1, "category": "red", "cost": 50, "turn": true, "dig": BUNGE_SHOT_DIG,
		"description": "Aumenta em 25% o alcance da explosão: o dano vai mais\nlonge e destrói mais terreno."},
	"power_up": {"name": "Power Up", "file": "PowerUp", "slots": 1, "category": "red", "cost": 150, "turn": true, "attack": POWER_UP_ATTACK,
		"description": "Aumenta o poder destrutivo do projétil: 20% a mais de\ndano no próximo tiro."},
	"change_wind": {"name": "Change Wind", "file": "ChangeWind", "slots": 1, "category": "blue", "cost": 150, "turn": false, "effect": "turn_wind", "wind_degrees": CHANGE_WIND_DEGREES,
		"description": "Inverte na hora a direção do vento."},
	"energy_up_1": {"name": "Energy Up 1", "file": "EnergyUp1", "slots": 1, "category": "green", "cost": 100, "turn": false, "effect": "heal", "heal_percent": ENERGY_UP_1,
		"description": "Recupera 15% da energia máxima do mobile, ou 20% no\nTrico, Boomer, Ice, Turtle, Grub e Dragon. Não repõe o\nescudo."},
}

static func has_id(id: String) -> bool:
	return DEFINITIONS.has(id)

static func definition(id: String) -> Dictionary:
	return DEFINITIONS[id]

static func slots(id: String) -> int:
	return int(DEFINITIONS[id].slots)

## MatchManager.ComputePlayerItem with the allocated ItemDelay, in prototype delay units.
static func delay(id: String, reduction: int = 0) -> float:
	return DelayUnits.from_original(int(DEFINITIONS[id].cost), reduction)

static func color(id: String) -> Color:
	return CATEGORY_COLORS[DEFINITIONS[id].category]

## Owner.Attack added for the turn (Projectile.CalculateDamage multiplier).
static func attack(id: String) -> float:
	return float(DEFINITIONS[id].get("attack", 0.0)) if DEFINITIONS.has(id) else 0.0

## Owner.Dig added for the turn (crater radius multiplier).
static func dig(id: String) -> float:
	return float(DEFINITIONS[id].get("dig", 0.0)) if DEFINITIONS.has(id) else 0.0

## 45f840: damage percent of the current shot, from its aim zone and its item.
static func percent(actor: Dictionary) -> int:
	var base := 100 if bool(actor.get("true_aim", true)) else OFF_ZONE_PERCENT
	return base + int(base * attack(str(actor.get("turn_item", ""))) / 100.0)

## Bunge widens the blast before damage and crater (42d6aa). Only for shells of
## 42bbb0/42f4b0/4305c0; mines and rays keep their reach.
static func blast_dimension(actor: Dictionary, dimension: int) -> int:
	return dimension + int(dimension * dig(str(actor.get("turn_item", ""))) / 100.0)

static func used_slots(loadout: Array) -> int:
	var total := 0
	for id in loadout:
		total += slots(id)
	return total

## EquippedButtonBar.AddItemIntoBarAction: unknown ids dropped, 6 slots at most.
static func sanitize(loadout: Array) -> Array:
	var result: Array = []
	var total := 0
	for id in loadout:
		if not id is String or not has_id(id):
			continue
		if total + slots(id) > MAX_SLOTS:
			continue
		result.append(id)
		total += slots(id)
	return result
