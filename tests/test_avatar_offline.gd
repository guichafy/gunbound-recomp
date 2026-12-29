extends "res://tests/support/suite.gd"
## Expectations fixed from the Ghidra/XFS audit, not catalog eligibility helpers.
const PATH := "res://.tools/avatar-offline-test.json"
const BAD := "res://.tools/no-offline-save-directory/profile.json"
const Profile = preload("res://scripts/profile.gd")
const Model = preload("res://scripts/avatar_shop_model.gd")
func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var expected: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/offline_avatar_keys.json"))
	var p = Profile.new(PATH)
	var before: Dictionary = p.snapshot()
	check(p.has_method("grant_offline_avatars"),"Offline grant exists")
	if p.has_method("grant_offline_avatars"):
		check(p.grant_offline_avatars(),"New profile receives grant")
		check(p.owned.size()==74,"Exactly 67 additions to seven defaults")
		for key in expected:
			check(p.owns(key),"Audited native piece granted: "+str(key))
		check(p.gold==before.shop.gold and p.cash==before.shop.cash and p.equipped_set()==before.shop.equipped["0"],"Grant changes neither wallet nor equipment")
		var saved := FileAccess.get_file_as_string(PATH)
		check(p.grant_offline_avatars() and FileAccess.get_file_as_string(PATH)==saved,"Grant is idempotent without rewriting save")
		var q = Profile.new(PATH)
		q.load_profile()
		check(q.owned==p.owned,"All granted pieces survive reload")
		p = Profile.new(PATH)
		p.gold=4321
		p.cash=765
		p.xp=812
		p.matches=7
		p.wins=2
		p.owned.append("xfs:0:0:1")
		check(p.equip("xfs:0:0:1"),"Existing save has purchased outfit")
		q = Profile.new(PATH)
		q.load_profile()
		check(q.grant_offline_avatars() and q.owned.size()==75 and q.gold==4321 and q.cash==765 and q.xp==812 and q.matches==7 and q.wins==2 and q.equipped_set()["0"]=="xfs:0:0:1","Existing profile receives only the missing pieces")
		var failed = Profile.new(BAD)
		var snapshot: Dictionary = failed.snapshot()
		check(not failed.grant_offline_avatars() and failed.snapshot()==snapshot,"Failed grant rolls back ownership and wallet")
		var corrupt_path := "res://.tools/avatar-offline-corrupt.json"
		var file := FileAccess.open(corrupt_path,FileAccess.WRITE)
		file.store_string("invalid profile JSON")
		file.close()
		var corrupt = Profile.new(corrupt_path)
		corrupt.load_profile()
		check(not corrupt.grant_offline_avatars() and FileAccess.get_file_as_string(corrupt_path)=="invalid profile JSON" and corrupt.owned.size()==7,"Automatic grant never overwrites an unreadable existing profile")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))
		for key in ["xfs:0:1:61","xfs:2:3:84","xfs:2:3:163"]:
			check(not q.owns(key),"Source art gap remains excluded: "+key)
		p.load_profile()
	check_gender_store(p)
	await check_scene()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	finish("OFFLINE AVATAR CHECKS")

