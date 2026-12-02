extends RefCounted
# mod_a0_slotsoff.gd (2-akkaunt): yadro 4 uyali boʻlsa (fighter.gd da select_slot bor), eski mod_slots.gd ni
# (u 2 uyali yadro uchun yozilgan, "stash" mantiqi) ishdan chiqaradi: ikkalasi birga slot mantiqini buzadi.
# Yangi interfeys plagini: mod_slots4.gd. Yadro 2 uyali boʻlib qaytsa, eski mod_slots.gd avtomatik qayta ishlaydi.
# mod_slots.gd ni Drive'dan oʻchirsangiz (Developer), bu fayl ham kerak emas, ammo zarar qilmaydi.
# Nomi "mod_a0_" bilan boshlanadi: boshqa mod'lardan oldin yuklanadi, ularni 1 kadrdan keyin tekshiradi.

var g


func setup(game) -> void:
	g = game
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		(ml as SceneTree).process_frame.connect(_strip, CONNECT_ONE_SHOT)


func _core4() -> bool:
	var sc = load("res://freefire/fighter.gd")
	if sc == null:
		return false
	for m in sc.get_script_method_list():
		if str(m.get("name", "")) == "select_slot":
			return true
	return false


func _name(m) -> String:
	if m == null:
		return ""
	var s: Variant = m.get_script()
	if s is Script:
		return (s as Script).resource_path.get_file()
	return ""


func _strip() -> void:
	if g == null or not is_instance_valid(g):
		return
	var mv: Variant = g.get("mods")
	if not (mv is Array):
		return
	if not _core4():
		return
	var mods: Array = mv
	for i in range(mods.size() - 1, -1, -1):
		if _name(mods[i]) == "mod_slots.gd":
			mods.remove_at(i)
