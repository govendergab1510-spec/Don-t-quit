class_name Level1
extends Node3D

signal trap_sfx(name: String)
signal taunt_triggered(msg: String)
signal player_killed(reason: String)
signal checkpoint_reached(pos: Vector3)
signal coin_collected(total: int)
signal level_completed()
signal shake_requested(strength: float)

const SPAWN_POS := Vector3(-1.5, 0.15, 0.0)
const REAL_CP_POS := Vector3(39.8, 0.85, 0.0)

var mat_grass: StandardMaterial3D
var mat_dirt: StandardMaterial3D
var mat_slab: StandardMaterial3D
var mat_gold: StandardMaterial3D
var mat_red: StandardMaterial3D
var mat_red_ghost: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_stone: StandardMaterial3D
var mat_green_flag: StandardMaterial3D
var mat_cyan_flag: StandardMaterial3D

# Trap 1: Invisible ceiling bonk
var bonk_body: StaticBody3D
var bonk_col: CollisionShape3D
var bonk_mesh: MeshInstance3D
var bonk_label: Label3D
var bonk_revealed: bool = false
var bonk_ever_seen: bool = false

# Trap 2: Collapsing bridge slabs
var collapse_slabs: Array[Dictionary] = []

# Trap 3: Bait coin & pop-up spikes
var popup_spikes: Node3D
var popup_state: int = 0 # 0 hidden, 1 rising, 2 up
var popup_progress: float = 0.0
var bait_coin: Node3D
var bait_coin_taken: bool = false

# Trap 4: Fake checkpoint + chase block
var fake_cp_flag: MeshInstance3D
var fake_cp_label: Label3D
var fake_cp_triggered: bool = false
var chase_block: Node3D
var chase_state: int = 0 # 0 hidden, 1 rise, 2 charge, 3 pause, 4 sink
var chase_timer: float = 0.0

# Real Checkpoint
var real_cp_flag: MeshInstance3D
var real_cp_label: Label3D
var checkpoint_active: bool = false

# Trap 5: Shifting platform
var shift_plat: StaticBody3D
var shift_triggered: bool = false
var shift_base_x: float = 45.6
var shift_target_x: float = 47.1

# Trap 6: Falling sky slab
var thwomp_body: StaticBody3D
var thwomp_state: int = 0 # 0 armed, 1 shake, 2 fall, 3 rest, 4 rise
var thwomp_timer: float = 0.0
var thwomp_base_x: float = 56.5
var thwomp_top_y: float = 4.9
var thwomp_rest_y: float = 1.6

# Trap 7: Running finish trophy + spike pit
var finish_group: Node3D
var finish_label: Label3D
var finish_moved: bool = false
var finish_move_t: float = 0.0
var finish_settled: bool = false
var finish_completed: bool = false

# Safe coins + death markers
var safe_coins: Array[Dictionary] = []
var death_markers: Array[Node3D] = []
var _clock: float = 0.0

func _ready() -> void:
	_init_materials()
	_build_scenery()
	_build_static_platforms()
	_build_trap_1_bonk()
	_build_trap_2_bridge()
	_build_trap_3_spikes_and_coin()
	_build_trap_4_fake_checkpoint()
	_build_real_checkpoint()
	_build_trap_5_shift_platform()
	_build_trap_6_falling_slab()
	_build_trap_7_finish()
	_build_safe_coins()

func _init_materials() -> void:
	mat_grass = _mat(Color(0.24, 0.78, 0.42), 0.75)
	mat_dirt = _mat(Color(0.36, 0.25, 0.18), 0.90)
	mat_slab = _mat(Color(0.30, 0.80, 0.48), 0.60)
	mat_gold = _mat(Color(1.0, 0.82, 0.16), 0.25, 0.65, Color(1.0, 0.72, 0.08), 0.45)
	mat_red = _mat(Color(0.92, 0.20, 0.24), 0.45, 0.0, Color(0.92, 0.12, 0.18), 0.35)
	mat_red_ghost = StandardMaterial3D.new()
	mat_red_ghost.albedo_color = Color(1.0, 0.22, 0.26, 0.28)
	mat_red_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_red_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_metal = _mat(Color(0.82, 0.86, 0.92), 0.25, 0.8)
	mat_stone = _mat(Color(0.45, 0.49, 0.56), 0.82)
	mat_green_flag = _mat(Color(0.18, 0.82, 0.45), 0.5)
	mat_cyan_flag = _mat(Color(0.18, 0.82, 1.0), 0.4, 0.2, Color(0.18, 0.78, 1.0), 0.4)

