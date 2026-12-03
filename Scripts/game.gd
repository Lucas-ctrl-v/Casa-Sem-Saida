extends Node3D

const PLAYER_SCRIPT := preload("res://Scripts/player_controller.gd")
const WALK_SOUND := "res://Assets/Audio/Footsteps/Concrete/Footstep Concrete 1.ogg"
const STAIR_SOUNDS := [
	preload("res://Assets/Audio/Footsteps/Stairs/Footstep Stairs 1.ogg"),
	preload("res://Assets/Audio/Footsteps/Stairs/Footstep Stairs 2.ogg"),
	preload("res://Assets/Audio/Footsteps/Stairs/Footstep Stairs 3.ogg"),
	preload("res://Assets/Audio/Footsteps/Stairs/Footstep Stairs 4.ogg"),
	preload("res://Assets/Audio/Footsteps/Stairs/Footstep Stairs 5.ogg")
]
const BED := "res://Assets/Models/Room/GLB/Bed/Bed.glb"
const MATTRESS := "res://Assets/Models/Room/GLB/MattressTwin/MattressTwin.glb"
const NIGHTSTAND := "res://Assets/Models/Room/GLB/NightStandSet/NightStandSet.glb"
const RUG := "res://Assets/Models/Room/GLB/RoomRug/RoomRug.glb"
const DOOR := "res://Assets/Models/Room/GLB/Door01/Door.glb"
const KEY_MODEL := "res://Assets/Models/Room/GLB/Key/Key.glb"
const CROWBAR := "res://Assets/Models/Room/GLB/Crowbar/Crowbar.glb"
const CHAIR := "res://Assets/Models/Room/GLB/Chair/Chair.glb"
const LAMP := "res://Assets/Models/Room/GLB/TableLamp/TableLamp.glb"
const FLASHLIGHT := "res://Assets/Models/Room/GLB/Flashlight01/Flashlight01.glb"
const CANDLE := "res://Assets/Models/Cordatix/GLB/candle__lit.glb"
const BAGMAN := "res://Assets/Characters/PSX_BagMan.glb"
const LOWPOLY_ROOT := "res://Assets/Models/LowPolyHorror/"
const AMBIENCE_PATH := "res://Assets/Audio/Horror/Ambience/low_drone.wav"
const CHASE_AUDIO_PATH := "res://Assets/Audio/Horror/Ambience/chase_tension.wav"
const BRAAM_PATH := "res://Assets/Audio/Horror/Stingers/braam.wav"
const WOOD_CREAK_PATH := "res://Assets/Audio/Horror/Foley/wood_creak.wav"
const AMBIENCE_MUSIC_PATH := "res://Assets/Audio/OST/Dark Forest.wav"
const TENSION_MUSIC_PATH := "res://Assets/Audio/OST/Doom Approaches.wav"
const CHASE_MUSIC_PATH := "res://Assets/Audio/OST/Chase 1.wav"

var player: HorrorPlayer
const BAGMAN_BRAIN := preload("res://Scripts/bagman.gd")
var bagman: BAGMAN_BRAIN
var bagman_visual: Node3D
var flashlight_found := false
var flashlight_pickup: Node3D
var last_safe_position := Vector3(0.2, 0.02, 2.55)
var key_found := false
var crowbar_found := false
var basement_active := false
var basement_door_open := false
var bagman_released := false
var enemy_stun := 0.0
const STAGGER := preload("res://Scripts/bagman_stagger.gd")
var stagger: STAGGER
var enemy_wakeup := 24.0
var message_clock := 0.0
var hint_label: Label
var message_label: Label
var footstep_player: AudioStreamPlayer3D
var stairstep_player: AudioStreamPlayer3D
var ambience_player: AudioStreamPlayer
var chase_audio_player: AudioStreamPlayer
var ambience_music_player: AudioStreamPlayer
var tension_music_player: AudioStreamPlayer
var chase_music_player: AudioStreamPlayer
var stinger_player: AudioStreamPlayer
var chase_audio_active := false
var tension_music_active := false
var music_fade: Tween
var lowpoly_grain_texture: Texture2D
var lowpoly_material_cache: Dictionary = {}
var key_visual: Node3D
var hatch_rug: Node3D
var hatch_panel: StaticBody3D
var basement_exit_blocker: StaticBody3D
var basement_exit_door: Node3D
var front_door_blocker: StaticBody3D
var bagman_animator: AnimationPlayer
const BEDROOM_SPAWN := Vector3(0.2, 0.02, 2.55)
var capture_clock := 0.0
var recovery_grace := 0.0
var blackout := ColorRect.new()
var hide_return_position := Vector3.ZERO
var room_keys: Dictionary = {}
var active_lock := ""
var lock_digits := ""
var fragments: Dictionary = {}
var radio_knob := false
var radio_tuned := false
var dial := 958
var receiver := AudioStreamPlayer.new()
var case_lid: StaticBody3D
var safe_open := false
var safe_panel: StaticBody3D
var exit_key_model: Node3D
var front_key_found := false
var game_complete := false
var note_overlay: ColorRect
var note_title: Label
var note_body: Label

func _ready() -> void:
	_build_environment()
	_build_audio()
	_build_bedroom()
	_build_basement()
	_build_upper_house()
	_build_house_story()
	_furnish_mansion()
	_dress_chapel()
	_build_radio_trail()
	_fit_furniture_collisions()
	_build_player()
	_build_bagman()
	_build_hud()
	_show_message("A porta está trancada. Procure no quarto.", 5.0)

func _process(delta: float) -> void:
	message_clock = maxf(0.0, message_clock - delta)
	if message_clock == 0.0:
		message_label.text = ""
	if capture_clock > 0.0 or (note_overlay and note_overlay.visible):
		hint_label.text = ""
	elif player and player.is_hidden:
		hint_label.text = "E - sair do esconderijo"
	else:
		_update_interaction_hint()
	_update_audio_mood()
	_recover_from_void()

func _physics_process(delta: float) -> void:
	if capture_clock > 0:
		_advance_capture(delta)
	recovery_grace = maxf(0.0, recovery_grace - delta)
	_check_basement_threshold()
	if not note_overlay.visible:
		_update_bagman(delta)

func _build_environment() -> void:
	lowpoly_grain_texture = _make_grain_texture()
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.012, 0.014, 0.018)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.28, 0.30, 0.34)
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.035, 0.04, 0.055)
	environment.fog_density = 0.016
	environment_node.environment = environment
	add_child(environment_node)

func _loop_wave(path: String) -> AudioStreamWAV:
	var stream := load(path) as AudioStreamWAV
	if stream:
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream

func _build_audio() -> void:
	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "LowHouseDrone"
	var ambience := _loop_wave(AMBIENCE_PATH)
	if ambience:
		ambience_player.stream = ambience
		ambience_player.volume_db = -29.0
		add_child(ambience_player)
		ambience_player.play()
	ambience_music_player = _create_looping_music("HouseTheme", AMBIENCE_MUSIC_PATH, -4.0)
	tension_music_player = _create_looping_music("ThreatTheme", TENSION_MUSIC_PATH, -42.0, false)
	chase_music_player = _create_looping_music("ChaseTheme", CHASE_MUSIC_PATH, -42.0, false)
	chase_audio_player = AudioStreamPlayer.new()
	chase_audio_player.name = "SlashChaseTension"
	var chase_stream := _loop_wave(CHASE_AUDIO_PATH)
	if chase_stream:
		chase_audio_player.stream = chase_stream
		chase_audio_player.volume_db = -19.0
		add_child(chase_audio_player)
	var hall_stream := _loop_wave("res://Assets/Audio/Horror/Ambience/flickering_hall.wav")
	if hall_stream:
		var hall_audio := AudioStreamPlayer3D.new()
		hall_audio.name = "HallwayFlickerAmbience"
		hall_audio.stream = hall_stream
		hall_audio.volume_db = -26.0
		hall_audio.max_distance = 16.0
		add_child(hall_audio)
		hall_audio.global_position = Vector3(-2.05, 2.0, -24.0)
		hall_audio.play()
	stinger_player = AudioStreamPlayer.new()
	stinger_player.name = "HorrorStinger"
	stinger_player.stream = load(BRAAM_PATH)
	stinger_player.volume_db = -13.0
	add_child(stinger_player)

func _create_looping_music(player_name: String, path: String, initial_volume: float, start_immediately: bool = true) -> AudioStreamPlayer:
	var player_node := AudioStreamPlayer.new()
	player_node.name = player_name
	var stream := _loop_wave(path)
	if stream:
		player_node.stream = stream
		player_node.volume_db = initial_volume
		add_child(player_node)
		if start_immediately:
			player_node.play()
	return player_node

func _update_audio_mood() -> void:
	if chase_audio_player == null or player == null:
		return
	var should_play_chase := false
	var threat_active := bagman_released and bagman and bagman.visible and not game_complete and capture_clock <= 0 and recovery_grace <= 0 and not player.is_hidden
	if threat_active and enemy_stun <= 0.0:
		should_play_chase = bagman.state == BAGMAN_BRAIN.State.CHASE
	var should_play_tension := threat_active and bagman.state in [BAGMAN_BRAIN.State.INVESTIGATE, BAGMAN_BRAIN.State.SEARCH]
	if should_play_tension == tension_music_active and should_play_chase == chase_audio_active:
		return
	tension_music_active = should_play_tension
	chase_audio_active = should_play_chase
	if music_fade:
		music_fade.kill()
	music_fade = create_tween().set_parallel(true)
	_mix_track(ambience_music_player, -17.0 if should_play_chase or should_play_tension else -4.0, true)
	_mix_track(tension_music_player, -7.0, tension_music_active)
	_mix_track(chase_music_player, -5.0, chase_audio_active)
	_mix_track(chase_audio_player, -19.0, chase_audio_active)

func _mix_track(track: AudioStreamPlayer, level: float, active: bool) -> void:
	if not track or not track.stream:
		return
	if active and not track.playing:
		track.volume_db = -55.0
		track.play()
	if track.playing:
		music_fade.tween_property(track, "volume_db", level if active else -55.0, 0.8)
		if not active:
			music_fade.tween_callback(track.stop).set_delay(0.81)

func _play_world_foley(path: String, at_position: Vector3) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = -5.0
	audio.max_distance = 18.0
	add_child(audio)
	audio.global_position = at_position
	audio.finished.connect(audio.queue_free)
	audio.play()

func _make_grain_texture() -> Texture2D:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var sample := 0.76 + float((x * 29 + y * 17 + x * y * 7) % 25) / 100.0
			image.set_pixel(x, y, Color(sample, sample, sample, 1.0))
	return ImageTexture.create_from_image(image)

var finish_textures: Dictionary = {}

func _finish_texture(kind: String) -> Texture2D:
	if finish_textures.has(kind):
		return finish_textures[kind]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var speck := float((x * 29 + y * 17 + x * y * 7) % 23) / 140.0
			var shade := 0.83 + speck
			match kind:
				"wood":
					shade -= 0.19 * pow(absf(sin(y * PI / 8.0 + sin(x * TAU / 64.0))), 6.0)
				"fabric":
					shade -= 0.16 if x % 4 == 0 or y % 4 == 0 else 0.0
				"metal":
					shade -= 0.12 if y % 8 == 1 else 0.0
			img.set_pixel(x, y, Color(shade, shade, shade))
	var tex := ImageTexture.create_from_image(img)
	finish_textures[kind] = tex
	return tex

func _make_lowpoly_material(folder: String) -> StandardMaterial3D:
	if lowpoly_material_cache.has(folder):
		return lowpoly_material_cache[folder] as StandardMaterial3D
	var category := "wood"
	if folder in ["Couch", "CouchPillow", "Pillow", "Chair", "ChairRocking"]:
		category = "fabric"
	elif folder in ["CutleryKnife", "CutleryFork", "CutlerySpoonTable", "CutlerySpoonTea", "Chainlink", "ChainlinkHook", "CandleStand"]:
		category = "metal"
	elif folder in ["PillBottle01", "PillBottle02", "BottleWine01", "BottleCampagne", "BottleWineCapped", "Glass01", "Glass02", "Glass03"]:
		category = "glass"
	elif folder in ["Plate", "Bowl01", "Bowl02", "Teacup", "TeaCupPlate"]:
		category = "ceramic"
	elif folder in ["Paperback", "Magazine", "Newspaper", "KidsDrawing", "Letter", "Photoframe"]:
		category = "paper"
	elif folder == "TVScreen":
		category = "screen"
	var tint := Color(0.40, 0.29, 0.19)
	match category:
		"fabric": tint = Color(0.36, 0.30, 0.27)
		"metal": tint = Color(0.52, 0.50, 0.46)
		"glass": tint = Color(0.43, 0.36, 0.22)
		"ceramic": tint = Color(0.70, 0.66, 0.56)
		"paper": tint = Color(0.60, 0.52, 0.39)
		"screen": tint = Color(0.12, 0.20, 0.22)
		_: tint = Color(0.42, 0.31, 0.21)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = _finish_texture(category)
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 3.0
	material.roughness = 0.92 if category != "metal" else 0.62
	material.metallic = 0.28 if category == "metal" else 0.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lowpoly_material_cache[folder] = material
	return material

