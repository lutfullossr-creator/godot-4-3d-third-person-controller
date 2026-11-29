extends RefCounted
# fx_a0_rigfix.gd (3-akkaunt): T-pose'da qotib qolgan Mixamo personajlarni tuzatadi (masalan 1Bot).
# Sabab: fighter._char_pose() modelda 0.5 s dan uzun animatsiya ("Take 001", T-pose) topsa, uni
# abadiy o'ynatadi va suyak/qo'l IK kodiga (ch_sk, ch_bones) o'tmaydi. Natijada qurol ushlanmaydi.
# Bu plagin on_character'da (fighter _char_pose'dan KEYIN) animatsiyani o'chiradi, suyaklarni
# rest holatga qaytaradi va ch_sk/ch_bones ni yadro bilan bir xil qoidada to'ldiradi.
# Nomi "fx_a0_" bilan boshlanadi: fx_anim.gd dan OLDIN ishga tushadi (tartib alifbo bo'yicha).

const KEYS: Array = ["leftarm", "leftforearm", "lefthand", "rightarm", "rightforearm", "righthand",
	"leftupleg", "leftleg", "leftfoot", "rightupleg", "rightleg", "rightfoot", "spine1", "head"]


func on_character(f) -> void:
	if f == null or f.ch_sk != null:
		return
	var vv: Variant = f.get("vis")
	if not (vv is Node):
		return
	var vn: Node = vv
	var model: Node = null
	var kids: Array = vn.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var c: Node = kids[i]
		if c is Node3D and (c as Node3D).visible:
			model = c
			break
	if model == null:
		return
	for skv in model.find_children("*", "Skeleton3D", true, false):
		var sk: Skeleton3D = skv
		var bones: Dictionary = {}
		for i in range(sk.get_bone_count()):
			var nm: String = sk.get_bone_name(i).to_lower()
			for key in KEYS:
				if nm.ends_with(str(key)) and not bones.has(key):
					bones[key] = i
		if bones.size() < 6:
			continue
		for apv in model.find_children("*", "AnimationPlayer", true, false):
			var ap: AnimationPlayer = apv
			ap.stop()
			ap.active = false
		sk.reset_bone_poses()
		f.ch_sk = sk
		f.ch_bones = bones
		return