func _mat(col: Color, rough: float, metal: float = 0.0, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m

func _add_platform(x0: float, x1: float, top_y: float, depth: float = 3.2, height: float = 3.6) -> StaticBody3D:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var body := StaticBody3D.new()
	body.position = Vector3(cx, top_y - height * 0.5, 0.0)
	add_child(body)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, height, depth)
	col.shape = box
	body.add_child(col)

	var dirt := MeshInstance3D.new()
	var dmesh := BoxMesh.new()
	dmesh.size = Vector3(w, height - 0.36, depth)
	dirt.mesh = dmesh
	dirt.position = Vector3(0.0, -0.18, 0.0)
	dirt.material_override = mat_dirt
	body.add_child(dirt)

	var grass := MeshInstance3D.new()
	var gmesh := BoxMesh.new()
	gmesh.size = Vector3(w + 0.08, 0.38, depth + 0.08)
	grass.mesh = gmesh
	grass.position = Vector3(0.0, height * 0.5 - 0.19, 0.0)
	grass.material_override = mat_grass
	body.add_child(grass)
	return body

func _add_sign(pos: Vector3, text: String, col: Color = Color.WHITE, size_px: int = 44) -> Label3D:
	var lbl := Label3D.new()
	lbl.position = pos
	lbl.text = text
	lbl.font_size = size_px
	lbl.pixel_size = 0.011
	lbl.modulate = col
	lbl.outline_modulate = Color(0.05, 0.08, 0.15)
	lbl.outline_size = 10
	lbl.no_depth_test = false
	add_child(lbl)
	return lbl

func _make_coin_mesh(pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	var coin := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.12
	cyl.radial_segments = 14
	coin.mesh = cyl
	coin.rotation.x = PI * 0.5
	coin.material_override = mat_gold
	holder.add_child(coin)
	add_child(holder)
	return holder

func _make_spike_row(parent: Node3D, count: int, spacing: float, height: float) -> void:
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.02
	tip_mesh.bottom_radius = 0.24
	tip_mesh.height = height
	tip_mesh.radial_segments = 8
	var start_x := -float(count - 1) * spacing * 0.5
	for i in range(count):
		var s := MeshInstance3D.new()
		s.mesh = tip_mesh
		s.position = Vector3(start_x + i * spacing, height * 0.5, 0.0)
		s.material_override = mat_metal
		parent.add_child(s)

		var tip := MeshInstance3D.new()
		var t := CylinderMesh.new()
		t.top_radius = 0.02
		t.bottom_radius = 0.10
		t.height = height * 0.35
		t.radial_segments = 8
		tip.mesh = t
		tip.position = Vector3(start_x + i * spacing, height * 0.83, 0.0)
		tip.material_override = mat_red
		parent.add_child(tip)

func _build_scenery() -> void:
	var pillar_mat := _mat(Color(0.14, 0.26, 0.42), 0.9)
	var cloud_mat := _mat(Color(0.92, 0.96, 1.0), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	for i in range(18):
		var p := MeshInstance3D.new()
		var box := BoxMesh.new()
		var h := rng.randf_range(10.0, 26.0)
		box.size = Vector3(rng.randf_range(2.2, 4.5), h, rng.randf_range(2.0, 4.0))
		p.mesh = box
		p.position = Vector3(-8.0 + i * 5.8, h * 0.5 - 12.0, rng.randf_range(-16.0, -9.0))
		p.material_override = pillar_mat
		add_child(p)

	for i in range(10):
		var c := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rng.randf_range(3.2, 5.8), rng.randf_range(0.9, 1.5), 1.6)
		c.mesh = box
		c.position = Vector3(-4.0 + i * 9.5, rng.randf_range(6.8, 10.2), rng.randf_range(-12.0, -6.5))
		c.material_override = cloud_mat
		add_child(c)

func _build_static_platforms() -> void:
	_add_platform(-4.0, 6.0, 0.0)                 # Start safe zone
	_add_sign(Vector3(0.5, 2.8, -1.3), "LEVEL 1: JUST WALK RIGHT →", Color(1.0, 0.96, 0.8), 46)
	_add_platform(8.4, 13.0, 0.0)                 # After Trap 1
	_add_platform(20.2, 29.0, 0.0)                # Trap 3 (Bait coin)
	_add_platform(31.2, 41.5, 0.7)                # Trap 4 (Fake + Real CP)
	_add_platform(51.6, 63.0, 0.7)                # Trap 6 (Falling slab)
	_add_platform(65.4, 70.4, 0.7)                # Finish Island A
	_add_platform(70.4, 72.8, -0.35, 3.2, 2.8)    # Spike pit floor
	_add_platform(72.8, 78.8, 0.7)                # Finish Island B (real goal!)

func _build_trap_1_bonk() -> void:
	bonk_body = StaticBody3D.new()
	bonk_body.position = Vector3(7.2, 3.5, 0.0)
	add_child(bonk_body)

	bonk_col = CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(1.5, 0.9, 2.2)
	bonk_col.shape = bshape
	bonk_col.disabled = true
	bonk_body.add_child(bonk_col)

	bonk_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.9, 2.2)
	bonk_mesh.mesh = bm
	bonk_mesh.material_override = mat_red
	bonk_mesh.visible = false
	bonk_body.add_child(bonk_mesh)

	bonk_label = Label3D.new()
	bonk_label.text = "NOPE!"
	bonk_label.position = Vector3(0.0, 0.0, 1.15)
	bonk_label.font_size = 42
	bonk_label.pixel_size = 0.011
	bonk_label.modulate = Color.WHITE
	bonk_label.outline_modulate = Color(0.05, 0.08, 0.15)
	bonk_label.outline_size = 8
	bonk_label.visible = false
	bonk_body.add_child(bonk_label)