func _build_bedroom() -> void:
	var room := Node3D.new()
	room.name = "Bedroom"
	add_child(room)
	var wall := Color(0.22, 0.19, 0.16)
	var floor := Color(0.14, 0.12, 0.105)
	# Leave a real opening under the hatch so the stairs remain usable in both directions.
	_add_box(room, "BedroomFloorWest", Vector3(2.6, 0.22, 7.0), Vector3(-2.7, -0.12, 0.0), floor)
	_add_box(room, "BedroomFloorEast", Vector3(1.3, 0.22, 7.0), Vector3(3.35, -0.12, 0.0), floor)
	_add_box(room, "BedroomFloorHatchNorth", Vector3(4.1, 0.22, 3.4), Vector3(0.65, -0.12, -1.8), floor)
	_add_box(room, "BedroomFloorHatchSouth", Vector3(4.1, 0.22, 1.6), Vector3(0.65, -0.12, 2.7), floor)
	_add_box(room, "WallWest", Vector3(0.22, 3.2, 7.0), Vector3(-4.0, 1.6, 0), wall)
	_add_box(room, "WallEast", Vector3(0.22, 3.2, 7.0), Vector3(4.0, 1.6, 0), wall)
	_add_box(room, "WallSouth", Vector3(8.0, 3.2, 0.22), Vector3(0, 1.6, 3.5), wall)
	_add_box(room, "WallNorthLeft", Vector3(3.0, 3.2, 0.22), Vector3(-2.5, 1.6, -3.5), wall)
	_add_box(room, "WallNorthRight", Vector3(3.0, 3.2, 0.22), Vector3(2.5, 1.6, -3.5), wall)
	_fit_entry(room, "LockedBedroomDoor", 0, 3.2, wall)
	_spawn_lowpoly(room, "Bed", "Bed.glb", "PlayerBed_Detailed", Vector3(-2.25, 0.02, 1.2), 1.0, 0.0)

	_spawn_asset(room, NIGHTSTAND, "Nightstand", Vector3(-1.1, 0.0, -0.15), 0.8, 0.0)
	_display_prop(room, "AlarmClock", "PlayerAlarmClock", Vector3(-0.97,0.486,-0.22), 0.16, 0.0)
	_display_prop(room, "Paperback", "BedsidePaperback", Vector3(-1.22,0.486,-0.04), 0.19, -0.15)

	hatch_rug = _spawn_asset(room, RUG, "RugOverHatch", Vector3(2.0, 0.015, 0.5), 1.15, 0.0)
	_add_box(room, "HatchLanding", Vector3(0.52, 0.22, 2.0), Vector3(2.44, -0.12, 0.9), floor)
	hatch_panel = _add_box(room, "HiddenHatch", Vector3(3.58, 0.16, 2.0), Vector3(0.39, -0.09, 0.9), Color(0.14, 0.085, 0.04))
	# Furniture, stored belongings, and sealed windows give the bedroom a lived-in silhouette.
	_add_box(room, "Ceiling", Vector3(8.0, 0.18, 7.0), Vector3(0, 3.22, 0), Color(0.11, 0.105, 0.10))
	_add_box(room, "WestBaseboard", Vector3(0.08, 0.18, 6.85), Vector3(-3.84, 0.03, 0), Color(0.095, 0.065, 0.047), false)
	_add_box(room, "EastBaseboard", Vector3(0.08, 0.18, 6.85), Vector3(3.84, 0.03, 0), Color(0.095, 0.065, 0.047), false)
	_add_box(room, "SouthBaseboard", Vector3(7.7, 0.18, 0.08), Vector3(0, 0.03, 3.34), Color(0.095, 0.065, 0.047), false)
	_add_box(room, "BedsideDresser", Vector3(1.05, 0.9, 0.68), Vector3(-3.34, 0.45, -1.65), Color(0.22, 0.14, 0.085))
	for drawer_index in range(3):
		var drawer_y := 0.23 + drawer_index * 0.25
		_add_box(room, "DresserDrawer_%d" % drawer_index, Vector3(0.9, 0.18, 0.035), Vector3(-3.34, drawer_y, -1.29), Color(0.31, 0.20, 0.12))
		_add_box(room, "DresserHandle_%d" % drawer_index, Vector3(0.10, 0.035, 0.035), Vector3(-3.34, drawer_y, -1.255), Color(0.48, 0.34, 0.19), false)

	_spawn_lowpoly(room, "Closet01Isolated", "Closet01Isolated.glb", "PlayerBedroomCloset", Vector3(3.42, 0.02, 2.64), 1.0, PI * 0.5)
	# A desk with a chair, old lamp, scattered papers, and the remaining useful tools.
	_add_box(room, "StudyDeskTop", Vector3(1.38, 0.12, 0.72), Vector3(3.12, 0.82, -1.35), Color(0.24, 0.15, 0.095))
	_add_box(room, "DeskLegNear", Vector3(0.12, 0.8, 0.12), Vector3(2.55, 0.4, -1.65), Color(0.14, 0.09, 0.055))
	_add_box(room, "DeskLegFar", Vector3(0.12, 0.8, 0.12), Vector3(3.68, 0.4, -1.65), Color(0.14, 0.09, 0.055))
	_add_box(room, "DeskLegNearBack", Vector3(0.12, 0.8, 0.12), Vector3(2.55, 0.4, -1.05), Color(0.14, 0.09, 0.055))
	_add_box(room, "DeskLegFarBack", Vector3(0.12, 0.8, 0.12), Vector3(3.68, 0.4, -1.05), Color(0.14, 0.09, 0.055))
	_spawn_lowpoly(room, "Chair", "Chair.glb", "DeskChair", Vector3(1.95, 0.0, -1.35), 1.0, -PI * 0.5)

	_spawn_asset(room, LAMP, "DustyDeskLamp", Vector3(3.45, 0.89, -1.32), 0.33, 0.0)
	flashlight_pickup = _spawn_asset(room, FLASHLIGHT, "OldFlashlight", Vector3(2.72, 0.91, -1.4), 0.80, 0.15)
	flashlight_pickup.rotation.z = PI/2
	flashlight_pickup.position.y += 0.882 - _mesh_bounds(flashlight_pickup, room).position.y
	var casing := StandardMaterial3D.new()
	casing.albedo_color = Color(0.20, 0.24, 0.23)
	casing.metallic = 0.42
	casing.roughness = 0.40
	for surface: MeshInstance3D in flashlight_pickup.find_children("*", "MeshInstance3D", true, false):
		surface.material_override = casing
	_add_interaction("FlashlightPickupInteraction", "flashlight", "E - pegar a lanterna", Vector3(2.72, 0.92, -1.4), Vector3(0.55, 0.55, 0.55))
	_spawn_asset(room, CANDLE, "BurnedCandle", Vector3(-1.10, 0.486, -0.26), 0.18, 0.0)
	_spawn_asset(room, "res://Assets/Models/Cordatix/GLB/candle.glb", "ColdCandleOnDresser", Vector3(-3.34, 0.92, -1.65), 0.18, 0.0)
	_place_letter(room, "BilheteNaMesa", Vector3(3.15, 0.884, -1.56), 0.14)
	_display_prop(room, "Battery", "DeskBattery", Vector3(3.05, 0.92, -1.36), 0.05, 0.0)
	_display_prop(room, "Cassette", "DeskCassette", Vector3(3.60, 0.92, -1.48), 0.1, 0.4)
	_display_prop(room, "Photoframe", "DeskPhotograph", Vector3(3.65, 0.94, -1.14), 0.19, -0.2)
	# A boarded window faces no exterior; it only suggests where daylight used to be.
	_add_box(room, "SealedWindowFrame", Vector3(0.10, 1.5, 2.0), Vector3(-3.84, 1.75, 1.1), Color(0.12, 0.08, 0.055), false)
	for board_index in range(5):
		_add_box(room, "WindowBoard_%d" % board_index, Vector3(0.12, 0.17, 2.1), Vector3(-3.75, 1.13 + board_index * 0.26, 1.1), Color(0.24, 0.15, 0.095), false)
	_add_box(room, "OldPortraitFrame", Vector3(0.10, 1.0, 0.72), Vector3(3.82, 2.05, 0.0), Color(0.09, 0.065, 0.045), false)
	_add_box(room, "OldPortrait", Vector3(0.035, 0.82, 0.54), Vector3(3.75, 2.05, 0.0), Color(0.22, 0.20, 0.17), false)
	_spawn_lowpoly(room, "WallPhotoframe01", "WallPhotoframe01.glb", "BedroomWallPhoto", Vector3(3.79, 1.95, -0.95), 0.72, -PI * 0.5)
	_add_interaction("DrawerInteraction", "drawer", "E — abrir a gaveta", Vector3(-1.1, 0.62, -0.15), Vector3(0.8, 0.65, 0.75))
	_add_interaction("HatchInteraction", "hatch", "E — examinar o tapete", Vector3(2.0, 0.10, 0.5), Vector3(1.1, 0.8, 1.1))
	_add_interaction("MainDoorInteraction", "main_door", "E — tentar a porta", Vector3(0, 1.0, -3.1), Vector3(0.9, 1.1, 0.8))
	_add_interaction("NoteInteraction", "note", "E - ler o bilhete", Vector3(3.15, 0.96, -1.56), Vector3(0.8, 0.7, 0.65))
	_add_light(room, "BedroomLamp", Vector3(-1.1, 2.45, -0.15), Color(1.0, 0.68, 0.38), 1.65, 8.0)
	_add_light(room, "DeskLampGlow", Vector3(3.25, 1.35, -1.3), Color(0.74, 0.56, 0.30), 0.45, 3.0)
	_spawn_asset(room, "res://Assets/Models/Cordatix/GLB/note__written.glb", "OldCaptiveNote", Vector3(2.88, 0.94, -1.52), 0.22, -0.18)

# The source door is 1.078 m wide and 2.126 m tall. Fill the entire two-metre opening around it.
func _fit_entry(room: Node3D, label: String, floor_y: float, height: float, wall: Color) -> Node3D:
	var center := Vector3(0, floor_y, -3.50)
	var wood := Color(0.20, 0.13, 0.08)
	for side in [-1, 1]:
		_add_box(room, label+"Ombreira", Vector3(0.47, height, 0.22), center + Vector3(side*0.765, height/2, 0), wall)
		_add_box(room, label+"Guarnicao", Vector3(0.09,2.20,0.27), center+Vector3(side*0.58,1.10,0),wood,false)
	_add_box(room,label+"Travessa",Vector3(1.25,0.10,0.27),center+Vector3.UP*2.17,wood,false)
	_add_box(room, label+"Verga", Vector3(1.08, height-2.12, 0.22), center+Vector3.UP*(height+2.12)/2, wall)
	var leaf := _spawn_asset(room, DOOR, label, center, 1.0, PI)
	_add_collision_box(leaf, "Barreira", Vector3(1.07, 2.12, 0.13), Vector3(0,1.06,0))
	return leaf

func _build_basement() -> void:
	var basement := Node3D.new()
	basement.name = "Basement"
	add_child(basement)
	var wall := Color(0.15, 0.15, 0.16)
	_add_box(basement, "BasementFloor", Vector3(8.0, 0.22, 7.0), Vector3(0, -4.15, 0), Color(0.13, 0.13, 0.14))
	# Keep the hatch shaft open through the basement ceiling.
	_add_box(basement, "BasementCeilingWest", Vector3(1.8, 0.18, 7.0), Vector3(-3.1, -0.9, 0.0), wall)
	_add_box(basement, "BasementCeilingEast", Vector3(1.3, 0.18, 7.0), Vector3(3.35, -0.9, 0.0), wall)
	_add_box(basement, "BasementCeilingHatchNorth", Vector3(4.9, 0.18, 3.4), Vector3(0.25, -0.9, -1.8), wall)
	_add_box(basement, "BasementCeilingHatchSouth", Vector3(4.9, 0.18, 1.6), Vector3(0.25, -0.9, 2.7), wall)
	_add_box(basement, "BasementWest", Vector3(0.22, 3.25, 7.0), Vector3(-4.0, -2.5, 0), wall)
	_add_box(basement, "BasementEast", Vector3(0.22, 3.25, 7.0), Vector3(4.0, -2.5, 0), wall)
	_add_box(basement, "BasementSouth", Vector3(8.0, 3.25, 0.22), Vector3(0, -2.5, 3.5), wall)
	_add_box(basement, "BasementNorthLeft", Vector3(3.0, 3.25, 0.22), Vector3(-2.5, -2.5, -3.5), wall)
	_add_box(basement, "BasementNorthRight", Vector3(3.0, 3.25, 0.22), Vector3(2.5, -2.5, -3.5), wall)
	basement_exit_door = _fit_entry(basement, "BasementExitDoor", -4.04, 3.17, wall)
	basement_exit_blocker = basement_exit_door.get_node("Barreira")
	_add_box(basement, "ExitCorridorFloor", Vector3(3.6, 0.22, 4.7), Vector3(0, -4.15, -5.85), Color(0.085, 0.09, 0.10))
	_add_box(basement, "ExitCorridorWest", Vector3(0.18, 3.25, 5.6), Vector3(-1.8, -2.5, -6.2), wall)
	_add_box(basement, "ExitCorridorEast", Vector3(0.18, 3.25, 5.6), Vector3(1.8, -2.5, -6.2), wall)
	_add_box(basement, "ExitCorridorCeiling", Vector3(3.6, 0.18, 5.6), Vector3(0, -0.9, -6.2), wall)
	_add_box(basement, "BasementWorkTable", Vector3(1.35, 0.12, 0.86), Vector3(-2.0, -3.28, -1.0), Color(0.18, 0.12, 0.08))
	for leg_x in [-2.55, -1.45]:
		for leg_z in [-1.32, -0.68]:
			_add_box(basement, "WorkbenchLeg_%s_%s" % [leg_x, leg_z], Vector3(0.12, 0.72, 0.12), Vector3(leg_x, -3.65, leg_z), Color(0.12, 0.08, 0.055))
	var bar := _spawn_asset(basement, CROWBAR, "CrowbarPickup", Vector3(-2.0, -3.22, -0.71), 0.72, 0)
	bar.rotation = Vector3(0.16, 0.06, PI/2)
	bar.position.y += -3.217 - _mesh_bounds(bar, basement).position.y
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://Assets/Models/Room/GLB/Crowbar/forged_steel.gdshader")
	steel.set_shader_parameter("finish_map", preload("res://Assets/Models/Room/GLB/Crowbar/steel_finish.png"))
	for part: MeshInstance3D in bar.find_children("*", "MeshInstance3D", true, false):
		part.material_override = steel
	_spawn_asset(basement, FLASHLIGHT, "BasementFlashlight", Vector3(-2.35, -3.16, -0.8), 0.22, 0.2)
	_add_box(basement, "BasementShelf", Vector3(0.42, 1.85, 2.2), Vector3(3.5, -3.1, -0.15), Color(0.16, 0.11, 0.075))
	for shelf_y in [-3.72, -3.08, -2.44]:
		_add_box(basement, "ShelfBoard_%s" % shelf_y, Vector3(0.6, 0.08, 2.1), Vector3(3.18, shelf_y, -0.15), Color(0.24, 0.16, 0.10))
	for crate_index in range(3):
		_add_box(basement, "Crate_%d" % crate_index, Vector3(0.58, 0.55, 0.55), Vector3(2.55, -3.75, -2.5 + crate_index * 0.7), Color(0.22, 0.16, 0.10))
	# Extra clutter from the supplied prop packs: ritual candles, a discarded note, and cellar supplies.
	_spawn_asset(basement, CANDLE, "BasementCandle_Workbench", Vector3(-1.65, -3.18, -1.0), 0.18, 0.0)
	_spawn_asset(basement, CANDLE, "BasementCandle_Shelf", Vector3(3.12, -3.68, -0.72), 0.15, 0.0)
	_place_letter(basement, "BasementScrawledNote", Vector3(2.55, -3.472, -1.10), -0.17)
	_spawn_lowpoly(basement, "CardboardBox01", "CardboardBox01.glb", "CellarBoxA", Vector3(2.8, -4.0, 2.2), 0.74, 0.3)
	_spawn_lowpoly(basement, "CardboardBox02", "CardboardBox02.glb", "CellarBoxB", Vector3(3.25, -4.0, 2.45), 0.68, -0.15)
	_spawn_lowpoly(basement, "Chainlink", "Chainlink.glb", "BasementHangingChain", Vector3(-3.75, -1.9, 1.0), 0.85, 0.0)
	_spawn_lowpoly(basement, "Paperback", "Paperback.glb", "BasementRitualBook", Vector3(-1.85, -3.17, -0.95), 0.36, -0.18)
	_spawn_asset(basement, LAMP, "BasementWorkLamp", Vector3(-2.25, -3.2, -1.0), 0.25, 0.0)
	_add_box(basement, "CellarSackA", Vector3(0.55, 0.62, 0.48), Vector3(-3.25, -3.72, -2.2), Color(0.24, 0.20, 0.13), false)
	_add_box(basement, "CellarSackB", Vector3(0.48, 0.52, 0.48), Vector3(-3.0, -3.77, -2.58), Color(0.20, 0.17, 0.12), false)
	_add_box(basement, "BrokenPlankStack", Vector3(1.1, 0.18, 0.38), Vector3(-2.9, -3.66, 1.95), Color(0.24, 0.16, 0.09), false)
	_add_box(basement, "JarsOnShelf", Vector3(0.55, 0.38, 0.62), Vector3(3.15, -3.43, -0.15), Color(0.20, 0.23, 0.20), false)
	_add_box(basement, "RitualMarking", Vector3(0.03, 0.01, 0.42), Vector3(0.0, -4.025, -2.55), Color(0.34, 0.12, 0.08), false)
	_add_interaction("CrowbarInteraction", "crowbar", "E — pegar o pé de cabra", Vector3(-2.0, -3.1, -1.0), Vector3(0.8, 0.65, 0.75))
	_add_interaction("BasementNoteInteraction", "basement_note", "E — ler a anotação", Vector3(2.75, -3.5, -1.2), Vector3(0.8, 0.8, 0.8))
	_add_interaction("BasementExitInteraction", "basement_exit", "E — forçar a porta", Vector3(0, -2.45, -3.08), Vector3(0.9, 1.1, 0.8))
	_add_light(basement, "BasementBareBulb", Vector3(-1.4, -1.45, -0.6), Color(0.68, 0.74, 0.82), 1.5, 8.5)
	_add_light(basement, "BasementWorkLampGlow", Vector3(-2.25, -2.85, -1.0), Color(1.0, 0.68, 0.36), 1.15, 5.2, false)
	_add_light(basement, "BasementStairFill", Vector3(2.0, -1.75, 1.0), Color(0.86, 0.78, 0.60), 0.95, 5.8, false)
	_add_light(basement, "BasementCorridorLight", Vector3(0.0, -2.05, -5.8), Color(0.58, 0.68, 0.78), 0.8, 5.5, false)

	# Both ends meet the finished floors. Leave a level turning space at the foot.
	var foot := Vector3(-2.45, -4.04, 0.9)
	var landing := Vector3(2.18, -0.01, 0.9)
	var span := landing - foot
	var angle := atan2(span.y, span.x)
	var normal := Vector3(-sin(angle), cos(angle), 0)
	# The collider is invisible so its slope cannot cover the wooden treads.
	var ramp := _add_collision_box(basement, "HatchStairRamp", Vector3(span.length(), 0.16, 1.9), (foot + landing) * 0.5 - normal * 0.08)
	ramp.rotation.z = angle
	for i in 20:
		var tread := foot.lerp(landing, (i + 0.5) / 20.0)
		_add_box(basement, "HatchStep_%02d" % i, Vector3(span.x / 20.0 + 0.012, span.y / 20.0, 1.9), tread - Vector3.UP * span.y / 40.0, Color(0.25, 0.17, 0.10), false)
	_add_light(basement, "LuzDoPrimeiroDegrau", Vector3(-3.42, -2.35, 1.2), Color(0.93, 0.68, 0.40), 0.65, 3.2, false)

