extends "res://base_actor.gd"

const SHIELD_MODEL := "res://assets/S01-M_Shield_Feedback.glb"
const GUARD := "ShieldGuard"
const MOVE := "ShieldAdvance"
const STOP := "ShieldStop"
const ATTACK := "ShieldAttack"
const BLOCK := "ShieldBlock"
const HIT := "ShieldHit"
const DOWN := "ShieldDown"

var last_stop := -1
var guard_clip: String
var move_clip: String
var stop_clip: String
var attack_clip: String
var block_clip: String
var hit_clip: String
var down_clip: String
var stop_time: float
var attack_entry: float
var attack_contact: float


func assemble_board(scene: PackedScene, travel_library: AnimationLibrary, _kind: String,
		profile: Dictionary) -> bool:
	return assemble(scene, travel_library, profile)


func assemble(scene: PackedScene, travel_library: AnimationLibrary, profile: Dictionary,
		extra_clips: Array = []) -> bool:
	var clips: Dictionary = profile.clips
	guard_clip = clips.guard
	move_clip = clips.travel
	stop_clip = clips.stop
	attack_clip = clips.attack
	block_clip = clips.get("block", "")
	hit_clip = clips.hit
	down_clip = clips.down
	attack_entry = float(profile.get("attack_entry", 0.14))
	attack_contact = float(profile.get("attack_contact", 0.25))
	var required := [guard_clip, stop_clip, attack_clip, hit_clip, down_clip]
	if clips.has("block"):
		required.append(block_clip)
	required.append_array(extra_clips)
	if not _attach_model(scene, travel_library, required, profile.get("require_root_track", true)) \
			or not player.has_animation("board/" + move_clip):
		return false
	stop_time = float(profile.stop_time) if profile.has("stop_time") else \
		minf(float(profile.get("stop_limit", INF)), player.get_animation(stop_clip).length)
	return true


func _attach_model(scene: PackedScene, travel_library: AnimationLibrary, required: Array, require_root := true) -> bool:
	var instance := scene.instantiate() as Node3D
	var animation_player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		instance.free()
		return false
	for clip in required:
		if not animation_player.has_animation(clip):
			instance.free()
			return false
	if travel_library == null:
		travel_library = _in_place_from_player(animation_player, move_clip, require_root)
		if travel_library == null:
			instance.free()
			return false
	animation_player.add_animation_library("board", travel_library)
	player = animation_player
	model = instance
	add_child(model)
	return true


static func in_place_travel(scene: PackedScene, clip := MOVE, require_root := true) -> AnimationLibrary:
	var source := scene.instantiate()
	var original := source.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := _in_place_from_player(original, clip, require_root)
	source.free()
	return library


static func _in_place_from_player(original: AnimationPlayer, clip: String, require_root: bool) -> AnimationLibrary:
	if original == null or not original.has_animation(clip):
		return null
	var animation := original.get_animation(clip).duplicate() as Animation
	var neutralized := false
	for track in range(animation.get_track_count()):
		var path := animation.track_get_path(track)
		if animation.track_get_type(track) != Animation.TYPE_POSITION_3D or path.get_subname_count() == 0 or path.get_subname(0) != &"Root":
			continue
		var origin: Vector3 = animation.track_get_key_value(track, 0)
		for key in range(animation.track_get_key_count(track)):
			var point: Vector3 = animation.track_get_key_value(track, key)
			animation.track_set_key_value(track, key, Vector3(origin.x, point.y, origin.z))
		neutralized = true
		break
	if require_root and not neutralized:
		return null
	var library := AnimationLibrary.new()
	library.add_animation(clip, animation)
	return library


func snap(point: Vector3, yaw: float, down: bool, still := false) -> void:
	_snap_transform(point, yaw, down)
	last_stop = -1
	if down:
		_pose(down_clip, player.get_animation(down_clip).length)
	else:
		_pose(guard_clip, 0.0)
		if not still:
			player.play(guard_clip)


func _pose(clip: String, time: float) -> void:
	_sample_clip(clip, time)


func _play(clip: String, start := 0.0, speed := 1.0, blend := 0.06) -> void:
	_play_clip(clip, blend, speed, start if start > 0.0 else -1.0)


func travel(point: Vector3, yaw: float) -> void:
	if fallen:
		return
	_cancel()
	_set_destination(point, yaw)
	var duration := 0.26
	_play("board/" + move_clip, 0.0, 2.8)
	motion = create_tween()
	motion.tween_property(self, "rotation:y", _closest_yaw(yaw), 0.08)
	motion.parallel().tween_property(self, "position", point, duration).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(_play_stop)
	motion.tween_interval(stop_time)
	motion.tween_callback(_play.bind(guard_clip))


func _play_stop() -> void:
	last_stop = Time.get_ticks_msec()
	_play(stop_clip)


func attack(yaw: float, contact: Callable) -> float:
	if fallen:
		return 0.0
	var still_travelling := player.current_animation == "board/" + move_clip
	var stopping := player.current_animation == stop_clip
	var remaining := maxf(0.0, stop_time - player.current_animation_position) if stopping else 0.0
	var entering := attack_entry if still_travelling or stopping or (last_stop >= 0 and Time.get_ticks_msec() - last_stop < 280) else 0.0
	var turn := 0.07
	_cancel()
	motion = create_tween()
	motion.tween_property(self, "rotation:y", _closest_yaw(yaw), turn)
	if still_travelling:
		motion.parallel().tween_property(self, "position", destination, turn)
		motion.tween_callback(_play_stop)
		motion.tween_interval(stop_time)
		remaining = stop_time
	elif stopping:
		motion.tween_interval(remaining)
	motion.tween_callback(_play.bind(attack_clip, entering))
	motion.tween_interval(attack_contact - entering)
	if contact.is_valid():
		motion.tween_callback(contact)
	motion.tween_interval(player.get_animation(attack_clip).length - attack_contact)
	motion.tween_callback(_return_guard)
	return turn + remaining + attack_contact - entering


func _return_guard() -> void:
	rotation.y = heading
	_play(guard_clip)


func react(clip: String, lag: float, reduced_motion: bool) -> void:
	if fallen:
		return
	if reduced_motion:
		if clip == DOWN:
			snap(destination, heading, true, true)
			clip_started.emit(down_clip)
		return
	var reaction_clip := clip
	var entry := 0.0
	match clip:
		BLOCK:
			reaction_clip = hit_clip if block_clip.is_empty() else block_clip
			if block_clip == BLOCK and model.scene_file_path == SHIELD_MODEL:
				# Only the original shield asset anticipates this pose by 0.14 seconds.
				entry = minf(0.14, player.get_animation(block_clip).length)
		HIT:
			reaction_clip = hit_clip
		DOWN:
			reaction_clip = down_clip
	_cancel()
	motion = create_tween()
	if lag > 0:
		motion.tween_interval(lag)
	motion.tween_callback(func() -> void:
		position = destination
		rotation.y = heading
		fallen = clip == DOWN
		_play(reaction_clip, entry)
	)
	var remaining := player.get_animation(reaction_clip).length - entry
	motion.tween_interval(remaining)
	if clip == DOWN:
		motion.tween_callback(_pose.bind(down_clip, player.get_animation(down_clip).length))
	else:
		motion.tween_callback(_play.bind(guard_clip))