func _build_trap_2_bridge() -> void:
	var delays: Array[float] = [0.22, 0.18, 0.14]
	for i in range(3):
		var cx := 14.2 + i * 2.4
		var body := StaticBody3D.new()
		body.position = Vector3(cx, -0.35, 0.0)
		add_child(body)

		var col := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(2.36, 0.70, 3.0)
		col.shape = s
		body.add_child(col)

		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.36, 0.70, 3.0)
		m.mesh = bm
		m.material_override = mat_slab.duplicate()
		body.add_child(m)

		collapse_slabs.append({
			"body": body,
			"col": col,
			"mesh": m,
			"base_x": cx,
			"base_y": -0.35,
			"delay": delays[i],
			"state": 0, # 0 idle, 1 shaking, 2 falling
			"timer": 0.0,
			"vy": 0.0,
		})

func _build_trap_3_spikes_and_coin() -> void:
	_add_sign(Vector3(24.3, 2.75, -1.0), "FREE COIN!", Color(1.0, 0.9, 0.3), 38)
	bait_coin = _make_coin_mesh(Vector3(24.3, 1.65, 0.0))

	popup_spikes = Node3D.new()
	popup_spikes.position = Vector3(24.4, -0.9, 0.0)
	_make_spike_row(popup_spikes, 5, 0.48, 0.85)
	add_child(popup_spikes)

func _build_trap_4_fake_checkpoint() -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.08
	pm.height = 2.6
	pole.mesh = pm
	pole.position = Vector3(34.5, 2.0, 0.0)
	pole.material_override = mat_metal
	add_child(pole)

	fake_cp_flag = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.1, 0.65, 0.12)
	fake_cp_flag.mesh = fm
	fake_cp_flag.position = Vector3(35.05, 2.95, 0.0)
	fake_cp_flag.material_override = mat_green_flag
	add_child(fake_cp_flag)

	fake_cp_label = _add_sign(Vector3(34.5, 3.85, 0.0), "SAVE?", Color(0.45, 1.0, 0.65), 40)

	chase_block = Node3D.new()
	chase_block.position = Vector3(37.2, -0.6, 0.0)
	var cb := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(1.15, 1.15, 2.2)
	cb.mesh = cbm
	cb.material_override = mat_red
	chase_block.add_child(cb)

	var eye := Label3D.new()
	eye.text = ">:D"
	eye.position = Vector3(0.0, 0.0, 1.14)
	eye.font_size = 34
	eye.pixel_size = 0.011
	eye.modulate = Color.WHITE
	eye.outline_modulate = Color(0.05, 0.08, 0.15)
	eye.outline_size = 8
	chase_block.add_child(eye)
	add_child(chase_block)