func _build_upper_house() -> void:
	# The cellar passage now climbs back into the main house instead of ending at a dead door.
	var stair_run := 9.6
	var stair_rise := 4.0
	var stair_angle := atan2(stair_rise, stair_run)
	var stair_length := Vector2(stair_run, stair_rise).length()
	var stair_ramp := _add_box(self, "ReturnStairRamp", Vector3(2.8, 0.22, stair_length), Vector3(0.0, -2.14, -13.0), Color(0.19, 0.15, 0.11))
	stair_ramp.rotation.x = stair_angle
	for side in [-1.0, 1.0]:
		_add_box(self, "ReturnStairWall", Vector3(0.18,7.52,9.62), Vector3(side * 1.49,-0.54,-13), Color(0.13,0.105,0.085))
		_add_box(self, "ParedeDoPeDaEscada", Vector3(0.32,3.25,0.18), Vector3(side*1.65,-2.48,-8.20), Color(0.13,0.105,0.085))
	var stair_ceiling := _add_box(self,"ReturnStairCeiling",Vector3(3.16,0.22,stair_length+0.36),Vector3(0,1.10,-13),Color(0.12,0.10,0.09))
	stair_ceiling.rotation.x = stair_angle
	for i in range(15):
		var stair_y := -3.94 + float(i) * (stair_rise / 14.0)
		var stair_z := -8.2 - float(i) * (stair_run / 14.0)
		_add_box(self, "ReturnStep_%02d" % i, Vector3(2.55, 0.08, 0.72), Vector3(0.0, stair_y, stair_z), Color(0.30, 0.22, 0.14), false)
	_add_light(self, "ReturnStairSconce", Vector3(0.0, -0.3, -15.8), Color(0.86, 0.63, 0.38), 1.05, 7.0, false)

	var hall := Node3D.new()
	hall.name = "UpperHall"
	add_child(hall)
	_add_box(hall, "HallFloor", Vector3(5.0, 0.22, 13.2), Vector3(0.0, -0.12, -24.4), Color(0.17, 0.14, 0.115))
	_add_box(hall, "HallCeiling", Vector3(5.0, 0.18, 13.2), Vector3(0.0, 3.18, -24.4), Color(0.105, 0.09, 0.08))
	# Offset the passage on the landing so the upstairs gallery cannot look straight into the cellar.
	_add_box(hall,"ParedeDoVestibulo",Vector3(3.35,3.20,0.18),Vector3(-0.82,1.60,-19.25),Color(0.20,0.16,0.13))
	_set_piece(hall,"RetroMansion/picture8","RetratoDoVestibulo",Vector3(-0.70,1.18,-19.37),0.48,PI)
	# Door openings on both sides lead into the kitchen and the owner's bedroom.
	_add_box(hall, "HallWestNear", Vector3(0.18, 3.2, 2.0), Vector3(-2.5, 1.6, -18.0), Color(0.20, 0.16, 0.13))
	_add_box(hall, "HallWestFar", Vector3(0.18, 3.2, 7.0), Vector3(-2.5, 1.6, -27.5), Color(0.20, 0.16, 0.13))
	_add_box(hall, "HallEastNear", Vector3(0.18, 3.2, 2.0), Vector3(2.5, 1.6, -18.0), Color(0.20, 0.16, 0.13))
	_add_box(hall, "HallEastFar", Vector3(0.18, 3.2, 7.0), Vector3(2.5, 1.6, -27.5), Color(0.20, 0.16, 0.13))
	_add_box(hall, "KitchenDoorwayFloor", Vector3(1.5, 0.22, 5.0), Vector3(3.25, -0.12, -21.5), Color(0.18, 0.15, 0.12))
	_add_box(hall, "OwnerRoomDoorwayFloor", Vector3(1.5, 0.22, 5.0), Vector3(-3.25, -0.12, -21.5), Color(0.16, 0.13, 0.12))
	# Enclose the sides of both bridges and the shoulders of the stair landing.
	var plaster := Color(0.20, 0.16, 0.13)
	for side in [-1.0, 1.0]:
		_add_box(hall,"BridgeCeiling", Vector3(1.5,0.18,5),Vector3(side*3.25,3.18,-21.5),plaster)
		for jamb_z in [-19.0, -24.0]:
			_add_box(hall, "BridgeWall", Vector3(1.5, 3.2, 0.14), Vector3(side * 3.25, 1.6, jamb_z), plaster)
		_add_box(hall, "LandingWall", Vector3(1.1, 3.2, 0.18), Vector3(side * 1.95, 1.6, -17.8), plaster)
	for sconce_z in [-18.0, -24.0, -29.0]:
		_add_box(hall, "HallSconce_%s" % sconce_z, Vector3(0.12, 0.42, 0.30), Vector3(-2.38, 2.15, sconce_z), Color(0.50, 0.31, 0.15), false)
		_add_light(hall, "HallLight_%s" % sconce_z, Vector3(-2.05, 2.0, sconce_z), Color(0.82, 0.54, 0.31), 0.55, 4.3, false)

	_build_kitchen()
	_build_owner_bedroom()
	_build_bathroom()
	_build_living_room()
	_build_ritual_room()

func _build_kitchen() -> void:
	var room := Node3D.new()
	room.name = "Kitchen"
	add_child(room)
	_add_box(room, "KitchenFloor", Vector3(8.0, 0.22, 9.0), Vector3(8.0, -0.12, -21.0), Color(0.20, 0.17, 0.14))
	_add_box(room, "KitchenCeiling", Vector3(8.0, 0.18, 9.0), Vector3(8.0, 3.18, -21.0), Color(0.10, 0.09, 0.08))
	_add_box(room, "KitchenEastWall", Vector3(0.18, 3.2, 9.0), Vector3(12.0, 1.6, -21.0), Color(0.20, 0.16, 0.13))
	_add_box(room, "KitchenNorthWall", Vector3(8.0, 3.2, 0.18), Vector3(8.0, 1.6, -16.5), Color(0.20, 0.16, 0.13))
	_add_box(room, "KitchenSouthWall", Vector3(8.0, 3.2, 0.18), Vector3(8.0, 1.6, -25.5), Color(0.20, 0.16, 0.13))
	# The west wall is split to leave a real doorway into the hall.
	_add_box(room, "KitchenWestNorth", Vector3(0.18, 3.2, 2.5), Vector3(4.0, 1.6, -17.75), Color(0.20, 0.16, 0.13))
	_add_box(room, "KitchenWestSouth", Vector3(0.18, 3.2, 2.0), Vector3(4.0, 1.6, -25.0), Color(0.20, 0.16, 0.13))
	_add_box(room, "SinkCounter", Vector3(0.72, 0.95, 4.8), Vector3(11.25, 0.48, -21.0), Color(0.28, 0.22, 0.16))
	_add_box(room, "Countertop", Vector3(1.02, 0.12, 5.0), Vector3(11.0, 1.0, -21.0), Color(0.34, 0.29, 0.22), false)
	_add_box(room, "SinkBasin", Vector3(0.46, 0.08, 0.72), Vector3(10.9, 0.93, -20.4), Color(0.08, 0.10, 0.10), false)
	_add_box(room, "KitchenIsland", Vector3(2.0, 0.95, 1.2), Vector3(7.5, 0.48, -21.2), Color(0.25, 0.18, 0.12))
	_add_box(room, "KitchenIslandTop", Vector3(2.15, 0.12, 1.3), Vector3(7.5, 1.02, -21.2), Color(0.34, 0.27, 0.19), false)

	_spawn_lowpoly(room, "Table01", "Table01.glb", "KitchenTable_Detailed", Vector3(8.0, 0.0, -18.8), 0.95, PI * 0.5)
	for chair_index in range(2):
		var chair_x := 7.45 + float(chair_index) * 1.1
		_spawn_lowpoly(room, "Chair", "Chair.glb", "KitchenChair_South_%d" % chair_index, Vector3(chair_x, 0.0, -17.65), 1.0, PI)
		_spawn_lowpoly(room, "Chair", "Chair.glb", "KitchenChair_North_%d" % chair_index, Vector3(chair_x, 0.0, -19.95), 1.0, 0.0)


	_display_prop(room, "Plate", "KitchenPlate", Vector3(7.45, 0.775, -18.8), 0.26, 0.0)
	_display_prop(room, "Teacup", "KitchenTeacup", Vector3(8.55, 0.775, -18.62), 0.105, 0.0)
	_display_prop(room, "CutleryKnife", "KitchenKnifeOnTable", Vector3(7.40, 0.775, -19.05), 0.21, 0.2)
	_display_prop(room, "CutleryFork", "KitchenForkOnTable", Vector3(7.02, 0.775, -19.05), 0.19, -0.1)

	_spawn_lowpoly(room, "Closet01Isolated", "Closet01Isolated.glb", "PantryCabinet_Detailed", Vector3(10.8, 0.02, -23.8), 0.92, PI * 0.5)
	_spawn_asset(room, CANDLE, "KitchenColdCandle", Vector3(8.0, 1.12, -21.2), 0.15, 0.0)
	_place_letter(room, "KitchenLetter", Vector3(7.91, 1.084, -20.89), 0.18)
	_display_prop(room, "CoffeeMug", "ColdCoffeeMug", Vector3(8.32, 1.10, -21.15), 0.115, 0.0)
	_display_prop(room, "BottleWine01", "KitchenOldBottle", Vector3(7.05, 1.08, -21.0), 0.295, 0.1)
	_spawn_lowpoly(room, "CardboardBox01", "CardboardBox01.glb", "KitchenSupplyBox", Vector3(5.1, 0.02, -17.0), 0.7, 0.4)
	_spawn_lowpoly(room, "WallClock01", "WallClock01.glb", "KitchenWallClock", Vector3(11.82, 2.3, -18.0), 0.72, -PI * 0.5)
	_add_interaction("KitchenNoteInteraction", "kitchen_note", "E - ler a carta na mesa", Vector3(8.0, 1.05, -21.2), Vector3(0.9, 0.7, 0.8))
	var pantry_hide := _add_interaction("PantryHideInteraction", "hide_spot", "E - esconder-se na despensa", Vector3(10.0, 0.0, -23.8), Vector3(1.1, 1.2, 1.1))
	pantry_hide.set_meta("spot_name", "despensa")
	pantry_hide.set_meta("hide_position", Vector3(10.8, 0.02, -23.4))
	_furnish_kitchen_worktops(room)
	_add_light(room, "KitchenWeakBulb", Vector3(8.0, 2.65, -21.0), Color(0.92, 0.72, 0.48), 0.75, 6.5, false)

func _furnish_kitchen_worktops(room: Node3D) -> void:
	var electric := "Electronics_kitchen/"
	var psx := "PSXKitchen/"
	_set_piece(room,electric+"fridge","GeladeiraAntiga",Vector3(5.18,0,-24.67),1.74,PI,true)
	_set_piece(room,electric+"stove","Fogao",Vector3(11.28,0,-17.98),0.93,PI/2,true)
	_set_piece(room,electric+"cooking_pot","PanelaDoFogao",Vector3(11.36,0.93,-18.10),0.26)
	_set_piece(room,psx+"pan","Frigideira",Vector3(11.15,0.93,-17.82),0.33,PI/2)
	_set_piece(room,psx+"knife_block","CepoDeFacas",Vector3(11.25,1.06,-18.73),0.26,PI/2)
	_set_piece(room,psx+"dirty_plate","LoucaUsada",Vector3(10.99,1.06,-20.70),0.235)
	_set_piece(room,electric+"blender","Liquidificador",Vector3(11.09,1.06,-21.53),0.38,PI/2)
	_add_box(room,"BalcaoDoCafe",Vector3(1.75,0.87,0.64),Vector3(6.65,0.435,-24.96),Color(0.24,0.16,0.10))
	_set_piece(room,psx+"microwave","MicroOndas",Vector3(6.13,0.87,-24.99),0.50,PI)
	_set_piece(room,electric+"coffee","Cafeteira",Vector3(7.18,0.87,-25.00),0.36,PI)
	_set_piece(room,psx+"bowl_02","TigelaDoCafe",Vector3(6.68,0.87,-24.84),0.16)
	_set_piece(room,psx+"toast","Torrada",Vector3(6.88,0.87,-24.83),0.11,0.12)
	_add_box(room,"PrateleiraDosCereais",Vector3(1.68,0.065,0.34),Vector3(6.68,1.62,-25.22),Color(0.23,0.17,0.12))
	_set_piece(room,psx+"Choco_Chumps_box","CerealDeChocolate",Vector3(6.10,1.653,-25.22),0.30,PI)
	_set_piece(room,psx+"Chipsy_Chunks_box","CerealDeMilho",Vector3(6.38,1.653,-25.21),0.28,PI-0.05)
	_set_piece(room,psx+"soda_bottle","GarrafaDaDespensa",Vector3(7.15,1.653,-25.23),0.29)
	_set_piece(room,psx+"pizza_box_semi_close_with_pizza","PizzaEsquecida",Vector3(7.36,1.08,-21.52),0.35,-0.08)
	_set_piece(room,psx+"can_cola_cola","LataNaIlha",Vector3(7.08,1.08,-21.56),0.12)

