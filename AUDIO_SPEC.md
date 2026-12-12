# Audio spec

What sound files the game expects, in which format, and where they go. The game
looks each sound up by its **key** (e.g. `fire_fireball_cast`): drop a file with that
name in the right folder and it plays the next time the game starts. Nothing else is
needed. A key without a file plays nothing (the game logs one warning), so sounds can
be added a few at a time.

## Folders

| Folder | What goes in it | Format |
|--------|-----------------|--------|
| `audio/music/` | music tracks | OGG Vorbis |
| `audio/ambience/` | background loops per zone (wind, birds, town bustle) | OGG Vorbis |
| `audio/sfx/ui/` | menu and window sounds (`ui_…`) | WAV |
| `audio/sfx/footsteps/` | hero footsteps per ground type (`footstep_…`) | WAV |
| `audio/sfx/weapons/` | Sword, Bow and Hammer abilities (`weapon_…`) | WAV |
| `audio/sfx/fire/`, `water/`, `earth/`, `air/` | element abilities (`fire_…`, `water_…`…) | WAV |
| `audio/sfx/creatures/` | enemy attacks, cries and steps (`creature_…`) | WAV |
| `audio/sfx/world/` | level-up, death, misses, potions, events (`world_…`) | WAV |

The first word of a key picks its folder. The file name is the key plus `.wav`
(`.ogg` for ambience): `fire_fireball_cast` → `audio/sfx/fire/fire_fireball_cast.wav`.

## Formats

- **Music and ambience:** OGG Vorbis, 44.1 kHz or 48 kHz, stereo, quality 6
  (about 190 kbps). Export a loop as one seamless piece: no silence at the start or
  end (MP3 adds some, so don't go through MP3), and the last sample should flow into
  the first.
- **Sound effects:** WAV, 16-bit PCM, 44.1 kHz or 48 kHz.
  - World sounds (abilities, creatures, footsteps): **mono**. The game places them
    in the world itself, louder near your hero and quieter further away.
  - Interface sounds: mono or stereo.
- Trim silence at the start of every effect, so it plays the moment it is
  triggered. End with a short fade, not a cut.

## Naming

- Lower case, words joined by `_`, no spaces: exactly the key from the list below.
- **Several takes of one sound:** instead of `footstep_grass.wav`, provide
  `footstep_grass_1.wav`, `footstep_grass_2.wav` … (up to 9). Each play picks one
  at random, never the same one twice in a row. This is good for footsteps, hits and
  creature cries. The game also varies pitch and volume a little on every play, so
  one good take is enough to start.
- **Music:** `music_<context>_<name>.ogg`, e.g. `music_town_millbrook.ogg`. A track
  also needs one small data file in `content/audio/music/`; copy `idle_draft.tres`
  and change the name, file, contexts (title, town, explore, combat, dungeon, boss)
  and whether it loops. A track marked **drained** is used instead when a zone's
  bond is low (a hook for later; no drained tracks yet).
- **Region music:** every zone belongs to a region (Heartland, Bedrun, Vael,
  Tidereach, Ashkara). A track's data file can list `regions`: it then plays only
  in zones of those regions, and wins there over the tracks for any region. A
  region without its own track for the context gets the any-region track (today
  the draft). Name region tracks `music_<context>_<region>.ogg`, e.g.
  `music_explore_bedrun.ogg`.
- **Zone music:** a track's data file can also list `zones` (e.g. a dungeon's own
  theme): it plays only there and wins over region tracks. A track may be listed
  before its file exists: until the file is in `audio/music/`, the game falls back
  as if it weren't there.
- **Ambience:** `ambience_<zone>.ogg` (keys below).

## Loudness targets

