extends RefCounted
# PLAGIN (2-akkaunt): AWM/AWP uchun 3D model — freefire/models/guns/awp.glb.
# Haqiqiy tayyor model: Sketchfab «AWM AWP» (Joker Boss, CC BY 4.0) -> awp_real.glb nomi bilan guns/ ga tashlang.
# Yadro fayllarga TEGILMAYDI: har kadr (jang) va lobbi vitrinasida AWM qurolli jangchining
# parts_root ichidagi modelni shu GLB bilan almashtiradi. awp.glb yoʻq boʻlsa — jim, yadro oʻz modelini koʻrsatadi.
# Orientatsiya/oʻlcham: yadroning oʻz `_compute_fit` i bilan (qolgan qurollar kabi), `gun_fix` burishi ham ishlaydi.
# Skopni yadroning scope_rig.gd i oʻzi tepaga oʻrnatadi (model optikasiz, faqat rail + halqa tayanchlari bor).

const DIR := "res://freefire/models/guns/"
const FILES: Array = ["awp_real.glb", "awp.glb"]  # avval yuklab olingan haqiqiy model, boʻlmasa ichki (gen_awp.py)
const NAMES: Array = ["AWM", "AWP"]
const LEN := 1.15  # yadro GUN_LEN["sniper"] bilan bir xil
const CREDIT := "AWP modeli: «AWM AWP» — Joker Boss (Sketchfab, CC BY 4.0)"

var g
var wlist: Array = []
var scene: PackedScene = null
var used: String = ""
var fits: Dictionary = {}
var next_try: int = 0
var timer: Timer


func setup(game) -> void:
	g = game


func _weapons() -> bool:
	if not wlist.is_empty():
		return true
	var sc = load("res://freefire/weapons.gd")
	if sc == null:
		return false
	var cm: Dictionary = sc.get_script_constant_map()
	if cm.has("W") and cm["W"] is Array:
		wlist = cm["W"]
	return not wlist.is_empty()


func _assets() -> bool:
	if scene != null:
		return true
	var now: int = Time.get_ticks_msec()
	if now < next_try:
		return false
	next_try = now + 5000  # assets.pck keyinroq kelishi mumkin: har 5 soniyada qayta urinadi
	for fn in FILES:
		var p: String = DIR + str(fn)
		if ResourceLoader.exists(p):
			var sc = load(p)
			if sc is PackedScene:
				scene = sc
				used = str(fn)
				return true
	return false


func _xf_to(n: Node, root: Node) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _canon_fit(inst: Node3D, meshes: Array) -> Dictionary:
	# zaxira: model orientatsiyasi kanonik (ogʻiz -Z, tepa +Y) deb olinadi
	var box: AABB = AABB()
	var first: bool = true
	for m in meshes:
		if m.mesh == null:
			continue
		var a: AABB = _xf_to(m, inst) * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first:
		return {}
	var s: float = LEN / maxf(box.size.z, 0.0001)
	var t: Vector3 = Vector3(0.0, 0.02, -0.15 * LEN)
	return {"xf": Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), t - box.get_center() * s),
		"muzzle": Vector3(0.0, 0.02, t.z - LEN * 0.5)}


func _fit_for(f, holder: Node3D, inst: Node3D, meshes: Array) -> Dictionary:
	# yadroning oʻz avto-joylashi (qolgan qurollar bilan bir xil); gun_fix (lobbidagi burish tugmasi) ham ishlaydi
	var fix: int = 0
	var gf = f.get("gun_fix")
	var key: String = "AWP"
	if f.has_method("key_of"):
		key = str(f.call("key_of", wlist[int(f.wid)]))
	if gf is Dictionary:
		fix = int(gf.get(key, 0))
	if fits.has(fix):
		return fits[fix]
	var res: Dictionary = {}
	if f.has_method("_compute_fit"):
		var r = f.call("_compute_fit", holder, inst, meshes, {"len": LEN}, fix)
		if r is Dictionary and r.has("xf") and r.has("muzzle"):
			res = r
	if res.is_empty():
		res = _canon_fit(inst, meshes)
	if not res.is_empty():
		fits[fix] = res
	return res


func _apply(f) -> void:
	if f == null or not is_instance_valid(f):
		return
	if not ("parts_root" in f) or not ("wid" in f) or not ("muzzle" in f):
		return
	var pr = f.parts_root
	if pr == null or not is_instance_valid(pr) or not _weapons():
		return
	var wi: int = int(f.wid)
	if wi < 0 or wi >= wlist.size() or not NAMES.has(str(wlist[wi]["n"])):
		return
	if pr.has_meta("awp_node"):
		var cur = pr.get_meta("awp_node")
		if is_instance_valid(cur) and cur.get_parent() == pr:
			return
	if not _assets():
		return
	var inst: Node3D = scene.instantiate()
	var meshes: Array = inst.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		inst.free()
		return
	var holder := Node3D.new()
	holder.add_child(inst)
	var res: Dictionary = _fit_for(f, holder, inst, meshes)
	if res.is_empty():
		holder.free()
		return
	inst.transform = res["xf"]
	for ch in pr.get_children():
		pr.remove_child(ch)
		ch.queue_free()
	pr.add_child(holder)
	pr.set_meta("awp_node", holder)
	f.muzzle.position = res["muzzle"]
	if f.has_method("_attach_scope"):
		f.call_deferred("_attach_scope")


func on_update(_delta) -> void:
	if g == null or not ("fighters" in g):
		return
	for f in g.fighters:
		_apply(f)


func on_lobby_build(lobby, k) -> void:
	if ResourceLoader.exists(DIR + "awp_real.glb"):
		var vs: Vector2 = lobby.get_viewport().get_visible_rect().size
		var kk: float = float(k)
		var cl := Label.new()
		cl.text = CREDIT
		cl.add_theme_font_size_override("font_size", int(13.0 * kk))
		cl.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		cl.position = Vector2(vs.x - 470.0 * kk, vs.y - 26.0 * kk)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lobby.add_child(cl)
	timer = Timer.new()
	timer.wait_time = 0.3
	timer.autostart = true
	timer.timeout.connect(_tick_lobby)
	lobby.add_child(timer)


func _tick_lobby() -> void:
	if g != null and "sc_f" in g and g.sc_f != null:
		_apply(g.sc_f)