func _build_owner_bedroom() -> void:
	var room := Node3D.new()
	room.name = "OwnerBedroom"
	add_child(room)
	_add_box(room, "OwnerRoomFloor", Vector3(8.0, 0.22, 9.0), Vector3(-8.0, -0.12, -21.0), Color(0.17, 0.13, 0.12))
	_add_box(room, "OwnerRoomCeiling", Vector3(8.0, 0.18, 9.0), Vector3(-8.0, 3.18, -21.0), Color(0.09, 0.075, 0.075))
	_add_box(room, "OwnerRoomWestWall", Vector3(0.18, 3.2, 9.0), Vector3(-12.0, 1.6, -21.0), Color(0.18, 0.13, 0.13))
	_add_box(room, "OwnerRoomNorthWall", Vector3(8.0, 3.2, 0.18), Vector3(-8.0, 1.6, -16.5), Color(0.18, 0.13, 0.13))
	_add_box(room, "OwnerRoomSouthWall", Vector3(8.0, 3.2, 0.18), Vector3(-8.0, 1.6, -25.5), Color(0.18, 0.13, 0.13))
	_add_box(room, "OwnerRoomEastNorth", Vector3(0.18, 3.2, 2.5), Vector3(-4.0, 1.6, -17.75), Color(0.18, 0.13, 0.13))
	_add_box(room, "OwnerRoomEastSouth", Vector3(0.18, 3.2, 2.0), Vector3(-4.0, 1.6, -25.0), Color(0.18, 0.13, 0.13))
	_spawn_lowpoly(room, "Bed", "Bed.glb", "OwnersBed_Detailed", Vector3(-8.5, 0.0, -21.4), 1.25, PI * 0.5)

	_spawn_asset(room, NIGHTSTAND, "OwnersNightstand", Vector3(-10.8, 0.0, -19.5), 0.75, 0.0)
	_spawn_asset(room, LAMP, "OwnersLamp", Vector3(-10.87, 0.456, -19.55), 0.25, 0.0)
	_display_prop(room, "AlarmClock", "OwnersAlarmClock", Vector3(-10.66,0.456,-19.36), 0.16, 0.0)

	_spawn_lowpoly(room, "Closet01Isolated", "Closet01Isolated.glb", "OwnersWardrobe_Detailed", Vector3(-10.8, 0.02, -23.8), 1.0, -PI * 0.5)
	var closet_hide := _add_interaction("OwnerClosetHide", "hide_spot", "E - esconder-se no armário", Vector3(-9.8, 0.0, -23.8), Vector3(1.05, 1.2, 1.0))
	closet_hide.set_meta("spot_name", "armário do quarto")
	closet_hide.set_meta("hide_position", Vector3(-10.8, 0.02, -23.4))
	var bed_hide := _add_interaction("OwnerBedHide", "hide_spot", "E - esconder-se embaixo da cama", Vector3(-8.5, 0.0, -23.0), Vector3(1.1, 0.85, 1.0))
	bed_hide.set_meta("spot_name", "embaixo da cama")
	bed_hide.set_meta("hide_position", Vector3(-8.5, 0.02, -22.0))
	_add_box(room, "DiaryDesk", Vector3(1.65, 0.92, 0.75), Vector3(-8.6, 0.46, -19.15), Color(0.28, 0.19, 0.11))
	_place_letter(room, "OwnersDiary", Vector3(-8.6, 0.924, -19.0), -0.1)
	_display_prop(room, "Paperback", "OwnersDiaryBook", Vector3(-8.15, 0.92, -19.25), 0.2, 0.15)
	_display_prop(room, "Photoframe", "OwnersFamilyPhoto", Vector3(-9.0, 0.94, -19.3), 0.19, -0.2)
	_spawn_lowpoly(room, "KidsDrawing", "KidsDrawing.glb", "ChildDrawingByBed", Vector3(-11.82, 1.7, -22.0), 0.72, -PI * 0.5)
	_add_interaction("OwnersDiaryInteraction", "owner_note", "E - ler o diário", Vector3(-8.6, 0.9, -19.0), Vector3(0.8, 0.7, 0.7))
	_add_box(room, "FamilyPortraitFrame", Vector3(0.1, 1.1, 0.78), Vector3(-11.82, 2.1, -20.5), Color(0.08, 0.055, 0.04), false)
	_add_box(room, "FamilyPortrait", Vector3(0.04, 0.9, 0.58), Vector3(-11.75, 2.1, -20.5), Color(0.26, 0.20, 0.18), false)
	_add_light(room, "OwnerRoomLampGlow", Vector3(-8.6, 2.55, -21.0), Color(0.68, 0.38, 0.30), 0.65, 5.8, false)

func _build_bathroom() -> void:
	var room := Node3D.new()
	room.name = "Bathroom"
	add_child(room)
	_add_box(room, "BathroomFloor", Vector3(6.0, 0.22, 7.0), Vector3(-10.0, -0.12, -35.5), Color(0.19, 0.18, 0.17))
	_add_box(room, "BathroomCeiling", Vector3(6.0, 0.18, 7.0), Vector3(-10.0, 3.18, -35.5), Color(0.09, 0.09, 0.085))
	_add_box(room, "BathroomWestWall", Vector3(0.18, 3.2, 7.0), Vector3(-13.0, 1.6, -35.5), Color(0.18, 0.16, 0.15))
	_add_box(room, "BathroomNorthWall", Vector3(6.0, 3.2, 0.18), Vector3(-10.0, 1.6, -32.0), Color(0.18, 0.16, 0.15))
	_add_box(room, "BathroomSouthWall", Vector3(6.0, 3.2, 0.18), Vector3(-10.0, 1.6, -39.0), Color(0.18, 0.16, 0.15))
	_add_box(room, "BathroomEastNorth", Vector3(0.18, 3.2, 2.5), Vector3(-7.0, 1.6, -33.25), Color(0.18, 0.16, 0.15))
	_add_box(room, "BathroomEastSouth", Vector3(0.18, 3.2, 2.5), Vector3(-7.0, 1.6, -37.75), Color(0.18, 0.16, 0.15))
	_add_box(room, "BathDoorwayFloor", Vector3(1.0, 0.22, 3.0), Vector3(-6.5, -0.12, -35.5), Color(0.19, 0.18, 0.17))
	_add_box(room,"TetoDaPassagemDoBanho",Vector3(1.04,0.18,3.04),Vector3(-6.50,3.18,-35.50),Color(0.11,0.10,0.09))
	_furnish_bath(room)
	_add_box(room, "BathroomMirrorFrame", Vector3(0.10, 1.0, 0.78), Vector3(-12.82, 2.0, -33.8), Color(0.08, 0.07, 0.06), false)
	_add_box(room, "BathroomMirror", Vector3(0.025, 0.82, 0.58), Vector3(-12.75, 2.0, -33.8), Color(0.28, 0.31, 0.31), false)
	_add_box(room, "MedicineCabinet", Vector3(0.65, 0.8, 0.35), Vector3(-10.0, 1.55, -32.5), Color(0.23, 0.18, 0.14))
	_display_prop(room, "PillBottle01", "BathroomMedicineBottle", Vector3(-10.0, 2.0, -32.48), 0.095, 0.0)
	_display_prop(room, "HandMirror", "BathroomHandMirror", Vector3(-10.21,1.95,-32.5), 0.205)
	_display_prop(room, "BottleWine01", "BathroomAmberBottle", Vector3(-9.78,1.95,-32.5), 0.16, 0.15)
	_spawn_lowpoly(room, "CardboardBox02", "CardboardBox02.glb", "BathroomLinenBox", Vector3(-7.75, 0.02, -33.2), 0.68, -0.2)
	_add_box(room, "BathroomTowelRail", Vector3(0.08, 0.08, 0.95), Vector3(-12.78, 1.52, -36.1), Color(0.34, 0.30, 0.25), false)
	_add_box(room, "BathroomHangingTowel", Vector3(0.06, 0.68, 0.72), Vector3(-12.72, 1.12, -36.1), Color(0.32, 0.27, 0.23), false)
	_add_interaction("BathroomMirrorInteraction", "bathroom_mirror", "E - olhar o espelho", Vector3(-12.0, 1.45, -33.8), Vector3(0.9, 1.0, 0.8))
	_add_light(room, "BathroomFlickerLight", Vector3(-10.0, 2.8, -35.5), Color(0.68, 0.76, 0.78), 0.8, 5.5, false)

func _furnish_bath(room: Node3D) -> void:
	var pack := "Bath_Hygiene/"
	_set_piece(room,pack+"toilet","VasoComTampa",Vector3(-8.55,0,-38.34),0.82,PI,true)
	_set_piece(room,pack+"bin","LixeiraDoBanho",Vector3(-8.02,0,-38.45),0.31,0,true)
	_set_piece(room,pack+"washbasin","GabineteDaPia",Vector3(-12.53,0,-33.82),0.96,-PI/2,true)
	_set_piece(room,pack+"shelf","PrateleiraDaPia",Vector3(-12.71,1.03,-33.82),0.84,PI/2)
	_set_piece(room,pack+"soap","SaboneteLiquido",Vector3(-12.69,1.221,-33.53),0.175)
	_set_piece(room,pack+"brush","Escova",Vector3(-12.64,1.221,-33.78),0.175)
	_set_piece(room,pack+"paste","CremeDental",Vector3(-12.73,1.221,-33.96),0.15,0.12)
	_set_piece(room,pack+"washer","Lavadora",Vector3(-9.03,0,-32.58),0.90,0,true)
	_set_piece(room,pack+"powder","SabaoEmPo",Vector3(-9.17,0.901,-32.65),0.22)
	_set_piece(room,pack+"softener","Amaciante",Vector3(-8.87,0.901,-32.68),0.24)
	_set_piece(room,pack+"basket","CestoDeRoupa",Vector3(-8.32,0,-32.66),0.54,0,true)
	_set_piece(room,pack+"rolls","RolosReserva",Vector3(-9.91,1.134,-38.74),0.20)
	# Recessed shower corner. The player enters from the room along the open side.
	_add_box(room,"PisoDoBox",Vector3(1.23,0.045,1.58),Vector3(-12.20,0.008,-37.98),Color(0.34,0.36,0.34))
	_add_box(room,"Ralo",Vector3(0.12,0.008,0.12),Vector3(-12.56,0.034,-38.35),Color(0.09,0.10,0.10),false)
	for i in 3:
		_add_box(room,"FendaRalo",Vector3(0.012,0.003,0.086),Vector3(-12.59+i*0.03,0.039,-38.35),Color(0.04,0.04,0.04),false)
	var glass := _add_box(room,"VidroFixoDoBox",Vector3(0.042,1.86,0.77),Vector3(-11.60,0.96,-38.45),Color(0.59,0.69,0.66))
	var pane := glass.find_children("*","MeshInstance3D",false,false)[0] as MeshInstance3D
	var frosted := StandardMaterial3D.new()
	frosted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frosted.albedo_color = Color(0.47,0.63,0.60,0.32)
	frosted.roughness = 0.72
	pane.material_override = frosted
	for end_z in [-38.83,-38.065]:
		_add_box(room,"PerfilDoBox",Vector3(0.046,1.88,0.035),Vector3(-11.6,0.97,end_z),Color(0.23,0.24,0.23),false)
	_set_piece(room,pack+"shower","DuchaDeParede",Vector3(-12.73,1.64,-37.93),0.43,-PI/2)
	_set_piece(room,pack+"tap","RegistroDaDucha",Vector3(-12.83,1.03,-37.93),0.17,-PI/2)
	_set_piece(room,pack+"shelf","PortaXampus",Vector3(-12.28,1.04,-38.79),0.53,PI)
	_set_piece(room,pack+"shampoo","Xampu",Vector3(-12.43,1.161,-38.79),0.18)
	_set_piece(room,pack+"shampoo2","Condicionador",Vector3(-12.22,1.161,-38.79),0.19)

