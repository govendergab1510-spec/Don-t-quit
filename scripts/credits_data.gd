class_name CreditsData
extends RefCounted

static func build_credits_text(using_external_bgm: bool, using_external_model: bool) -> String:
	var music_status := (
		"Active: Custom dropped-in track (res://assets/audio/bgm.*)"
		if using_external_bgm
		else "Active: Built-in procedural Web-safe retro loop (GDScript)"
	)
	var model_status := (
		"Active: Custom dropped-in 3D model (res://assets/models/player.glb)"
		if using_external_model
		else "Active: Built-in procedural low-poly 3D hero (GDScript)"
	)

	return "\n".join([
		"[b]TRUST ISSUES 2.5D — Level 1[/b]",
		"Built with Godot Engine (MIT License)",
		"",
		"[b]MUSIC[/b]",
		music_status,
		"Recommended Web Tracks (CC BY 4.0) by Kevin MacLeod:",
		"• \"Mischief Maker\" Kevin MacLeod (incompetech.com)",
		"• \"Fluffing a Duck\" Kevin MacLeod (incompetech.com)",
		"• \"Pixel Peeker Polka - faster\" Kevin MacLeod (incompetech.com)",
		"Licensed under Creative Commons: By Attribution 4.0 License",
		"http://creativecommons.org/licenses/by/4.0/",
		"",
		"[b]3D MODELS & ANIMATIONS[/b]",
		model_status,
		"Recommended Free Packs (CC0 Public Domain):",
		"• Quaternius — Ultimate Platformer Pack & Universal Animation Library",
		"  (quaternius.itch.io)",
		"• Kenney — Platformer Kit (kenney.itch.io)",
		"",
		"[b]CONTROLS[/b]",
		"Keyboard: A/D or Arrows = Move | Space/W/Up = Jump | R = Retry | M = Mute",
		"Mobile / Tablet: On-screen multi-touch buttons (auto-shown or toggleable)",
	])
