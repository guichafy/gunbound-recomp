extends "res://tests/support/suite.gd"
## Two local inputs, no scene or CPU planner in the replay path.
const Model = preload("res://scripts/match.gd")
const Config = preload("res://scripts/match_config.gd")
const Actions = preload("res://scripts/turn_actions.gd")
const CpuTurn = preload("res://scripts/cpu_turn.gd")
const Snapshot = preload("res://scripts/flight_snapshot.gd")

func state(model) -> Dictionary:
	return {
		"actors": model.actors.duplicate(true), "order": model.current_order(), "turn": model.total_turns,
		"active": model.active, "phase": model.phase, "winner": model.winner,
		"clock": model.clock, "time": model.turn_time, "movement": model.movement_left,
		"ticks": model.spark_tick, "thinking": model.cpu_thinking, "shots": model.last_shots.duplicate(true),
		"events": model.events.duplicate(true), "commands": model.next_command.duplicate(),
		"rng": model.rng.state, "wind": model.wind, "weather": model.weather.queue.duplicate(true),
		"weather_rng": [model.weather.crt_seed, model.weather.random_cursor],
		"jewel": model.jewel_state.duplicate(true), "cells": model.terrain.cells.duplicate(),
		"native": model.terrain.native_cells.duplicate(),
	}

func locals(mode: String) -> Dictionary:
	return Config.resolve(Config.participant(2, Config.LOCAL), Config.participant(1, Config.LOCAL),
		{"mode": mode, "seed": 46})

func replay(config: Dictionary, turns: Array) -> Array:
	var model := Model.new()
	check(model.start_config(config), "Resolved configuration starts")
	var history := [state(model)]
	for turn in turns:
		var input := Actions.new(model, turn.actor)
		for action in turn.actions:
			check(input.submit(input.command(action)), "Local command accepted %s" % str(action))
		for frame in 1500:
			model.tick(Model.Combat.STEP)
			if model.phase in [Model.PHASE_AIM, Model.PHASE_FINISHED]:
				break
		check(model.phase == Model.PHASE_AIM, "Shot resolves in bounded time")
		history.append(state(model))
		model.events.clear()
	return history

func check_replay(mode: String) -> void:
	var setup := locals(mode)
	var turns := [
		{"actor": 0, "actions": [["fire", 23.0, 84.1492, 2]]},
		{"actor": 1, "actions": [["fire", 45.10946, 64.16304, 2]]},
	]
	if mode == "jewel":
		turns[0].actions = [["flip"], ["fire", 24.72394, 11.1492, 2]]
		turns[1].actions = [["fire", 39.10946, 59.16304, 2]]
	var first := replay(setup, turns)
	var second := replay(setup, turns)
	check(first == second, mode + " replay matches events, RNG, order, actors, terrain and scores")
	check(first[0].cells != first[2].cells, mode + " replay changes terrain")
	if mode == "solo":
		check(first[2].actors[0].hp < first[0].actors[0].hp, "SOLO replay includes damage")
	else:
		check(first[2].jewel.scores != first[0].jewel.scores, "JEWEL replay includes points")

func check_order() -> void:
	var setup := locals("solo")
	var model := Model.new()
	model.start_config(setup)
	var a := Actions.new(model, 0)
	var b := Actions.new(model, 1)
	var first := a.command(["flip"])
	var before := state(model)
	var gap := first.duplicate()
	gap.sequence += 1
	check(not a.submit(gap) and not b.submit(first) and not b.flip(), "No gap, wrong author or out-of-turn action")
	check(not a.submit({}) and not a.submit(a.command(["fire", "30", 50, 0])), "Bad payload rejected")
	check(before == state(model), "Rejected input leaves the complete session untouched")
	check(a.submit(first), "Missing command still accepted")
	var duplicate := Actions.new(model, 0)
	before = state(model)
	check(not duplicate.submit(first) and before == state(model), "Duplicate rejected across handles")
	check(a.pass_turn() and model.next_command == [0,0], "Pass opens a fresh sequence")
	var current := Actions.new(model, 1)
	check(current.pass_turn(), "Second local controller passes")
	before = state(model)
	check(not Actions.new(model, 0).submit(first) and before == state(model), "Delayed command rejected on later turn")
	model.start_config(setup)
	before = state(model)
	var restarted := Actions.new(model, 0)
	check(not a.flip() and not restarted.submit(first) and before == state(model), "Same seed, actor, turn and sequence cannot revive an old session")
	check(restarted.flip(), "Restart accepts a fresh command")