func _build_living_room() -> void:
	var room := Node3D.new()
	room.name = "LivingRoom"
	add_child(room)
	_add_box(room, "LivingFloor", Vector3(12.0, 0.22, 10.0), Vector3(0.0, -0.12, -36.0), Color(0.17, 0.14, 0.12))
	_add_box(room, "LivingCeiling", Vector3(12.0, 0.18, 10.0), Vector3(0.0, 3.18, -36.0), Color(0.09, 0.08, 0.075))
	_add_box(room, "LivingWestWallNorth", Vector3(0.18, 3.2, 3.0), Vector3(-6.0, 1.6, -32.5), Color(0.19, 0.15, 0.12))
	_add_box(room, "LivingWestWallSouth", Vector3(0.18, 3.2, 4.0), Vector3(-6.0, 1.6, -39.0), Color(0.19, 0.15, 0.12))
	_add_box(room, "LivingEastWallFront", Vector3(0.18, 3.2, 4.1), Vector3(6.0, 1.6, -33.05), Color(0.19, 0.15, 0.12))
	_add_box(room, "LivingEastWallBack", Vector3(0.18, 3.2, 4.1), Vector3(6.0, 1.6, -38.95), Color(0.19, 0.15, 0.12))
	_add_box(room, "FrontDoorBlocker", Vector3(0.22, 2.45, 1.8), Vector3(5.9, 1.2, -36.0), Color(0.11, 0.075, 0.055))
	front_door_blocker = get_node("LivingRoom/FrontDoorBlocker") as StaticBody3D
	_spawn_asset(room, DOOR, "FrontEntranceDoor", Vector3(5.78, 0.0, -36.0), 1.05, PI * 0.5)
	_add_box(room, "FrontPorch", Vector3(5.0, 0.22, 4.0), Vector3(8.5, -0.12, -36.0), Color(0.12, 0.11, 0.10))
	_add_box(room, "PorchStep", Vector3(4.0, 0.28, 1.25), Vector3(8.6, -0.32, -38.5), Color(0.16, 0.14, 0.12))
	_add_box(room, "HallToLivingNorthLeft", Vector3(4.0, 3.2, 0.18), Vector3(-4.0, 1.6, -31.0), Color(0.19, 0.15, 0.12))
	_add_box(room, "HallToLivingNorthRight", Vector3(4.0, 3.2, 0.18), Vector3(4.0, 1.6, -31.0), Color(0.19, 0.15, 0.12))
	_add_box(room, "LivingSouthWallLeft", Vector3(4.0, 3.2, 0.18), Vector3(-4.0, 1.6, -41.0), Color(0.19, 0.15, 0.12))
	_add_box(room, "LivingSouthWallRight", Vector3(4.0, 3.2, 0.18), Vector3(4.0, 1.6, -41.0), Color(0.19, 0.15, 0.12))
	_add_box(room, "RitualPassageFloor", Vector3(4.0, 0.22, 2.0), Vector3(0.0, -0.12, -42.0), Color(0.13, 0.11, 0.105))
	for side in [-1.0, 1.0]:
		_add_box(room, "RitualPassageWall", Vector3(0.16, 3.2, 2.1), Vector3(side * 2.0, 1.6, -42), Color(0.16, 0.12, 0.11))
		_add_box(room, "BathPassageWall", Vector3(1.0, 3.2, 0.12), Vector3(-6.5, 1.6, -35.5 + side * 1.5), Color(0.20, 0.17, 0.16))
		_add_box(room, "PorchSide", Vector3(5, 1.2, 0.15), Vector3(8.5, 0.6, -36 + side * 2.0), Color(0.23, 0.16, 0.10))
	_add_box(room, "PorchRailing", Vector3(0.15, 1.2, 4), Vector3(10.95, 0.6, -36), Color(0.23, 0.16, 0.10))

	var sofa_visual := _spawn_lowpoly(room, "Couch", "Couch.glb", "LivingRoomSofa_Detailed", Vector3(-2.1, 0.02, -34.1), 1.0, 0.0)
	if sofa_visual:
		sofa_visual.scale = Vector3(1.10, 0.95, 1.04)

	_spawn_lowpoly(room, "Table01", "Table01.glb", "LivingRoomCoffeeTable", Vector3(-1.4, 0.02, -36.0), 0.8, PI * 0.5)
	_spawn_lowpoly(room, "TV", "TV.glb", "LivingRoomTelevision", Vector3(4.65, 0.72, -40.28), 1.25, PI)
	_add_box(room, "TVStand", Vector3(0.55, 0.72, 2.2), Vector3(4.65, 0.36, -40.25), Color(0.17, 0.105, 0.067))
	_display_prop(room, "TVRemote", "TVRemoteOnTable", Vector3(-1.35, 0.672, -35.82), 0.19, 0.3)
	_display_prop(room, "Magazine", "LivingRoomMagazine", Vector3(-1.7, 0.672, -36.15), 0.26, -0.2)
	_spawn_lowpoly(room, "RoomRug", "RoomRug.glb", "LivingRoomRug", Vector3(-1.4, 0.01, -36.0), 3.2, 0.0)
	_spawn_lowpoly(room, "GrandfatherClock", "GrandfatherClock.glb", "LivingRoomGrandfatherClock", Vector3(5.15, 0.02, -33.2), 0.8, PI)
	_set_piece(room, "RetroMansion/single_sofa", "PoltronaDaSala", Vector3(0.75, 0.0, -34.65), 0.80, -PI * 0.65, true)

	var family_photo := _display_prop(room, "Photoframe", "LivingRoomPhoto", Vector3(-2.52, 0.82, -40.03), 0.27, -0.12)
	_soft_highlight(family_photo, 0.18)
	_add_interaction("LivingNoteInteraction", "living_note", "E - examinar a fotografia", Vector3(-2.52, 0.95, -40.03), Vector3(0.35, 0.40, 0.35))
	var sofa_hide := _add_interaction("LivingHideInteraction", "hide_spot", "E - esconder-se atrás do sofá", Vector3(-3.0, 0.0, -35.6), Vector3(1.0, 0.9, 1.0))
	sofa_hide.set_meta("spot_name", "atrás do sofá")
	sofa_hide.set_meta("hide_position", Vector3(-3.0, 0.02, -35.6))
	_add_interaction("FrontDoorInteraction", "front_door", "E - tentar a porta da frente", Vector3(5.0, 1.0, -36.0), Vector3(1.0, 1.2, 1.0))
	_add_light(room, "LivingRoomCeilingLight", Vector3(0.0, 2.85, -36.0), Color(0.73, 0.52, 0.38), 0.7, 7.0, false)

func _build_ritual_room() -> void:
	var room := Node3D.new()
	room.name = "RitualRoom"
	add_child(room)
	_add_box(room, "RitualFloor", Vector3(14.0, 0.22, 14.0), Vector3(0.0, -0.12, -50.0), Color(0.10, 0.09, 0.095))
	_add_box(room, "RitualCeiling", Vector3(14.0, 0.18, 14.0), Vector3(0.0, 3.18, -50.0), Color(0.045, 0.04, 0.05))
	_add_box(room, "RitualWestWall", Vector3(0.18, 3.2, 14.0), Vector3(-7.0, 1.6, -50.0), Color(0.12, 0.085, 0.09))
	_add_box(room, "RitualEastWall", Vector3(0.18, 3.2, 14.0), Vector3(7.0, 1.6, -50.0), Color(0.12, 0.085, 0.09))
	_add_box(room, "RitualNorthLeft", Vector3(5.0, 3.2, 0.18), Vector3(-4.5, 1.6, -43.0), Color(0.12, 0.085, 0.09))
	_add_box(room, "RitualNorthRight", Vector3(5.0, 3.2, 0.18), Vector3(4.5, 1.6, -43.0), Color(0.12, 0.085, 0.09))
	_add_box(room, "RitualSouthWall", Vector3(14.0, 3.2, 0.18), Vector3(0.0, 1.6, -57.0), Color(0.12, 0.085, 0.09))
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var candle_pos := Vector3(cos(angle) * 3.0, 0.0, -50.0 + sin(angle) * 3.0)
		_spawn_asset(room, CANDLE, "RitualCandle_%02d" % i, candle_pos, 0.17, angle)
		var ritual_mark := _add_box(room, "RitualMark_%02d" % i, Vector3(0.04, 0.012, 2.4), Vector3(cos(angle) * 1.55, 0.015, -50.0 + sin(angle) * 1.55), Color(0.35, 0.08, 0.09), false)
		ritual_mark.rotation.y = angle
	_add_box(room, "RitualAltar", Vector3(1.8, 0.9, 1.15), Vector3(0.0, 0.45, -52.0), Color(0.17, 0.10, 0.08))
	_spawn_lowpoly(room, "CandleStand", "CandleStand.glb", "RitualCandleStand", Vector3(-2.5, 0.02, -53.5), 0.85, 0.0)
	_spawn_lowpoly(room, "ChainlinkHook", "ChainlinkHook.glb", "RitualWallHookA", Vector3(-6.78, 1.9, -48.0), 0.8, -PI * 0.5)
	_spawn_lowpoly(room, "CardboardBox01", "CardboardBox01.glb", "RitualOfferingBox", Vector3(5.95, 0.02, -55.65), 0.85, 0.25)
	_spawn_lowpoly(room, "Paperback", "Paperback.glb", "RitualBookStack", Vector3(0.60, 0.90, -52.0), 0.45, 0.2)
	_add_box(room, "RitualWallScratches", Vector3(0.035, 0.65, 0.48), Vector3(-6.86, 1.65, -51.0), Color(0.32, 0.10, 0.12), false)
	_place_letter(room, "FinalRitualLetter", Vector3(0.0, 0.904, -52.0), -0.08)
	_add_interaction("RitualLetterInteraction", "ritual_note", "E - ler o caderno do ritual", Vector3(0.0, 0.9, -52.0), Vector3(1.2, 1.0, 1.0))
	_add_light(room, "RitualCandleGlow", Vector3(0.0, 1.4, -50.0), Color(0.68, 0.10, 0.11), 1.0, 10.0, false)
	_add_light(room, "RitualBackLight", Vector3(0.0, 2.4, -55.0), Color(0.35, 0.27, 0.37), 0.55, 7.0, false)

func _place_letter(room: Node3D, label: String, base: Vector3, yaw: float) -> void:
	var paper := _spawn_asset(room, "res://Assets/Models/Cordatix/GLB/note__written.glb", label, base, 1.60, yaw)
	_soft_highlight(paper, 0.16)

func _soft_highlight(prop: Node3D, energy: float) -> void:
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(surface) as StandardMaterial3D
			if original:
				var material := original.duplicate() as StandardMaterial3D
				material.emission_enabled = true
				material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				material.emission = Color(0.80, 0.73, 0.59)
				material.emission_texture = material.albedo_texture
				material.emission_energy_multiplier = energy
				mesh.set_surface_override_material(surface, material)

# Fit the visible mesh, including offsets baked into the source GLB.
func _display_prop(room: Node3D, model: String, label: String, base: Vector3, length_m: float, yaw: float = 0.0) -> Node3D:
	var prop := _spawn_lowpoly(room, model, model + ".glb", label, base, 1, yaw)
	if not prop:
		return null
	var bounds := _mesh_bounds(prop, room)
	var factor := length_m / maxf(bounds.size[bounds.size.max_axis_index()], 0.001)
	prop.scale *= factor
	bounds = _mesh_bounds(prop, room)
	prop.position += base - Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	return prop

func _mesh_bounds(prop: Node3D, room: Node3D) -> AABB:
	var bounds := AABB()
	for piece in prop.find_children("*", "MeshInstance3D", true, false):
		var mesh := piece as MeshInstance3D
		var box: AABB = room.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds

func _install_door(label: String, center: Vector3, yaw: float, opening: float, lock_id: String = "") -> void:
	var frame := Node3D.new()
	frame.name = "Porta_" + label
	add_child(frame)
	frame.position = center
	frame.rotation.y = yaw
	var width := 1.18
	var pier := (opening - width) * 0.5
	var plaster := Color(0.22, 0.18, 0.15)
	for side in [-1.0, 1.0]:
		_add_box(frame, "Batente", Vector3(pier, 3.2, 0.18), Vector3(side * (width + pier) * 0.5, 1.6, 0), plaster)
	_add_box(frame, "Verga", Vector3(width, 1, 0.18), Vector3(0, 2.7, 0), plaster)
	var slab := _add_box(frame, "Folha", Vector3(width, 2.19, 0.09), Vector3(0, 1.095, 0), Color(0.32, 0.18, 0.105))
	for side in [-1.0, 1.0]:
		_add_box(slab, "Almofada", Vector3(0.93, 1.42, 0.025), Vector3(0, 0.21, side * 0.055), Color(0.25,0.14,0.085), false)
		_add_box(slab, "Puxador", Vector3(0.14, 0.045, 0.08), Vector3(0.43, -0.10, side * 0.09), Color(0.56,0.41,0.20), false)
	var area := _add_interaction("Acesso_" + label, "room_door", "E - abrir: " + label, center + Vector3.UP, Vector3(0.55,1,0.5))
	area.set_meta("lock_id", lock_id)
	area.set_meta("leaf", slab)

func _build_house_story() -> void:
	_install_door("cozinha", Vector3(4,0,-21.5), PI/2, 5)
	_install_door("quarto do dono", Vector3(-4,0,-21.5), PI/2, 5, "quarto")
	_install_door("sala", Vector3(0,0,-31), 0, 4)
	_install_door("banheiro", Vector3(-7,0,-35.5), PI/2, 2)
	_install_door("capela", Vector3(0,0,-43), 0, 4, "capela")
	var kitchen := $Kitchen as Node3D
	var living := $LivingRoom as Node3D
	var owner := $OwnerBedroom as Node3D
	var ritual := $RitualRoom as Node3D
	var bath := $Bathroom as Node3D
	_add_box(bath,"PrateleiraDeBanho",Vector3(1.45,0.065,0.30),Vector3(-10.45,1.10,-38.76),Color(0.26,0.21,0.15))
	_display_prop(bath,"PillBottle02","VidroEscuro",Vector3(-10.89,1.1325,-38.77),0.102)
	_display_prop(bath,"Glass02","CopoDeEnxague",Vector3(-10.63,1.1325,-38.73),0.11)
	_display_prop(bath,"Napkin02","PanoDobrado",Vector3(-10.15,1.1325,-38.76),0.24)
	var hall := $UpperHall as Node3D
	_add_box(hall,"AparadorDoCorredor",Vector3(0.44,0.87,1.65),Vector3(2.15,0.435,-27.4),Color(0.23,0.14,0.09))
	_display_prop(hall,"Vase","VasoSeco",Vector3(2.14,0.87,-27.86),0.30)
	_display_prop(hall,"Newspaper","CorreioAntigo",Vector3(2.13,0.87,-27.22),0.34,PI/2)
	_display_prop(hall,"Ashtray","Cinzeiro",Vector3(2.14,0.87,-26.81),0.13)
	_add_box(ritual,"BancoDeVigilia",Vector3(2.45,0.43,0.47),Vector3(-5.75,0.215,-52),Color(0.20,0.13,0.09))
	_display_prop(ritual,"Radio","RadioDeVigilia",Vector3(-6.31,0.43,-52),0.31)
	_display_prop(ritual,"Cassette","FitaDeOracoes",Vector3(-5.96,0.43,-52.05),0.10)
	_display_prop(ritual,"Letter","CartaDeDespedida",Vector3(-5.28,0.43,-52),0.23,-0.15)
	_display_prop(kitchen,"Bowl01","Fruteira",Vector3(11.08,1.06,-19.18),0.32)
	_display_prop(kitchen,"CutlerySpoonTable","ColherDeServir",Vector3(10.8,1.06,-19.32),0.21,0.2)
	_display_prop(owner,"BaseballBat","TacoGuardado",Vector3(-11.32,0.0,-24.78),0.78,PI/2)
	_display_prop(kitchen,"Plate","SegundoPrato",Vector3(8.55,0.775,-18.91),0.26)
	_display_prop(kitchen,"NapkinHolder","Guardanapos",Vector3(8,0.775,-18.57),0.17)
	_display_prop(kitchen,"Glass01","CopoNaPia",Vector3(11.15,1.06,-19.95),0.12)
	_display_prop(kitchen,"Bowl02","Tigela",Vector3(11,1.06,-22.52),0.31)
	_display_prop(kitchen,"Envelope","EnvelopeManchado",Vector3(10.87,1.06,-22.14),0.24,0.17)
	_add_interaction("EnvelopeDaCozinha","owner_key","E - abrir o envelope manchado",Vector3(10.87,1.06,-22.14),Vector3.ONE*0.35)
	_display_prop($Bedroom,"Baseball","BolaGuardada",Vector3(-3.67,0.9,-1.65),0.075)
	_display_prop($Bedroom,"NewspaperRolled","JornalAntigo",Vector3(-3.06,0.9,-1.72),0.32)
	_display_prop($Basement,"Hammer","Martelo",Vector3(-2.48,-3.22,-1.23),0.29,0.17)
	_display_prop(owner,"Pen","Caneta",Vector3(-8.32,0.92,-19.02),0.14)
	_display_prop(owner,"Teddybear","UrsoRemendado",Vector3(-7.97,0.92,-19.06),0.33)
	_add_box(living,"Aparador",Vector3(2.9,0.82,0.64),Vector3(-3.7,0.41,-39.95),Color(0.26,0.17,0.10))
	_display_prop(living,"Telephone","Telefone",Vector3(-4.60,0.82,-39.94),0.29)
	_display_prop(living,"VCR","Videocassete",Vector3(-3.90,0.82,-39.99),0.43)
	for i in 3:
		_display_prop(living,"VHSTape","Fita%d" % i,Vector3(-3.39+i*0.30,0.82,-39.91),0.19,0.08*i)
	_add_interaction("RecadoTelefone","phone_note","E - ouvir o último recado",Vector3(-4.60,0.9,-39.94),Vector3.ONE*0.45)
	_add_interaction("ArquivoFitas","tape_note","E - examinar as gravações",Vector3(-2.85,0.9,-39.94),Vector3.ONE*0.45)
	_add_box(owner,"MesaDoRelogio",Vector3(1.05,0.84,0.58),Vector3(-6.35,0.42,-24.7),Color(0.24,0.16,0.10))
	_display_prop(owner,"AlarmClock","RelogioComGaveta",Vector3(-6.35,0.84,-24.70),0.27)
	_add_interaction("FechoRelogio","clock_lock","E - ajustar o relógio",Vector3(-6.35,0.94,-24.7),Vector3.ONE*0.45)
	var safe_base := Vector3(3.8,0,-52.5)
	_add_box(ritual,"Pedestal",Vector3(1.15,0.80,0.82),safe_base+Vector3.UP*0.4,Color(0.19,0.16,0.13))
	# Hollow steel cabinet leaves the brass key visible inside when the panel slides aside.
	for side in [-1.0, 1.0]:
		_add_box(ritual,"LateralCofre",Vector3(0.06,0.72,0.62),safe_base+Vector3(side*0.45,1.16,0),Color(0.19,0.21,0.21))
		_add_box(ritual,"ChapaCofre",Vector3(0.96,0.06,0.62),safe_base+Vector3(0,1.16+side*0.33,0),Color(0.23,0.25,0.24))
	_add_box(ritual,"FundoCofre",Vector3(0.94,0.72,0.05),safe_base+Vector3(0,1.16,-0.29),Color(0.16,0.17,0.16))
	safe_panel = _add_box(ritual,"PortaCofre",Vector3(0.95,0.72,0.065),safe_base+Vector3(0,1.16,0.33),Color(0.29,0.31,0.30))
	_add_box(safe_panel,"Teclado",Vector3(0.23,0.18,0.035),Vector3(-0.13,0.04,0.05),Color(0.12,0.14,0.12),false)
	exit_key_model = _display_prop(ritual,"Key","ChaveDeLatao",safe_base+Vector3(0,0.86,0.13),0.12)
	_add_interaction("SegredoCofre","safe_lock","E - examinar o cofre",safe_base+Vector3(0,1.16,0.37),Vector3.ONE*0.50)