func check_gender_store(p) -> void:
	var shop = Model.new(p)
	var seen := {}
	for wearer in [0,1]:
		p.gender=wearer
		shop.reset_preview()
		for category in range(4):
			shop.filter(category,"",false)
			var count := 0
			for page in range(shop.last_page):
				for item in shop.filter(category,"",false,page):
					check(int(item.gender) in [wearer,2],"Store card fits the pilot %d: %s" % [wearer,item.key])
					seen[item.key]=true
					count+=1
			check(count==[[76,74,36,167],[80,77,36,167]][wearer][category],"Full category for pilot %d including offline pieces: %d" % [wearer,category])
			for page in range(ceili(count/9.0)):
				for item in shop.filter(category,"",true,page):
					check(int(item.gender) in [wearer,2],"Owned card fits the pilot %d: %s" % [wearer,item.key])
	check(seen.size()==546,"Both stores together still reach all 479 sale and 67 offline pieces")
	p.gender=0
	shop.reset_preview()
	var old: Dictionary = p.snapshot()
	for owned_only in [false,true]:
		shop.inventory=owned_only
		check(not shop.select("xfs:1:0:77") and shop.selected_key.is_empty() and p.snapshot()==old,"Other-gender piece is refused without touching the profile")
	shop.inventory=false
	check(not p.equip("xfs:1:0:77") and p.snapshot()==old,"Owned other-gender piece never switches the pilot")
	p.cash=2000
	check(shop.select("xfs:0:0:2") and shop.try_selected() and shop.preview["0"]=="xfs:0:0:2" and p.equipped_set()==old.shop.equipped["0"],"Unowned Try stays a temporary preview")
	shop.reset_preview()
	check(shop.preview==p.equipped_set(),"Laundry restores saved outfit")
	var saved: Dictionary = p.snapshot()
	p.path=BAD
	check(shop.select("xfs:0:0:73") and not shop.try_selected() and p.snapshot()==saved and shop.preview==p.equipped_set(),"Failed dress preserves profile and preview")
	p.path=PATH
	check(shop.try_selected() and p.gender==0 and p.equipped_set()["0"]=="xfs:0:0:73","Owned Skeleton head dresses the male pilot")
	shop.reset_preview()

func fits(view, wearer: int) -> bool:
	return view.inventory_rows.get_children().all(func(row): return int(row.item.gender) in [wearer,2])

func check_scene() -> void:
	const SCENE_PATH := "res://.tools/avatar-offline-scene.json"
	for path in [SCENE_PATH,SCENE_PATH.get_basename()+"-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var scene=load("res://scenes/main.tscn").instantiate()
	scene.profile=Profile.new(SCENE_PATH)
	root.size=Vector2i(1280,800)
	root.add_child(scene)
	scene.set_process(false)
	scene.sound.muted=true
	scene.show_shop()
	await process_frame
	var view=scene.shop
	var p=scene.profile
	check(p.owns("xfs:1:0:77") and p.owns("xfs:0:0:73"),"App startup grants both genders")
	check(view.inventory_count()==58 and fits(view,0),"Male inventory lists only male and shared pieces")
	check(view.inventory_rows.get_node_or_null("Owned_xfs_1_0_77")==null,"Female Skeleton is absent from the male inventory")
	var before: Dictionary = p.snapshot()
	view.equip_inventory("xfs:1:0:77")
	check(p.snapshot()==before and view.model.preview==p.equipped_set(),"Other-gender piece cannot switch the pilot from the inventory")
	view.equip_inventory("xfs:0:0:73")
	view.toggle_gender()
	check(p.gender==1 and view.gender_button.text.contains("Feminino"),"Side button switches the pilot")
	check(view.inventory_count()==58 and fits(view,1),"Female inventory lists only female and shared pieces")
	view.refresh(0,view.model.page_for("xfs:1:0:77",0))
	for card in view.cards.get_children():
		if card.item.key=="xfs:1:0:77":
			card.pressed.emit()
			break
	view.try_selected()
	check(p.equipped_set()["0"]=="xfs:1:0:77" and view.model.selected_key=="xfs:1:0:77" and view.try_state=="Vestido","Dressed card stays visible and selected")
	check(view.buy_button.disabled,"Granted item cannot be bought or charged")
	view.equip_inventory("xfs:1:1:74")
	check(p.equipped_set()["1"]=="xfs:1:1:74","Granted body can be dressed from inventory")
	view.toggle_gender()
	check(p.gender==0 and p.equipped_set()["0"]=="xfs:0:0:73","Male outfit survives the round trip")
	view.toggle_gender()
	check(p.gender==1 and p.equipped_set()["1"]=="xfs:1:1:74","Returning to female outfit retains its dressed Skeleton body")
	scene.leave_shop()
	scene.show_menu()
	scene.opening=0
	scene.start_match()
	check(scene.actor_avatars[0]["0"]=="xfs:1:0:77" and scene.actor_avatars[0]["1"]=="xfs:1:1:74","Offline outfit reaches the battle presentation")
	var restored=Profile.new(SCENE_PATH)
	restored.load_profile()
	check(restored.gender==1 and restored.equipped_set()==p.equipped_set(),"Scene dressing survives reload")
	scene.queue_free()
	await process_frame
	for path in [SCENE_PATH,SCENE_PATH.get_basename()+"-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
