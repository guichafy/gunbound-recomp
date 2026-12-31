extends RefCounted
## Objective policy. SOLO remains the default; JEWEL never substitutes team
## alternation for initiative. Native contracts: JEWEL_IMPLEMENTATION.md.
const SOLO := "solo"
const JEWEL := "jewel"

static func normalize(value: String) -> String:
	return JEWEL if value==JEWEL else SOLO

static func setup(model, value: String) -> void:
	model.mode=normalize(value)
	for actor in model.actors:
		actor.jewel_mode=model.mode==JEWEL
		actor.jewel_waiting=false
		actor.jewel_respawn_turn=-1
		actor.jewel_respawn_x=0.0
		actor.jewel_fall_turn=-1
		actor.jewel_shot_ticks=0
		actor.jewel_return_ticks=0
	model.jewel_state=model.JewelRules.initial(model.terrain,int(model.rng.seed)) if model.mode==JEWEL else {}
	if model.mode==JEWEL:model.jewel_state.teams=model.teams.duplicate()

static func fall(model, index: int) -> bool:
	if model.mode!=JEWEL:return false
	var actor: Dictionary=model.actors[index]
	if bool(actor.jewel_waiting):return true
	actor.jewel_fall_turn=model.total_turns
	actor.jewel_waiting=true
	actor.invulnerable=true
	actor.jewel_respawn_turn=-1
	model.events.append({"type":"jewel_waiting","actor":index,"position":actor.pos})
	# Offline CPU chooses its previous X immediately. Human choice stays a
	# map click. The client supplies no offline AI policy for that choice.
	if model.is_cpu(index):choose_respawn(model,index,float(actor.pos.x))
	return true

static func choose_respawn(model, index: int, x: float) -> bool:
	if model.mode != JEWEL or index < 0 or index >= model.actors.size() or not is_finite(x):return false
	if model.phase in [model.PHASE_MENU, model.PHASE_FINISHED]:return false
	var actor: Dictionary=model.actors[index]
	if bool(actor.get("left",false)) or not bool(actor.jewel_waiting) or int(actor.jewel_respawn_turn)>=0:return false
	actor.jewel_respawn_x=clampf(floorf(x),model.WORLD_MARGIN,model.terrain.world_size().x-model.WORLD_MARGIN)
	actor.jewel_respawn_turn=model.total_turns+2
	actor.jewel_return_ticks=model.TurnTable.return_ticks(model,index)
	model.events.append({"type":"jewel_return_selected","actor":index,"position":Vector2(actor.jewel_respawn_x,0)})
	return true

## The pilot left a network match (REQ-LAN-6). SOLO: the mobile is out. JEWEL:
## it never returns to the field, and a team without pilots loses.
static func leave(model, index: int) -> bool:
	if index < 0 or index >= model.actors.size() or model.phase in [model.PHASE_MENU, model.PHASE_FINISHED]:return false
	var actor: Dictionary=model.actors[index]
	if bool(actor.get("left",false)):return false
	actor.left=true
	model.events.append({"type":"left","actor":index,"position":actor.pos})
	# A disconnect during flight earns neither a kill nor a friendly-fire penalty.
	if actor.hp>0 and not model.shot_gold.is_empty():
		model.shot_gold.dead[index]=true
	actor.hp=0
	actor.out=true
	if model.mode!=JEWEL:return true
	actor.jewel_waiting=true
	actor.invulnerable=true
	actor.jewel_respawn_turn=-1
	for team in 2:
		var gone := true
		for other in model.actors.size():
			gone=gone and (int(model.teams[other])!=team or bool(model.actors[other].get("left",false)))
		if gone:_finish(model,1-team)
	return true

static func begin_turn(model) -> void:
	if model.mode!=JEWEL:return
	if model.total_turns>1:model.JewelRules.next_turn(model.jewel_state,model.terrain)
	for index in model.actors.size():
		var actor: Dictionary=model.actors[index]
		if not bool(actor.jewel_waiting) or int(actor.jewel_respawn_turn)<0 or model.total_turns<int(actor.jewel_respawn_turn):continue
		actor.jewel_waiting=false
		actor.invulnerable=false
		actor.jewel_respawn_turn=-1
		actor.hp=actor.max_hp
		actor.shield=actor.max_shield
		# Existing offline support resolver is the declared return/drop bridge.
		actor.pos=Vector2(actor.jewel_respawn_x,0)
		model.events.append({"type":"jewel_return","actor":index,"position":actor.pos})

static func check_end(model) -> bool:
	if model.mode!=JEWEL:return false
	if model.phase==model.PHASE_FINISHED:return true
	var score: Array=model.jewel_state.scores
	if maxi(int(score[0]),int(score[1]))<100:return false
	_finish(model,1 if int(score[1])>int(score[0]) else 0)
	return true

static func _finish(model, winner: int) -> void:
	model.winner=winner
	model.jewel_state.finished=true
	model.phase=model.PHASE_FINISHED
	model.projectiles.clear()
	model.battle_effects.clear()
	model.events.append({"type":"finished","winner":model.winner})