# Pack models have their textured geometry centred on a floor-level pivot.
# Build solid props' boxes before yaw so they follow the furniture's orientation.
func _set_piece(room: Node3D, model: String, label: String, base: Vector3, factor: float, yaw: float = 0.0, solid: bool = false) -> Node3D:
	var prop := _spawn_asset(room, "res://Assets/Models/" + model + ".glb", label, base, factor, 0)
	if not prop:
		push_error("Modelo ausente: " + model)
		return null
	if solid:
		var bounds := _mesh_bounds(prop, prop)
		_add_collision_box(prop, "Corpo", bounds.size, bounds.get_center())
	prop.rotation.y = yaw
	return prop

func _furnish_mansion() -> void:
	var pack := "RetroMansion/"
	var bedroom := $Bedroom as Node3D
	_set_piece(bedroom, pack + "picture8", "RetratoSobreACama", Vector3(-2.35, 1.20, 3.35), 0.52, PI)
	_set_piece(bedroom, pack + "rug2", "TapeteDaPorta", Vector3(-0.10, 0.003, -2.40), 0.68, PI / 2)
	_set_piece(bedroom, pack + "book0", "AlbumDaComoda", Vector3(-3.52, 0.90, -1.48), 0.56, -0.12)

	var hall := $UpperHall as Node3D
	_set_piece(hall, pack + "rug2", "Passadeira", Vector3(0, 0.003, -27.0), 1.50)
	_set_piece(hall, pack + "picture8", "RetratoDaGaleria", Vector3(-2.38, 0.88, -26.8), 0.73, PI / 2)
	for z in [-24.65, -29.55]:
		for side in [-1, 1]:
			_set_piece(hall, pack + "pillar0", "Pilastra", Vector3(side * 2.19, 0, z), 1.28, 0, true)

	var kitchen := $Kitchen as Node3D
	_set_piece(kitchen, pack + "drawers", "BuffetDaCopa", Vector3(8.2, 0, -25.03), 1.05, 0, true)
	_set_piece(kitchen, pack + "book0", "CadernoDeReceitas", Vector3(7.98, 0.975, -25.02), 0.68, 0.08)
	_set_piece(kitchen, pack + "mug", "CanecaDoBuffet", Vector3(8.52, 0.975, -24.96), 0.75)
	_set_piece(kitchen, pack + "window_clean", "JanelaDaCopa", Vector3(8.20, 1.23, -25.38), 1.13)
	_set_piece(kitchen, pack + "papers", "ContasDaDespensa", Vector3(11.1, 1.062, -23.11), 0.25, -0.05)

	var owner := $OwnerBedroom as Node3D
	_set_piece(owner, pack + "drawers", "ComodaDeCartas", Vector3(-6.25, 0, -17.04), 1.0, PI, true)
	_set_piece(owner, pack + "papers", "CartasAbertas", Vector3(-6.46, 0.931, -17.04), 0.19)
	_set_piece(owner, pack + "candle_holder", "CasticalDasCartas", Vector3(-5.94, 0.93, -17.05), 0.54)
	_set_piece(owner, pack + "picture8", "RetratoDaComoda", Vector3(-6.25, 1.30, -16.64), 0.60, PI)
	_set_piece(owner, pack + "rug2", "TapeteAosPes", Vector3(-6.1, 0.003, -21.4), 0.88)
	_set_piece(owner, pack + "single_sofa", "PoltronaDeLeitura", Vector3(-10.45, 0, -17.65), 0.82, -0.25, true)

	var bath := $Bathroom as Node3D
	_set_piece(bath, pack + "window_clean", "JanelaAlta", Vector3(-11.55, 1.63, -38.87), 0.84)
	_set_piece(bath, pack + "rug2", "TapeteDoLavatorio", Vector3(-11.30, 0.003, -34.1), 0.56)
	_set_piece(bath, pack + "candle_unlit0", "VelaDaPrateleira", Vector3(-10.62, 1.133, -38.82), 0.98)

	var living := $LivingRoom as Node3D
	_set_piece(living, pack + "table", "MesaDeCorrespondencia", Vector3(3.40, 0, -31.83), 0.96, 0, true)
	_set_piece(living, pack + "papers", "Correspondencia", Vector3(3.64, 0.737, -31.91), 0.31, 0.15)
	_set_piece(living, pack + "book0", "AlbumDeVisitas", Vector3(2.85, 0.737, -31.77), 0.74, -0.22)
	_set_piece(living, pack + "candle_holder", "CasticalDeVisitas", Vector3(4.02, 0.737, -32.14), 0.67)
	_set_piece(living, pack + "window_clean", "JanelaDoSalao", Vector3(-5.85, 1.17, -38.3), 1.27, PI / 2)
	_set_piece(living, pack + "picture8", "RetratoDasFitas", Vector3(-3.70, 1.22, -40.86), 0.65)

func _dress_chapel() -> void:
	var room := $RitualRoom as Node3D
	var pack := "StarkFantasy/"
	_set_piece(room, pack + "shrine", "Retabulo", Vector3(0, 0, -56.37), 0.98, 0, true)
	_set_piece(room, pack + "Devilsface", "MascaraDoCofre", Vector3(3.8, 1.48, -56.50), 0.83)
	_set_piece(room, pack + "AngelWall", "RelevoDaVigilia", Vector3(-4.6, 0.72, -56.55), 0.55, PI)
	for side in [-1, 1]:
		for z in [-46.4, -54.5]:
			_set_piece(room, pack + "obelisk", "MarcoDePedra", Vector3(side * 4.85, 0, z), 0.70, 0, true)
	_set_piece(room, pack + "Skull", "CranioDoAltar", Vector3(-0.59, 0.90, -52.12), 0.26, 0.18)
	_set_piece(room, pack + "Skull", "CranioDeVigilia", Vector3(-5.60, 0.43, -52.02), 0.23, -0.30)
	_set_piece(room, pack + "ps1_skeleton", "OssadaDoNicho", Vector3(-6.50, 0.12, -46.85), 4.20, PI / 2)
	_set_piece(room, pack + "Sword", "EspadaVotiva", Vector3(0, 0.76, -55.85), 0.92)
	_add_light(room, "LuzDoRetabulo", Vector3(0, 1.8, -54.8), Color(0.84, 0.52, 0.28), 0.83, 4.6, false)
	_add_light(room, "LuzDoNicho", Vector3(-5.30, 1.70, -47.60), Color(0.48, 0.53, 0.60), 0.77, 4.6, false)
	_add_light(room, "LuzDoRelevo", Vector3(-4.32, 1.15, -54.9), Color(0.79, 0.52, 0.33), 0.62, 3.5, false)
	_add_light(room, "ReflexoDoCofre", Vector3(4.6, 1.9, -51.0), Color(0.68, 0.59, 0.47), 0.63, 4.2, false)

func _build_radio_trail() -> void:
	# Three places from the family photographs. Each number is also legible in the world.
	_display_prop($Kitchen,"Photoframe","FotoDoAlmoco",Vector3(8.22,0.976,-24.99),0.22)
	_add_fragment("Mesa", $Kitchen, Vector3(8.22,1.12,-25.395), "2", "Fotografia do almoço", "No verso, a marca MESA e o número 2. Um recorte do mostrador estava preso à moldura. A próxima foto está no livro ao lado da poltrona do quarto do dono.")
	_set_piece($OwnerBedroom,"RetroMansion/drawers","MesinhaDeLeitura",Vector3(-11.38,0,-17.79),0.60,PI/2,true)
	_set_piece($OwnerBedroom,"RetroMansion/book0","AlbumDaPoltrona",Vector3(-11.38,0.558,-17.79),0.68,PI/2)
	_add_fragment("Poltrona", $OwnerBedroom, Vector3(-11.38,0.624,-17.81), "5", "Página do álbum", "POLTRONA, número 5. O segundo recorte serve de marcador de página. Na foto, uma mão fecha um frasco na prateleira junto ao box do chuveiro.")
	_display_prop($Bathroom,"PillBottle01","FrascoDaVigilia",Vector3(-10.42,1.134,-38.76),0.14)
	_add_fragment("Agua", $Bathroom, Vector3(-10.42,1.32,-38.895), "8", "Etiqueta do frasco", "ÁGUA, número 8. Dentro do vidro está o terceiro recorte. A etiqueta diz que a caixa das peças do rádio ficou no aparador do corredor.")
	var hall := $UpperHall as Node3D
	var at := Vector3(2.13,0.87,-27.55)
	_add_box(hall,"CaixaDeManutencao",Vector3(0.29,0.17,0.32),at+Vector3.UP*0.085,Color(0.23,0.20,0.15))
	case_lid = _add_box(hall,"TampaDeManutencao",Vector3(0.30,0.035,0.33),at+Vector3.UP*0.188,Color(0.37,0.29,0.18),false)
	_add_interaction("FechoDaCaixa","parts_case","E - examinar a caixa do rádio",at+Vector3.UP*0.18,Vector3.ONE*0.35)
	_add_interaction("SintoniaDaCapela","receiver","E - sintonizar o rádio",Vector3(-6.31,0.68,-52),Vector3.ONE*0.5)
	receiver.name = "SomDoReceptor"
	receiver.volume_db = -10
	add_child(receiver)

func _add_fragment(id: String, room: Node3D, at: Vector3, digit: String, title: String, description: String) -> void:
	var tag := Label3D.new()
	tag.text = digit
	tag.font_size = 32
	tag.pixel_size = 0.0025
	tag.modulate = Color(0.89,0.74,0.48)
	tag.outline_size = 4
	tag.position = at
	if id == "Poltrona":
		tag.rotation.x = -PI / 2
	else:
		_add_box(room,"Placa"+id,Vector3(0.105,0.095,0.012), at-Vector3.BACK*0.009,Color(0.28,0.19,0.10),false)
	room.add_child(tag)
	var area := _add_interaction("Recorte"+id,"fragment","E - examinar: "+title,at,Vector3.ONE*0.35)
	area.set_meta("id",id)
	area.set_meta("title",title)
	area.set_meta("description",description)

func _radio_input(event: InputEventKey) -> void:
	if not event.pressed: return
	match event.keycode:
		KEY_LEFT, KEY_RIGHT:
			dial = clampi(dial + (1 if event.keycode == KEY_RIGHT else -1), 950, 990)
			_refresh_dial()
		KEY_ENTER, KEY_KP_ENTER:
			if dial == 964:
				radio_tuned = true
				_close_note()
				receiver.stream = load("res://Assets/Audio/Horror/Radio/prefixo_luz.wav")
				receiver.play()
				_show_note("Transmissão da vigília", "Três grupos de pulsos repetem o prefixo LUZ. O relé do cofre estala. Entre os pulsos se ouve a sequência: idade do menino, lugares à mesa, fitas guardadas.")
			else:
				_refresh_dial("Só estática. Confira a escala na caixa do corredor.")
		KEY_E, KEY_ESCAPE:
			_close_note()
	get_viewport().set_input_as_handled()

func _refresh_dial(feedback: String = "") -> void:
	receiver.volume_db = -15.0 if absi(dial-964) <= 1 else -10.0
	var signal_text := "Há pulsos por baixo do chiado." if absi(dial-964) <= 1 else "A agulha oscila no silêncio."
	note_body.text = "%0.1f MHz" % (dial/10.0) + "\n" + signal_text + "\n\n← e → giram o seletor. Enter fixa a estação.\n" + feedback

func _open_room_door(area: Area3D) -> void:
	var key := String(area.get_meta("lock_id"))
	if not key.is_empty() and not room_keys.has(key):
		_show_message("A fechadura tem uma etiqueta: " + key + ".", 2.8)
		return
	var slab := area.get_meta("leaf") as StaticBody3D
	area.remove_from_group("interactable")
	area.queue_free()
	_play_world_foley(WOOD_CREAK_PATH, slab.global_position)
	var slide := create_tween().set_trans(Tween.TRANS_SINE)
	slide.tween_property(slab,"position:x",-1.25,0.55)
	slide.tween_callback(_refresh_routes)
	_emit_noise(slab.global_position, 9.0)

