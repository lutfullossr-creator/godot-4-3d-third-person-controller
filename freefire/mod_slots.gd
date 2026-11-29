extends RefCounted
# PLAGIN (2-akkaunt): 4 UYALI QUROL TIZIMI.
#   1-uya: asosiy qurol A | 2-uya: asosiy qurol B | 3-uya: toponcha (kichik qurol) | 4-uya: sovuq qurol (musht ∞, pichoq, machete, katana)
# Qurol uyasini bosib (yoki klaviatura 1-4) almashtiriladi. Yadro fayllarga TEGILMAYDI:
#   yadroda 2 uya bor (slot 0 = faol asosiy, slot 1 = toponcha). Ikkinchi asosiy qurol "stash"da turadi va
#   tanlanganda slot 0 bilan almashtiriladi, shuning uchun yadroning zaryad/otish/swap tugmasi buzilmaydi.
# Bot jangchilar oʻzgarmaydi (faqat oʻyinchi).
# Maʼlumot: user://mod_slots.json (lobbida "QUROLLAR": 2-asosiy, toponcha, sovuq qurol).

const LIVE := 2  # ultimatum.gd: enum S { MENU, PICK, LIVE, END, EDIT }
const SAVE := "user://mod_slots.json"
const GOLD := Color(1.0, 0.8, 0.25)
const RED := Color(0.92, 0.2, 0.2)
const MELEE: Array = [
	{"n": "MUSHT", "dmg": 35, "cd": 0.45, "rng": 1.9, "len": 0.0, "w": 0.0},
	{"n": "PICHOQ", "dmg": 60, "cd": 0.55, "rng": 2.3, "len": 0.24, "w": 0.040},
	{"n": "MACHETE", "dmg": 85, "cd": 0.75, "rng": 2.6, "len": 0.42, "w": 0.070},
	{"n": "KATANA", "dmg": 110, "cd": 0.95, "rng": 2.9, "len": 0.68, "w": 0.034},
]
const CLASS_COL: Dictionary = {
	"ar": Color(0.82, 0.22, 0.22), "smg": Color(0.25, 0.55, 0.92), "shotgun": Color(0.92, 0.52, 0.15),
	"sniper": Color(0.95, 0.76, 0.15), "lmg": Color(0.3, 0.76, 0.42), "pistol": Color(0.55, 0.57, 0.64),
	"melee": Color(0.42, 0.42, 0.48),
}

var g
var wl: Array = []
var cfg: Dictionary = {"prim2": -1, "pistol": -1, "melee": 0}
var stash: Dictionary = {}
var active_idx: int = 0
var melee_on: bool = false
var melee_id: int = 0
var melee_slot: int = 0
var melee_cd: float = 0.0
var swing: float = 0.0
var blade: Node3D = null
var prev0: Dictionary = {}
var round_key: String = ""
var tiles: Array = []
var ov: Control = null
var ov_btns: Array = []
var proot: Node3D = null
var pickups: Array = []
var kk: float = 1.0
var lobby_ref: Control
var panel: Panel = null
var row_vals: Array = []


func setup(game) -> void:
	g = game
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		if f != null:
			var p = JSON.parse_string(f.get_as_text())
			if p is Dictionary:
				for k in cfg:
					if p.has(k):
						cfg[k] = int(p[k])


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg))


func _weapons() -> bool:
	if not wl.is_empty():
		return true
	var sc = load("res://freefire/weapons.gd")
	if sc == null:
		return false
	var cm: Dictionary = sc.get_script_constant_map()
	if cm.has("W") and cm["W"] is Array:
		wl = cm["W"]
	return not wl.is_empty()


func _pl():
	if g == null:
		return null
	var p = g.player
	if p == null or not is_instance_valid(p):
		return null
	return p


func _cls(w: int) -> String:
	if w < 0 or w >= wl.size():
		return "ar"
	return str(wl[w]["s"])


func _mag0(p) -> int:
	return int(p.mag) if int(p.slot) == 0 else int(p.slot_mag[0])


func _snap(p) -> void:
	prev0 = {"wid": int(p.slot_wid[0]), "mag": _mag0(p), "res": int(p.slot_res[0])}


