class_name AudioConfig
extends Resource
## Every tunable number of the audio system, in one place
## (content/audio/audio_config.tres), plus the sound library's tuning entries.

const BUSES := ["Master", "Music", "Ambience", "SFX", "UI"]

@export_group("Music")
@export var crossfade_seconds: float = 1.5
## How far big sounds (SfxDef.ducks_music) lower the music, and for how long.
@export var duck_db: float = -6.0
@export var duck_hold_seconds: float = 0.8
@export var duck_release_seconds: float = 0.6
## A fight this close to the local hero (tiles) switches to combat music.
@export var combat_radius_tiles: int = 12
## When a context has no track, try these contexts instead, in order
## (MusicTrackDef.Context ids). A context mapped to [-1] keeps whatever plays.
@export var fallbacks: Dictionary = {
	MusicTrackDef.Context.BOSS: [MusicTrackDef.Context.COMBAT],
	MusicTrackDef.Context.COMBAT: [-1],
	MusicTrackDef.Context.DUNGEON: [MusicTrackDef.Context.EXPLORE, MusicTrackDef.Context.TOWN],
	MusicTrackDef.Context.EXPLORE: [MusicTrackDef.Context.TOWN],
}
## Below this zone bond (0..1), a drained variant of the track is used if one exists.
@export var drained_bond_below: float = 0.35

@export_group("Sound effects")
## Where positional sounds fade out completely, in tiles from the listener.
@export var hearing_tiles: float = 14.0
## How quickly they fade with distance (Godot's AudioStreamPlayer2D attenuation).
@export var attenuation: float = 1.6
## Copies of one key playing at once, unless its entry says otherwise.
@export var max_voices: int = 4
## Key prefix -> {"folder", "bus", "pitch" (± fraction), "volume" (± dB), "ext"}.
@export var categories: Dictionary = {
	"ui": {"folder": "sfx/ui", "bus": "UI", "pitch": 0.0, "volume": 0.0, "ext": "wav"},
	"footstep": {"folder": "sfx/footsteps", "bus": "SFX", "pitch": 0.08, "volume": 2.0, "ext": "wav"},
	"weapon": {"folder": "sfx/weapons", "bus": "SFX", "pitch": 0.05, "volume": 1.5, "ext": "wav"},
	"fire": {"folder": "sfx/fire", "bus": "SFX", "pitch": 0.05, "volume": 1.5, "ext": "wav"},
	"earth": {"folder": "sfx/earth", "bus": "SFX", "pitch": 0.05, "volume": 1.5, "ext": "wav"},
	"water": {"folder": "sfx/water", "bus": "SFX", "pitch": 0.05, "volume": 1.5, "ext": "wav"},
	"air": {"folder": "sfx/air", "bus": "SFX", "pitch": 0.05, "volume": 1.5, "ext": "wav"},
	"creature": {"folder": "sfx/creatures", "bus": "SFX", "pitch": 0.06, "volume": 1.5, "ext": "wav"},
	"world": {"folder": "sfx/world", "bus": "SFX", "pitch": 0.03, "volume": 1.0, "ext": "wav"},
	"ambience": {"folder": "ambience", "bus": "Ambience", "pitch": 0.0, "volume": 0.0, "ext": "ogg"},
}
## Mixing level per kind of sound (dB, added to every play): key suffix -> dB. Keeps
## the sounds that repeat a lot in a 4-player fight (steps, hurt cries, the hits of
## basic attacks) under the ability casts. A key's own SfxDef.volume_db adds to it.
@export var suffix_levels: Dictionary = {"_step": -10.0, "_hurt": -5.0, "_hit": -2.0}
## Mixing level per category (key prefix -> dB), added like suffix_levels.
@export var category_levels: Dictionary = {"footstep": -10.0, "ui": 0.0}
## Tuning per key (optional; see SfxDef).
@export var sfx: Array[SfxDef] = []

@export_group("Water")
## Water sound near the local hero (WaterAmbience, client side): looping emitters of
## SoundCatalog.WATER_AMBIENCE at the nearest water tile of each cluster of water
## within this many tiles; loudest at the water, silent at this distance.
@export var water_radius_tiles: float = 10.0
## At most this many emitters at once (the nearest clusters).
@export var water_max_emitters: int = 3
## How often the water tiles around the hero are looked at again.
@export var water_update_seconds: float = 0.5
## Fade in when an emitter appears or jumps, fade out when it goes.
@export var water_fade_seconds: float = 1.0
## Level of each emitter at the water's edge (dB, 0 = as mastered).
@export var water_volume_db: float = 0.0
## How the level falls with distance: gain = (1 - distance / radius) ^ this.
@export var water_falloff: float = 1.5
## A cluster's nearest tile that moved less than this (tiles) glides there; further
## and the emitter fades out and a new one fades in at the new spot.
@export var water_glide_tiles: float = 3.0

const ROOT := "res://audio"


## The category of a key (its first word), or {} if the prefix is unknown.
func category(key: StringName) -> Dictionary:
	var prefix := String(key).get_slice("_", 0)
	return categories.get(prefix, {})


func entry(key: StringName) -> SfxDef:
	for e in sfx:
		if e.key == key:
			return e
	return null


## The mixing level of `key` (category + suffix + its own entry), in dB.
func level_db(key: StringName) -> float:
	var k := String(key)
	var db := float(category_levels.get(k.get_slice("_", 0), 0.0))
	for suffix in suffix_levels:
		if k.ends_with(suffix):
			db += float(suffix_levels[suffix])
			break
	var e := entry(key)
	if e != null:
		db += e.volume_db
	return db


## The file a key plays: its entry's file, else audio/<folder>/<key>.<ext>.
func file_for(key: StringName) -> String:
	var e := entry(key)
	if e != null and e.file != "":
		return e.file
	var cat := category(key)
	if cat.is_empty():
		return ""
	return "%s/%s/%s.%s" % [ROOT, cat.folder, key, cat.get("ext", "wav")]
