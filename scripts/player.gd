class_name RagePlayer
extends CharacterBody3D

signal jumped

const MOVE_SPEED := 7.6
const GROUND_ACCEL := 68.0
const AIR_ACCEL := 44.0
const GRAVITY := 38.0
const FALL_MULT := 1.45
const JUMP_CUT_MULT := 2.15
const JUMP_VELOCITY := 14.5
const COYOTE_TIME := 0.11
const JUMP_BUFFER := 0.12

var input_enabled: bool = false
var dead: bool = false
var touch_move: float = 0.0
var using_external_model: bool = false

var _touch_jump_held: bool = false
var _touch_jump_queued: bool = false
var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _facing: float = 1.0
var _anim_time: float = 0.0
var _squash: Vector3 = Vector3.ONE
var _death_spin: float = 0.0

var visual_root: Node3D
var limb_arm_l: MeshInstance3D
var limb_arm_r: MeshInstance3D
var limb_leg_l: MeshInstance3D
var limb_leg_r: MeshInstance3D
var ext_anim_player: AnimationPlayer
var shadow_ray: RayCast3D
var blob_shadow: MeshInstance3D

func _ready() -> void:
	axis_lock_linear_z = true
	floor_snap_length = 0.25

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.35
	col.shape = cap
	col.position = Vector3(0.0, 0.675, 0.0)
	add_child(col)

	visual_root = Node3D.new()
	add_child(visual_root)

	if not _try_load_external_model():
		_build_procedural_hero()

	shadow_ray = RayCast3D.new()
	shadow_ray.target_position = Vector3(0.0, -14.0, 0.0)
	shadow_ray.position = Vector3(0.0, 0.5, 0.0)
	add_child(shadow_ray)

	blob_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.02
	disc.radial_segments = 16
	blob_shadow.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.0, 0.0, 0.0, 0.34)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob_shadow.material_override = smat
	blob_shadow.top_level = true
	add_child(blob_shadow)

func _try_load_external_model() -> bool:
	var path := "res://assets/models/player.glb"
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path)
	if packed is PackedScene:
		var inst := (packed as PackedScene).instantiate()
		inst.rotation.y = PI * 0.5
		visual_root.add_child(inst)
		ext_anim_player = _find_anim_player(inst)
		using_external_model = true
		return true
	return false

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null

func _build_procedural_hero() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(1.0, 0.74, 0.20)
	body_mat.roughness = 0.45

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.10, 0.14, 0.24)
	dark_mat.roughness = 0.3

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.95, 0.28, 0.30)
	band_mat.roughness = 0.5

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.96, 0.96, 0.98)
	shoe_mat.roughness = 0.6

	var torso := MeshInstance3D.new()
	var tmesh := CapsuleMesh.new()
	tmesh.radius = 0.34
	tmesh.height = 0.96
	torso.mesh = tmesh
	torso.position = Vector3(0.0, 0.72, 0.0)
	torso.material_override = body_mat
	visual_root.add_child(torso)

	var band := MeshInstance3D.new()
	var bmesh := CylinderMesh.new()
	bmesh.top_radius = 0.355
	bmesh.bottom_radius = 0.355
	bmesh.height = 0.13
	band.mesh = bmesh
	band.position = Vector3(0.0, 0.99, 0.0)
	band.material_override = band_mat
	visual_root.add_child(band)

	var visor := MeshInstance3D.new()
	var vmesh := BoxMesh.new()
	vmesh.size = Vector3(0.24, 0.17, 0.46)
	visor.mesh = vmesh
	visor.position = Vector3(0.24, 0.85, 0.0)
	visor.material_override = dark_mat
	visual_root.add_child(visor)

	# Eyes on visor
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 1.0, 1.0)
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var emesh := BoxMesh.new()
		emesh.size = Vector3(0.06, 0.08, 0.08)
		eye.mesh = emesh
		eye.position = Vector3(0.35, 0.86, 0.11 * side)
		eye.material_override = eye_mat
		visual_root.add_child(eye)

	# Arms & legs
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.16, 0.34, 0.16)
	limb_arm_l = MeshInstance3D.new()
	limb_arm_l.mesh = arm_mesh
	limb_arm_l.position = Vector3(0.0, 0.62, -0.40)
	limb_arm_l.material_override = body_mat
	visual_root.add_child(limb_arm_l)

	limb_arm_r = MeshInstance3D.new()
	limb_arm_r.mesh = arm_mesh
	limb_arm_r.position = Vector3(0.0, 0.62, 0.40)
	limb_arm_r.material_override = body_mat
	visual_root.add_child(limb_arm_r)

	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.22, 0.30, 0.19)
	limb_leg_l = MeshInstance3D.new()
	limb_leg_l.mesh = leg_mesh
	limb_leg_l.position = Vector3(0.0, 0.16, -0.15)
	limb_leg_l.material_override = shoe_mat
	visual_root.add_child(limb_leg_l)

	limb_leg_r = MeshInstance3D.new()
	limb_leg_r.mesh = leg_mesh
	limb_leg_r.position = Vector3(0.0, 0.16, 0.15)
	limb_leg_r.material_override = shoe_mat
	visual_root.add_child(limb_leg_r)

func queue_touch_jump() -> void:
	if not _touch_jump_held:
		_touch_jump_queued = true
	_touch_jump_held = true

