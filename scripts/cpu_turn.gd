extends RefCounted
## CPU turn in the scene (REQ-32, ADR-053/070): starts the aim search on a
## worker thread over a snapshot, waits the presentation delay, then fires.
## The plan only appears when the search is done and the wait is over.
## ADR-168: before aiming it may use an Energy Up and walk (CpuTactics, on
## its own worker search); after aiming it may use a shot item.

const TurnActions = preload("res://scripts/turn_actions.gd")
const Match = preload("res://scripts/match.gd")
const CpuTactics = preload("res://scripts/cpu_tactics.gd")
# Pause before the CPU acts on a new turn, and between choosing and firing.
const TURN_WAIT := 1.1
const CHARGE_WAIT := 0.75

var actions: TurnActions
var plan: Dictionary = {}
var search: Dictionary = {}
var task := -1
var wait := 0.0
# Movement step of the turn: "" not started, "search", "walk", "done".
var stage := ""
var walk_target := NAN

## The CPU has chosen its shot and is charging it on screen.
func charging(model) -> bool:
	return model.phase == Match.PHASE_AIM and model.is_cpu(model.active) and not plan.is_empty()

## Weapon shown for the CPU: the chosen plan, else `fallback`.
func weapon(fallback: int = 0) -> int:
	return int(plan.get("weapon", fallback))

func begin_turn() -> void:
	plan.clear()
	discard()
	stage = ""
	walk_target = NAN
	wait = TURN_WAIT

func tick(model, delta: float) -> void:
	if not model.is_cpu(model.active) or not model.can_act(model.active):
		return
	if actions != null and not actions.available():
		begin_turn()
	if actions == null and stage != "":
		# A discarded turn restarts from the item check (used items stay used).
		stage = ""
	if stage == "":
		# The search starts on the first frame and runs during TURN_WAIT.
		actions = TurnActions.new(model, model.active, Match.Config.CPU)
		var heal := CpuTactics.heal_slot(model)
		if heal >= 0:
			actions.use_item(heal)
		start_move(model)
	wait -= delta
	if stage == "search":
		if task < 0:
			start_move(model)
		elif wait <= 0.0 and WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1
			walk_target = CpuTactics.finish_move(model, search)
			search = {}
			stage = "walk"
		return
	if stage == "walk":
		var direction := CpuTactics.walk_direction(model, walk_target)
		var before := float(model.actors[model.active].pos.x)
		if direction != 0.0:
			var step := minf(delta, absf(walk_target - before) / 60.0)
			actions.move(direction, maxf(step, 0.0001))
		if direction == 0.0 or is_equal_approx(before, float(model.actors[model.active].pos.x)):
			stage = "done"
		return
	if plan.is_empty() and search.is_empty():
		start(model)
	if wait > 0.0:
		return
	if plan.is_empty():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1
			plan = model.finish_cpu_plan(search)
			search = {}
			var item := CpuTactics.attack_slot(model, plan)
			if item >= 0:
				actions.use_item(item)
			wait = CHARGE_WAIT
	else:
		actions.fire(plan.angle, plan.power, plan.weapon)
		plan.clear()

func start_move(model) -> void:
	search = CpuTactics.begin_move(model)
	if search.is_empty():
		stage = "done"
		start(model)
		return
	stage = "search"
	var pending := search
	task = WorkerThreadPool.add_task(func(): CpuTactics.search_move(pending), false, "CPU move search")

func start(model) -> void:
	if not model.is_cpu(model.active) or not model.can_act(model.active):
		return
	if actions == null:
		actions = TurnActions.new(model, model.active, Match.Config.CPU)
	search = CpuTactics.begin_aim(model)
	var pending := search
	task = WorkerThreadPool.add_task(func(): Match.search_cpu_plan(pending), false, "CPU aim search")

## A running search only reads its own snapshot; wait for it before dropping it.
func discard() -> void:
	actions = null
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	search = {}

func reset() -> void:
	plan.clear()
	discard()
	stage = ""
	walk_target = NAN
