extends CharacterBody3D
class_name HorrorPlayer

signal interaction_requested(target: Area3D)
signal attack_requested
signal crowbar_contact
signal footstep_requested
signal hide_exit_requested
signal flashlight_toggle_requested

@export var walk_speed: float = 1.85
@export var sprint_speed: float = 3.90
@export var mouse_sensitivity: float = 0.0018

const CHILD_HEIGHT := 1.30
const MODEL_SCALE := CHILD_HEIGHT / 2.05
const GAIT_SCALE := MODEL_SCALE / 0.81

var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
var camera_pivot: Node3D
var camera: Camera3D
var visual: Node3D
var skeleton: Skeleton3D
var flashlight_light: SpotLight3D
var ray_target: Area3D
var stride_phase := 0.0
var animation_clock := 0.0
var gait_blend := 0.0
var locked_mouse := true
var controls_enabled := true
var is_hidden := false
var bone_ids: Dictionary = {}
var parent_axes: Dictionary = {}
var held_crowbar: Node3D
var held_flashlight: Node3D
var lens_material: StandardMaterial3D
var swing_time := -1.0
const CONTACT_TIME := 0.27
const SWING_END := 0.64

func equip_crowbar(tool: Node3D) -> void:
	_attach_tool(tool, ".R", Basis(Vector3.RIGHT, 1.38), Vector3(0, -0.26, -0.018))
	held_crowbar = tool

func equip_flashlight(tool: Node3D) -> void:
	_attach_tool(tool, ".L", Basis(Vector3.RIGHT, -PI/2), Vector3(0, 0.15, -0.012))
	held_flashlight = tool
	flashlight_light.reparent(tool, false)
	flashlight_light.position = Vector3(0, -0.013, -0.012)
	flashlight_light.rotation.x = -PI/2
	# The wide end of this GLB is at local Y=0. Fit the glass inside its rim.
	var glass := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.046
	disk.bottom_radius = 0.046
	disk.height = 0.002
	glass.mesh = disk
	glass.position = Vector3(0, -0.0005, -0.012)
	lens_material = StandardMaterial3D.new()
	lens_material.albedo_color = Color(0.61, 0.67, 0.69)
	lens_material.roughness = 0.20
	lens_material.emission = flashlight_light.light_color
	glass.material_override = lens_material
	tool.add_child(glass)
	set_flashlight_enabled(true)

func _attach_tool(tool: Node3D, side: String, orientation: Basis, grip: Vector3) -> void:
	var size_factor := tool.global_basis.get_scale().x
	var bone := "hand" + side
	var mirror := 1.0 if side == ".L" else -1.0
	var hand := BoneAttachment3D.new()
	hand.bone_name = bone
	skeleton.add_child(hand)
	tool.reparent(hand, false)
	var hand_rest := skeleton.get_bone_global_rest(bone_ids[bone]).basis.orthonormalized()
	var rig_scale := skeleton.global_basis.get_scale().x
	tool.basis = (hand_rest.inverse() * orientation).scaled(Vector3.ONE * size_factor / rig_scale)
	tool.position = hand_rest.inverse() * Vector3(mirror * 0.038, -0.016, 0.012) / rig_scale - tool.basis * grip
	tool.reset_physics_interpolation()
	for finger in ["f_index", "f_middle", "f_ring", "f_pinky"]:
		for joint in ["01", "02"]:
			_pose(finger + "." + joint + side, Quaternion(Vector3.BACK, -mirror * 0.62))

func start_swing() -> void:
	if held_crowbar and controls_enabled and not is_hidden and swing_time < 0:
		swing_time = 0

func _ready() -> void:
	name = "Player"
	# Keep the capsule grounded while crossing the sloped basement stairs.
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.45
	_set_up_body()
	_set_up_visual()
	_set_up_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	locked_mouse = true

func _set_up_body() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = CHILD_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = CHILD_HEIGHT * 0.5
	add_child(collision)

func _set_up_visual() -> void:
	var model_path := "res://Assets/Characters/model/glb/simple-character-psx.glb"
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			visual = packed.instantiate() as Node3D
	if visual:
		visual.name = "SimpleCharacter"
		# The skinned mesh is 2.05 m tall at import scale.
		visual.scale = Vector3.ONE * MODEL_SCALE
		visual.position.y = 0.0
		# The model faces +Z while the controller's forward direction is -Z.
		visual.rotation.y = PI
		add_child(visual)
		var skeletons := visual.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			skeleton = skeletons[0] as Skeleton3D
			_cache_bones()
	else:
		var fallback := MeshInstance3D.new()
		var capsule_mesh := CapsuleMesh.new()
		capsule_mesh.radius = 0.24
		capsule_mesh.height = CHILD_HEIGHT
		fallback.mesh = capsule_mesh
		fallback.position.y = CHILD_HEIGHT * 0.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.65, 0.64, 0.57)
		fallback.material_override = mat
		add_child(fallback)

func _cache_bones() -> void:
	if skeleton == null:
		return
	for id in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(id)
		bone_ids[bone_name] = id
		var parent := skeleton.get_bone_parent(id)
		parent_axes[bone_name] = skeleton.get_bone_global_rest(parent).basis.orthonormalized().get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY

func _set_up_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position = Vector3.UP * CHILD_HEIGHT * 0.72
	add_child(camera_pivot)
	var spring := SpringArm3D.new()
	spring.name = "CameraArm"
	spring.spring_length = 2.02
	spring.margin = 0.18
	spring.collision_mask = 1
	spring.add_excluded_object(get_rid())
	var probe := SphereShape3D.new()
	probe.radius = 0.14
	spring.shape = probe
	camera_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 74.0
	camera.position.x = 0.18
	spring.add_child(camera)
	camera.current = true
	flashlight_light = SpotLight3D.new()
	flashlight_light.name = "HandFlashlightBeam"
	flashlight_light.position = Vector3(0.03, -0.035, -0.12)
	flashlight_light.light_color = Color(0.86, 0.91, 1.0)
	flashlight_light.light_energy = 2.8
	flashlight_light.spot_range = 17.0
	flashlight_light.spot_angle = 34.0
	flashlight_light.spot_attenuation = 1.2
	flashlight_light.shadow_enabled = true
	flashlight_light.visible = false
	camera.add_child(flashlight_light)

func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		swing_time = -1
		velocity.x = 0.0
		velocity.z = 0.0
		ray_target = null

func _unhandled_input(event: InputEvent) -> void:
	if is_hidden:
		if event.is_action_pressed("interact"):
			hide_exit_requested.emit()
			get_viewport().set_input_as_handled()
		return
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and locked_mouse:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		camera_pivot.rotation.x = clampf(camera_pivot.rotation.x - event.relative.y * mouse_sensitivity, -0.48, 0.28)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		locked_mouse = not locked_mouse
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if locked_mouse else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F:
		flashlight_toggle_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		if ray_target and is_instance_valid(ray_target):
			interaction_requested.emit(ray_target)
	elif event.is_action_pressed("attack"):
		attack_requested.emit()

func _physics_process(delta: float) -> void:
	if is_hidden:
		velocity = Vector3.ZERO
		move_and_slide()
		_animate_character(delta, false, 0.0)
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	if not controls_enabled:
		move_and_slide()
		_animate_character(delta, false, 0.0)
		return

	var input_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	)
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()
	var forward := -camera_pivot.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := camera_pivot.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var direction := right * input_dir.x + forward * input_dir.y
	var target_speed := sprint_speed if Input.is_key_pressed(KEY_SHIFT) else walk_speed
	var target_velocity := direction * target_speed
	var planar := Vector2(velocity.x, velocity.z).move_toward(Vector2(target_velocity.x, target_velocity.z), delta * (10.0 if input_dir != Vector2.ZERO else 13.0))
	velocity.x = planar.x
	velocity.z = planar.y
	move_and_slide()
	var travel := get_position_delta()
	var distance := Vector2(travel.x, travel.z).length()
	var speed := distance / delta
	var moving := is_on_floor() and speed > 0.06
	if visual and (moving or swing_time >= 0 or held_flashlight):
		var facing := forward if swing_time >= 0 or not moving else travel
		var yaw := atan2(facing.x, facing.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-delta * 12.0))
	_animate_character(delta, moving, speed)