func _build_real_checkpoint() -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.09
	pm.height = 2.8
	pole.mesh = pm
	pole.position = Vector3(39.8, 2.1, 0.0)
	pole.material_override = mat_metal
	add_child(pole)

	real_cp_flag = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.15, 0.7, 0.14)
	real_cp_flag.mesh = fm
	real_cp_flag.position = Vector3(40.4, 3.1, 0.0)
	real_cp_flag.material_override = mat_stone
	add_child(real_cp_flag)

	real_cp_label = _add_sign(Vector3(39.8, 4.0, 0.0), "REAL CHECK", Color(0.55, 0.90, 1.0), 34)

func _build_trap_5_shift_platform() -> void:
	shift_plat = StaticBody3D.new()
	shift_plat.position = Vector3(shift_base_x, 0.7 - 0.55, 0.0)
	add_child(shift_plat)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.6, 1.1, 3.0)
	col.shape = bs
	shift_plat.add_child(col)

	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.6, 1.1, 3.0)
	m.mesh = bm
	m.material_override = mat_grass
	shift_plat.add_child(m)

func _build_trap_6_falling_slab() -> void:
	thwomp_body = StaticBody3D.new()
	thwomp_body.position = Vector3(thwomp_base_x, thwomp_top_y, 0.0)
	add_child(thwomp_body)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.6, 1.8, 2.4)
	col.shape = bs
	thwomp_body.add_child(col)

	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 1.8, 2.4)
	m.mesh = bm
	m.material_override = mat_stone
	thwomp_body.add_child(m)

	var face := Label3D.new()
	face.text = "ò_ó"
	face.position = Vector3(0.0, 0.0, 1.24)
	face.font_size = 48
	face.pixel_size = 0.012
	face.modulate = Color(1.0, 0.35, 0.35)
	face.outline_modulate = Color(0.05, 0.08, 0.15)
	face.outline_size = 8
	thwomp_body.add_child(face)

	# Subtle warning shadow on floor below
	var warn := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(2.5, 0.04, 2.2)
	warn.mesh = wm
	warn.position = Vector3(thwomp_base_x, 0.72, 0.0)
	warn.material_override = mat_red_ghost
	add_child(warn)

func _build_trap_7_finish() -> void:
	# Spike pit at x = 70.4..72.8
	var pit_spikes := Node3D.new()
	pit_spikes.position = Vector3(71.6, -0.35, 0.0)
	_make_spike_row(pit_spikes, 5, 0.48, 0.85)
	add_child(pit_spikes)

	finish_group = Node3D.new()
	finish_group.position = Vector3(68.4, 0.7, 0.0)
	add_child(finish_group)

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.55
	bm.bottom_radius = 0.65
	bm.height = 0.4
	base.mesh = bm
	base.position = Vector3(0.0, 0.2, 0.0)
	base.material_override = mat_stone
	finish_group.add_child(base)

	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.09
	pm.height = 3.2
	pole.mesh = pm
	pole.position = Vector3(0.0, 1.8, 0.0)
	pole.material_override = mat_gold
	finish_group.add_child(pole)

	var trophy := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.55
	trophy.mesh = tm
	trophy.position = Vector3(0.0, 3.35, 0.0)
	trophy.material_override = mat_gold
	finish_group.add_child(trophy)

	finish_label = Label3D.new()
	finish_label.text = "FINISH!"
	finish_label.position = Vector3(0.0, 4.35, 0.0)
	finish_label.font_size = 48
	finish_label.pixel_size = 0.012
	finish_label.modulate = Color(1.0, 0.9, 0.25)
	finish_label.outline_modulate = Color(0.05, 0.08, 0.15)
	finish_label.outline_size = 10
	finish_group.add_child(finish_label)

