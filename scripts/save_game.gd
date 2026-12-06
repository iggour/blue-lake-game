extends RefCounted
## Saves (2026-11-12, user: ESC menu with save / load / quit).
## A save is a room checkpoint: which room Graham is in, plus the few choices that change how that
## room looks (the S01 route). Loading reloads the scene and starts that room the way the tests start
## it (see main.gd `_apply_checkpoint`). Progress inside a room is not kept yet.
## Preloaded by main.gd (no class_name, so headless test runs don't need the editor's class cache).

const PATH := "user://save.cfg"

## Set just before reloading the scene; main.gd reads and clears it in _ready.
static var pending_load: Dictionary = {}

static func write(data: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	for k in data:
		cfg.set_value("checkpoint", String(k), data[k])
	cfg.set_value("meta", "saved_at", Time.get_datetime_string_from_system())
	return cfg.save(PATH) == OK

static func read() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or not cfg.has_section("checkpoint"):
		return {}
	var out := {}
	for k in cfg.get_section_keys("checkpoint"):
		out[k] = cfg.get_value("checkpoint", k)
	return out

static func exists() -> bool:
	return not read().is_empty()
