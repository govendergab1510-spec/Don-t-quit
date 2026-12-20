extends Node3D

enum GameState { TITLE, PLAYING, DEAD, WON }

const SAVE_PATH := "user://trust_issues_save.cfg"

var state: int = GameState.TITLE
var deaths: int = 0
var elapsed: float = 0.0
var coins: int = 0
var best_time: float = 0.0
var best_deaths: int = -1
var _death_timer: float = 0.0
var _shake_amp: float = 0.0
var _rng := RandomNumberGenerator.new()

var cam: Camera3D
var audio: AudioMgr
var level: Level1
var player: RagePlayer
var hud: HudUI

func _ready() -> void:
	_rng.randomize()
	_load_save()
	_setup_environment()
	_setup_camera()

	audio = AudioMgr.new()
	add_child(audio)

	level = Level1.new()
	add_child(level)
	level.trap_sfx.connect(func(n: String): audio.play(n))
	level.taunt_triggered.connect(func(m: String): hud.show_toast(m, 2.2))
	level.player_killed.connect(_on_player_killed)
	level.checkpoint_reached.connect(func(_pos: Vector3): _shake_amp = 0.18)
	level.coin_collected.connect(func(_total: int): pass)
	level.level_completed.connect(_on_level_completed)
	level.shake_requested.connect(func(s: float): _shake_amp = maxf(_shake_amp, s))

	player = RagePlayer.new()
	player.position = Level1.SPAWN_POS
	add_child(player)
	player.jumped.connect(func(): audio.play("jump"))

	hud = HudUI.new()
	add_child(hud)
	hud.play_pressed.connect(_start_play)
	hud.restart_pressed.connect(_quick_respawn)
	hud.full_reset_pressed.connect(_full_restart)
	hud.mute_pressed.connect(_toggle_mute)
	hud.touch_move_changed.connect(func(d: float): player.touch_move = d)
	hud.touch_jump_pressed.connect(func(): player.queue_touch_jump())
	hud.touch_jump_released.connect(func(): player.release_touch_jump())
	hud.set_credits_text(CreditsData.build_credits_text(audio.using_external_bgm, player.using_external_model))
	hud.set_mode(false, true, false)
	hud.update_stats(deaths, elapsed, coins, best_time)

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.11, 0.24, 0.48)
	mat.sky_horizon_color = Color(0.42, 0.68, 0.90)
	mat.ground_bottom_color = Color(0.06, 0.12, 0.22)
	mat.ground_horizon_color = Color(0.24, 0.42, 0.62)
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false # Keeps mobile & WebGL2 locked at 60 FPS!
	add_child(sun)

func _setup_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.position = Vector3(2.0, 3.6, 17.5)
	cam.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
	cam.current = true
	add_child(cam)

func _start_play() -> void:
	audio.start_music_if_needed()
	state = GameState.PLAYING
	player.input_enabled = true
	hud.set_mode(true, false, false)
	hud.show_toast("Good luck. You'll need it.", 2.2)

func _toggle_mute() -> void:
	var m := audio.toggle_mute()
	hud.set_muted(m)

func _on_player_killed(reason: String) -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.DEAD
	deaths += 1
	_death_timer = 0.55
	_shake_amp = 0.55
	player.input_enabled = false
	player.trigger_death_fling()
	level.add_death_marker(player.global_position)
	audio.play("death")
	hud.show_toast(reason, 1.8)
	hud.update_stats(deaths, elapsed, coins, best_time)

func _quick_respawn() -> void:
	if state == GameState.TITLE:
		return
	audio.start_music_if_needed()
	level.reset_traps_for_respawn()
	player.reset_to(level.get_respawn_pos())
	player.input_enabled = true
	state = GameState.PLAYING
	hud.set_mode(true, false, false)

func _full_restart() -> void:
	audio.start_music_if_needed()
	deaths = 0
	elapsed = 0.0
	coins = 0
	level.full_reset()
	player.reset_to(Level1.SPAWN_POS)
	player.input_enabled = true
	state = GameState.PLAYING
	hud.set_mode(true, false, false)
	hud.update_stats(deaths, elapsed, coins, best_time)
	hud.show_toast("Fresh run! Beat your best!", 1.8)

func _on_level_completed() -> void:
	state = GameState.WON
	player.input_enabled = false
	if best_time <= 0.0 or elapsed < best_time:
		best_time = elapsed
	if best_deaths < 0 or deaths < best_deaths:
		best_deaths = deaths
	_save_progress()
	var rank := _compute_rank(deaths)
	hud.set_mode(false, false, true)
	hud.show_win_summary(deaths, elapsed, coins, best_time, rank)

func _compute_rank(d: int) -> String:
	if d == 0:
		return "S — PSYCHIC GOD"
	elif d <= 2:
		return "A — SUSPICIOUS PRO"
	elif d <= 5:
		return "B — TRUSTS NOBODY"
	elif d <= 10:
		return "C — CERTIFIED BAITED"
	return "F — EMOTIONAL DAMAGE"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_M:
			_toggle_mute()
		elif ke.keycode == KEY_R and state != GameState.TITLE:
			_quick_respawn()

func _process(delta: float) -> void:
	if state == GameState.PLAYING:
		elapsed += delta
		coins = level.step(delta, player, coins)
		hud.update_stats(deaths, elapsed, coins, best_time)
	elif state == GameState.DEAD:
		_death_timer -= delta
		if _death_timer <= 0.0:
			_quick_respawn()

	_update_camera(delta)

func _update_camera(delta: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	# Automatically pulls camera back on portrait phones & square tablets!
	var desired_z := clampf(17.5 * (1.38 / maxf(aspect, 0.50)), 17.5, 31.0)
	var look_ahead := 2.4 if player.velocity.x >= -0.5 else -1.6
	var tx := clampf(player.global_position.x + look_ahead, 2.5, 72.5)
	var ty := maxf(player.global_position.y + 3.1, 3.2)

	var next_pos := cam.position.lerp(Vector3(tx, ty, desired_z), minf(delta * 6.5, 1.0))
	if _shake_amp > 0.01:
		next_pos.x += _rng.randf_range(-_shake_amp, _shake_amp)
		next_pos.y += _rng.randf_range(-_shake_amp, _shake_amp)
		_shake_amp = move_toward(_shake_amp, 0.0, delta * 2.8)
	cam.position = next_pos

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_time = float(cfg.get_value("stats", "best_time", 0.0))
		best_deaths = int(cfg.get_value("stats", "best_deaths", -1))

func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_time", best_time)
	cfg.set_value("stats", "best_deaths", best_deaths)
	cfg.save(SAVE_PATH)