func _build_safe_coins() -> void:
	var positions: Array[Vector3] = [
		Vector3(2.2, 1.15, 0.0),
		Vector3(4.0, 1.15, 0.0),
		Vector3(10.7, 1.25, 0.0),
		Vector3(47.1, 2.0, 0.0),
	]
	for p in positions:
		safe_coins.append({"node": _make_coin_mesh(p), "pos": p, "taken": false})

func add_death_marker(pos: Vector3) -> void:
	if death_markers.size() >= 6:
		var old: Node3D = death_markers.pop_front()
		old.queue_free()
	var lbl := _add_sign(Vector3(pos.x, maxf(pos.y, 0.4), 0.7), "X", Color(1.0, 0.22, 0.28, 0.85), 52)
	death_markers.append(lbl)

func get_respawn_pos() -> Vector3:
	return REAL_CP_POS if checkpoint_active else SPAWN_POS

func reset_traps_for_respawn() -> void:
	# Trap 1: leave subtle translucent outline once ever discovered so player learns!
	bonk_revealed = false
	bonk_col.disabled = true
	if bonk_ever_seen:
		bonk_mesh.visible = true
		bonk_mesh.material_override = mat_red_ghost
		bonk_label.visible = true
		bonk_label.text = "?"
	else:
		bonk_mesh.visible = false
		bonk_label.visible = false

	# Trap 2: restore slabs
	for s in collapse_slabs:
		s["state"] = 0
		s["timer"] = 0.0
		s["vy"] = 0.0
		(s["body"] as StaticBody3D).position = Vector3(float(s["base_x"]), float(s["base_y"]), 0.0)
		(s["col"] as CollisionShape3D).disabled = false
		((s["mesh"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = mat_slab.albedo_color

	# Trap 3: hide spikes
	popup_state = 0
	popup_progress = 0.0
	popup_spikes.position.y = -0.9

	# Trap 4: reset fake CP + chase block
	fake_cp_triggered = false
	fake_cp_flag.material_override = mat_green_flag
	fake_cp_label.text = "SAVE?"
	fake_cp_label.modulate = Color(0.45, 1.0, 0.65)
	chase_state = 0
	chase_timer = 0.0
	chase_block.position = Vector3(37.2, -0.6, 0.0)

	# Trap 5: reset shift platform
	shift_triggered = false
	shift_plat.position.x = shift_base_x

	# Trap 6: reset falling slab
	thwomp_state = 0
	thwomp_timer = 0.0
	thwomp_body.position = Vector3(thwomp_base_x, thwomp_top_y, 0.0)

	# Trap 7: reset finish trophy
	finish_moved = false
	finish_move_t = 0.0
	finish_settled = false
	finish_completed = false
	finish_group.position = Vector3(68.4, 0.7, 0.0)
	finish_label.text = "FINISH!"

func full_reset() -> void:
	checkpoint_active = false
	real_cp_flag.material_override = mat_stone
	real_cp_label.text = "REAL CHECK"
	bonk_ever_seen = false
	for m in death_markers:
		m.queue_free()
	death_markers.clear()
	bait_coin_taken = false
	bait_coin.visible = true
	for c in safe_coins:
		c["taken"] = false
		(c["node"] as Node3D).visible = true
	reset_traps_for_respawn()

func step(delta: float, player: RagePlayer, coins_count: int) -> int:
	_clock += delta
	var updated_coins := coins_count

	# Animate coins
	if not bait_coin_taken:
		bait_coin.rotation.y = _clock * 3.0
		bait_coin.position.y = 1.65 + sin(_clock * 4.5) * 0.14
	for c in safe_coins:
		if not bool(c["taken"]):
			var n: Node3D = c["node"]
			var bp: Vector3 = c["pos"]
			n.rotation.y = _clock * 3.2
			n.position.y = bp.y + sin(_clock * 4.0 + bp.x) * 0.12

	if player.dead or finish_completed:
		return updated_coins

	var p := player.global_position
	var px := p.x
	var py := p.y

	# Out of bounds void kill
	if py < -5.5:
		player_killed.emit("Gravity sends its regards.")
		return updated_coins

	# Safe coins collection
	for c in safe_coins:
		if not bool(c["taken"]):
			var cp: Vector3 = c["pos"]
			if Vector2(px - cp.x, py + 0.68 - cp.y).length() < 0.95:
				c["taken"] = true
				(c["node"] as Node3D).visible = false
				updated_coins += 1
				trap_sfx.emit("coin")
				coin_collected.emit(updated_coins)

	# --- TRAP 1: Invisible ceiling bonk block ---
	if not bonk_revealed and absf(px - 7.2) < 1.05 and py + 1.35 >= 3.05 and py < 3.55 and player.velocity.y > 0.0:
		bonk_revealed = true
		bonk_ever_seen = true
		bonk_col.disabled = false
		bonk_mesh.visible = true
		bonk_mesh.material_override = mat_red
		bonk_label.visible = true
		bonk_label.text = "NOPE!"
		player.bonk_down(-0.8, -8.5)
		trap_sfx.emit("bonk")
		shake_requested.emit(0.45)
		taunt_triggered.emit("Nice headbutt. Try a LOW hop.")

	# --- TRAP 2: Collapsing bridge ---
	for s in collapse_slabs:
		var st := int(s["state"])
		var b: StaticBody3D = s["body"]
		var bx := float(s["base_x"])
		if st == 0:
			if player.is_on_floor() and absf(px - bx) < 1.3 and absf(py - 0.0) < 0.25:
				s["state"] = 1
				s["timer"] = float(s["delay"])
				trap_sfx.emit("crack")
				((s["mesh"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.55, 0.22)
		elif st == 1:
			var t_left := float(s["timer"]) - delta
			s["timer"] = t_left
			b.position.x = bx + sin(_clock * 65.0) * 0.09
			if t_left <= 0.0:
				s["state"] = 2
				(s["col"] as CollisionShape3D).disabled = true
				s["vy"] = -2.0
		elif st == 2:
			var vy := float(s["vy"]) - 30.0 * delta
			s["vy"] = vy
			b.position.y += vy * delta
			b.position.x = bx

	# --- TRAP 3: Bait coin & pop-up spikes ---
	if not bait_coin_taken and Vector2(px - 24.3, py + 0.68 - 1.65).length() < 0.95:
		bait_coin_taken = true
		bait_coin.visible = false
		updated_coins += 1
		trap_sfx.emit("coin")
		coin_collected.emit(updated_coins)
		taunt_triggered.emit("Wait—you actually got it?!")

	if popup_state == 0 and px >= 22.8 and px <= 26.2 and py < 1.9:
		popup_state = 1
		trap_sfx.emit("spike")
		shake_requested.emit(0.25)
		taunt_triggered.emit("Nothing in life is free.")
	if popup_state == 1:
		popup_progress = minf(popup_progress + delta * 14.0, 1.0)
		popup_spikes.position.y = lerpf(-0.9, 0.0, popup_progress)
		if popup_progress >= 1.0:
			popup_state = 2
	if popup_progress > 0.35 and px > 23.25 and px < 25.55 and py < 0.72:
		player_killed.emit("Ooh, shiny coin. Ouch.")
		return updated_coins

	# --- TRAP 4: Fake checkpoint + chase block ---
	if not fake_cp_triggered and absf(px - 34.5) < 0.95 and py < 2.8:
		fake_cp_triggered = true
		fake_cp_flag.material_override = mat_red
		fake_cp_label.text = "LOL NO"
		fake_cp_label.modulate = Color(1.0, 0.3, 0.35)
		chase_state = 1
		chase_timer = 0.0
		trap_sfx.emit("troll")
		shake_requested.emit(0.30)
		taunt_triggered.emit("Did you think that was a checkpoint?")

	if chase_state == 1:
		chase_block.position.y = move_toward(chase_block.position.y, 1.3, 18.0 * delta)
		if chase_block.position.y >= 1.29:
			chase_state = 2
	elif chase_state == 2:
		chase_block.position.x = move_toward(chase_block.position.x, 31.8, 8.6 * delta)
		if chase_block.position.x <= 31.82:
			chase_state = 3
			chase_timer = 0.35
	elif chase_state == 3:
		chase_timer -= delta
		if chase_timer <= 0.0:
			chase_state = 4
	elif chase_state == 4:
		chase_block.position.y = move_toward(chase_block.position.y, -0.7, 9.0 * delta)

	if chase_state == 1 or chase_state == 2 or chase_state == 3:
		var cp_b := chase_block.position
		if absf(px - cp_b.x) < 0.85 and absf((py + 0.68) - cp_b.y) < 1.05:
			player_killed.emit("Never trust a green flag.")
			return updated_coins

	# --- REAL CHECKPOINT ---
	if not checkpoint_active and absf(px - 39.8) < 1.05 and py < 3.0:
		checkpoint_active = true
		real_cp_flag.material_override = mat_cyan_flag
		real_cp_label.text = "SAVED! (real)"
		trap_sfx.emit("checkpoint")
		checkpoint_reached.emit(REAL_CP_POS)
		taunt_triggered.emit("Okay fine. That one was real.")

	# --- TRAP 5: Shifting platform ---
	if not shift_triggered and px > 41.8 and not player.is_on_floor() and px < 46.5:
		shift_triggered = true
		trap_sfx.emit("boing")
		taunt_triggered.emit("Whoa—it moved! Jump further!")
	if shift_triggered:
		shift_plat.position.x = move_toward(shift_plat.position.x, shift_target_x, 18.0 * delta)

	# --- TRAP 6: Falling sky slab ---
	if thwomp_state == 0:
		if px > 54.4 and px < 58.6 and py < 4.4:
			thwomp_state = 1
			thwomp_timer = 0.12
	elif thwomp_state == 1:
		thwomp_timer -= delta
		thwomp_body.position.x = thwomp_base_x + sin(_clock * 80.0) * 0.1
		if thwomp_timer <= 0.0:
			thwomp_body.position.x = thwomp_base_x
			thwomp_state = 2
	elif thwomp_state == 2:
		thwomp_body.position.y = move_toward(thwomp_body.position.y, thwomp_rest_y, 24.0 * delta)
		var slab_bottom := thwomp_body.position.y - 0.9
		if absf(px - thwomp_base_x) < 1.52 and py < slab_bottom + 0.1 and py + 1.35 > slab_bottom:
			player_killed.emit("Flattened like a pancake.")
			return updated_coins
		if thwomp_body.position.y <= thwomp_rest_y + 0.01:
			thwomp_state = 3
			thwomp_timer = 1.4
			trap_sfx.emit("thud")
			shake_requested.emit(0.55)
	elif thwomp_state == 3:
		thwomp_timer -= delta
		if thwomp_timer <= 0.0:
			thwomp_state = 4
	elif thwomp_state == 4:
		thwomp_body.position.y = move_toward(thwomp_body.position.y, thwomp_top_y, 3.8 * delta)
		if thwomp_body.position.y >= thwomp_top_y - 0.01:
			thwomp_state = 0

	# --- TRAP 7: Spike pit + cheeky running finish trophy ---
	if px > 70.55 and px < 72.65 and py < 0.42:
		player_killed.emit("So close! Literally two feet away!")
		return updated_coins

	if not finish_moved and px >= 66.8:
		finish_moved = true
		finish_move_t = 0.0
		trap_sfx.emit("boing")
		finish_label.text = "PSYCH! →"
		taunt_triggered.emit("Almost! One last jump!")
	if finish_moved and not finish_settled:
		finish_move_t = minf(finish_move_t + delta * 2.5, 1.0)
		var fx := lerpf(68.4, 75.8, finish_move_t)
		var fy := 0.7 + sin(finish_move_t * PI) * 2.8
		finish_group.position = Vector3(fx, fy, 0.0)
		if finish_move_t >= 1.0:
			finish_settled = true
			finish_group.position = Vector3(75.8, 0.7, 0.0)
			finish_label.text = "OK REALLY HERE"

	if finish_settled and absf(px - 75.8) < 1.05 and py < 3.1:
		finish_completed = true
		trap_sfx.emit("win")
		level_completed.emit()

	return updated_coins