func release_touch_jump() -> void:
	_touch_jump_held = false

func reset_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	dead = false
	_coyote = 0.0
	_jump_buf = 0.0
	_facing = 1.0
	_squash = Vector3.ONE
	_death_spin = 0.0
	visual_root.rotation = Vector3.ZERO
	visual_root.scale = Vector3.ONE
	_touch_jump_queued = false

func bonk_down(push_x: float, push_y: float) -> void:
	velocity.x = push_x
	velocity.y = push_y
	_squash = Vector3(1.38, 0.62, 1.38)

func trigger_death_fling() -> void:
	dead = true
	velocity = Vector3(-_facing * 2.5, 11.5, 0.0)
	_death_spin = 11.0
	_squash = Vector3(1.3, 0.72, 1.3)

func _physics_process(delta: float) -> void:
	if dead:
		velocity.y -= GRAVITY * 0.9 * delta
		global_position += velocity * delta
		visual_root.rotation.z += _death_spin * delta
		blob_shadow.visible = false
		return

	var key_dir := Input.get_axis("move_left", "move_right") if input_enabled else 0.0
	var move_dir := clampf(key_dir + (touch_move if input_enabled else 0.0), -1.0, 1.0)
	var jump_pressed := input_enabled and (Input.is_action_just_pressed("jump") or _touch_jump_queued)
	var jump_held := input_enabled and (Input.is_action_pressed("jump") or _touch_jump_held)
	_touch_jump_queued = false

	var on_floor := is_on_floor()
	if on_floor:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	if jump_pressed:
		_jump_buf = JUMP_BUFFER
	else:
		_jump_buf = maxf(_jump_buf - delta, 0.0)

	if _jump_buf > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_coyote = 0.0
		_jump_buf = 0.0
		_squash = Vector3(0.75, 1.32, 0.75)
		jumped.emit()
		on_floor = false

	var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
	velocity.x = move_toward(velocity.x, move_dir * MOVE_SPEED, accel * delta)

	if not on_floor:
		var mult := 1.0
		if velocity.y < 0.0:
			mult = FALL_MULT
		elif not jump_held:
			mult = JUMP_CUT_MULT
		velocity.y -= GRAVITY * mult * delta

	var was_falling := velocity.y < -6.0
	move_and_slide()
	global_position.z = 0.0

	if was_falling and is_on_floor():
		_squash = Vector3(1.26, 0.76, 1.26)

	if absf(move_dir) > 0.1:
		_facing = 1.0 if move_dir > 0.0 else -1.0

	_update_visuals(delta, move_dir, is_on_floor())
	_update_shadow()

func _update_visuals(delta: float, move_dir: float, on_floor: bool) -> void:
	_anim_time += delta * (11.5 if absf(move_dir) > 0.1 else 3.2)
	_squash = _squash.lerp(Vector3.ONE, minf(delta * 14.0, 1.0))
	visual_root.scale = _squash

	var target_yaw := 0.0 if _facing > 0.0 else PI
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(delta * 18.0, 1.0))
	visual_root.rotation.z = lerpf(visual_root.rotation.z, -move_dir * 0.09, minf(delta * 12.0, 1.0))

	if using_external_model:
		_update_external_anim(absf(move_dir), on_floor)
		return

	if not on_floor:
		limb_leg_l.rotation.z = 0.45
		limb_leg_r.rotation.z = -0.35
		limb_arm_l.rotation.z = -0.95
		limb_arm_r.rotation.z = 0.95
	elif absf(move_dir) > 0.1:
		var swing := sin(_anim_time) * 0.85
		limb_leg_l.rotation.z = swing
		limb_leg_r.rotation.z = -swing
		limb_arm_l.rotation.z = -swing * 0.8
		limb_arm_r.rotation.z = swing * 0.8
	else:
		limb_leg_l.rotation.z = lerpf(limb_leg_l.rotation.z, 0.0, delta * 12.0)
		limb_leg_r.rotation.z = lerpf(limb_leg_r.rotation.z, 0.0, delta * 12.0)
		var breathe := sin(_anim_time) * 0.08
		limb_arm_l.rotation.z = breathe
		limb_arm_r.rotation.z = -breathe

func _update_external_anim(speed: float, on_floor: bool) -> void:
	if ext_anim_player == null:
		return
	var list := ext_anim_player.get_animation_list()
	if list.is_empty():
		return
	var want := "idle"
	if not on_floor:
		want = "jump" if velocity.y > 0.0 else "fall"
	elif speed > 0.1:
		want = "run"
	for anim_name in list:
		var lower := String(anim_name).to_lower()
		if lower.contains(want) or (want == "run" and lower.contains("walk")):
			if ext_anim_player.current_animation != anim_name:
				ext_anim_player.play(anim_name, 0.12)
			return

func _update_shadow() -> void:
	if shadow_ray.is_colliding():
		var hit := shadow_ray.get_collision_point()
		var dist := maxf(global_position.y - hit.y, 0.0)
		blob_shadow.visible = dist < 11.0
		blob_shadow.global_position = Vector3(global_position.x, hit.y + 0.03, 0.0)
		var s := clampf(1.0 - dist * 0.09, 0.35, 1.0)
		blob_shadow.scale = Vector3(s, 1.0, s)
	else:
		blob_shadow.visible = false