# ======================= uyalarni almashtirish =======================
func _select(i: int) -> void:
	var p = _pl()
	if p == null or not p.alive or not _weapons() or int(g.state) != LIVE:
		return
	if g.has_method("_ui_click"):
		g._ui_click()
	if i == 0 or i == 1:
		_equip_prim(p, i)
	elif i == 2:
		_equip_pistol(p)
	else:
		_equip_melee(p)
	_snap(p)


func _core_swap_to(p, s: int) -> void:
	if int(p.slot) != s:
		p.rl = 0.0
		p.swap()


func _equip_prim(p, t: int) -> void:
	if melee_on:
		_leave_melee(p)
	if t != active_idx:
		if stash.is_empty():
			if g.has_method("_msg"):
				g._msg("Bu uya boʻsh: yerdan qurol oling", 1.4)
			return
		_core_swap_to(p, 0)
		_swap_stash(p)
		active_idx = t
	else:
		_core_swap_to(p, 0)


func _swap_stash(p) -> void:
	p.slot_mag[0] = _mag0(p)
	var cur: Dictionary = {"wid": int(p.slot_wid[0]), "mag": int(p.slot_mag[0]), "res": int(p.slot_res[0])}
	p.rl = 0.0
	p.slot_wid[0] = int(stash["wid"])
	p.slot_mag[0] = int(stash["mag"])
	p.slot_res[0] = int(stash["res"])
	if int(p.slot) == 0:
		p.wid = int(stash["wid"])
		p.mag = int(stash["mag"])
	p.cd = 0.3
	stash = cur


func _equip_pistol(p) -> void:
	if melee_on:
		_leave_melee(p)
	_core_swap_to(p, 1)


func _equip_melee(p) -> void:
	if melee_on:
		return
	p.slot_mag[int(p.slot)] = int(p.mag)
	p.rl = 0.0
	melee_on = true
	melee_slot = int(p.slot)
	if p.parts_root != null:
		p.parts_root.visible = false
	if p.scope_node != null and is_instance_valid(p.scope_node):
		p.scope_node.visible = false
	g.zoomed = false
	_rebuild_blade(p)


func _leave_melee(p) -> void:
	if blade != null and is_instance_valid(blade):
		blade.queue_free()
	blade = null
	if not melee_on:
		return
	melee_on = false
	if p != null and is_instance_valid(p):
		if p.parts_root != null:
			p.parts_root.visible = true
		if p.scope_node != null and is_instance_valid(p.scope_node):
			p.scope_node.visible = true
		p.cd = 0.25


func on_key(code) -> bool:
	var c: int = int(code)
	if c >= KEY_1 and c <= KEY_4:
		_select(c - KEY_1)
		return true
	return false