func check_policies() -> void:
	var pilot := {"items": ["dual"], "equipment": {"0": "head"}, "attributes": [1, 2], "bonuses": [3, -1]}
	var setup := Config.resolve(Config.participant(2, Config.CPU), Config.participant(1, Config.LOCAL, pilot),
		{"mode": "jewel", "seed": 46, "opening": 1, "map_id": ""})
	pilot.items.clear()
	pilot.equipment.clear()
	pilot.attributes.clear()
	pilot.bonuses.clear()
	var model := Model.new()
	model.start_config(setup)
	var local := Actions.new(model, 1)
	var cpu := CpuTurn.new()
	var before := state(model)
	cpu.tick(model, 1.0)
	check(cpu.task == -1 and before == state(model), "Worker ignores local slot 1")
	check(model.actors[1].attributes.slice(0, 2) == [4, 1] and setup.participants[1].equipment == {"0":"head"}, "Pilot values and signed bonuses copied")
	check(local.use_item(0) and model.actors[1].items[0].used, "Second participant owns a working inventory")
	model.tick(4.25)
	check(local.fire(35, 50, 0) and model.shot_elapsed == 4, "Second local actor pays actual time")
	model.start_config(setup)
	check(not model.actors[1].items[0].used, "Configuration can be reused after item consumption")
	model.kill_by_fall(0)
	check(model.actors[0].jewel_respawn_turn == model.total_turns + 2, "CPU auto-return works in slot zero")
	model.start_config(setup)
	Actions.new(model, 1).pass_turn()
	var automatic := Actions.new(model, 0, Config.CPU)
	check(automatic.available() and not Actions.new(model, 0).available(), "Controller identity independent of actor index")
	var plan := model.begin_cpu_plan()
	model.tick(4.25)
	check(model.turn_time == Model.TURN_TIME, "CPU search freezes slot zero")
	model.finish_cpu_plan(plan)
	model.tick(4.25)
	check(automatic.fire(35, 50, 0) and model.shot_elapsed == Model.TurnTable.CPU_THINK_SECONDS, "Fixed CPU cost follows controller")
	model.start_config(setup)
	Actions.new(model, 1).pass_turn()
	var unfinished := model.begin_cpu_plan()
	model.start_config(setup)
	Actions.new(model, 1).pass_turn()
	before = state(model)
	check(model.finish_cpu_plan(unfinished).is_empty() and before == state(model), "Old CPU completion cannot consume RNG")

func check_returns() -> void:
	var setup := locals("jewel")
	var model := Model.new()
	model.start_config(setup)
	var b := Actions.new(model, 1)
	model.kill_by_fall(1)
	check(model.actors[1].jewel_respawn_turn == -1, "Local slot 1 waits for a manual selection")
	var choice := b.command(["respawn", 1200.5])
	var before := state(model)
	check(not b.choose_respawn(NAN) and not b.pass_turn() and state(model) == before, "Waiting actor rejects malformed return and normal actions")
	check(b.submit(choice) and model.actors[1].jewel_respawn_x == 1200, "Return is allowed during opponent's turn")
	before = state(model)
	check(not b.submit(choice) and not b.choose_respawn(800) and before == state(model), "Single return per fall")
	model.start_config(setup)
	model.kill_by_fall(1)
	before = state(model)
	check(not Actions.new(model, 1).submit(choice) and before == state(model), "Rematch rejects a previous return")
	var delayed := Actions.new(model, 1).command(["respawn", 920])
	Actions.new(model, 0).pass_turn()
	model.tick(Model.Combat.STEP)
	before = state(model)
	check(not Actions.new(model, 1).submit(delayed) and state(model) == before, "Return must belong to current turn")
	var snapshot = Snapshot.capture(model)
	snapshot.controllers[1] = Config.CPU
	check(not model.is_cpu(1) and snapshot.total_turns == model.total_turns, "Prediction owns its policy copy")

func run() -> void:
	check_replay("solo")
	check_replay("jewel")
	check_order()
	check_policies()
	check_returns()
	finish("MATCH SESSIONS CHECKS")
