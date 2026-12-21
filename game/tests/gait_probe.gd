extends SceneTree
## Measures each locomotion clip: how fast the planted foot moves at 1x (m/s, model scale 1), how many
## step cycles it holds, and where the left foot passes under the hips while planted.
##   godot --headless --path game -s res://tests/gait_probe.gd


func _initialize() -> void:
	var m: Node3D = load("res://assets/characters/hero.scn").instantiate()
	root.add_child(m)
	await process_frame
	var sk: Skeleton3D = m.get_node("Skeleton3D")
	var ap: AnimationPlayer = m.get_node("AnimationPlayer")
	var lf := sk.find_bone("LeftFoot")
	var rf := sk.find_bone("RightFoot")
	var hp := sk.find_bone("Hips")
	preload("res://scripts/hero_anim.gd").stretch(ap.get_animation("walk"), preload("res://scripts/hero_anim.gd").LONGER_WALK)
	for c in ["walk", "run", "sprint"]:
		var a := ap.get_animation(c)
		var n := 240
		var zs := []
		var ys := []
		var zr := []
		for i in n:
			ap.play(c)
			ap.seek(a.length * i / n, true)
			zs.append(sk.get_bone_global_pose(lf).origin.z - sk.get_bone_global_pose(hp).origin.z)
			ys.append(sk.get_bone_global_pose(lf).origin.y)
			zr.append(sk.get_bone_global_pose(rf).origin.z - sk.get_bone_global_pose(hp).origin.z)
		var lo: float = ys.min()
		var sum := 0.0
		var cnt := 0
		var cross := []
		for i in n:
			var j := (i + 1) % n
			var vz: float = (zs[j] - zs[i]) / (a.length / n)
			if ys[i] < lo + 0.035 and vz < 0.0:
				sum += -vz
				cnt += 1
			if zs[i] > 0.0 and zs[j] <= 0.0:
				cross.append([snappedf(float(i) / n, 0.004), snappedf(ys[i] - lo, 0.01)])
		print(c, " len ", a.length, " planted speed ", snappedf(sum / maxi(cnt, 1), 0.01), " share ", float(cnt) / n, " left passes back at ", cross, " reach L ", zs.max(), "..", zs.min(), " R ", zr.max(), "..", zr.min())
	quit()
