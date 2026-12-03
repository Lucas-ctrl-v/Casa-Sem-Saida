extends SkeletonModifier3D

const DURATION := 4.5
var remaining := 0.0

func _process_modification_with_delta(_delta: float) -> void:
	if remaining <= 0:
		return
	var elapsed := DURATION - remaining
	var weight := smoothstep(0.0, 0.08, elapsed) * smoothstep(0.0, 0.55, remaining)
	var recoil := exp(-4.0 * elapsed)
	var sway := sin(elapsed * 5.6) * exp(-0.42 * elapsed)
	_tilt("SPINE", Vector3(0.33 - 0.86*recoil, 0.08*sway, 0.13 + 0.19*sway) * weight)
	_tilt("HEAD", Vector3(0.20 - 0.47*recoil, -0.19*sway, -0.14) * weight)
	_tilt("UPPER ARM.R", Vector3(-0.48, 0.14, -0.18) * weight)
	_tilt("FOREARM.R", Vector3(-0.68, 0.15, 0.22) * weight)
	_tilt("UPPER ARM.L", Vector3(-0.22, -0.15, 0.35 + 0.18*sway) * weight)

func _tilt(bone_name: StringName, angles: Vector3) -> void:
	var rig := get_skeleton()
	var id := rig.find_bone(bone_name)
	var parent := rig.get_bone_parent(id)
	var axes := rig.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(id, axes.inverse() * Quaternion.from_euler(angles) * axes * rig.get_bone_pose_rotation(id))