func _start_combination(kind: String) -> void:
	active_lock = kind
	lock_digits = ""
	_show_note({"clock":"Relógio de viagem","case":"Caixa de manutenção","safe":"Cofre da capela"}[kind], "")
	_refresh_combination()

func _refresh_combination(feedback: String = "") -> void:
	var clock := active_lock == "clock"
	var count := 2 if clock else 3
	var clue := "Ajuste a hora da última ligação (00–23)." if clock else "Na chapa: IDADE • LUGARES À MESA • FITAS."
	if active_lock == "case": clue = "Na tampa: MESA · POLTRONA · ÁGUA. As marcas vêm das três lembranças."
	note_body.text = clue + "\n\n" + lock_digits + "_".repeat(count-lock_digits.length()) + "\n\nDigite os algarismos. Enter confirma. Backspace apaga.\n" + feedback

func _combination_input(event: InputEventKey) -> void:
	if event.echo or not event.pressed:
		return
	var count := 2 if active_lock == "clock" else 3
	if event.keycode == KEY_ESCAPE or event.is_action_pressed("interact"):
		_close_note()
	elif event.keycode == KEY_BACKSPACE:
		lock_digits = lock_digits.left(maxi(lock_digits.length()-1,0))
		_refresh_combination()
	elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		if lock_digits == {"clock":"04","case":"258","safe":"723"}[active_lock]:
			var parts_case := active_lock == "case"
			var clock := active_lock == "clock"
			_close_note()
			if parts_case:
				radio_knob = true
				case_lid.hide()
				_show_note("Peças de reposição", "Você guarda o botão do rádio. Os três recortes recompõem a faixa do mostrador: VIGÍLIA · 96,4 MHz. O receptor está no banco da capela.")
			elif clock:
				room_keys["capela"] = true
				_show_message("A mola solta o fundo do relógio. Você guarda a chave da capela.",4)
			else:
				safe_open = true
				_play_world_foley(WOOD_CREAK_PATH,safe_panel.global_position)
				create_tween().tween_property(safe_panel,"position:x",safe_panel.position.x+0.98,0.5)
				get_node("SegredoCofre").set_meta("prompt","E - pegar a chave de latão")
		else:
			lock_digits = ""
			_refresh_combination("O fecho continua preso.")
	else:
		var digit := event.unicode - 48
		if digit >= 0 and digit <= 9 and lock_digits.length() < count:
			lock_digits += str(digit)
			_refresh_combination()
	get_viewport().set_input_as_handled()

func _build_player() -> void:
	player = PLAYER_SCRIPT.new()
	player.position = BEDROOM_SPAWN
	add_child(player)
	player.interaction_requested.connect(_handle_interaction)
	player.attack_requested.connect(_handle_attack)
	player.crowbar_contact.connect(_crowbar_impact)
	player.footstep_requested.connect(_play_footstep)
	player.hide_exit_requested.connect(_exit_hide_spot)
	player.flashlight_toggle_requested.connect(_toggle_flashlight)
	footstep_player = AudioStreamPlayer3D.new()
	footstep_player.stream = load(WALK_SOUND)
	footstep_player.volume_db = -10.0
	footstep_player.max_distance = 9.0
	player.add_child(footstep_player)
	stairstep_player = AudioStreamPlayer3D.new()
	stairstep_player.stream = STAIR_SOUNDS[0]
	stairstep_player.volume_db = -9.0
	stairstep_player.max_distance = 10.0
	player.add_child(stairstep_player)

func _build_bagman() -> void:
	bagman = BAGMAN_BRAIN.new()
	bagman.caught.connect(_capture_player)
	bagman.name = "Slash"
	bagman.position = Vector3(-2.75, 0.0, -2.1)
	bagman.visible = false
	bagman.collision_layer = 0
	bagman.collision_mask = 0
	var body_shape := CapsuleShape3D.new()
	body_shape.radius = 0.32
	body_shape.height = 1.72
	var body_collision := CollisionShape3D.new()
	body_collision.shape = body_shape
	body_collision.position.y = 0.86
	bagman.add_child(body_collision)
	if ResourceLoader.exists(BAGMAN):
		var packed := load(BAGMAN) as PackedScene
		if packed:
			bagman_visual = packed.instantiate() as Node3D
	if bagman_visual == null:
		bagman_visual = Node3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.42
		mesh.height = 2.0
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.12, 0.08, 0.075)
		mesh_instance.material_override = material
		mesh_instance.position.y = 1.0
		bagman_visual.add_child(mesh_instance)
	bagman_visual.name = "Visual"
	bagman_visual.scale = Vector3.ONE * 0.68
	bagman.add_child(bagman_visual)
	add_child(bagman)
	var animation_players := bagman_visual.find_children("*", "AnimationPlayer", true, false)
	if not animation_players.is_empty():
		bagman_animator = animation_players[0] as AnimationPlayer
		bagman_animator.stop()
	var rigs := bagman_visual.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty():
		stagger = STAGGER.new()
		rigs[0].add_child(stagger)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	hint_label = Label.new()
	hint_label.name = "InteractionHint"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.anchor_left = 0.0
	hint_label.anchor_right = 1.0
	hint_label.anchor_top = 0.82
	hint_label.anchor_bottom = 0.9
	hint_label.add_theme_font_size_override("font_size", 18)
	hint_label.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	layer.add_child(hint_label)
	message_label = Label.new()
	message_label.name = "StoryMessage"
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.anchor_left = 0.1
	message_label.anchor_right = 0.9
	message_label.anchor_top = 0.12
	message_label.anchor_bottom = 0.32
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_font_size_override("font_size", 21)
	message_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	layer.add_child(message_label)
	var controls_label := Label.new()
	controls_label.name = "Controls"
	controls_label.text = "WASD mover | Mouse olhar | E interagir | F lanterna | Shift correr | Esc soltar mouse"
	controls_label.anchor_left = 0.02
	controls_label.anchor_right = 0.98
	controls_label.anchor_top = 0.94
	controls_label.anchor_bottom = 0.99
	controls_label.add_theme_font_size_override("font_size", 13)
	controls_label.add_theme_color_override("font_color", Color(0.62, 0.59, 0.52, 0.9))
	layer.add_child(controls_label)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.anchor_left = 0.49
	crosshair.anchor_right = 0.51
	crosshair.anchor_top = 0.48
	crosshair.anchor_bottom = 0.52
	crosshair.add_theme_color_override("font_color", Color(0.75, 0.72, 0.64, 0.8))
	layer.add_child(crosshair)
	_build_note_view(layer)
	blackout.color = Color(0,0,0,0)
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(blackout)
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blackout.hide()

func _build_note_view(layer: CanvasLayer) -> void:
	note_overlay = ColorRect.new()
	note_overlay.name = "NoteOverlay"
	note_overlay.color = Color(0.015, 0.012, 0.01, 0.78)
	note_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	note_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	note_overlay.visible = false
	layer.add_child(note_overlay)
	var paper := PanelContainer.new()
	paper.name = "Paper"
	paper.anchor_left = 0.17
	paper.anchor_top = 0.08
	paper.anchor_right = 0.83
	paper.anchor_bottom = 0.92
	var paper_style := StyleBoxFlat.new()
	paper_style.bg_color = Color(0.76, 0.70, 0.54)
	paper_style.border_color = Color(0.29, 0.22, 0.14)
	paper_style.set_border_width_all(5)
	paper_style.set_content_margin_all(22.0)
	paper.add_theme_stylebox_override("panel", paper_style)
	note_overlay.add_child(paper)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	paper.add_child(content)
	note_title = Label.new()
	note_title.name = "NoteTitle"
	note_title.add_theme_font_size_override("font_size", 23)
	note_title.add_theme_color_override("font_color", Color(0.18, 0.13, 0.08))
	content.add_child(note_title)
	note_body = Label.new()
	note_body.name = "NoteBody"
	note_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_body.add_theme_font_size_override("font_size", 16)
	note_body.add_theme_color_override("font_color", Color(0.20, 0.16, 0.11))
	content.add_child(note_body)
	var close_hint := Label.new()
	close_hint.name = "CloseHint"
	close_hint.text = "E ou ESC — guardar o papel"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close_hint.add_theme_font_size_override("font_size", 13)
	close_hint.add_theme_color_override("font_color", Color(0.35, 0.27, 0.17))
	content.add_child(close_hint)

func _show_note(title: String, body: String) -> void:
	if note_overlay == null:
		return
	note_title.text = title
	note_body.text = body
	note_overlay.show()
	message_label.text = ""
	hint_label.text = ""
	player.set_controls_enabled(false)
	player.locked_mouse = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().set_input_as_handled()

func _close_note() -> void:
	if active_lock == "radio": receiver.stop()
	active_lock = ""
	note_overlay.hide()
	player.set_controls_enabled(true)
	player.locked_mouse = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_hide_spot() -> void:
	if player == null or not player.is_hidden:
		return
	player.set_hidden(false)
	player.teleport_to(hide_return_position)
	_show_message("Você sai do esconderijo. O corredor voltou a ficar em silêncio.", 2.5)

func _unhandled_input(event: InputEvent) -> void:
	if note_overlay == null or not note_overlay.visible:
		return
	if not active_lock.is_empty() and event is InputEventKey:
		if active_lock == "radio":
			_radio_input(event)
		else:
			_combination_input(event)
		return
	if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.is_action_pressed("interact")):
		_close_note()
		get_viewport().set_input_as_handled()