The playtest mix (2026-12-12). Measure with any LUFS meter (e.g. the free Youlean
Loudness Meter, or ffmpeg's `ebur128`). Peaks are true peaks.

| Kind | File level | Peak at most | Then in the game |
|------|------------|--------------|------------------|
| Music | −20 LUFS integrated | −1 dBTP | tracks mastered louder are pulled down with their data file's `volume_db` |
| Ambience | −26 LUFS integrated (it sits under everything) | −3 dBTP | |
| Ability, creature and world sounds | −16 LUFS | −1 dBTP | hits −2 dB, hurt cries −5 dB, creature steps −10 dB (`suffix_levels`) |
| Footsteps | −16 LUFS | −1 dBTP | −10 dB (`category_levels`): they repeat a lot |
| Interface | −19 LUFS (3 dB under the effects) | −1 dBTP | |

Short sounds are measured as if repeated (loudness gating needs 0.4 s). A sound whose
peaks would pass the ceiling is limited by at most 8 dB; very spiky takes (some
footsteps, Ice Spikes, Water Whip) stay a few dB under their target rather than being
squashed. In a 4-player fight the levels in the last column keep steps, hurt cries and
the hits of basic attacks under the casts (`content/audio/audio_config.tres`).

Players set the Master, Music, Ambience, Sound effects and Interface volumes
themselves in Settings, so aim for these levels and leave the rest to the sliders.
Big sounds (Wolf howl, the drake's breath and dive, Grizzlehide's charge, the bosses'
cries, level-up) lower the music a little while they play; the end-of-act and
party-wipe stings hold it down for their whole length (`SfxDef.duck_seconds`).

## Music now

Files from the Dec 13 playtest pack are levelled to −20 LUFS; earlier masters keep
their file and are brought to the same level by `volume_db`. Loops in the pack had
their last second crossfaded into their start, so the loop point has no click. What
plays where: `tests/unit/test_zone_music.gd`.

| File | Plays for | Notes |
|------|-----------|-------|
| `music_town_millbrook.ogg` ("Millbrook / Greenfields") | Millbrook (town) and Greenfields (explore) | −18 LUFS master, `volume_db` −1.8. Fades in and out, so every loop dips. |
| `music_town_crossing.ogg` ("The Crossing") | the Crossing (town); once on the first arrival in Millbrook | −18 LUFS, `volume_db` −2. |
| `music_town_deepcut.ogg` ("Medieval: The Old Tower Inn", randommind, CC0) | Deepcut (town) | pack |
| `music_explore_generic.ogg` ("Medieval: Exploration", randommind, CC0) | explore in any map without its own or its region's track: the Road to Deepcut | pack |
| `music_combat_generic.ogg` ("Battle Theme A", cynicmusic, CC0) | every fight (and elites outside a boss's own map) | pack |
| `music_dungeon_silentshaft.ogg` ("The Silent Shaft") | the Silent Shaft (dungeon) | −18 LUFS, `volume_db` −2. Ends in a fade. |
| `music_boss_golem.ogg` ("Colossal Boss Battle Theme", Matthew Pablo, CC-BY 3.0) | the Earth Golem's fight (any elite fighting in the Silent Shaft) | pack |
| `music_dungeon_drowneddig.ogg` ("Underwater Theme", cleytonkauffman, CC0) | the Drowned Dig (dungeon) | pack |
| `music_boss_riverwyrm.ogg` ("Jungle Battle Loop", omfgdude, CC0) | the Riverwyrm's fight | pack |
| `music_explore_windsteppe.ogg` ("Windsteppe") | explore in Vael (the Windsteppe) | −23.7 LUFS, `volume_db` +3.7. Loops with a small dip. |
| `music_explore_tidereach.ogg` ("Water Idle") | town, explore and dungeon in every Tidereach map but the Drowned Dig | −24 LUFS, `volume_db` +4. **Still doesn't loop cleanly:** 2.35 s of near-silence at the start, ends at full level. |
| `music_idle_draft.ogg` | the title screen | −19.4 LUFS, `volume_db` −0.6. |

The pack's victory and defeat stings are sound effects, not music (there is no sting
context): `world/world_act_complete.wav` (the first 20 s of "Can't Stop Winning",
inspectorj, CC-BY 3.0, faded out) and `world/world_party_wipe.wav` (the first 12 s of
"Medieval: Defeat Theme", randommind, CC0). Both are stereo.

## Sound effects now

146 files from the Dec 13 playtest pack (`veyra-playtest-audio.zip`, installed by
`tools/once/install_playtest_audio.py`; its manifest and credits in `CREDITS.md`) plus
the earlier ones below. Pack sound effects are mono 16-bit 44.1 kHz, start on their
first sound (leading silence trimmed) and stop by 3 s (cries 6 s, `world_mastered` 5 s)
with a short fade.

Ambience loops: `ambience_town` (Millbrook), `ambience_greenfields`, `ambience_deepcut`
("Cave Drips"; peaky, it sits at about −32 LUFS), `ambience_windsteppe`,
`ambience_river_lowlands` (the pack's "lowlands") and `ambience_silent_shaft` (the
pack's "enemy_testing", a dungeon loop: the testing grounds are retired).

Not installed (no catalog key): `footstep_rocky_dirt` (no map uses that ground any
more), `water_ice_spikes_hit` and `water_pulse_hit` (those abilities have no hit
sound in the current Water kit).

Earlier files:

| File | Notes |
|------|-------|
| `ui/ui_click.wav`, `ui/ui_quest_accept.wav`, `ui/ui_quest_complete.wav` | interface |
| `world/world_level_up.wav` | ducks the music |
| `water/water_healing_touch_hit.wav`, `water/water_whip_hit.wav`, `air/air_palm_hit.wav` | `_hit`, not `_cast`, on purpose: these abilities have a timing bar, and `_cast` plays when the bar starts; the sound belongs to the moment the ability lands |
| `air/air_gust_cast.wav` | Gust has no bar, so `_cast` |
| `creatures/creature_wolf_bite.wav`, `creatures/creature_iron_wolf_bite.wav` | the same file for both. **Source: the Mixkit sound library (mixkit.co), free for games, no credit required.** |
| `creatures/creature_old_grizzlehide_cleave.wav` | Old Grizzlehide's swipe |
| `creatures/creature_stag_aggro.wav` | the stag's first bellow, cut from a 6 s take; plays once when it turns hostile (it only fights when attacked) |
| `ambience/ambience_water.ogg` | a mono, 31.5 s seamless loop built from the user's "Sound of the rivers" (random windows of the take, slightly re-pitched and re-levelled, crossfaded, the end flowing into the start). Plays beside water near you (below). |

### Water near you

`ambience_water` isn't a zone loop: up to 3 copies play at the water closest to you
(the nearest tile of each river, pond or lake within 10 tiles; water is every terrain
the tileset catalog puts in its "water" category), loudest at the water's edge and
gone about 10 tiles away. They fade in and out over about 1 s, start at different
points of the loop, and play on the Ambience bus beside the zone's own ambience.
Tuning: the `water_…` numbers in `content/audio/audio_config.tres`.

## Sound keys

Every key the game tries to play today. This list is generated from the game's
content (`godot --headless --path . -s res://tools/write_audio_spec.gd`), so new
abilities, enemies and ground types show up here automatically. "Lands on someone"
plays where an ability hits or heals; "is used" plays at the caster when it starts.

<!-- sound keys start: written by tools/write_audio_spec.gd -->

463 keys, 153 with a file, 310 missing. File = `audio/<folder>/<key>.wav` (`.ogg` for ambience).

### Interface (audio/sfx/ui, UI bus)

| Key | Plays when | File |
|-----|-----------|------|
| `ui_click` | any button is pressed | yes |
| `ui_close` | a window closes | yes |
| `ui_coins` | buying or selling at a vendor | yes |
| `ui_equip` | putting on or taking off gear | yes |
| `ui_error` | an action is refused (the red error text) | yes |
| `ui_learn` | placing an item in the learning slot | yes |
| `ui_loot` | loot goes into your bag | yes |
| `ui_open` | a window opens (inventory, quests, trees, settings...) | yes |
| `ui_quest_accept` | a quest is accepted | yes |
| `ui_quest_complete` | a quest is handed in | yes |

### World events (audio/sfx/world)

| Key | Plays when | File |
|-----|-----------|------|
| `world_act_complete` | an act of the story ends (the end-of-act screen opens) | yes |
| `world_dungeon_enter` | your party enters a dungeon (its own copy) | **missing** |
| `world_event` | a world event is announced (the bells of Millbrook) | yes |
| `world_health_potion_cast` | Health Potion is used | yes |
| `world_hero_death` | a hero dies | yes |
| `world_level_up` | a hero levels up | yes |
| `world_lift` | a mine lift rattles along its shaft (you ride it) | **missing** |
| `world_loot_common` | you pick up a Common item (a soft cloth rustle) | **missing** |
| `world_loot_epic` | you pick up an Epic item (a rich shimmer) | **missing** |
| `world_loot_legendary` | you pick up a Legendary item (a golden fanfare sting) | **missing** |
| `world_loot_rare` | you pick up a Rare item (a bright two-note chime) | **missing** |
| `world_loot_uncommon` | you pick up an Uncommon item (a light chime) | **missing** |
| `world_mana_potion_cast` | Mana Potion is used | yes |
| `world_mastered` | a hero masters an ability | yes |
| `world_miss` | an attack misses | yes |
| `world_party_wipe` | the whole party has fallen in a dungeon | yes |
| `world_release` | a hero releases to a graveyard | yes |
| `world_shrine_reset` | the Reset Shrine resets the testing grounds | yes |
| `world_way_out` | a way out of a cleared dungeon opens (a low chime, light swelling) | **missing** |
| `world_whiff` | an attack hits nothing | yes |
| `world_wipe_respawn` | the fallen party wakes at the dungeon's entrance | **missing** |
| `world_zone_enter` | you walk into another map | yes |

### Footsteps (audio/sfx/footsteps)

| Key | Plays when | File |
|-----|-----------|------|
| `footstep_boardwalk` | a hero steps on boardwalk | **missing** |
| `footstep_channel` | a hero steps on channel | **missing** |
| `footstep_clay` | a hero steps on clay | **missing** |
| `footstep_cobble` | a hero steps on cobble | yes |
| `footstep_cracked` | a hero steps on cracked | yes |
| `footstep_dark_earth` | a hero steps on dark earth | **missing** |
| `footstep_dark_grass` | a hero steps on dark grass | yes |
| `footstep_default` | a hero steps on ground without a known surface | yes |
| `footstep_dense_grass` | a hero steps on dense grass | yes |
| `footstep_dirt` | a hero steps on dirt | yes |
| `footstep_ford` | a hero steps on ford | yes |
| `footstep_grass` | a hero steps on grass | yes |
| `footstep_grey_rock` | a hero steps on grey rock | **missing** |
| `footstep_lunhaven_stone` | a hero steps on lunhaven stone | **missing** |
| `footstep_marsh` | a hero steps on marsh | **missing** |
| `footstep_meadow` | a hero steps on meadow | yes |
| `footstep_mine_floor` | a hero steps on mine floor | **missing** |
| `footstep_mine_stone` | a hero steps on mine stone | **missing** |
| `footstep_moss` | a hero steps on moss | **missing** |
| `footstep_mud` | a hero steps on mud | **missing** |
| `footstep_path` | a hero steps on path | yes |
| `footstep_red_earth` | a hero steps on red earth | **missing** |
| `footstep_red_rock` | a hero steps on red rock | **missing** |
| `footstep_red_stone` | a hero steps on red stone | **missing** |
| `footstep_rocky_ground` | a hero steps on rocky ground | yes |
| `footstep_slab` | a hero steps on slab | **missing** |
| `footstep_steppe` | a hero steps on steppe | **missing** |
| `footstep_steppe_dry` | a hero steps on steppe dry | **missing** |
| `footstep_swamp_grass` | a hero steps on swamp grass | **missing** |
| `footstep_swamp_moss` | a hero steps on swamp moss | **missing** |
| `footstep_tall_grass` | a hero steps on tall grass | **missing** |
| `footstep_tilled` | a hero steps on tilled | **missing** |
| `footstep_torn_earth` | a hero steps on torn earth | **missing** |

### Weapons: Sword, Bow and Hammer arts (audio/sfx/weapons)

| Key | Plays when | File |
|-----|-----------|------|
| `weapon_aimed_shot_cast` | Aimed Shot is used | yes |
| `weapon_aimed_shot_hit` | Aimed Shot lands on someone | yes |
| `weapon_ground_slam_cast` | Ground Slam is used | yes |
| `weapon_ground_slam_hit` | Ground Slam lands on someone | yes |
| `weapon_lunge_cast` | Lunge is used | yes |
| `weapon_lunge_hit` | Lunge lands on someone | yes |
| `weapon_quick_shot_cast` | Quick Shot is used | yes |
| `weapon_quick_shot_hit` | Quick Shot lands on someone | yes |
| `weapon_slash_cast` | Slash is used | yes |
| `weapon_slash_hit` | Slash lands on someone | yes |
| `weapon_smash_cast` | Smash is used | yes |
| `weapon_smash_hit` | Smash lands on someone | yes |

### Fire (audio/sfx/fire)

| Key | Plays when | File |
|-----|-----------|------|
| `fire_blazing_combo_cast` | Blazing Combo is used | yes |
| `fire_blazing_combo_hit` | Blazing Combo lands on someone | yes |
| `fire_breath_of_fire_cast` | Breath of Fire is used | **missing** |
| `fire_breath_of_fire_hit` | Breath of Fire lands on someone | **missing** |
| `fire_burning_ground_burn_hit` | Burning Ground: its ground zone hurts someone standing in it | yes |
| `fire_burning_ground_cast` | Burning Ground is used | yes |
| `fire_combustion_blast_cast` | Combustion Blast is used | **missing** |
| `fire_combustion_blast_hit` | Combustion Blast lands on someone | **missing** |
| `fire_dart_cast` | Fire Dart is used | yes |
| `fire_dart_hit` | Fire Dart lands on someone | yes |
| `fire_fireball_cast` | Fireball is used | yes |
| `fire_fireball_hit` | Fireball lands on someone | yes |
| `fire_flame_dash_burn_hit` | Flame Dash: its ground zone hurts someone standing in it | yes |
| `fire_flame_dash_cast` | Flame Dash is used | yes |
| `fire_flame_wheel_cast` | Flame Wheel is used | **missing** |
| `fire_flame_wheel_hit` | Flame Wheel lands on someone | **missing** |
| `fire_inferno_burn_hit` | Inferno: its ground zone hurts someone standing in it | **missing** |
| `fire_inferno_cast` | Inferno is used | **missing** |
| `fire_jet_propulsion_cast` | Jet Propulsion is used | **missing** |
| `fire_jet_propulsion_hit` | Jet Propulsion lands on someone | **missing** |
| `fire_jet_propulsion_landing_cast` | Jet Propulsion landing is used | **missing** |
| `fire_jet_propulsion_landing_hit` | Jet Propulsion landing lands on someone | **missing** |
| `fire_kick_cast` | Fire Kick is used | yes |
| `fire_kick_hit` | Fire Kick lands on someone | yes |
| `fire_lightning_bolt_cast` | Lightning Bolt is used | **missing** |
| `fire_lightning_bolt_hit` | Lightning Bolt lands on someone | **missing** |
| `fire_overheat_burst_cast` | Overheat burst is used | **missing** |
| `fire_overheat_burst_hit` | Overheat burst lands on someone | **missing** |
| `fire_overheat_cast` | Overheat is used | **missing** |
| `fire_phoenix_kick_cast` | Phoenix Kick is used | **missing** |
| `fire_phoenix_kick_fire_cast` | Phoenix Kick fire is used | **missing** |
| `fire_phoenix_kick_fire_hit` | Phoenix Kick fire lands on someone | **missing** |
| `fire_phoenix_kick_landing_cast` | Phoenix Kick landing is used | **missing** |
| `fire_phoenix_kick_landing_hit` | Phoenix Kick landing lands on someone | **missing** |
| `fire_punch_cast` | Fire Punch is used | yes |
| `fire_punch_hit` | Fire Punch lands on someone | yes |
| `fire_scorch_cast` | Scorch is used | **missing** |
| `fire_solar_zenith_cast` | Solar Zenith is used | **missing** |
| `fire_stream_cast` | Fire Stream is used | **missing** |
| `fire_stream_hit` | Fire Stream lands on someone | **missing** |
| `fire_sun_warrior_s_breath_cast` | Sun Warrior's Breath is used | yes |
| `fire_whip_cast` | Fire Whip is used | yes |
| `fire_whip_hit` | Fire Whip lands on someone | yes |

### Water (audio/sfx/water)

| Key | Plays when | File |
|-----|-----------|------|
| `water_blessing_cast` | Water Blessing is used | **missing** |
| `water_blood_stance_cast` | Blood Stance is used | **missing** |
| `water_bloodbending_cast` | Bloodbending is used | **missing** |
| `water_dash_cast` | Water Dash is used | **missing** |
| `water_flow_state_cast` | Flow State is used | yes |
| `water_freeze_cast` | Freeze is used | **missing** |
| `water_frost_breath_cast` | Frost Breath is used | **missing** |
| `water_frost_breath_hit` | Frost Breath lands on someone | **missing** |
| `water_frost_ring_cast` | Frost Ring is used | **missing** |
| `water_frost_shard_cast` | Frost Shard is used | yes |
| `water_frost_shard_hit` | Frost Shard lands on someone | yes |
| `water_healing_rain_cast` | Healing Rain is used | **missing** |
| `water_healing_touch_cast` | Healing Touch is used | yes |
| `water_healing_touch_hit` | Healing Touch lands on someone | yes |
| `water_ice_prison_cast` | Ice Prison is used | **missing** |
| `water_ice_punch_cast` | Ice Punch is used | **missing** |
| `water_ice_skating_cast` | Ice Skating is used | **missing** |
| `water_ice_slide_cast` | Ice Slide is used | **missing** |
| `water_ice_spikes_cast` | Ice Spikes is used | yes |
| `water_jet_cast` | Water Jet is used | **missing** |
| `water_jet_hit` | Water Jet lands on someone | **missing** |
| `water_leeching_tide_cast` | Leeching Tide is used | yes |
| `water_leeching_tide_hit` | Leeching Tide lands on someone | yes |
| `water_life_extraction_cast` | Life Extraction is used | **missing** |
| `water_moon_stance_cast` | Moon Stance is used | **missing** |
| `water_octopus_arms_cast` | Octopus Arms is used | **missing** |
| `water_pulse_cast` | Water Pulse is used | yes |
| `water_shield_cast` | Water Shield is used | **missing** |
| `water_shield_hit` | Water Shield lands on someone | **missing** |
| `water_soothing_mist_cast` | Soothing Mist is used | yes |
| `water_tidal_blessing_cast` | Tidal Blessing is used | yes |
| `water_tidal_resurgence_cast` | Tidal Resurgence is used | **missing** |
| `water_whip_cast` | Water Whip is used | yes |
| `water_whip_hit` | Water Whip lands on someone | yes |

### Earth (audio/sfx/earth)

| Key | Plays when | File |
|-----|-----------|------|
| `earth_armor_cast` | Earth Armor is used | **missing** |
| `earth_boulder_crush_cast` | Boulder Crush is used | **missing** |
| `earth_boulder_crush_hit` | Boulder Crush lands on someone | **missing** |
| `earth_boulder_shield_cast` | Boulder Shield is used | **missing** |
| `earth_boulder_shield_hit` | Boulder Shield lands on someone | **missing** |
| `earth_earthquake_cast` | Earthquake is used | **missing** |
| `earth_earthquake_hit` | Earthquake lands on someone | **missing** |
| `earth_leap_cast` | Earth Leap is used | **missing** |
| `earth_leap_landing_cast` | Earth Leap landing is used | **missing** |
| `earth_leap_landing_hit` | Earth Leap landing lands on someone | **missing** |
| `earth_metalbending_cast` | Metalbending is used | **missing** |
| `earth_protection_wall_cast` | Protection Wall is used | yes |
| `earth_protection_wall_hit` | Protection Wall lands on someone | yes |
| `earth_raise_pillar_cast` | Raise Pillar is used | yes |
| `earth_raise_pillar_hit` | Raise Pillar lands on someone | **missing** |
| `earth_rock_throw_cast` | Rock Throw is used | yes |
| `earth_rock_throw_hit` | Rock Throw lands on someone | yes |
| `earth_rumbling_taunt_cast` | Rumbling Taunt is used | **missing** |
| `earth_seismic_blast_cast` | Seismic Blast is used | **missing** |
| `earth_seismic_blast_hit` | Seismic Blast lands on someone | **missing** |
| `earth_seismic_shout_cast` | Seismic Shout is used | yes |
| `earth_shield_cast` | Earth Shield is used | **missing** |
| `earth_shield_hit` | Earth Shield lands on someone | **missing** |
| `earth_sinkhole_cast` | Sinkhole is used | **missing** |
| `earth_sinkhole_hit` | Sinkhole lands on someone | **missing** |
| `earth_stone_fist_cast` | Stone Fist is used | **missing** |
| `earth_stone_fist_hit` | Stone Fist lands on someone | **missing** |
| `earth_stone_punch_cast` | Stone Punch is used | **missing** |
| `earth_stone_punch_hit` | Stone Punch lands on someone | **missing** |
| `earth_stone_skin_cast` | Stone Skin is used | **missing** |
| `earth_stone_skin_hit` | Stone Skin lands on someone | **missing** |

### Air (audio/sfx/air)

| Key | Plays when | File |
|-----|-----------|------|
| `air_airflow_cast` | Airflow is used | **missing** |
| `air_airflow_hit` | Airflow lands on someone | **missing** |
| `air_blade_cast` | Air Blade is used | **missing** |
| `air_blade_hit` | Air Blade lands on someone | **missing** |
| `air_blast_cast` | Air Blast is used | yes |
| `air_blast_hit` | Air Blast lands on someone | yes |
| `air_cyclone_spin_cast` | Cyclone Spin is used | **missing** |
| `air_cyclone_spin_hit` | Cyclone Spin lands on someone | **missing** |
| `air_gust_cast` | Gust is used | yes |
| `air_gust_hit` | Gust lands on someone | yes |
| `air_hurricane_cast` | Hurricane is used | **missing** |
| `air_hurricane_hit` | Hurricane lands on someone | **missing** |
| `air_palm_cast` | Air Palm is used | yes |
| `air_palm_hit` | Air Palm lands on someone | yes |
| `air_pressure_lock_cast` | Pressure Lock is used | **missing** |
| `air_pressure_lock_hit` | Pressure Lock lands on someone | **missing** |
| `air_scooter_cast` | Air Scooter is used | **missing** |
| `air_scooter_hit` | Air Scooter lands on someone | **missing** |
| `air_sky_dancer_cast` | Sky Dancer is used | **missing** |
| `air_sphere_cast` | Air Sphere is used | **missing** |
| `air_step_cast` | Air Step is used | yes |
| `air_stolen_breath_cast` | Stolen Breath is used | **missing** |
| `air_stolen_breath_hit` | Stolen Breath lands on someone | **missing** |
| `air_storm_front_cast` | Storm Front is used | **missing** |
| `air_storm_front_hit` | Storm Front lands on someone | **missing** |
| `air_suffocate_cast` | Suffocate is used | **missing** |
| `air_suffocate_hit` | Suffocate lands on someone | **missing** |
| `air_suffocation_cast` | Suffocation is used | **missing** |
| `air_tornado_cast` | Tornado is used | **missing** |
| `air_tornado_hit` | Tornado lands on someone | **missing** |
| `air_updraft_cast` | Updraft is used | **missing** |
| `air_updraft_slam_cast` | Updraft slam is used | **missing** |
| `air_updraft_slam_hit` | Updraft slam lands on someone | **missing** |
| `air_vortex_cast` | Vortex is used | **missing** |
| `air_vortex_hit` | Vortex lands on someone | **missing** |
| `air_weightless_cast` | Weightless is used | **missing** |
| `air_wind_fists_cast` | Wind Fists is used | **missing** |
| `air_wind_fists_hit` | Wind Fists lands on someone | **missing** |
| `air_wind_snare_cast` | Wind Snare is used | **missing** |
| `air_wind_snare_hit` | Wind Snare lands on someone | **missing** |
| `air_wind_walk_cast` | Wind Walk is used | **missing** |
| `air_wind_walk_hit` | Wind Walk lands on someone | **missing** |

### Creatures (audio/sfx/creatures)

| Key | Plays when | File |
|-----|-----------|------|
| `creature_bandit_brute_aggro` | Bandit Brute starts a fight (spots a hero, or is attacked first) | yes |
| `creature_bandit_brute_crushing_blow` | Crushing Blow is used | yes |
| `creature_bandit_brute_crushing_blow_hit` | Crushing Blow lands on someone | yes |
| `creature_bandit_brute_death` | Bandit Brute dies | yes |
| `creature_bandit_brute_hurt` | Bandit Brute takes damage | yes |
| `creature_bandit_brute_step` | Bandit Brute moves one tile (paws, wings...) | yes |
| `creature_boar_aggro` | Boar starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_boar_death` | Boar dies | **missing** |
| `creature_boar_gore` | Gore is used | **missing** |
| `creature_boar_gore_hit` | Gore lands on someone | **missing** |
| `creature_boar_hurt` | Boar takes damage | **missing** |
| `creature_boar_step` | Boar moves one tile (paws, wings...) | **missing** |
| `creature_boar_tusk_charge` | Tusk Charge is used | **missing** |
| `creature_boar_tusk_charge_hit` | Tusk Charge lands on someone | **missing** |
| `creature_burrowing_wyrm_aggro` | Burrowing Wyrm starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_burrowing_wyrm_bite` | Bite is used | **missing** |
| `creature_burrowing_wyrm_bite_hit` | Bite lands on someone | **missing** |
| `creature_burrowing_wyrm_death` | Burrowing Wyrm dies | **missing** |
| `creature_burrowing_wyrm_gravel_spit` | Gravel Spit is used | **missing** |
| `creature_burrowing_wyrm_gravel_spit_hit` | Gravel Spit lands on someone | **missing** |
| `creature_burrowing_wyrm_hurt` | Burrowing Wyrm takes damage | **missing** |
| `creature_burrowing_wyrm_step` | Burrowing Wyrm moves one tile (paws, wings...) | **missing** |
| `creature_crown_harpy_aggro` | Crown Harpy starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_crown_harpy_crown_dive` | Crown Dive is used | **missing** |
| `creature_crown_harpy_crown_dive_hit` | Crown Dive lands on someone | **missing** |
| `creature_crown_harpy_death` | Crown Harpy dies | **missing** |
| `creature_crown_harpy_hurt` | Crown Harpy takes damage | **missing** |
| `creature_crown_harpy_step` | Crown Harpy moves one tile (paws, wings...) | **missing** |
| `creature_crown_harpy_talons` | Talons is used | **missing** |
| `creature_crown_harpy_talons_hit` | Talons lands on someone | **missing** |
| `creature_earth_golem_adds` | Earth Golem splits the floor: Hollowed Wyrmling climb out of the cracks | **missing** |
| `creature_earth_golem_aggro` | Earth Golem starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_earth_golem_death` | Earth Golem dies | **missing** |
| `creature_earth_golem_enrage` | Earth Golem enrages (Hollow Fury, phase 3) | **missing** |
| `creature_earth_golem_hurl` | Hurl is used | **missing** |
| `creature_earth_golem_hurl_hit` | Hurl lands on someone | **missing** |
| `creature_earth_golem_hurt` | Earth Golem takes damage | **missing** |
| `creature_earth_golem_patience` | Earth Golem turns to still stone (Patience) | **missing** |
| `creature_earth_golem_phase` | Earth Golem enters a new phase of the fight (phases 2 and 3) | **missing** |
| `creature_earth_golem_reset` | Earth Golem goes back to the start of its phase (after a party wipe) | **missing** |
| `creature_earth_golem_step` | Earth Golem moves one tile (paws, wings...) | **missing** |
| `creature_earth_golem_stone_fist` | Stone Fist is used | **missing** |
| `creature_earth_golem_stone_fist_hit` | Stone Fist lands on someone | **missing** |
| `creature_earth_golem_wake` | Earth Golem rises from its rubble (the fight begins) | **missing** |
| `creature_earth_golem_wall` | Earth Golem raises a wall of earth against a hero far off | **missing** |
| `creature_fen_skirmisher_aggro` | Fen Skirmisher starts a fight (spots a hero, or is attacked first) | yes |
| `creature_fen_skirmisher_death` | Fen Skirmisher dies | yes |
| `creature_fen_skirmisher_hurt` | Fen Skirmisher takes damage | yes |
| `creature_fen_skirmisher_quick_slash` | Quick Slash is used | yes |
| `creature_fen_skirmisher_quick_slash_hit` | Quick Slash lands on someone | yes |
| `creature_fen_skirmisher_step` | Fen Skirmisher moves one tile (paws, wings...) | yes |
| `creature_giant_hornet_aggro` | Giant Hornet starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_giant_hornet_death` | Giant Hornet dies | **missing** |
| `creature_giant_hornet_hurt` | Giant Hornet takes damage | **missing** |
| `creature_giant_hornet_step` | Giant Hornet moves one tile (paws, wings...) | **missing** |
| `creature_giant_hornet_sting` | Sting is used | **missing** |
| `creature_giant_hornet_sting_hit` | Sting lands on someone | **missing** |
| `creature_glowfen_spitter_aggro` | Glowfen Spitter starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_glowfen_spitter_crystal_spit` | Crystal Spit is used | **missing** |
| `creature_glowfen_spitter_crystal_spit_hit` | Crystal Spit lands on someone | **missing** |
| `creature_glowfen_spitter_death` | Glowfen Spitter dies | **missing** |
| `creature_glowfen_spitter_hurt` | Glowfen Spitter takes damage | **missing** |
| `creature_glowfen_spitter_step` | Glowfen Spitter moves one tile (paws, wings...) | **missing** |
| `creature_goblin_shaman_aggro` | Goblin Shaman starts a fight (spots a hero, or is attacked first) | yes |
| `creature_goblin_shaman_death` | Goblin Shaman dies | yes |
| `creature_goblin_shaman_hurt` | Goblin Shaman takes damage | yes |
| `creature_goblin_shaman_shadow_bolt` | Shadow Bolt is used | yes |
| `creature_goblin_shaman_shadow_bolt_hit` | Shadow Bolt lands on someone | yes |
| `creature_goblin_shaman_step` | Goblin Shaman moves one tile (paws, wings...) | yes |
| `creature_hollow_broodmother_aggro` | Hollow Brood-Mother starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_hollow_broodmother_bite` | Bite is used | **missing** |
| `creature_hollow_broodmother_bite_hit` | Bite lands on someone | **missing** |
| `creature_hollow_broodmother_death` | Hollow Brood-Mother dies | **missing** |
| `creature_hollow_broodmother_gravel_spit` | Gravel Spit is used | **missing** |
| `creature_hollow_broodmother_gravel_spit_hit` | Gravel Spit lands on someone | **missing** |
| `creature_hollow_broodmother_hurt` | Hollow Brood-Mother takes damage | **missing** |
| `creature_hollow_broodmother_step` | Hollow Brood-Mother moves one tile (paws, wings...) | **missing** |
| `creature_hollowed_wyrm_aggro` | Hollowed Wyrm starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_hollowed_wyrm_bite` | Bite is used | **missing** |
| `creature_hollowed_wyrm_bite_hit` | Bite lands on someone | **missing** |
| `creature_hollowed_wyrm_death` | Hollowed Wyrm dies | **missing** |
| `creature_hollowed_wyrm_gravel_spit` | Gravel Spit is used | **missing** |
| `creature_hollowed_wyrm_gravel_spit_hit` | Gravel Spit lands on someone | **missing** |
| `creature_hollowed_wyrm_hurt` | Hollowed Wyrm takes damage | **missing** |
| `creature_hollowed_wyrm_step` | Hollowed Wyrm moves one tile (paws, wings...) | **missing** |
| `creature_hollowed_wyrmling_aggro` | Hollowed Wyrmling starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_hollowed_wyrmling_bite` | Bite is used | **missing** |
| `creature_hollowed_wyrmling_bite_hit` | Bite lands on someone | **missing** |
| `creature_hollowed_wyrmling_death` | Hollowed Wyrmling dies | **missing** |
| `creature_hollowed_wyrmling_hurt` | Hollowed Wyrmling takes damage | **missing** |
| `creature_hollowed_wyrmling_step` | Hollowed Wyrmling moves one tile (paws, wings...) | **missing** |
| `creature_hornet_nest_aggro` | Giant Hornet Nest starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_hornet_nest_death` | Giant Hornet Nest dies | **missing** |
| `creature_hornet_nest_hurt` | Giant Hornet Nest takes damage | **missing** |
| `creature_hornet_nest_step` | Giant Hornet Nest moves one tile (paws, wings...) | **missing** |
| `creature_hornet_nest_swarm` | Swarm is used | **missing** |
| `creature_hornet_nest_swarm_hit` | Swarm lands on someone | **missing** |
| `creature_iron_wolf_aggro` | Iron Wolf starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_iron_wolf_bite` | Bite is used | yes |
| `creature_iron_wolf_bite_hit` | Bite lands on someone | **missing** |
| `creature_iron_wolf_death` | Iron Wolf dies | **missing** |
| `creature_iron_wolf_howl` | Howl is used | **missing** |
| `creature_iron_wolf_hurt` | Iron Wolf takes damage | **missing** |
| `creature_iron_wolf_step` | Iron Wolf moves one tile (paws, wings...) | **missing** |
| `creature_jaguar_moonseer_aggro` | Jaguar Order Moonseer starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_jaguar_moonseer_death` | Jaguar Order Moonseer dies | **missing** |
| `creature_jaguar_moonseer_healing_rain` | Healing Rain is used | **missing** |
| `creature_jaguar_moonseer_healing_rain_hit` | Healing Rain lands on someone | **missing** |
| `creature_jaguar_moonseer_hurt` | Jaguar Order Moonseer takes damage | **missing** |
| `creature_jaguar_moonseer_moon_bolt` | Moon Bolt is used | **missing** |
| `creature_jaguar_moonseer_moon_bolt_hit` | Moon Bolt lands on someone | **missing** |
| `creature_jaguar_moonseer_step` | Jaguar Order Moonseer moves one tile (paws, wings...) | **missing** |
| `creature_jaguar_warrior_aggro` | Jaguar Order Warrior starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_jaguar_warrior_death` | Jaguar Order Warrior dies | **missing** |
| `creature_jaguar_warrior_hurt` | Jaguar Order Warrior takes damage | **missing** |
| `creature_jaguar_warrior_moon_blade` | Moon Blade is used | **missing** |
| `creature_jaguar_warrior_moon_blade_hit` | Moon Blade lands on someone | **missing** |
| `creature_jaguar_warrior_moon_pounce` | Moon Pounce is used | **missing** |
| `creature_jaguar_warrior_moon_pounce_hit` | Moon Pounce lands on someone | **missing** |
| `creature_jaguar_warrior_step` | Jaguar Order Warrior moves one tile (paws, wings...) | **missing** |
| `creature_mire_slime_aggro` | Mire Slime starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_mire_slime_bog_hit` | Bog Puddle: its ground zone hurts someone standing in it | **missing** |
| `creature_mire_slime_bog_puddle` | Bog Puddle is used | **missing** |
| `creature_mire_slime_death` | Mire Slime dies | **missing** |
| `creature_mire_slime_hurt` | Mire Slime takes damage | **missing** |
| `creature_mire_slime_lunge_slam` | Lunge Slam is used | **missing** |
| `creature_mire_slime_lunge_slam_hit` | Lunge Slam lands on someone | **missing** |
| `creature_mire_slime_mire_lash` | Mire Lash is used | **missing** |
| `creature_mire_slime_mire_lash_hit` | Mire Lash lands on someone | **missing** |
| `creature_mire_slime_step` | Mire Slime moves one tile (paws, wings...) | **missing** |
| `creature_mire_slimelet_aggro` | Mire Slimelet starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_mire_slimelet_death` | Mire Slimelet dies | **missing** |
| `creature_mire_slimelet_hurt` | Mire Slimelet takes damage | **missing** |
| `creature_mire_slimelet_lunge_slam` | Lunge Slam is used | **missing** |
| `creature_mire_slimelet_lunge_slam_hit` | Lunge Slam lands on someone | **missing** |
| `creature_mire_slimelet_step` | Mire Slimelet moves one tile (paws, wings...) | **missing** |
| `creature_moon_jaguar_aggro` | Moon Jaguar starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_moon_jaguar_death` | Moon Jaguar dies | **missing** |
| `creature_moon_jaguar_hurt` | Moon Jaguar takes damage | **missing** |
| `creature_moon_jaguar_moon_pounce` | Moon Pounce is used | **missing** |
| `creature_moon_jaguar_moon_pounce_hit` | Moon Pounce lands on someone | **missing** |
| `creature_moon_jaguar_moon_rake` | Moon Rake is used | **missing** |
| `creature_moon_jaguar_moon_rake_hit` | Moon Rake lands on someone | **missing** |
| `creature_moon_jaguar_step` | Moon Jaguar moves one tile (paws, wings...) | **missing** |
| `creature_old_grizzlehide_aggro` | Old Grizzlehide starts a fight (spots a hero, or is attacked first) | yes |
| `creature_old_grizzlehide_charge` | Charge is used | yes |
| `creature_old_grizzlehide_charge_hit` | Charge lands on someone | yes |
| `creature_old_grizzlehide_cleave` | Cleave is used | yes |
| `creature_old_grizzlehide_cleave_hit` | Cleave lands on someone | yes |
| `creature_old_grizzlehide_death` | Old Grizzlehide dies | yes |
| `creature_old_grizzlehide_hurt` | Old Grizzlehide takes damage | yes |
| `creature_old_grizzlehide_step` | Old Grizzlehide moves one tile (paws, wings...) | yes |
| `creature_riverwyrm_aggro` | The Riverwyrm starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_riverwyrm_death` | The Riverwyrm dies | **missing** |
| `creature_riverwyrm_enrage` | The Riverwyrm enrages (Mother's Fury) | **missing** |
| `creature_riverwyrm_hurt` | The Riverwyrm takes damage | **missing** |
| `creature_riverwyrm_river_bite` | River Bite is used | **missing** |
| `creature_riverwyrm_river_bite_hit` | River Bite lands on someone | **missing** |
| `creature_riverwyrm_step` | The Riverwyrm moves one tile (paws, wings...) | **missing** |
| `creature_riverwyrm_tidal_surge` | Tidal Surge is used | **missing** |
| `creature_riverwyrm_tidal_surge_hit` | Tidal Surge lands on someone | **missing** |
| `creature_salamander_hound_aggro` | Salamander Hound starts a fight (spots a hero, or is attacked first) | yes |
| `creature_salamander_hound_bite` | Bite is used | yes |
| `creature_salamander_hound_bite_hit` | Bite lands on someone | yes |
| `creature_salamander_hound_cinder_pounce` | Cinder Pounce is used | yes |
| `creature_salamander_hound_cinder_pounce_hit` | Cinder Pounce lands on someone | yes |
| `creature_salamander_hound_death` | Salamander Hound dies | yes |
| `creature_salamander_hound_embers_hit` | Ember Trail: its ground zone hurts someone standing in it | yes |
| `creature_salamander_hound_hurt` | Salamander Hound takes damage | yes |
| `creature_salamander_hound_step` | Salamander Hound moves one tile (paws, wings...) | yes |
| `creature_stag_aggro` | Stag starts a fight (spots a hero, or is attacked first) | yes |
| `creature_stag_antler_thrust` | Antler Thrust is used | **missing** |
| `creature_stag_antler_thrust_hit` | Antler Thrust lands on someone | **missing** |
| `creature_stag_death` | Stag dies | **missing** |
| `creature_stag_hurt` | Stag takes damage | **missing** |
| `creature_stag_step` | Stag moves one tile (paws, wings...) | **missing** |
| `creature_sunburnt_tidecaller_aggro` | Sunburnt Tidecaller starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_sunburnt_tidecaller_burning_tide` | Burning Tide is used | **missing** |
| `creature_sunburnt_tidecaller_burning_tide_hit` | Burning Tide lands on someone | **missing** |
| `creature_sunburnt_tidecaller_death` | Sunburnt Tidecaller dies | **missing** |
| `creature_sunburnt_tidecaller_hurt` | Sunburnt Tidecaller takes damage | **missing** |
| `creature_sunburnt_tidecaller_step` | Sunburnt Tidecaller moves one tile (paws, wings...) | **missing** |
| `creature_sunburnt_tidecaller_tide_crash` | Tide Crash is used | **missing** |
| `creature_sunburnt_tidecaller_tide_crash_hit` | Tide Crash lands on someone | **missing** |
| `creature_sunscale_drake_aggro` | Sunscale Drake starts a fight (spots a hero, or is attacked first) | yes |
| `creature_sunscale_drake_death` | Sunscale Drake dies | yes |
| `creature_sunscale_drake_enrage` | Sunscale Drake enrages (Molten Fury) | yes |
| `creature_sunscale_drake_grounded` | Sunscale Drake is knocked out of the air | yes |
| `creature_sunscale_drake_hurt` | Sunscale Drake takes damage | yes |
| `creature_sunscale_drake_searing_dive` | Searing Dive is used | yes |
| `creature_sunscale_drake_searing_dive_hit` | Searing Dive hits someone in its path | yes |
| `creature_sunscale_drake_step` | Sunscale Drake moves one tile (paws, wings...) | yes |
| `creature_sunscale_drake_sunfire_breath` | Sunfire Breath is used | yes |
| `creature_sunscale_drake_sunfire_breath_hit` | Sunfire Breath lands on someone | yes |
| `creature_sunscale_drake_sunfire_hit` | Sunfire Breath: its ground zone hurts someone standing in it | yes |
| `creature_sunscale_drake_talon_rake` | Talon Rake is used | yes |
| `creature_sunscale_drake_talon_rake_hit` | Talon Rake lands on someone | yes |
| `creature_swamp_alligator_aggro` | Swamp Alligator starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_swamp_alligator_death` | Swamp Alligator dies | **missing** |
| `creature_swamp_alligator_hurt` | Swamp Alligator takes damage | **missing** |
| `creature_swamp_alligator_snap` | Snap is used | **missing** |
| `creature_swamp_alligator_snap_hit` | Snap lands on someone | **missing** |
| `creature_swamp_alligator_step` | Swamp Alligator moves one tile (paws, wings...) | **missing** |
| `creature_swamp_alligator_tail_sweep` | Tail Sweep is used | **missing** |
| `creature_swamp_alligator_tail_sweep_hit` | Tail Sweep lands on someone | **missing** |
| `creature_training_dummy_aggro` | Training Dummy starts a fight (spots a hero, or is attacked first) | **missing** |
| `creature_training_dummy_death` | Training Dummy dies | **missing** |
| `creature_training_dummy_hurt` | Training Dummy takes damage | **missing** |
| `creature_training_dummy_step` | Training Dummy moves one tile (paws, wings...) | **missing** |
| `creature_wolf_aggro` | Wolf starts a fight (spots a hero, or is attacked first) | yes |
| `creature_wolf_bite` | Bite is used | yes |
| `creature_wolf_bite_hit` | Bite lands on someone | yes |
| `creature_wolf_death` | Wolf dies | yes |
| `creature_wolf_howl` | Howl is used | yes |
| `creature_wolf_hurt` | Wolf takes damage | yes |
| `creature_wolf_step` | Wolf moves one tile (paws, wings...) | yes |

### Ambience loops (audio/ambience, OGG, Ambience bus)

| Key | Plays when | File |
|-----|-----------|------|
| `ambience_ark_landing` | background loop in Ark Landing (Ambience bus, OGG) | **missing** |
| `ambience_blackwater_run` | background loop in Black-water Run (Ambience bus, OGG) | **missing** |
| `ambience_canopy_walk` | background loop in Canopy Walk (Ambience bus, OGG) | **missing** |
| `ambience_cleared_lands` | background loop in The Cleared Lands (Ambience bus, OGG) | **missing** |
| `ambience_crossing` | background loop in The Crossing (Ambience bus, OGG) | **missing** |
| `ambience_deepcut` | background loop in Deepcut (Ambience bus, OGG) | yes |
| `ambience_deepcut_road` | background loop in Road to Deepcut (Ambience bus, OGG) | **missing** |
| `ambience_drowned_dig` | background loop in The Drowned Dig (Ambience bus, OGG) | **missing** |
| `ambience_glowfen_ponds` | background loop in Glowfen Ponds (Ambience bus, OGG) | **missing** |
| `ambience_greenfields` | background loop in Greenfields (Ambience bus, OGG) | yes |
| `ambience_lunhaven` | background loop in Lunhaven (Ambience bus, OGG) | **missing** |
| `ambience_moon_tide` | background loop in The Moon Tide (Ambience bus, OGG) | **missing** |
| `ambience_moonwater_lagoon` | background loop in Moonwater Lagoon (Ambience bus, OGG) | **missing** |
| `ambience_moonwave_estuary` | background loop in Moonwave Estuary (Ambience bus, OGG) | **missing** |
| `ambience_river_lowlands` | background loop in River Lowlands (Ambience bus, OGG) | yes |
| `ambience_silent_shaft` | background loop in The Silent Shaft (Ambience bus, OGG) | yes |
| `ambience_town` | background loop in Millbrook (Ambience bus, OGG) | yes |
| `ambience_water` | water nearby: loops beside rivers, ponds and lakes close to you, a few at once (Ambience bus, OGG, mono; see AudioConfig water_…) | yes |
| `ambience_weaverfall` | background loop in Weaverfall (Ambience bus, OGG) | **missing** |
| `ambience_windsteppe` | background loop in Windsteppe (Ambience bus, OGG) | yes |

<!-- sound keys end -->
