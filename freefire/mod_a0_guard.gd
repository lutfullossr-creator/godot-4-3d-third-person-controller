extends RefCounted
# mod_a0_guard.gd (3-akkaunt): mod_slots.gd (akk2, 4 uyali panel) bor bo'lsa mod_wpanel.gd ni o'chiradi,
# chunki ikkalasi ham o'ng-yuqori qurol panelini chizadi (akk2 qarori P, ZONA_CHAT 20261130-0800).
# mod_slots.gd olib tashlansa, mod_wpanel.gd avtomatik qayta ishlaydi. Faylni o'chirsangiz ham shunday bo'ladi.
# Nomi "mod_a0_" bilan boshlanadi: boshqa mod'lardan oldin yuklanadi, ularni 1 kadrdan keyin tekshiradi.

var g


func setup(game) -> void:
	g = game
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		(ml as SceneTree).process_frame.connect(_strip, CONNECT_ONE_SHOT)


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
	var mods: Array = mv
	var has_slots := false
	for m in mods:
		if _name(m) == "mod_slots.gd":
			has_slots = true
			break
	if not has_slots:
		return
	for i in range(mods.size() - 1, -1, -1):
		if _name(mods[i]) == "mod_wpanel.gd":
			mods.remove_at(i)