# ======================= sovuq qurol =======================
func _mat(c: Color, metal: float = 0.0, rough: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


func _box(par: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	par.add_child(mi)


func _make_blade(id: int) -> Node3D:
	var n := Node3D.new()
	var m: Dictionary = MELEE[clampi(id, 0, MELEE.size() - 1)]
	var L: float = float(m["len"])
	if L <= 0.0:
		return n
	var bw: float = float(m["w"])
	_box(n, Vector3(0.03, 0.034, 0.13), Vector3(0.0, 0.0, 0.02), _mat(Color(0.07, 0.07, 0.08), 0.1, 0.8))
	_box(n, Vector3(0.012, bw + 0.03, 0.012), Vector3(0.0, 0.0, -0.05), _mat(Color(0.5, 0.42, 0.2), 0.8, 0.4))
	_box(n, Vector3(0.008, bw, L), Vector3(0.0, 0.0, -0.056 - L * 0.5), _mat(Color(0.78, 0.8, 0.84), 0.95, 0.22))
	return n


func _grip(p) -> Vector3:
	if bool(p.gun_box_ok):
		var gb: AABB = p.gun_box
		return Vector3(gb.get_center().x, gb.position.y + gb.size.y * 0.28, gb.end.z - gb.size.z * 0.30)
	return Vector3(0.0, 0.0, 0.1)


func _rebuild_blade(p) -> void:
	if blade != null and is_instance_valid(blade):
		blade.queue_free()
	blade = _make_blade(melee_id)
	p.gun_root.add_child(blade)
	_pose_blade(p)


func _pose_blade(p) -> void:
	if blade == null or not is_instance_valid(blade):
		return
	blade.position = _grip(p) + Vector3(0.0, 0.0, -swing * 0.16)
	blade.rotation = Vector3(-sin(swing * PI) * 1.1, 0.0, 0.0)


func _melee_tick(p, d: float) -> void:
	p.rl = 0.0
	g.zoomed = false
	if int(p.slot) != melee_slot:
		_leave_melee(p)
		return
	var wf: bool = bool(p.want_fire)
	p.want_fire = false
	if wf and melee_cd <= 0.0:
		_strike(p)
	_pose_blade(p)


func _strike(p) -> void:
	var m: Dictionary = MELEE[melee_id]
	melee_cd = float(m["cd"])
	swing = 1.0
	var fw := Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	var best = null
	var bd: float = 1e9
	for e in g.fighters:
		if not is_instance_valid(e) or e == p or e.team == p.team or not e.alive:
			continue
		var to: Vector3 = e.global_position - p.global_position
		to.y = 0.0
		var dist: float = to.length()
		if dist > 0.01 and dist < float(m["rng"]) and fw.dot(to / dist) > 0.35 and dist < bd:
			bd = dist
			best = e
	if best != null:
		best.hurt(int(m["dmg"]), p, false)
	if p.has_method("_play") and p.has_method("_snd"):
		p._play(p._snd("swish"), -2.0, 0.08)


# ======================= oʻyin hooklari =======================
func on_match_start(_n) -> void:
	_reset_all()


func on_lobby() -> void:
	_reset_all()
	if ov != null and is_instance_valid(ov):
		ov.visible = false


func _reset_all() -> void:
	_leave_melee(_pl())
	_clear_pickups()
	stash = {}
	prev0 = {}
	round_key = ""
	active_idx = 0


func on_update(delta) -> void:
	var p = _pl()
	if p == null or g == null or int(g.state) != LIVE or not _weapons():
		return
	var d: float = float(delta)
	var key: String = "%d:%d" % [int(g.round_i), int(p.get_instance_id())]
	if key != round_key:
		round_key = key
		_apply_loadout(p)
		return
	melee_cd = maxf(melee_cd - d, 0.0)
	swing = maxf(swing - d * 4.0, 0.0)
	if not p.alive:
		_leave_melee(p)
		return
	_detect_pickup(p)
	if melee_on:
		_melee_tick(p, d)
	_pickups_tick(p, d)
	_snap(p)


func _detect_pickup(p) -> void:
	# yerdan (mod_loot) qurol olinsa yadro slot 0 ni almashtiradi: eski asosiy qurol boʻsh uyaga tushadi
	if prev0.is_empty():
		return
	if int(p.slot_wid[0]) == int(prev0["wid"]):
		return
	if melee_on:
		_leave_melee(p)
	if stash.is_empty() and _cls(int(prev0["wid"])) != "pistol":
		stash = prev0.duplicate()
		active_idx = 1 - active_idx


func _apply_loadout(p) -> void:
	_leave_melee(p)
	_clear_pickups()
	stash = {}
	active_idx = 0
	melee_cd = 0.0
	melee_id = 0
	var br: bool = int(g.sel_map) == 2
	if not br:
		var pi: int = int(cfg["prim2"])
		if pi >= 0 and pi < wl.size():
			var mg: int = int(wl[pi]["mag"])
			stash = {"wid": pi, "mag": mg, "res": mg * 5}
		var pw: int = int(cfg["pistol"])
		if pw >= 0 and pw < wl.size() and _cls(pw) == "pistol":
			var pm: int = int(wl[pw]["mag"])
			p.slot_wid[1] = pw
			p.slot_mag[1] = pm
			p.slot_res[1] = pm * 5
			if int(p.slot) == 1:
				p.wid = pw
				p.mag = pm
		melee_id = clampi(int(cfg["melee"]), 0, MELEE.size() - 1)
	_snap(p)
	if br:
		_spawn_pickups()


# ======================= BR: yerdagi sovuq qurollar =======================
func _clear_pickups() -> void:
	if proot != null and is_instance_valid(proot):
		proot.queue_free()
	proot = null
	pickups = []


func _spawn_pickups() -> void:
	proot = Node3D.new()
	g.add_child(proot)
	var my_root: Node3D = proot
	await g.get_tree().physics_frame
	await g.get_tree().physics_frame
	if not is_instance_valid(my_root) or my_root != proot:
		return
	var space = g.get_world_3d().direct_space_state
	var made: int = 0
	var tries: int = 0
	while made < 16 and tries < 600:
		tries += 1
		var x: float = randf_range(-150.0, 150.0)
		var z: float = randf_range(-150.0, 150.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40.0, z), Vector3(x, -3.0, z), 1)
		var h: Dictionary = space.intersect_ray(q)
		if h.is_empty():
			continue
		var pos: Vector3 = h["position"]
		if pos.y > 0.8:
			continue
		var r: float = randf()
		var id: int = 1 if r < 0.5 else (2 if r < 0.82 else 3)
		_make_pickup(pos + Vector3(0.0, 0.5, 0.0), id)
		made += 1


func _make_pickup(pos: Vector3, id: int) -> void:
	var n := Node3D.new()
	n.position = pos
	var b: Node3D = _make_blade(id)
	b.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	b.position = Vector3(0.0, 0.2, 0.0)
	n.add_child(b)
	var lb := Label3D.new()
	lb.text = str(MELEE[id]["n"])
	lb.font_size = 56
	lb.pixel_size = 0.004
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.modulate = Color(0.8, 0.85, 1.0)
	lb.position = Vector3(0.0, 0.75, 0.0)
	n.add_child(lb)
	proot.add_child(n)
	pickups.append({"node": n, "id": id})


func _pickups_tick(p, d: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var it: Dictionary = pickups[i]
		var n = it["node"]
		if not is_instance_valid(n):
			pickups.remove_at(i)
			continue
		n.rotation.y += d * 1.6
		var dx: float = p.global_position.x - n.global_position.x
		var dz: float = p.global_position.z - n.global_position.z
		if Vector2(dx, dz).length() < 1.8:
			melee_id = int(it["id"])
			if g.has_method("_msg"):
				g._msg("Sovuq qurol: %s" % str(MELEE[melee_id]["n"]), 1.5)
			n.queue_free()
			pickups.remove_at(i)
			if melee_on:
				_rebuild_blade(p)


# ======================= HUD =======================
func _tile(p, i: int) -> Dictionary:
	# {empty, wid, res, sel, melee}
	if i == 0 or i == 1:
		var cur: bool = (i == active_idx)
		var sel: bool = cur and not melee_on and int(p.slot) == 0
		if cur:
			return {"empty": false, "wid": int(p.slot_wid[0]), "res": int(p.slot_res[0]), "sel": sel, "melee": false}
		if stash.is_empty():
			return {"empty": true, "wid": -1, "res": 0, "sel": false, "melee": false}
		return {"empty": false, "wid": int(stash["wid"]), "res": int(stash["res"]), "sel": false, "melee": false}
	if i == 2:
		return {"empty": false, "wid": int(p.slot_wid[1]), "res": int(p.slot_res[1]), "sel": (not melee_on and int(p.slot) == 1), "melee": false}
	return {"empty": false, "wid": -1, "res": -1, "sel": melee_on, "melee": true}


func _gicon(h: Control, kind: String, r: Rect2, col: Color) -> void:
	if g != null and g.has_method("_gun_icon"):
		g._gun_icon(kind, r, col, h)


func _melee_icon(h: Control, r: Rect2, id: int, col: Color) -> void:
	if id == 0:
		var c: Vector2 = r.position + r.size * 0.5
		var u: float = minf(r.size.x, r.size.y) * 0.5
		h.draw_rect(Rect2(c + Vector2(-u * 0.7, -u * 0.3), Vector2(u * 1.4, u * 0.85)), col)
		for i in range(4):
			h.draw_circle(c + Vector2(-u * 0.52 + float(i) * u * 0.35, -u * 0.36), u * 0.21, col)
		h.draw_rect(Rect2(c + Vector2(-u * 0.45, u * 0.55), Vector2(u * 0.9, u * 0.3)), Color(col.r, col.g, col.b, col.a * 0.65))
		return
	var a: Vector2 = r.position + Vector2(r.size.x * 0.12, r.size.y * 0.88)
	var b: Vector2 = r.position + Vector2(r.size.x * 0.88, r.size.y * 0.12)
	var dv: Vector2 = (b - a).normalized()
	var nv: Vector2 = Vector2(-dv.y, dv.x)
	var L: float = a.distance_to(b)
	var wd: float = r.size.y * (0.11 if id == 1 else (0.19 if id == 2 else 0.08))
	var hl: Vector2 = a + dv * L * 0.26
	h.draw_line(a, hl, Color(col.r * 0.7, col.g * 0.7, col.b * 0.7, col.a), maxf(3.0, wd))
	h.draw_line(hl - nv * wd * 0.9, hl + nv * wd * 0.9, col, 3.0)
	var s: Vector2 = a + dv * L * 0.28
	h.draw_colored_polygon(PackedVector2Array([s - nv * wd * 0.5, s + nv * wd * 0.5, b + nv * wd * 0.15, b]), col)


func draw_hud(hud, vs, k) -> void:
	var p = _pl()
	if p == null or not p.alive or g == null or not _weapons():
		return
	_ensure_overlay()
	var h: Control = hud
	var v: Vector2 = vs
	var kf: float = float(k)
	var font: Font = ThemeDB.fallback_font
	var w: float = 300.0 * kf
	var o: Vector2 = Vector2(v.x - w - 14.0 * kf, 92.0 * kf)
	# yadroning eski panelini toʻliq yopamiz (u shu joyda, shu oʻlchamda chiziladi)
	h.draw_rect(Rect2(o - Vector2(5.0, 5.0) * kf, Vector2(w + 10.0 * kf, 156.0 * kf)), Color(0.03, 0.035, 0.05, 1.0))
	# ---- sarlavha: joriy qurol
	var cls: String = "melee"
	var title: String = ""
	var mag_txt: String = "∞"
	var res_txt: String = ""
	var status: String = ""
	var frac: float = 1.0
	var reloading: bool = false
	if melee_on:
		var m: Dictionary = MELEE[melee_id]
		title = str(m["n"])
		status = title
		frac = 1.0 - clampf(melee_cd / float(m["cd"]), 0.0, 1.0)
	else:
		var wd: Dictionary = wl[clampi(int(p.wid), 0, wl.size() - 1)]
		cls = str(wd["s"])
		title = str(wd["n"])
		mag_txt = str(int(p.mag))
		res_txt = "/" + str(int(p.slot_res[int(p.slot)]))
		reloading = float(p.rl) > 0.0
		status = "ZARYADLANMOQDA" if reloading else title
		if reloading:
			frac = 1.0 - clampf(float(p.rl) / float(wd["rl"]), 0.0, 1.0)
		else:
			frac = clampf(float(p.mag) / float(wd["mag"]), 0.0, 1.0)
	var cc: Color = CLASS_COL.get(cls, CLASS_COL["ar"])
	var hr: Rect2 = Rect2(o, Vector2(w, 86.0 * kf))
	h.draw_polygon(PackedVector2Array([hr.position, hr.position + Vector2(hr.size.x, 0.0), hr.end, hr.position + Vector2(0.0, hr.size.y)]),
		PackedColorArray([Color(0.08, 0.09, 0.11), Color(cc.r * 0.75, cc.g * 0.75, cc.b * 0.75), Color(cc.r * 0.6, cc.g * 0.6, cc.b * 0.6), Color(0.08, 0.09, 0.11)]))
	h.draw_rect(hr, Color(cc.r, cc.g, cc.b, 0.9), false, 2.0)
	h.draw_string(font, o + Vector2(12.0, 46.0) * kf, mag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(44.0 * kf), Color.WHITE)
	if res_txt != "":
		var rx: float = 14.0 * kf + float(mag_txt.length()) * 25.0 * kf
		h.draw_string(font, o + Vector2(rx, 46.0 * kf), res_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * kf), Color(1, 1, 1, 0.7))
	h.draw_string(font, o + Vector2(12.0, 69.0) * kf, status, HORIZONTAL_ALIGNMENT_LEFT, w * 0.55, int(17.0 * kf), GOLD if reloading else Color.WHITE)
	var ir: Rect2 = Rect2(o + Vector2(w * 0.5, 6.0 * kf), Vector2(w * 0.46, 56.0 * kf))
	if melee_on:
		_melee_icon(h, ir, melee_id, Color(1, 1, 1, 0.95))
	else:
		_gicon(h, cls, ir, Color(1, 1, 1, 0.95))
	h.draw_rect(Rect2(o + Vector2(12.0, 76.0) * kf, Vector2(w - 24.0 * kf, 6.0 * kf)), Color(1, 1, 1, 0.2))
	h.draw_rect(Rect2(o + Vector2(12.0, 76.0) * kf, Vector2((w - 24.0 * kf) * frac, 6.0 * kf)), GOLD if reloading else Color(1, 1, 1, 0.95))
	# ---- 4 ta uya
	var gap: float = 6.0 * kf
	var tw: float = (w - gap * 3.0) / 4.0
	var th: float = 54.0 * kf
	var y0: float = o.y + 94.0 * kf
	tiles = []
	for i in range(4):
		var rc: Rect2 = Rect2(Vector2(o.x + float(i) * (tw + gap), y0), Vector2(tw, th))
		tiles.append(rc)
		var t: Dictionary = _tile(p, i)
		var sel: bool = bool(t["sel"])
		var bg: Color = Color(0.09, 0.1, 0.12)
		var tc: Color = CLASS_COL["melee"]
		if bool(t["melee"]):
			tc = CLASS_COL["melee"]
		elif not bool(t["empty"]):
			tc = CLASS_COL.get(_cls(int(t["wid"])), CLASS_COL["ar"])
		if not bool(t["empty"]):
			bg = Color(0.1 + tc.r * 0.28, 0.1 + tc.g * 0.28, 0.1 + tc.b * 0.28)
		if sel:
			bg = Color(bg.r + 0.12, bg.g + 0.05, bg.b + 0.05)
		h.draw_rect(rc, bg)
		h.draw_rect(rc, RED if sel else Color(1, 1, 1, 0.22), false, 3.0 if sel else 1.5)
		var icr: Rect2 = Rect2(rc.position + Vector2(5.0, 3.0) * kf, Vector2(tw - 10.0 * kf, th - 22.0 * kf))
		var ac: float = 0.95 if sel else 0.7
		if bool(t["melee"]):
			_melee_icon(h, icr, melee_id, Color(1, 1, 1, ac))
			h.draw_string(font, rc.position + Vector2(7.0, th - 6.0 * kf), "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * kf), Color(1, 1, 1, 0.85))
		elif bool(t["empty"]):
			h.draw_string(font, rc.position + Vector2(0.0, th * 0.62), "+", HORIZONTAL_ALIGNMENT_CENTER, tw, int(30.0 * kf), Color(1, 1, 1, 0.3))
		else:
			_gicon(h, _cls(int(t["wid"])), icr, Color(1, 1, 1, ac))
			h.draw_string(font, rc.position + Vector2(7.0, th - 6.0 * kf), str(int(t["res"])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * kf), Color(1, 1, 1, 0.85))
		h.draw_string(font, rc.position + Vector2(tw - 16.0 * kf, 13.0 * kf), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * kf), Color(1, 1, 1, 0.45))
	_sync_overlay()


# ======================= bosish (touch) =======================
func _ensure_overlay() -> void:
	if ov != null and is_instance_valid(ov):
		return
	if g == null or not ("ui" in g) or g.ui == null:
		return
	ov = Control.new()
	ov.name = "ZSlotsOverlay"
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.ui.add_child(ov)
	ov_btns = []
	for i in range(4):
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.pressed.connect(_select.bind(i))
		ov.add_child(b)
		ov_btns.append(b)
	var tm := Timer.new()
	tm.wait_time = 0.25
	tm.autostart = true
	tm.timeout.connect(_tick)
	ov.add_child(tm)


func _tick() -> void:
	if ov == null or not is_instance_valid(ov):
		return
	var p = _pl()
	ov.visible = p != null and p.alive and g != null and int(g.state) == LIVE


func _sync_overlay() -> void:
	if ov == null or not is_instance_valid(ov) or tiles.size() < 4:
		return
	for i in range(4):
		var b: Button = ov_btns[i]
		var rc: Rect2 = tiles[i]
		b.position = rc.position
		b.size = rc.size


# ======================= lobbi: QUROLLAR =======================
func _sb(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	return s


func _lab(txt: String, sz: int, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(text: String, sz: int, pos: Vector2, size: Vector2, gold: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", sz)
	if g != null and g.has_method("_style_btn"):
		g._style_btn(b, gold)
	if g != null and g.has_method("_ui_click"):
		b.pressed.connect(g._ui_click)
	b.pressed.connect(cb)
	return b


func on_lobby_build(lobby, k) -> void:
	kk = float(k)
	lobby_ref = lobby
	var qb: Button = _btn("QUROLLAR", int(24.0 * kk), Vector2(14.0, 442.0) * kk, Vector2(250.0, 56.0) * kk, false, _open)
	lobby.add_child(qb)


func _list(which: int) -> Array:
	var out: Array = []
	if which == 0:
		out.append(-1)
		for i in range(wl.size()):
			if _cls(i) != "pistol":
				out.append(i)
	elif which == 1:
		out.append(-1)
		for i in range(wl.size()):
			if _cls(i) == "pistol":
				out.append(i)
	else:
		for i in range(MELEE.size()):
			out.append(i)
	return out


func _val_name(which: int, v: int) -> String:
	if which == 0:
		return "YOʻQ" if v < 0 else str(wl[v]["n"])
	if which == 1:
		return "STANDART" if v < 0 else str(wl[v]["n"])
	return str(MELEE[clampi(v, 0, MELEE.size() - 1)]["n"])


func _key_of(which: int) -> String:
	return ["prim2", "pistol", "melee"][which]


func _cycle(which: int, dir: int) -> void:
	var lst: Array = _list(which)
	var cur: int = int(cfg[_key_of(which)])
	var idx: int = lst.find(cur)
	if idx < 0:
		idx = 0
	idx = (idx + dir + lst.size()) % lst.size()
	cfg[_key_of(which)] = int(lst[idx])
	_save()
	_fill()


func _open() -> void:
	if lobby_ref == null or not is_instance_valid(lobby_ref) or not _weapons():
		return
	if panel == null or not is_instance_valid(panel):
		_build_panel()
	for n in lobby_ref.get_tree().get_nodes_in_group("zona_modal"):
		n.visible = false
	_fill()
	panel.visible = true


func _build_panel() -> void:
	var vs: Vector2 = lobby_ref.get_viewport().get_visible_rect().size
	panel = Panel.new()
	panel.position = Vector2(vs.x * 0.5 - 330.0 * kk, 60.0 * kk)
	panel.size = Vector2(660.0 * kk, 470.0 * kk)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.04, 0.1, 0.97), Color(0.75, 0.6, 0.2, 0.95)))
	panel.add_to_group("zona_modal")
	lobby_ref.add_child(panel)
	panel.add_child(_lab("QUROLLAR (4 UYA)", int(28.0 * kk), GOLD))
	panel.get_child(0).position = Vector2(16.0, 8.0) * kk
	var x: Button = _btn("YOPISH", int(20.0 * kk), Vector2(524.0, 8.0) * kk, Vector2(130.0, 46.0) * kk, false, _close)
	panel.add_child(x)
	var titles: Array = ["2-ASOSIY QUROL", "TOPONCHA", "SOVUQ QUROL"]
	row_vals = []
	for i in range(3):
		var y: float = (78.0 + float(i) * 84.0) * kk
		var tl: Label = _lab(str(titles[i]), int(22.0 * kk), GOLD)
		tl.position = Vector2(20.0 * kk, y)
		panel.add_child(tl)
		var lv: Label = _lab("", int(26.0 * kk))
		lv.position = Vector2(150.0 * kk, y + 34.0 * kk)
		lv.custom_minimum_size = Vector2(360.0 * kk, 0.0)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(lv)
		row_vals.append(lv)
		panel.add_child(_btn("<", int(26.0 * kk), Vector2(20.0, 66.0 + float(i) * 84.0 + 20.0) * kk, Vector2(110.0, 52.0) * kk, false, _cycle.bind(i, -1)))
		panel.add_child(_btn(">", int(26.0 * kk), Vector2(530.0, 66.0 + float(i) * 84.0 + 20.0) * kk, Vector2(110.0, 52.0) * kk, false, _cycle.bind(i, 1)))
	var hint: Label = _lab("Birinchi qurol — oʻyin boshidagi tanlovingiz. 2-asosiy va toponcha har raund beriladi.\nJang paytida uyani bosing (yoki 1-4 tugmalari). BR rejimida qurol yerdan topiladi.", int(15.0 * kk), Color(1, 1, 1, 0.65))
	hint.position = Vector2(20.0, 340.0) * kk
	hint.custom_minimum_size = Vector2(620.0 * kk, 0.0)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(hint)


func _fill() -> void:
	for i in range(row_vals.size()):
		(row_vals[i] as Label).text = _val_name(i, int(cfg[_key_of(i)]))


func _close() -> void:
	if panel != null and is_instance_valid(panel):
		panel.visible = false
