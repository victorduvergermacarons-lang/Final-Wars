extends Node
## The aim outline drafts (AimStyles) at 1080p: for each style, a hero holding
## Tornado (a lane), Inferno (a circle round the hero), Earthquake (a cone) and
## Storm Front (a wide lane), cropped round the hero.
##   SHOTS_DIR=<dir> xvfb-run -a godot --path . res://tests/visual/aim_style_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game

const STYLE_FILES := {
	AimStyles.Style.CURRENT: "current", AimStyles.Style.SKILLSHOT: "1_skillshot",
	AimStyles.Style.GLOW: "2_glow", AimStyles.Style.BRACKETS: "3_brackets",
	AimStyles.Style.CHARGE: "4_charge", AimStyles.Style.PIXEL: "5_pixel",
}
## A crop round the hero (screen px from its feet).
const CROP := Rect2i(-300, -230, 1160, 640)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	TileArt.freeze_water = true
	WorldView.freeze_pulses = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://aim_style_shots_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
	add_child(game)
	game.start_solo(TestCharacters.make(&"earth", ContentDB))
	await _frames(10)
	# Ark Landing: open ground and nobody about.
	var hud: Hud = game.get_node("Hud")
	hud.console.open()
	hud.console._submit("goto ark_landing")
	hud.console.close()
	hud.visible = false # the drafts only: no wheel or tracker in the crop
	await _frames(30)
	var hero: Hero = game.session.local_hero()
	var spot := Vector2i(int(OS.get_environment("AIM_X")) if OS.get_environment("AIM_X") != "" else 24,
			int(OS.get_environment("AIM_Y")) if OS.get_environment("AIM_Y") != "" else 12)
	hero.move.place(spot)
	await _frames(40)
	print("hero at ", hero.move.pos, " zone ", game.session.zone_sim().zone.id)
	for style in STYLE_FILES:
		game.client.aim_style = style
		for shot in _shapes(hero):
			game.client.aim = shot.aim
			await _frames(4)
			var img := get_viewport().get_texture().get_image()
			# The canvas is drawn at the window's stretch: scale its point to the image's pixels.
			var stretch := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
			var feet := (get_viewport().get_canvas_transform() * Iso.to_screen(hero.move.pos, hero.move.ground_h)) * stretch
			var r := Rect2i(Vector2i(feet) + CROP.position, CROP.size).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			img.get_region(r).save_png(out_dir + "%s_%s.png" % [STYLE_FILES[style], shot.name])
			print("shot ", STYLE_FILES[style], " ", shot.name)
	game.client.aim = {}
	get_tree().quit()


## The four held aims, as PlayerInput._show_hold_aim would set them.
func _shapes(hero: Hero) -> Array:
	var pos := hero.move.pos
	var out := []
	var right := Vector2(1, -1).normalized() # straight right on screen
	# Tornado: its 1-wide path, held a little over halfway.
	var tornado: AbilityDef = ContentDB.abilities[&"A10"]
	out.append({"name": "tornado", "aim": _aim(tornado, Hitbox.outline("rect", pos, right, 13.5 * 0.55, 1.0),
			HitboxDef.Shape.RECT, pos + right * 7.4, 0.55)})
	# Inferno: its circle round the hero, 80% grown.
	var inferno: AbilityDef = ContentDB.abilities[&"F16"]
	out.append({"name": "inferno", "aim": _aim(inferno, Hitbox.outline("circle", pos, Vector2.RIGHT,
			inferno.block_circle * 0.8, 0.0, pos), HitboxDef.Shape.SELF_CIRCLE, pos, 0.75)})
	# Earthquake: its cone, 70% grown, toward screen down-right.
	var quake: AbilityDef = (ContentDB.abilities[&"E11"] as AbilityDef).sized(0.7)
	var hb := quake.hitbox
	out.append({"name": "earthquake", "aim": _aim(quake, Hitbox.outline("cone", pos, right,
			hb.reach, hb.angle), HitboxDef.Shape.CONE, pos + right * hb.reach, 0.6)})
	# Storm Front: the wide rectangle its wall sweeps.
	var storm: AbilityDef = ContentDB.abilities[&"A17"]
	var P := AirSettings.settings(&"A17", 0.0)
	var reach := (float(P.range) + 3.0) / AirField.CELLS_PER_TILE
	var width := float(P.width) / AirField.CELLS_PER_TILE
	out.append({"name": "storm_front", "aim": _aim(storm, Hitbox.outline("rect", pos, right, reach, width),
			HitboxDef.Shape.RECT, pos + right * reach, 0.4)})
	return out


func _aim(ability: AbilityDef, outline: PackedVector2Array, shape: int, point: Vector2, charge: float) -> Dictionary:
	var a := ability.duplicate()
	var hb := HitboxDef.new()
	hb.shape = shape
	a.hitbox = hb
	return {"ability": a, "tiles": [], "point": point, "valid": true, "hold": false,
			"color": PlayerInput.HOLD_AIM_COLOR, "outline": outline, "helps": false, "charge": charge}