func _add_box(parent: Node3D, object_name: String, size: Vector3, pos: Vector3, color: Color, with_collision: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = object_name
	body.position = pos
	body.collision_layer = 1 if with_collision else 0
	body.collision_mask = 1 if with_collision else 0
	parent.add_child(body)
	if with_collision:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
	var box := BoxMesh.new()
	box.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = lowpoly_grain_texture
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 3.0
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.material_override = material
	body.add_child(visual)
	return body

func _add_collision_box(parent: Node3D, object_name: String, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = object_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body

func _spawn_asset(parent: Node3D, path: String, object_name: String, pos: Vector3, model_scale: float, yaw: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return null
	instance.name = object_name
	instance.position = pos
	instance.scale = Vector3.ONE * model_scale
	instance.rotation.y = yaw
	parent.add_child(instance)
	if path.get_base_dir().get_file() not in ["Bath_Hygiene","Electronics_kitchen","PSXKitchen"]:
		_finish_prop(instance, path.get_base_dir().get_file())
	return instance

func _spawn_lowpoly(parent: Node3D, folder: String, filename: String, object_name: String, pos: Vector3, model_scale: float, yaw: float) -> Node3D:
	return _spawn_asset(parent, LOWPOLY_ROOT + folder + "/" + filename, object_name, pos, model_scale, yaw)

func _finish_prop(instance: Node3D, folder: String) -> void:
	for node in instance.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if not part.mesh:
			continue
		var kind := folder
		var part_name := String(part.name).to_lower()
		if part_name.contains("leg"):
			kind = "Table01"
		elif folder == "Bed" and not part_name.contains("spring"):
			kind = "Pillow"
		elif folder == "TV" and part_name.contains("screen"):
			kind = "TVScreen"
		for surface in part.mesh.get_surface_count():
			var original := part.get_active_material(surface) as BaseMaterial3D
			var vertex_colors: int = part.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR if part.mesh is ArrayMesh else 0
			if original and (original.albedo_texture or (original.vertex_color_use_as_albedo and vertex_colors != 0)):
				continue
			var finish := _make_lowpoly_material(kind)
			if original and original.albedo_color.v - original.albedo_color.s < 0.85:
				finish = original.duplicate() as StandardMaterial3D
				if finish == null:
					continue
				finish.albedo_texture = lowpoly_grain_texture
				finish.uv1_triplanar = true
			part.set_surface_override_material(surface, finish)

# Measure the final mesh transforms after scaling and rotating the furniture.
func _fit_furniture_collisions() -> void:
	for room in get_children():
		if not room is Node3D:
			continue
		for prop in room.get_children():
			if not prop is Node3D or prop.scene_file_path.is_empty():
				continue
			var kind := String(prop.scene_file_path.get_base_dir().get_file())
			if kind not in ["Chair", "Closet01Isolated", "Bed", "Couch", "Table01", "NightStandSet", "GrandfatherClock", "CardboardBox01", "CardboardBox02", "CandleStand", "TV"]:
				continue
			var bounds := AABB()
			for part in prop.find_children("*", "MeshInstance3D", true, false):
				var mesh_part := part as MeshInstance3D
				var part_box: AABB = room.global_transform.affine_inverse() * mesh_part.global_transform * mesh_part.get_aabb()
				bounds = bounds.merge(part_box) if bounds.has_volume() else part_box
			if bounds.has_volume():
				_add_collision_box(room, String(prop.name) + "Body", bounds.size, bounds.get_center())

func _add_interaction(object_name: String, action: String, prompt: String, pos: Vector3, extents: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = object_name
	area.position = pos
	area.collision_layer = 2
	area.collision_mask = 0
	area.set_meta("action", action)
	area.set_meta("prompt", prompt)
	area.add_to_group("interactable")
	var shape := BoxShape3D.new()
	shape.size = extents * 2.0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	return area

func _add_light(parent: Node3D, light_name: String, pos: Vector3, color: Color, energy: float, radius: float, shadows: bool = true) -> void:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = shadows
	parent.add_child(light)

func _find_interaction() -> Area3D:
	if player == null:
		return null
	# Proximity selection avoids the old third-person reticle aiming through the player mesh.
	var player_flat := Vector2(player.global_position.x, player.global_position.z)
	var nearest: Area3D = null
	var nearest_distance := 1.9
	for node in get_tree().get_nodes_in_group("interactable"):
		var area := node as Area3D
		if area == null or not is_instance_valid(area) or not area.is_inside_tree():
			continue
		if absf(area.global_position.y - player.global_position.y) > 2.35:
			continue
		var area_flat := Vector2(area.global_position.x, area.global_position.z)
		var distance := player_flat.distance_to(area_flat)
		if distance < nearest_distance:
			nearest = area
			nearest_distance = distance
	return nearest

func _update_interaction_hint() -> void:
	if hint_label == null:
		return
	var target := _find_interaction()
	if target and is_instance_valid(target):
		var prompt: String = target.get_meta("prompt", "E — interagir")
		if target.get_meta("action", "") == "drawer" and key_found:
			prompt = "A gaveta está vazia"
		elif target.get_meta("action", "") == "crowbar" and crowbar_found:
			prompt = "Você já pegou o pé de cabra"
		hint_label.text = prompt
	else:
		hint_label.text = ""
	player.ray_target = target

func _handle_interaction(target: Area3D) -> void:
	if game_complete or target == null or not is_instance_valid(target):
		return
	match String(target.get_meta("action", "")):
		"flashlight":
			if not flashlight_found:
				flashlight_found = true
				if flashlight_pickup and is_instance_valid(flashlight_pickup):
					player.equip_flashlight(flashlight_pickup)
				target.remove_from_group("interactable")
				_show_message("Lanterna encontrada. Pressione F para ligar ou desligar.", 3.5)
			else:
				_show_message("A lanterna já está com você. F liga e desliga.", 2.5)
		"drawer":
			if not key_found:
				key_found = true
				key_visual = _spawn_asset(self, KEY_MODEL, "SmallHatchKey", Vector3(-1.1, 0.76, -0.15), 0.18, 0.0)
				_show_message("Dentro da gaveta há uma chave pequena. A fechadura da porta principal é diferente.", 4.5)
			else:
				_show_message("Só poeira e marcas antigas na madeira.", 2.5)
		"hatch":
			if not key_found:
				_show_message("O tapete esconde uma portinhola. Preciso encontrar uma chave.", 3.2)
			else:
				if hatch_rug and is_instance_valid(hatch_rug):
					hatch_rug.queue_free()
				if hatch_panel and is_instance_valid(hatch_panel):
					target.remove_from_group("interactable")
					target.queue_free()
					hatch_panel.queue_free()
				_play_world_foley(WOOD_CREAK_PATH, player.global_position)
				basement_active = true
				# Place the player on the ramp surface, clear of the west wall.
				# The player can now walk onto the stairs.
				_show_message("O alçapão range. O porão cheira a terra molhada.", 4.0)
		"main_door":
			_show_message("A porta principal tem três travas. A chave da gaveta não serve.", 3.5)
		"note":
			_show_note("Anotação amassada", "A chave pequena abre o alçapão.\n\nSe ele me vir, diz que sou o filho dele. Não tente enfrentá-lo sem uma ferramenta.\n\nOuvi passos no corredor depois da meia-noite. Ele sempre volta para verificar a porta.")
		"room_door":
			_open_room_door(target)
		"kitchen_note":
			_show_note("Lista de domingo", "Separei os lugares como antes. O dele continua posto. Deixei a chave do quarto no envelope ao lado da tigela. Deixei também a foto do almoço no buffet, junto ao caderno de receitas.")
		"owner_key":
			if not room_keys.has("quarto"):
				room_keys["quarto"] = true
				_show_message("Dentro da conta de luz há uma chave com a etiqueta «quarto».", 4)
			else:
				_show_message("Só sobrou a conta de luz.", 2)
		"owner_note":
			_show_note("O aniversário", "Sete anos. Costurei a orelha do urso para a foto. Ele pediu que eu filmasse tudo.\n\nEscondi a chave da capela no relógio de viagem. O fundo abre na hora em que o telefone tocou pela última vez. Ainda guardo o recado na sala.")
		"living_note":
			_show_note("No verso da fotografia", "Sete velas no bolo. O menino abraça um urso com uma orelha torta. Atrás dele dá para ver o telefone e a pilha de filmes da família.")
		"phone_note":
			_show_note("Memória do telefone", "ÚLTIMA CHAMADA — 04:00. A fita chia. Uma voz de criança diz: «Pai? Deixa a luz acesa.»")
		"tape_note":
			_show_note("Arquivo de família", "As etiquetas dizem: Primeiro banho. Primeiro dia de aula. Último aniversário. O restante da prateleira está vazio.")
		"bathroom_mirror":
			_show_message("Por um instante, seu reflexo veste o casaco do menino da fotografia.", 4)
		"clock_lock":
			if room_keys.has("capela"):
				_show_message("O fundo falso está vazio.", 2)
			else:
				_start_combination("clock")
		"ritual_note":
			_show_note("Caderno das vigílias", "Guardei a chave da rua no cofre. Se eu esquecer, a casa lembra por mim. Primeiro o aniversário dele. Depois, os lugares postos na cozinha. Por último, os filmes que consegui salvar.")
		"fragment":
			fragments[target.get_meta("id")] = true
			_show_note(target.get_meta("title"),String(target.get_meta("description")) + "\n\nRecortes guardados: %d/3" % fragments.size())
		"parts_case":
			if radio_knob:
				_show_note("Escala recomposta", "VIGÍLIA · 96,4 MHz. Você já guardou o botão do rádio da capela.")
			elif fragments.size() < 3:
				_show_note("Caixa de manutenção", "Mesa · Poltrona · Água. Guardei um pedaço da escala em cada lembrança. Comece pela fotografia do almoço no buffet da cozinha.\n\nRecortes guardados: %d/3" % fragments.size())
			else:
				_start_combination("case")
		"receiver":
			if radio_tuned:
				receiver.stream = load("res://Assets/Audio/Horror/Radio/prefixo_luz.wav")
				receiver.play()
				_show_note("Transmissão da vigília","O relé está ligado. A transmissão repete: idade, lugares à mesa, fitas guardadas.")
			elif not radio_knob:
				_show_note("Receptor da vigília","O eixo gira em falso. Na etiqueta: BOTÃO DE REPOSIÇÃO NA CAIXA DO CORREDOR.")
			else:
				active_lock = "radio"
				_show_note("Receptor da vigília","")
				receiver.stream = _loop_wave("res://Assets/Audio/Horror/Radio/sintonia.wav")
				receiver.play()
				_refresh_dial()
		"safe_lock":
			if not radio_tuned:
				_show_message("O teclado está apagado. Um fio liga o relé ao rádio no banco da capela.",4)
			elif not safe_open:
				_start_combination("safe")
			elif not front_key_found:
				front_key_found = true
				exit_key_model.hide()
				target.set_meta("prompt", "E - examinar o cofre vazio")
				_show_message("Você guarda a chave de latão. A porta da rua fica na sala.", 4)
			else:
				_show_message("O cofre está vazio.",2)
		"hide_spot":
			if player and not player.is_hidden:
				hide_return_position = player.global_position
				var hide_position: Vector3 = target.get_meta("hide_position", player.global_position)
				player.set_hidden(true)
				player.teleport_to(hide_position)
				_show_message("Você se esconde em %s. Segure a respiração e pressione E para sair." % String(target.get_meta("spot_name", "um esconderijo")), 3.2)
		"front_door":
			if front_key_found:
				_finish_game()
			else:
				_show_message("A porta da frente está trancada. Uma chave de latão deve abrir esta fechadura.", 3.5)
		"basement_note":
			_show_note("Rabiscos no porão", "A porta não abre por fora. O pé de cabra soltou o ferrolho. O corredor segue adiante e termina numa escada antiga.\n\nAs velas estão voltadas para o desenho no chão. A marca aponta para dentro da casa, não para a rua. Encontre um lugar para se esconder antes de procurar outra saída.\n\n- M.")
		"crowbar":
			if not crowbar_found:
				crowbar_found = true
				var pickup := get_node_or_null("Basement/CrowbarPickup")
				if pickup:
					player.equip_crowbar(pickup)
				target.remove_from_group("interactable")
				_show_message("Você pegou o pé de cabra. Clique com o botão esquerdo para usá-lo.", 4.0)
		"basement_exit":
			if crowbar_found:
				target.remove_from_group("interactable")
				basement_door_open = true
				_play_world_foley(WOOD_CREAK_PATH, player.global_position)
				if basement_exit_blocker and is_instance_valid(basement_exit_blocker):
					basement_exit_blocker.queue_free()
				if basement_exit_door and is_instance_valid(basement_exit_door):
					basement_exit_door.hide()
				_show_message("A porta cede. O corredor além dela continua dentro da casa.", 4.0)
			else:
				_show_message("A porta do porão está emperrada. O pé de cabra pode ajudar.", 3.3)

func _finish_game() -> void:
	game_complete = true
	player.set_controls_enabled(false)
	set_process(false)
	set_physics_process(false)
	bagman.hide()
	for element: CanvasItem in $HUD.get_children():
		element.hide()
	blackout.color = Color.TRANSPARENT
	blackout.show()
	_play_world_foley(WOOD_CREAK_PATH, front_door_blocker.global_position)
	front_door_blocker.queue_free()
	var door: Node3D = $LivingRoom/FrontEntranceDoor
	var hinge := Node3D.new()
	$LivingRoom.add_child(hinge)
	var bounds := _mesh_bounds(door, $LivingRoom)
	hinge.position = Vector3(bounds.get_center().x, bounds.position.y, bounds.end.z)
	door.reparent(hinge)
	if music_fade:
		music_fade.kill()
	var fade := create_tween().set_parallel(true)
	fade.tween_property(hinge, "rotation:y", -PI * 0.48, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(blackout, "color:a", 1.0, 0.65).set_delay(0.48)
	for track in [ambience_music_player, tension_music_player, chase_music_player, chase_audio_player, ambience_player]:
		if track.playing:
			fade.tween_property(track, "volume_db", -55.0, 1.1)
	await fade.finished
	get_tree().change_scene_to_file("res://Scenes/Encerramento.tscn")

func _handle_attack() -> void:
	if not crowbar_found:
		_show_message("Você está desarmado.", 2.0)
		return
	player.start_swing()

func _crowbar_impact() -> void:
	_emit_noise(player.global_position, 11.0)
	var offset := bagman.global_position - player.global_position
	var facing := player.visual.global_basis.z.normalized()
	if bagman_released and offset.length() < 1.65 and facing.dot(offset.normalized()) > 0.22 and bagman._clear_line(player.global_position + Vector3.UP * 0.9, [player.get_rid()]):
		enemy_stun = STAGGER.DURATION
		bagman.velocity = Vector3.ZERO
		if stagger:
			stagger.remaining = enemy_stun
		_show_message("Ele cambaleia. É a sua chance de fugir.", 1.8)
	else:
		_show_message("O golpe não alcança ninguém.", 1.8)

func _toggle_flashlight() -> void:
	if not flashlight_found:
		_show_message("Preciso encontrar uma lanterna primeiro.", 2.5)
		return
	var enabled := not player.flashlight_light.visible
	player.set_flashlight_enabled(enabled)
	_show_message("Lanterna ligada." if enabled else "Lanterna desligada.", 1.3)

func _refresh_routes() -> void:
	if bagman_released:
		bagman.rebuild_routes()

func _emit_noise(source: Vector3, radius: float) -> void:
	if bagman_released and not game_complete and enemy_stun <= 0 and enemy_wakeup <= 0 and capture_clock <= 0 and recovery_grace <= 0:
		bagman.hear(source, radius, player.get_rid())

func _update_bagman(delta: float) -> void:
	if not bagman_released or game_complete or capture_clock > 0.9: return
	if enemy_wakeup > 0 or enemy_stun > 0:
		enemy_wakeup = maxf(0, enemy_wakeup - delta)
		enemy_stun = maxf(0, enemy_stun - delta)
		if stagger:
			stagger.remaining = enemy_stun
		_play_bagman_animation("Idle")
		return
	bagman.tick(delta, player, recovery_grace <= 0 and capture_clock <= 0)
	if capture_clock > 0.9: return
	var speed := Vector2(bagman.get_real_velocity().x, bagman.get_real_velocity().z).length()
	_play_bagman_animation("Walk" if speed > 0.12 else "Idle")
	if bagman_animator:
		bagman_animator.speed_scale = clampf(speed/1.60, 0.8, 1.38) if speed > 0.12 else 1.0

func _capture_player() -> void:
	if capture_clock > 0 or recovery_grace > 0: return
	player.set_controls_enabled(false)
	bagman.velocity = Vector3.ZERO
	if bagman_animator:
		bagman_animator.speed_scale = 1.0
		_play_bagman_animation("Attack")
	capture_clock = 1.45
	blackout.show()

func _advance_capture(delta: float) -> void:
	var previous := capture_clock
	capture_clock = maxf(0.0, capture_clock - delta)
	if previous > 0.9 and capture_clock <= 0.9:
		player.camera_pivot.rotation = Vector3.ZERO
		if player.visual: player.visual.rotation.y = PI
		player.teleport_to(BEDROOM_SPAWN)
		last_safe_position = BEDROOM_SPAWN
		# Restart on an open stretch upstairs, away from the child's only route out.
		bagman.global_position = Vector3(0,-0.01,-26.0)
		bagman_visual.rotation.y = PI
		bagman.reset_patrol(2)
		bagman.reset_physics_interpolation()
		enemy_stun = 0
		enemy_wakeup = 0
		recovery_grace = 6.0
	var alpha := clampf((1.45-capture_clock)/0.38,0,1) if capture_clock > 0.65 else capture_clock/0.65
	blackout.color = Color(0,0,0,alpha)
	if capture_clock <= 0:
		blackout.hide()
		player.set_controls_enabled(true)
		_show_message("Você acorda de novo no quarto. Há passos no andar de cima.",3.0)

func _check_basement_threshold() -> void:
	if not basement_active or not basement_door_open or bagman_released or player == null:
		return
	if absf(player.global_position.x) > 1.1 or player.global_position.z > -4.15:
		return
	basement_active = false
	bagman_released = true
	bagman.visible = true
	bagman.collision_layer = 1
	bagman.collision_mask = 1
	bagman.global_position = Vector3(0.0, -4.03, -1.90)
	bagman.reset_physics_interpolation()
	bagman.reset_patrol()
	_refresh_routes()
	bagman.velocity = Vector3.ZERO
	if stinger_player and stinger_player.stream:
		stinger_player.play()
	bagman_visual.rotation.y = PI
	_play_bagman_animation("Idle")
	enemy_wakeup = 2.4
	_show_message("Passos pesados descem para o porão. Há uma escada adiante e esconderijos pela casa.", 4.5)

func _recover_from_void() -> void:
	if player == null or player.is_hidden or game_complete:
		return
	var position := player.global_position
	var outside_house := absf(position.x) > 24.0 or position.z < -65.0 or position.z > 18.0
	if position.y < -8.0 or outside_house:
		player.teleport_to(last_safe_position)
		_show_message("Você recupera o equilíbrio e volta ao último piso seguro.", 3.0)
		return
	if player.is_on_floor() and position.y > -6.5:
		last_safe_position = position

func _play_bagman_animation(animation_name: String) -> void:
	if bagman_animator == null:
		return
	if bagman_animator.has_animation(animation_name) and bagman_animator.current_animation != animation_name:
		bagman_animator.get_animation(animation_name).loop_mode = Animation.LOOP_NONE if animation_name == "Attack" else Animation.LOOP_LINEAR
		bagman_animator.play(animation_name, 0.24)

func _play_footstep() -> void:
	_emit_noise(player.global_position, 9.0 if Input.is_key_pressed(KEY_SHIFT) else 4.4)
	if stairstep_player and player and player.is_on_floor() and player.get_floor_angle() > deg_to_rad(6.0):
		stairstep_player.stream = STAIR_SOUNDS[randi_range(0, STAIR_SOUNDS.size() - 1)]
		stairstep_player.pitch_scale = randf_range(0.92, 1.06)
		stairstep_player.play()
		return
	if footstep_player and footstep_player.stream:
		footstep_player.pitch_scale = randf_range(0.92, 1.06)
		footstep_player.play()

func _show_message(text: String, duration: float) -> void:
	if message_label:
		message_label.text = text
		message_clock = duration