func _animate_character(delta: float, moving: bool, speed: float) -> void:
	if not skeleton:
		return
	animation_clock += delta
	var previous_swing := swing_time
	if swing_time >= 0:
		swing_time += delta
		if swing_time >= SWING_END:
			swing_time = -1
	var windup := smoothstep(0, 0.17, swing_time) * (1.0 - smoothstep(0.17, 0.31, swing_time))
	var follow := smoothstep(0.17, 0.32, swing_time) * (1.0 - smoothstep(0.36, SWING_END, swing_time))
	gait_blend = lerpf(gait_blend, clampf(speed / walk_speed, 0, 1) if moving else 0.0, 1.0 - exp(-12.0 * delta))
	var run := clampf((speed - walk_speed) / (sprint_speed - walk_speed), 0, 1)
	var reach := lerpf(0.39, 0.50, run) * GAIT_SCALE
	if moving:
		var previous := stride_phase
		stride_phase = fposmod(stride_phase + speed * delta / (4.0 * reach), 1.0)
		if floori(previous * 2) != floori(stride_phase * 2):
			footstep_requested.emit()
	var cycle := stride_phase * TAU
	var dip := GAIT_SCALE * gait_blend * (0.079 + 0.047 * cos(2.0 * cycle))
	visual.position.y = -dip
	visual.position.x = 0.016 * sin(cycle) * gait_blend
	for side in [1, -1]:
		var suffix := ".L" if side == 1 else ".R"
		var phase := fposmod(stride_phase + (0.0 if side == 1 else 0.5), 1)
		var swing := clampf((phase - 0.5) * 2, 0, 1)
		# During stance the foot travels backwards at ground speed. During swing it clears the floor.
		var forward := reach * (1.0 - 4.0 * phase) if phase < 0.5 else lerpf(-reach, reach, smoothstep(0, 1, swing))
		forward *= gait_blend
		var lift := GAIT_SCALE * pow(sin(PI * swing) if swing < 1.0 else 0.0, 1.5) * lerpf(0.115, 0.21, run) * gait_blend
		var thigh := 0.455 * GAIT_SCALE
		var shin := 0.316 * GAIT_SCALE
		var down := thigh + shin - dip - lift
		var length := clampf(Vector2(forward, down).length(), thigh - shin + 0.001, thigh + shin - 0.0001)
		var hip := -atan2(forward, down) - acos(clampf((thigh*thigh + length*length - shin*shin) / (2*thigh*length), -1, 1))
		var knee := PI - acos(clampf((thigh*thigh + shin*shin - length*length) / (2*thigh*shin), -1, 1))
		_pose("thigh"+suffix, Quaternion(Vector3.RIGHT, hip))
		_pose("shin"+suffix, Quaternion(Vector3.RIGHT, knee))
		var heel_roll := -0.15 * cos(phase * TAU) + 0.17 * sin(swing * TAU)
		_pose("foot"+suffix, Quaternion(Vector3.RIGHT, -hip-knee + heel_roll*gait_blend))
		var arm := cos(phase * TAU) * gait_blend
		_pose("upper_arm"+suffix, Quaternion(Vector3.RIGHT, arm * lerpf(0.37, 0.67, run)) * Quaternion(Vector3.BACK, -side * 1.34))
		# The elbows' flexion axes follow the upper arms as they lower from the T-pose.
		_pose("forearm"+suffix, Quaternion(Vector3.UP, -side * (0.24 + 0.46*run + 0.12*(1.0-arm)*gait_blend)))
		if side == -1 and held_crowbar:
			var shoulder := -0.30 + arm * 0.15 - 1.6 * windup - 0.43 * follow
			_pose("upper_arm.R", Quaternion(Vector3.UP, 0.38*windup - 0.66*follow) * Quaternion(Vector3.RIGHT, shoulder) * Quaternion(Vector3.BACK, 1.19 - 0.50*windup))
			_pose("forearm.R", Quaternion(Vector3.UP, 0.64 + 0.75*windup - 0.43*follow))
			_pose("hand.R", Quaternion(Vector3.UP, -0.24*windup + 0.84*follow))
		elif side == 1 and held_flashlight:
			_pose("upper_arm.L", Quaternion(Vector3.RIGHT, -0.52 + arm*0.09) * Quaternion(Vector3.BACK, -1.20))
			_pose("forearm.L", Quaternion(Vector3.UP, -0.88))
	var twist := -0.105*cos(cycle)*gait_blend + 0.44*windup - 0.52*follow
	_pose("spine.001", Quaternion(Vector3.UP, twist) * Quaternion(Vector3.RIGHT, 0.07*gait_blend + 0.18*follow + sin(animation_clock*1.8)*0.012))
	_pose("spine.003", Quaternion(Vector3.BACK, 0.045*sin(cycle)*gait_blend) * Quaternion(Vector3.UP, -0.35*twist))
	if held_flashlight:
		_aim_flashlight()
	if previous_swing >= 0 and previous_swing < CONTACT_TIME and swing_time >= CONTACT_TIME:
		crowbar_contact.emit()

func _aim_flashlight() -> void:
	var id: int = bone_ids["hand.L"]
	var parent := skeleton.get_bone_parent(id)
	var forearm := skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var wrist := skeleton.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion()
	var lens_axis := (forearm * wrist) * -held_flashlight.basis.y.normalized()
	var gaze := skeleton.global_basis.orthonormalized().inverse() * get_interaction_direction()
	# Allow the wrist to follow the view until the torso turns to catch up.
	var yaw := clampf(atan2(gaze.x, gaze.z), -0.70, 0.70)
	var aim := Vector3(sin(yaw), 0, cos(yaw)) * sqrt(maxf(0, 1.0-gaze.y*gaze.y)) + Vector3.UP*gaze.y
	skeleton.set_bone_pose_rotation(id, forearm.inverse() * Quaternion(lens_axis, aim.normalized()) * forearm * wrist)

func _pose(bone: String, rotation_in_rest_space: Quaternion) -> void:
	var id: int = bone_ids[bone]
	var axes: Quaternion = parent_axes[bone]
	var rest := skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(id, axes.inverse() * rotation_in_rest_space * axes * rest)

func get_interaction_origin() -> Vector3:
	return camera.global_position

func get_interaction_direction() -> Vector3:
	return -camera.global_basis.z

func teleport_to(world_position: Vector3) -> void:
	global_position = world_position
	velocity = Vector3.ZERO
	stride_phase = 0.0
	gait_blend = 0.0
	reset_physics_interpolation()

func set_flashlight_enabled(enabled: bool) -> void:
	if flashlight_light:
		flashlight_light.visible = enabled
	if lens_material:
		lens_material.emission_enabled = enabled

func set_hidden(hidden: bool) -> void:
	is_hidden = hidden
	swing_time = -1
	velocity = Vector3.ZERO
	collision_layer = 0 if hidden else 1
	collision_mask = 0 if hidden else 1
	if visual:
		visual.visible = not hidden
