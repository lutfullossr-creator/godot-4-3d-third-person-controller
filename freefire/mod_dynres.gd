extends RefCounted
# mod_dynres.gd (3-akkaunt): barqaror FPS uchun dinamik ruxsat (3D resolution scale).
# Maqsad FPS = min(Engine.max_fps, ekran yangilanish tezligi). FPS 2 soniya ketma-ket maqsaddan
# ~12% past bo'lsa miqyos 0.05 ga kamayadi (pastki chegara 0.5), yaxshilansa asta-sekin foydalanuvchi
# tanlagan sifatga qaytadi. Sozlamalarda sifat/FPS o'zgarsa, yangi qiymat asos bo'ladi.
# Yadro fayllarga tegmaydi. O'chirish: faylni o'chiring.

const MIN_SCALE: float = 0.5
const STEP: float = 0.05
const WARMUP: int = 4

var g
var base: float = -1.0
var cur: float = 1.0
var low: int = 0
var high: int = 0
var warm: int = 0


func setup(game) -> void:
	g = game
	_schedule()


func _schedule() -> void:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		(ml as SceneTree).create_timer(1.0, true, false, true).timeout.connect(_tick)


func _tick() -> void:
	_schedule()
	if g == null or not is_instance_valid(g) or not (g is Node):
		return
	var vp: Viewport = (g as Node).get_viewport()
	if vp == null:
		return
	if warm < WARMUP:
		warm += 1
		return
	var target: float = float(Engine.max_fps)
	var rr: float = DisplayServer.screen_get_refresh_rate()
	if rr > 0.0 and (target <= 0.0 or rr < target):
		target = rr
	if target <= 0.0:
		target = 60.0
	step(vp, Engine.get_frames_per_second(), target)


func step(vp: Viewport, fps: float, target: float) -> void:
	var s: float = vp.scaling_3d_scale
	if base < 0.0 or absf(s - cur) > 0.004:
		base = s
		cur = s
		low = 0
		high = 0
	if fps < target * 0.88:
		low += 1
		high = 0
	elif fps >= target * 0.97:
		high += 1
		low = 0
	else:
		low = 0
		high = 0
	if low >= 2 and cur > MIN_SCALE + 0.001:
		cur = maxf(MIN_SCALE, cur - STEP)
		vp.scaling_3d_scale = snappedf(cur, 0.01)
		cur = vp.scaling_3d_scale
		low = 0
	elif high >= 6 and cur < base - 0.001:
		cur = minf(base, cur + STEP)
		vp.scaling_3d_scale = snappedf(cur, 0.01)
		cur = vp.scaling_3d_scale
		high = 0
