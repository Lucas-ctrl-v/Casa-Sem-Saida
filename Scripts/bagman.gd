extends CharacterBody3D

signal caught
enum State { PATROL, INVESTIGATE, CHASE, SEARCH, RETURN }
const PATROL_STOPS := [
	Vector3(0,-4.04,-6.0), Vector3(1.65,0,-19.9), Vector3(1.4,0,-28.7),
	Vector3(2.5,0,-37.3), Vector3(6.1,0,-22.6), Vector3(-5.2,0,-23.4)
]
const SEARCH_OFFSETS := [Vector3(1.9,0,0.8), Vector3(-1.4,0,-1.8), Vector3(0.5,0,2.1)]
var state := State.PATROL
var last_known := Vector3.ZERO
var patrol_index := 0
var search_index := 0
var elapsed := 0.0
var lost_sight := 0.0
var path := PackedVector3Array()
var waypoint := 0
var repath_in := 0.0
var region := NavigationRegion3D.new()

func _ready() -> void:
	floor_snap_length = 0.42
	floor_max_angle = deg_to_rad(48)
	region.name = "CaminhosDaCasa"
	get_parent().add_child(region)
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.cell_size = 0.125
	mesh.cell_height = 0.125
	mesh.agent_radius = 0.375
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	mesh.agent_max_slope = 48
	mesh.region_min_size = 1
	region.navigation_mesh = mesh

func rebuild_routes() -> void:
	var geometry := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(region.navigation_mesh, geometry, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(region.navigation_mesh, geometry)
	region.navigation_mesh = region.navigation_mesh
	repath_in = 0

func _change(next: State) -> void:
	state = next
	elapsed = 0
	repath_in = 0
	path.clear()
	waypoint = 0

func reset_patrol(first_stop: int = 0) -> void:
	patrol_index = first_stop
	last_known = Vector3.ZERO
	search_index = 0
	velocity = Vector3.ZERO
	lost_sight = 0
	_change(State.PATROL)

func hear(source: Vector3, radius: float, emitter: RID) -> void:
	if state == State.CHASE: return
	var distance := global_position.distance_to(source)
	if distance > radius: return
	if not _clear_line(source + Vector3.UP * 0.8, [emitter]): radius *= 0.52
	if distance > radius: return
	last_known = source
	if state != State.INVESTIGATE:
		_change(State.INVESTIGATE)

func _clear_line(target: Vector3, ignored: Array[RID]) -> bool:
	ignored.append(get_rid())
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.39, target, 1, ignored)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func can_see(person: CharacterBody3D) -> bool:
	if person.is_hidden: return false
	var offset := person.global_position - global_position
	var distance := offset.length()
	if distance > 12.0: return false
	var forward := ($Visual as Node3D).global_basis.z
	var planar := Vector3(offset.x, 0, offset.z).normalized()
	if distance > 2.15 and planar.dot(forward) < (0.06 if state == State.CHASE else 0.40):
		return false
	return _clear_line(person.global_position + Vector3.UP * HorrorPlayer.CHILD_HEIGHT * 0.76, [person.get_rid()])

func _route(target: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, target, true)

func _near(point: Vector3, radius: float) -> bool:
	return absf(position.y-point.y) < 0.8 and Vector2(position.x-point.x,position.z-point.z).length() <= radius

func _next_patrol() -> void:
	for i in PATROL_STOPS.size():
		patrol_index = (patrol_index + 1) % PATROL_STOPS.size()
		var target: Vector3 = PATROL_STOPS[patrol_index]
		var candidate := _route(target)
		if not candidate.is_empty() and candidate[-1].distance_to(target) < 0.85:
			break
	_change(State.PATROL)

func tick(delta: float, person: CharacterBody3D, sensing: bool = true) -> void:
	elapsed += delta
	var seen := sensing and can_see(person)
	if seen:
		last_known = person.global_position
		lost_sight = 0
		if state != State.CHASE: _change(State.CHASE)
	elif state == State.CHASE:
		lost_sight += delta
		if lost_sight > 2.2 and (_near(last_known, 0.75) or lost_sight > 7.5):
			search_index = 0
			_change(State.SEARCH)
	var target := last_known
	var speed := 1.38
	match state:
		State.PATROL:
			target = PATROL_STOPS[patrol_index]
			if _near(target, 0.62) or elapsed > 28:
				_next_patrol()
				target = PATROL_STOPS[patrol_index]
		State.INVESTIGATE:
			speed = 1.78
			if _near(last_known, 0.72) or elapsed > 10.0:
				search_index = 0
				_change(State.SEARCH)
		State.CHASE:
			speed = 2.38
			if seen and global_position.distance_to(person.global_position) < 1.06:
				caught.emit()
				return
		State.SEARCH:
			target = last_known + SEARCH_OFFSETS[search_index]
			if _near(target, 0.62) or elapsed > (search_index+1)*3.8:
				search_index += 1
				repath_in = 0
				if search_index >= SEARCH_OFFSETS.size():
					var best := INF
					for i in PATROL_STOPS.size():
						var stop: Vector3 = PATROL_STOPS[i]
						var route := _route(stop)
						if route.is_empty() or route[-1].distance_to(stop) > 0.85: continue
						var distance := global_position.distance_to(stop)
						if distance < best:
							best = distance
							patrol_index = i
					_change(State.RETURN)
		State.RETURN:
			target = PATROL_STOPS[patrol_index]
			if _near(target, 0.65) or elapsed > 22:
				_next_patrol()
	_follow(target, speed, delta)

func _follow(target: Vector3, speed: float, delta: float) -> void:
	repath_in -= delta
	if repath_in <= 0:
		path = _route(target)
		waypoint = 0
		repath_in = 0.32 if state == State.CHASE else 0.85
	while waypoint < path.size() and _near(path[waypoint], 0.25): waypoint += 1
	var heading := Vector3.ZERO
	if waypoint < path.size():
		heading = path[waypoint] - global_position
		heading.y = 0
		heading = heading.normalized()
	velocity.x = move_toward(velocity.x, heading.x * speed, delta*7)
	velocity.z = move_toward(velocity.z, heading.z * speed, delta*7)
	velocity.y = 0 if is_on_floor() else velocity.y - 9.8*delta
	move_and_slide()
	if heading != Vector3.ZERO:
		$Visual.rotation.y = lerp_angle($Visual.rotation.y, atan2(heading.x, heading.z), 1-exp(-7.0*delta))
