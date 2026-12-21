extends "res://tests/support/suite.gd"
const Mobiles = preload("res://scripts/mobiles.gd")
const Match = preload("res://scripts/match.gd")
const Art = preload("res://scripts/battle_art.gd")

func run() -> void:
	for pair in [[4,1,14], [4,2,14], [11,0,13], [7,0,11]]:
		var shells: Array = Mobiles.emission(pair[0],pair[1])
		check(is_equal_approx(float(shells[0].spawn), pair[2] * 0.05), "MainAction tick %s" % str(pair))
	for id in range(1,17):
		for weapon in 3:
			var source: Dictionary = Mobiles.ShotTiming.shot(id,weapon)
			var emitted: Array = Mobiles.emission(id,weapon)
			var cursor := 0
			for group in source.spawn_ticks.size():
				for component in int(source.components_per_spawn[group]):
					check(is_equal_approx(float(emitted[cursor].spawn),int(source.spawn_ticks[group])*0.05) and bool(emitted[cursor].sound) == (component == 0),"48 source contracts: ID%d weapon%d group%d component%d" % [id,weapon,group,component])
					cursor += 1
			check(cursor + (1 if id==16 and weapon==1 else 0) == emitted.size(),"Source count plus explicit Aduka T2 user override ID%d weapon%d" % [id,weapon])
	var boomer := Mobiles.emission(6,1)
	for i in 4:
		check(is_equal_approx(float(boomer[i].spawn),(8+i*2)*0.05),"Boomer four source spawns without double delay")
	var model = Match.new()
	model.start(4,1,42,"", "original", null, ["dual"])
	model.actors[0].ss_lock = 0
	model.use_item(0)
	var dual: Array = model.shot_shells(0,40,60,1)
	var poses: Array = Match.second_volley(dual)
	check(not poses.is_empty() and float(poses[0].time) < float(dual[-1].spawn_at),"Dual starts second pose before source spawn")
	for fps in [30,60,120]:
		for pair in [[1,1,1], [2,1,2], [5,1,1], [6,1,4], [7,1,1], [16,2,3]]:
			model = Match.new()
			model.start(pair[0],1,42,"","original")
			model.actors[0].ss_lock = 0
			model.fire(40,60,pair[1])
			var sounds := 0
			var launches := 0
			for _frame in range(fps*2):
				for event in model.events:
					if event.type == "projectile_launch":
						launches += 1
						if bool(event.get("sound",true)): sounds += 1
				model.events.clear()
				model.tick(1.0/fps)
			check(sounds == pair[2],"%dFPS one audio event per spawn group %s (%d/%d launches)" % [fps,str(pair),sounds,launches])
	model = Match.new()
	model.start(4,1,42,"","original")
	var art = Art.new()
	art.reset(model.actors)
	art.react({"type":"fire","actor":0,"vehicle":4,"weapon":1})
	check(is_equal_approx(float(art.motion[0].recoil), 1.25),"Armor recoil duration follows fire2 EPA")
	check_ss_shade()
	finish("CLASSIC SHOT TIMING CHECKS")

func check_ss_shade() -> void:
	var model = Match.new()
	var art = Art.new()
	# 0x4c30fd..311c, integer alpha from the native counter, before any
	# component of Armor (tick 14) and across Bigfoot's eight emissions.
	var expected := [0,9,19,28,38,48,57,67,76,86,96,105,115,124,134,144,153,163,172,182,192,192]
	for actor in [Match.PLAYER, Match.CPU]:
		model.start(4,1,42,"","original",null,[],[],[],actor,2)
		model.weather.columns.clear()
		model.wind = Vector2.ZERO
		art.reset(model.actors)
		art.tick(model,0.05,true,2,true,2)
		check(art.ss_shade_alpha == 0, "Selecting or charging SS leaves the sky clear")
		model.actors[actor].ss_lock = 1
		check(not model.fire(65,88,2), "Locked SS rejected")
		art.tick(model,0.05)
		check(art.ss_shade_alpha == 0, "Rejected SS leaves the sky clear")
		model.actors[actor].ss_lock = 0
		check(model.fire(65,88,2), "SS accepted for actor %d" % actor)
		for tick in expected.size():
			if tick > 0:
				model.tick(0.05)
			art.tick(model,0.05)
			check(art.ss_shade_alpha == expected[tick], "SS actor %d tick %d" % [actor,tick])
		for step in 240:
			if model.phase != Match.PHASE_FLIGHT:
				break
			model.tick(0.05)
			art.tick(model,0.05)
		check(model.phase == Match.PHASE_SETTLE and art.ss_shade_alpha == 192, "Last SS object starts hold")
		# 0x4c1a78 increments on the removal tick itself. State 5 clears at 20.
		for count in range(2,22):
			model.tick(0.05)
			art.tick(model,0.05)
			check(art.ss_shade_alpha == (192 if count < 20 else 0), "SS hold count %d" % count)
	for weapon in [0,1]:
		model.start(4,1,42,"","original")
		art.reset(model.actors)
		check(model.fire(40,60,weapon), "Normal shot accepted")
		model.tick(0.5)
		art.tick(model,0.5)
		check(art.ss_shade_alpha == 0, "No shade for weapon %d" % weapon)
