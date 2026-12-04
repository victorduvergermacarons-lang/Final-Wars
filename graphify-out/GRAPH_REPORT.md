# Graph Report - Final-Wars  (2026-12-04)

## Corpus Check
- Large corpus: 2778 files · ~273,945 words. Semantic extraction will be expensive (many Claude tokens). Consider running on a subfolder.

## Summary
- 1395 nodes · 2675 edges · 131 communities (82 shown, 49 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 176 edges (avg confidence: 0.83)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Fire Tree & Ability Sheet
- Hand Anchor Tools
- Air Abilities
- Ability Animations Checklist
- Sword Tree
- Bow Tree
- Map Editor
- Hammer Tree
- Element Set Rewards
- Act I Zone Builder
- Tier-1 Scrolls & Weapons
- Hero Sheet Tools
- Earth & Quake Kits
- Free Movement Mechanics
- Effect Sheet Tools
- Air Physics Checklist
- Earth Tree & Hybrids
- Greenfields Enemies & Loot
- Free Movement Checklist
- Elite & Dungeon Enemies
- Tilesets & Map Art
- Water Kit (Water stance)
- Fire Physics Sheet Tools
- Animation Sheet Tools
- Bloodbending & Ice Plan
- Water Support Abilities
- Aseprite Tools
- Game Overview (Act I, elements)
- Earth Terrain Abilities
- Effect & Animation Art
- Fire & Air Physics Overview
- Act I Quests Checklist
- Ice Kit (Ice stance)
- Hitbox Sheet Tools
- Art & Audio Inventory
- Streams, Jets & Octopus
- Code Effects & Fire Behaviors
- Hero Art Checklist
- Controller & Element Kits
- Engine Systems
- Silent Shaft & End of Act I
- Ability Data Pipeline
- Combat Rules & Balance
- Loot/Trade/Duel Assets
- Milestone 2 Checklist
- Act I Zones & Region Music
- Tileset & Wolves Checklists
- Water Passives (Moon/Blood)
- Stance Behavior Generator
- Air Physics Plan
- Water Physics & Redesign
- Ability Import Guide
- Water Whip Reference Bench
- Earth Armor & Fortress
- Ability Rebalance Script
- Silent Shaft Generator
- Ambience & World Sounds
- Audio Spec Rules
- Air Host Rules
- Sunscale Drake
- Act I Rewards & Icon Links
- Unassigned Abilities
- Potions & Side Quests
- Critter & Walk GIF Tools
- Music by Region & Zone
- Air/Fire GPU Fields
- Stone Skin & Boulder Shield
- Windsteppe Wildlife
- Item Database Writer
- Icon Puller
- Earth Tanking Script
- Stance Sheet Fixes
- Hitbox Shapes
- Map Editor Checklist
- Starting Kits (Fire, Water)
- Icon Column Script
- Timing Sheet Script
- Earth Stance Plan Script
- make_element_set.py
- make_sunscale_drake_sheets.py
- Creature sound keys (aggro, attacks, hur
- Personal loot, boss rolls, binding, trad
- Playtest checklist: audio
- earth_tanking_stances.py
- make_water_stance_plan.ps1
- Decisions Log
- Windows Desktop export preset (export_pr
- make_act1_quests.py
- water_redesign_sheet.ps1
- write_controls_sheet.ps1
- DODGE WARNING at load
- Air ability sound keys
- Interface sound keys (ui_)
- Water stance 1 and Water Whip reference 
- Hero animation: stone_shatter
- run_tests.sh
- run_fire_gpu_checks.sh
- run_party_check.sh
- Earth ability sound keys
- Fire ability sound keys
- Exporting the game (exporting.md)
- Quests and dialogue editing guide (quest
- Goblin Fetishes
- Word to Hilda
- Air physics contact sheets (docs/air)
- Boar sprites
- Fire physics screenshots (docs/fire-phys
- GUT addon images
- Menu book UI art (menu_book, inventory_p
- Placeholder icon
- Salamander Hound sprites
- Stag sprites
- Sunscale Drake sprites
- Test audio fixtures (beep takes)

## God Nodes (most connected - your core abstractions)
1. `Item_Database.xlsx` - 201 edges
2. `Water tree` - 46 edges
3. `Air tree` - 41 edges
4. `Earth tree` - 37 edges
5. `Fire tree` - 36 edges
6. `Ability_Tree.xlsx` - 27 edges
7. `Hilda the Trader (vendor)` - 26 edges
8. `Act I element set rewards` - 26 edges
9. `Quartermaster Ilse Harrow (vendor)` - 25 edges
10. `Tamsin Reed, Trader (vendor)` - 25 edges

## Surprising Connections (you probably didn't know these)
- `Pixel-perfect 2x art scale (PixelCamera.ART_SCALE)` --conceptually_related_to--> `Hero sprite sheets (assets/heroes/pl01)`  [INFERRED]
  docs/tilesets.md → graphify-out/art_inventory.md
- `Zone regions and respawn_zone` --semantically_similar_to--> `Zone regions (Heartland, Bedrun, Vael, Tidereach, Ashkara)`  [INFERRED] [semantically similar]
  docs/tilesets.md → AUDIO_SPEC.md
- `What's in the game (Milestone 2)` --references--> `Quest Goblin Fetishes`  [INFERRED]
  README.md → graphify-out/converted/Item_Database_d780ea7f.md
- `Placeholder tiles 115-136 (recoloured Act I terrain)` --references--> `iso_basic tileset images (tiles 0-146)`  [INFERRED]
  docs/tilesets.md → graphify-out/art_inventory.md
- `Tile animations (sparkle, river ripple)` --references--> `iso_basic tileset images (tiles 0-146)`  [INFERRED]
  docs/tilesets.md → graphify-out/art_inventory.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Element physics looks (fire, water, air share the GPU fire windows and the rope)** — claude_fire_physics, claude_water_physics, claude_air_physics, claude_mastery_curve_g [EXTRACTED 1.00]
- **Four bending elements with two stances and an ultimate each** — claude_fire_element, claude_water_element, claude_earth_element, claude_air_element, claude_two_stances_ultimates, claude_element_kits [EXTRACTED 1.00]
- **Ability data pipeline from the spreadsheet to the game** — claude_ability_tree_xlsx, claude_ability_tree_importer, claude_hitboxes, claude_timing_bars, claude_icons [EXTRACTED 1.00]
- **Stance ultimates (hold R1, template timing bar)** — graphify_out_converted_ability_tree_48f8d243_combustion_blast_f18, graphify_out_converted_ability_tree_48f8d243_lightning_bolt_f17, graphify_out_converted_ability_tree_48f8d243_tidal_resurgence_w23, graphify_out_converted_ability_tree_48f8d243_ice_prison_w13, graphify_out_converted_ability_tree_48f8d243_unbreakable_defense_e27, graphify_out_converted_ability_tree_48f8d243_seismic_blast_e20, graphify_out_converted_ability_tree_48f8d243_hurricane_a15, graphify_out_converted_ability_tree_48f8d243_suffocate_a12, graphify_out_converted_ability_tree_48f8d243_life_extraction_w29, graphify_out_converted_controls_bad76e42_ultimate_hold_timing_bar [EXTRACTED 1.00]
- **Water redesign Wet / Freeze combo system** — graphify_out_converted_water_stance_plan_c5b47e6b_wet_status, graphify_out_converted_water_stance_plan_c5b47e6b_freeze_shatter, graphify_out_converted_ability_tree_48f8d243_water_whip_w02, graphify_out_converted_ability_tree_48f8d243_water_pulse_w06, graphify_out_converted_ability_tree_48f8d243_water_dash_w27, graphify_out_converted_ability_tree_48f8d243_freeze_w31, graphify_out_converted_ability_tree_48f8d243_frost_breath_w32, graphify_out_converted_ability_tree_48f8d243_ice_slide_w25, graphify_out_converted_ability_tree_48f8d243_frost_ring_w26, graphify_out_converted_ability_tree_48f8d243_ice_prison_w13 [EXTRACTED 1.00]
- **Element flight toggles (L3 / Shift)** — graphify_out_converted_controls_bad76e42_flight_toggle, graphify_out_converted_ability_tree_48f8d243_jet_propulsion_f11, graphify_out_converted_ability_tree_48f8d243_air_scooter_a09, graphify_out_converted_ability_tree_48f8d243_ice_skating_w33 [INFERRED 0.85]
- **Creature sprite sets (sheets plus no_shadow hit-flash variants)** — graphify_out_art_inventory_boar_sprites, graphify_out_art_inventory_salamander_hound_sprites, graphify_out_art_inventory_stag_sprites, graphify_out_art_inventory_sunscale_drake_sprites, graphify_out_art_inventory_wolf_sprites [INFERRED 0.85]
- **Element and weapon ability sound key families (_cast / _hit)** — audio_spec_fire_sound_keys, audio_spec_water_sound_keys, audio_spec_earth_sound_keys, audio_spec_air_sound_keys, audio_spec_weapon_sound_keys [EXTRACTED 1.00]
- **Music selection: track data, region, zone, drained fallback** — audio_spec_music_track_data, audio_spec_region_music, audio_spec_zone_music, audio_spec_drained_tracks, audio_spec_zone_regions [EXTRACTED 1.00]
- **Free movement netcode: shared Mover, prediction, interpolation** — docs_free_movement_plan_mover, docs_free_movement_plan_motion, docs_free_movement_plan_prediction, docs_free_movement_plan_interpolation [EXTRACTED 1.00]
- **Map editor save pipeline (ZoneEdit, ZoneCheck, ZoneSaver)** — docs_map_editor_zoneedit, docs_map_editor_zonecheck, docs_map_editor_zonesaver, docs_map_editor_mapeditor [EXTRACTED 1.00]
- **Consumers of the analytic AirField** — docs_air_physics_plan_airfield, docs_air_physics_plan_air_w_pass, docs_air_physics_plan_waterrope, docs_air_physics_plan_airparticles [EXTRACTED 1.00]
- **The Foreman boss fight** — docs_playtest_checklist_act1_full_the_foreman, docs_playtest_checklist_act1_full_grey_heart, docs_playtest_checklist_act1_full_grey_ground, docs_playtest_checklist_act1_full_party_wipe [EXTRACTED 1.00]
- **Element physics (fire, air, water) interacting** — docs_playtest_checklist_fire_physics_fire_fluid, docs_playtest_checklist_air_physics_air_physics, docs_playtest_checklist_water_physics_water_resource, docs_playtest_checklist_stances_and_effects_water_rope [INFERRED 0.85]
- **Act I zone network around the Crossing** — docs_playtest_checklist_act1_zones_millbrook, docs_playtest_checklist_act1_zones_the_crossing, docs_playtest_checklist_act1_zones_road_to_deepcut, docs_playtest_checklist_act1_zones_deepcut, docs_playtest_checklist_act1_zones_windsteppe [EXTRACTED 1.00]

## Communities (131 total, 49 thin omitted)

### Community 0 - "Fire Tree & Ability Sheet"
Cohesion: 0.05
Nodes (54): Ability_Tree.xlsx, Blazing Combo (F09), Blue Fire (F20), Breath of Fire (F14), Burning Ground (F08), Combustion Blast (F18), Fire Dart (F03), Fire Kick (F02) (+46 more)

### Community 1 - "Hand Anchor Tools"
Cohesion: 0.07
Nodes (25): cells(), from_aseprite(), from_png(), guess(), guess_cell(), load(), magenta_in(), put() (+17 more)

### Community 2 - "Air Abilities"
Cohesion: 0.07
Nodes (45): Air Blast (A05), Air Palm (A01), Air Scooter (A09), Air Sphere (A11), Air Step (A03), Air tree, Airflow (A25), Cyclone Spin (A13) (+37 more)

### Community 3 - "Ability Animations Checklist"
Cohesion: 0.08
Nodes (40): Playtest checklist: ability animations and effects, Air Palm and Gust wind spirals, Fire Punch instant (no timing bar), Hero ability animations, Rock Throw two-press throw, Stone Skin stone look and shatter, Water Whip lash on snap, Action bar pages and keybinds (+32 more)

### Community 4 - "Sword Tree"
Cohesion: 0.07
Nodes (40): Blade Dance (S13), Bleeding Cut (S07), Counter Stance (S16), Disarm (S11), Double Slash (S05), Elemental Edge (S18), Execute (S12), Feint (S09) (+32 more)

### Community 5 - "Bow Tree"
Cohesion: 0.08
Nodes (39): Aimed Shot (B02), Arrowstorm (B20), Bow tree, Camouflage (B14), Deadeye (B19), Disengage (B03), Explosive Trap (B12), High Ground (B09) (+31 more)

### Community 6 - "Map Editor"
Cohesion: 0.07
Nodes (36): Map edge connections and offsets, Map editor guide (map-editor.md), EditorSession, Map size and coordinate shift, MapEditor screen and EditorOverlay, New map, ZoneDef.NO_TILE (missing tiles), Shape tool (non-rectangular maps) (+28 more)

### Community 7 - "Hammer Tree"
Cohesion: 0.08
Nodes (37): Armor Crush (H12), Brace (H03), Concussive Blow (H06), Crater (H10), Earthshatter (H16), Ground Slam (H02), Hammer Cyclone (H11), Hammer tree (+29 more)

### Community 8 - "Element Set Rewards"
Cohesion: 0.13
Nodes (33): Ashglass Pendant, Bedrock Charm, Breezecloth Hood, Breezecloth Shoes, Breezecloth Wraps, Cinder Ring, Emberstitch Boots, Emberstitch Cap (+25 more)

### Community 9 - "Act I Zone Builder"
Cohesion: 0.20
Nodes (13): crossing(), deepcut(), deepcut_road(), h32(), Map, millbrook(), noise(), v() (+5 more)

### Community 10 - "Tier-1 Scrolls & Weapons"
Cohesion: 0.19
Nodes (28): Breeze Scroll, Cinder Kick Scroll, Ember Fist Scroll, Featherstep Scroll, Frost Shard Scroll, Hunter's Shortbow, Iron Helm, Iron Mallet (+20 more)

### Community 11 - "Hero Sheet Tools"
Cohesion: 0.13
Nodes (14): best_overlay(), copy_from_drafts(), cut_mound(), feet_line(), feet_point(), frame_paths(), is_dirt(), is_outline() (+6 more)

### Community 12 - "Earth & Quake Kits"
Cohesion: 0.12
Nodes (20): Earth Leap (E26), Earthquake (E11), Rock Throw (E01), Seismic Stomp (E04), Stone Fist (E25), Unbreakable Defense (E27), Earth stance (Earth kit), Quake stance (Earth kit) (+12 more)

### Community 13 - "Free Movement Mechanics"
Cohesion: 0.10
Nodes (21): Air movement buffs (glide, scooter, sky_dance), Circle colliders and move-and-slide, Edge-to-edge ranges, Drops, gravity falls and fall damage, Interpolation buffer (~100 ms), Motion (continuous pos, vel, facing; replaces MoveState), MovementDef (content/rules/movement.tres), Mover (shared host/client movement code) (+13 more)

### Community 14 - "Effect Sheet Tools"
Cohesion: 0.16
Nodes (12): luma(), main(), fetch(), main(), newest_frames(), pieces(), read_tres(), rotsprite_sheet() (+4 more)

### Community 15 - "Air Physics Checklist"
Cohesion: 0.15
Nodes (21): Playtest checklist: air physics, 21 Air abilities, Air turning and starving fire (stagger), Air ripping and pinning water, Air physics, cast debug command, Hurricane and Eye of the Storm, Tornado dragged with the mouse (+13 more)

### Community 16 - "Earth Tree & Hybrids"
Cohesion: 0.19
Nodes (18): Bedrock (E24), Boulder Crush (E23), Earth tree, Lavabending (E17), Metal Cable (E22), Metal Shards (E21), Metalbending (E15), Sandstorm (E16) (+10 more)

### Community 17 - "Greenfields Enemies & Loot"
Cohesion: 0.18
Nodes (21): Acolyte's Leggings, Bulwark Scroll, Bandit Brute (enemy), Goblin Shaman (enemy), Iron Wolf (enemy), Old Grizzlehide (enemy), Wolf (enemy), Frostweave Robe (+13 more)

### Community 18 - "Free Movement Checklist"
Cohesion: 0.16
Nodes (19): Playtest checklist: free movement and mouse-aimed attacks, Co-op movement prediction, Enemy free navigation, Falls and fall damage, Free movement, Hitbox aiming shapes, Knockbacks sliding, Dodging telegraphs (+11 more)

### Community 19 - "Elite & Dungeon Enemies"
Cohesion: 0.15
Nodes (19): Blazing Fist Scroll, Fen Skirmisher (enemy), Grey Overseer (enemy), Human Husk (enemy), Salamander Hound (enemy), Sunscale Drake (enemy), The Foreman (enemy), Gale Scroll (+11 more)

### Community 20 - "Tilesets & Map Art"
Cohesion: 0.13
Nodes (18): Footstep sound keys per terrain, Trees for the Wilds (tileset has none), Act I maps (make_act1_zones.py, bake_zone_rows.gd), Pixel-perfect 2x art scale (PixelCamera.ART_SCALE), Placeholder tiles 115-136 (recoloured Act I terrain), Prop groups, Terrains (variants, fill, shore, walkable override), test_tileset.gd catalog checks (+10 more)

### Community 21 - "Water Kit (Water stance)"
Cohesion: 0.18
Nodes (14): Healing Rain (W17), Healing Touch (W01), Leeching Tide (W07), Life Extraction (W29), Water Dash (W27), Water Pulse (W06), Water Whip (W02), Water stance (Water kit) (+6 more)

### Community 22 - "Fire Physics Sheet Tools"
Cohesion: 0.15
Nodes (3): main(), set_cell(), main()

### Community 23 - "Animation Sheet Tools"
Cohesion: 0.13
Nodes (4): main(), set_cell(), main(), set_cell()

### Community 24 - "Bloodbending & Ice Plan"
Cohesion: 0.15
Nodes (7): Bloodbending (W19), Ice Skating (W33), Ice Wall (W24), Crimson Moon Codex, blood_bend (hero animation), ice_skate (hero animation), Water_Stance_Plan.xlsx

### Community 25 - "Water Support Abilities"
Cohesion: 0.18
Nodes (17): Flow State (W03), Revive (W14), Rising Tide (W16), Soothing Mist (W05), Spirit Water (W10), Steam Veil (W18), Tidal Blessing (W08), Water Blessing (W28) (+9 more)

### Community 26 - "Aseprite Tools"
Cohesion: 0.29
Nodes (11): cel_image(), parse(), read_string(), render(), cel_chunk(), chunk(), layer_chunk(), main() (+3 more)

### Community 27 - "Game Overview (Act I, elements)"
Cohesion: 0.15
Nodes (16): Ability effects (FxDef, approved art, code-drawn ribbons and fronts), Veyra Act I: The Floor Guild, Dialogue system (act1.json, DialogueBox), Dungeon rules (instanced per party, wipe, way out), Earth element, Element set rewards (Act I quest gear per element), Healing Touch (W01), Hero art PL-01-1 (eight facings, ability animations) (+8 more)

### Community 28 - "Earth Terrain Abilities"
Cohesion: 0.16
Nodes (14): Earth Ramp (E09), Earth Wall (E05), Raise Pillar (E03), Seismic Blast (E20), Sinkhole (E06), Trench (E12, merged), Raised and sunk terrain, Scroll of the Stone Path (+6 more)

### Community 29 - "Effect & Animation Art"
Cohesion: 0.13
Nodes (15): Water ability sound keys, FX-08-5 wind spiral frames (Air Palm / Gust), FX-09-1 water lash frames (Water Whip), FX-10 rock impact, flying rock and flame arc frames, Hero animation: air_palm and air_gust, Hero animations: bend_* kit moves (dash, push, press, slam, leap, spin, storm, taunt, control, channel, breath, flight, revive, blessing), Hero animation: earth_punch, Hero animation: earth_root and earth_hold (+7 more)

### Community 30 - "Fire & Air Physics Overview"
Cohesion: 0.19
Nodes (14): Air element, Air physics (AirField, verbs push/spin/lift/starve/cut), Air Scooter (A09), Air Step (A03), Fire element, Fire physics (GPU fluid, ground fire, FireSim), Fire Punch (F01), Fire Stream (F12) (+6 more)

### Community 31 - "Act I Quests Checklist"
Cohesion: 0.23
Nodes (14): Playtest checklist: Act I quests and dialogue (placeholder story), Dialogue box, Investigate (examine spots) objective, Placeholder Act I story, Quest failure and restart, Playthrough checklist: Act I Floor Guild quests 1-01 to 1-06, Boar (Tusk Charge), Co-op quest join prompt (+6 more)

### Community 32 - "Ice Kit (Ice stance)"
Cohesion: 0.26
Nodes (12): Freeze (W31), Frost Breath (W32), Frost Ring (W26), Frost Shard (W04), Ice Prison (W13), Ice Slide (W25), Ice Spikes (W09), Ice stance (Water kit) (+4 more)

### Community 33 - "Hitbox Sheet Tools"
Cohesion: 0.30
Nodes (7): append_cells(), cell_xml(), col_name(), from_text(), main(), num(), plan_rows()

### Community 34 - "Art & Audio Inventory"
Cohesion: 0.17
Nodes (13): Music now (tracks per zone, levelled to -18 LUFS), Item icons in roll, trade and boss summary windows (needed), Ability icons (A, E, F, W), Art and audio inventory, Buff icons (scorched), Effect source art (FX-10 to FX-16 approved stills), Effect sprite sheets (assets/effects), Item icons (+5 more)

### Community 35 - "Streams, Jets & Octopus"
Cohesion: 0.18
Nodes (10): Fire Stream (F12), Octopus Arms (W20), Tidal Wave (W15), Water Jet (W11), Eight Arms Scroll, Firestream Scroll, Pressure Jet Scroll, Tsunami Codex (+2 more)

### Community 36 - "Code Effects & Fire Behaviors"
Cohesion: 0.19
Nodes (3): write(), main(), no_shadow()

### Community 37 - "Hero Art Checklist"
Cohesion: 0.20
Nodes (12): Weapon art sound keys (Sword, Bow, Hammer), Hero ability animation checks (cast, sword, bow), Playtest checklist: hero art, Hero facings and walk checks, hero_art_shots.tscn screenshots, Hero hit, death, downed and revive checks, Known hero art draft flaws, Hero animations: sword_slash, sword_lunge, bow_quick_shot, bow_aimed_shot (+4 more)

### Community 38 - "Controller & Element Kits"
Cohesion: 0.18
Nodes (12): Temporary instant combat (action_combat), Combustion Blast (F18, Fire ultimate), Controller support and Hades-style controls (ability wheel), Controls.xlsx (generated from element_kits.json), Element kits (Hades-style per-element buttons, element_kits.json), Escape menu (log, controls, gameplay test, game speed), Hurricane (A15, Air ultimate), Menu book UI (BookView, ink on parchment) (+4 more)

### Community 39 - "Engine Systems"
Cohesion: 0.18
Nodes (11): Audio system (Audio autoload, music contexts, SoundDirector, AUDIO_SPEC.md), Client-side prediction and interpolation, Debug console (level, mastery, spawn, goto, cast, fx), Free movement (continuous positions, Mover, Navigator), GridModel (heights, walkability, sight), Host-authority ENet networking (intents, snapshots, events), Map art tileset (iso_basic, pixel-perfect camera), Map editor (ZoneEdit, ZoneSaver, map shapes) (+3 more)

### Community 40 - "Silent Shaft & End of Act I"
Cohesion: 0.32
Nodes (12): Playthrough checklist: all of Act I (The Floor Guild), Dungeon testing setting, Ember Hand recruitment (Caedan), End of Act I screen, Grey ground (slow and mana drain), The Grey Heart, Grey Overseer, Mine Lift (+4 more)

### Community 41 - "Ability Data Pipeline"
Cohesion: 0.20
Nodes (11): AbilityPower formula (tier default + stats x mastery), Ability tree importer (ability_tree.json, TreeContent), Ability_Tree.xlsx (source of truth for abilities), Hitboxes (HitboxDef, HitboxResolver), Icons (abilities and items, Icons helper), Item per-level stat growth (progression from gear), Learning slot and AP mastery, Tree Mastery (permanent vs gear, unlock thresholds) (+3 more)

### Community 42 - "Combat Rules & Balance"
Cohesion: 0.20
Nodes (10): Balance targets (bots, balance_report), Combat math (hit chance, D/(D+100) mitigation, crits, flanking), CombatRules (tunable constants, default_rules.tres), Creature art (CreatureArtDef, animation timing from art), Enemies (Wolf, Iron Wolf, Boar, Stag, Salamander Hound, Bandit Brute, Goblin Shaman, Fen Skirmisher, Human Husk), Enemy AI (EnemyBrain: melee, kiter, flanker, leash, reaction delay), Enemy Testing Grounds (retired), GUT unit, integration and balance tests (+2 more)

### Community 43 - "Loot/Trade/Duel Assets"
Cohesion: 0.20
Nodes (11): Loot, rolls, trading, duels, the Wilds: assets still needed, Boss loot summary frame, Duel flag, boundary and countdown art, Legendary rarity border (needed), Loot beam and drop glyph art (needed), Player context menu skin (Trade / Duel), Request window art (trade, duel), Roll window art (Need / Greed / Pass) (+3 more)

### Community 44 - "Milestone 2 Checklist"
Cohesion: 0.25
Nodes (11): Milestone 2 playtest checklist, Characters and saving, Death, graveyards and resurrection, Flanking, Inventory and equipment, Multiplayer host/join (2-4 players), Old Grizzlehide (elite), Personal loot (+3 more)

### Community 45 - "Act I Zones & Region Music"
Cohesion: 0.31
Nodes (11): Playtest checklist: Act I zones and region music, Respawn at the Crossing Graveyard Shrine, Deepcut, Iron Wolf, Millbrook, Region music crossfade, Road to Deepcut, The Crossing (hub) (+3 more)

### Community 46 - "Tileset & Wolves Checklists"
Cohesion: 0.27
Nodes (11): Enemy types (Shaman, Brute, Skirmisher), Playtest checklist: new tileset, Greenfields, iso_basic tileset, Pixel-perfect zoom, Sight-blocking props, Playtest checklist: animated wolves, Animated wolves (+3 more)

### Community 47 - "Water Passives (Moon/Blood)"
Cohesion: 0.22
Nodes (9): Blood Stance (W34), Moon Stance (W21), Ocean Spirit (W22), Tidal Resurgence (W23), Wind's Grace (A23), Codex of Returning Tides, Full Moon Codex, Ocean Spirit Codex (+1 more)

### Community 48 - "Stance Behavior Generator"
Cohesion: 0.24
Nodes (9): ability(), AP, buff(), fs, K, props(), T, TT (+1 more)

### Community 49 - "Air Physics Plan"
Cohesion: 0.20
Nodes (9): Ability_Tree.xlsx (source of truth for abilities), Air bench scene (tests/visual/air_bench.tscn), Air units (bench cell = 1/16 tile, heights x1.55), AirLookDef (content/effects/air/<ID>.tres), Air Physics Plan (AIR_PHYSICS_PLAN.md), Air Step becomes a +40% speed burst, Free Movement Plan (FREE_MOVEMENT_PLAN.md), Enemy speeds rescaled to 3 tiles/s hero (+1 more)

### Community 50 - "Water Physics & Redesign"
Cohesion: 0.31
Nodes (9): Frost Shard (W04), Stances (stance rework; Water only on host now), Water as a resource (stance water, Water Pouch), Water element, Water physics (Verlet water rope, hoop, WaterRope), Water redesign plan (Wet/Freeze, Moon/Blood schemes), Water Shield (W12), Water_Stance_Plan.xlsx (Water redesign plan) (+1 more)

### Community 51 - "Ability Import Guide"
Cohesion: 0.22
Nodes (8): ability_tree.json (content/tree), Behavior files (content/tree/behaviors/<ID>.tres), tools/import_ability_tree.gd, tools/make_behaviors.gd generator, Removed abilities (F13, E10, E12, A08 merged), Stance Key column (S -> B, entry cast, Passive), Timing bar columns (Status, Bar, Zones, Notes), Unlock steps (tier base + step x points)

### Community 52 - "Water Whip Reference Bench"
Cohesion: 0.22
Nodes (9): cast(): pull-back, spin and timed Catmull-Rom throw (HIT 30 frames), constrain(): rope link constraints, enterOrbit(): wrap onto the orbit tangent, pourOff(): points splash off at impact, regroup(): farthest point leads, strays soak in, release(): builds the throw path, Tuning sliders (max return speed, half-trip speed, return delay, orbit brake), startReturn(): Bezier return path into the orbit entry (+1 more)

### Community 53 - "Earth Armor & Fortress"
Cohesion: 0.22
Nodes (9): Earth Armor (E14), Fortress Stance (E10, merged), Living Fortress (E19), Mountain's Stand (E18), Stone look (stone_25/50/75/full recolour), Citadel Codex, Fortress Scroll, Mountain Codex (+1 more)

### Community 54 - "Ability Rebalance Script"
Cohesion: 0.28
Nodes (5): cell_text(), has_formula(), plus_two(), set_cell(), unescape()

### Community 55 - "Silent Shaft Generator"
Cohesion: 0.33
Nodes (5): ability(), buff(), enemy(), loot(), save()

### Community 56 - "Ambience & World Sounds"
Cohesion: 0.25
Nodes (8): Ambience loop keys per zone, AudioConfig (content/audio/audio_config.tres), Loot pickup sound keys by rarity, Water near you (nearby water ambience emitters), World event sound keys (world_), Loot, way out and Wilds ambience sounds (needed), Water ambience loop (ambience_water.ogg), World sound effects (level up)

### Community 57 - "Audio Spec Rules"
Cohesion: 0.25
Nodes (7): Audio folder layout, Audio formats (OGG music/ambience, mono WAV world sounds), Audio spec (AUDIO_SPEC.md), Loudness targets, Music ducking for big sounds, Numbered takes rotation, write_audio_spec.gd (sound key list generator)

### Community 58 - "Air Host Rules"
Cohesion: 0.25
Nodes (8): Air host gameplay rules (sim/combat/air_rules.gd), AirRulesDef (content/rules/air_rules.tres), Mist heal from ally water, Stagger rule (push across enemy flame line), Tornado catch and Eye of the Storm carry, WaterRope (wind drag, dump and cut states), draw(): pixel rope with sun-lit slices and ripples, Verlet water rope (24 points, 2.5D)

### Community 59 - "Sunscale Drake"
Cohesion: 0.46
Nodes (8): Playtest checklist: Sunscale Drake, Grounding the drake (Air knockbacks), Molten Fury, Searing Dive, Sunfire Breath, Sunscale Drake, Enemy Testing Grounds (retired), Reset Shrine

### Community 61 - "Unassigned Abilities"
Cohesion: 0.32
Nodes (8): Air Blade (A22), Rumbling Taunt (E08), Storm Front (A17), Vortex (A06), Abilities not on a button, Rumble Scroll, Storm Front Scroll, Vortex Scroll

### Community 62 - "Potions & Side Quests"
Cohesion: 0.25
Nodes (8): Minor Health Potion, Minor Mana Potion, Quest Pins on the Map, Quest Shift Bell, Quest The White Death, Quest Word to Hilda, Odo the Apothecary (vendor), Winter Stores

### Community 64 - "Music by Region & Zone"
Cohesion: 0.38
Nodes (7): Drained tracks (zone bond hook), Foreman boss music (waiting for its file), Music track data files (content/audio/music), Region music, Zone music (track listed per zone), Zone regions (Heartland, Bedrun, Vael, Tidereach, Ashkara), Zone regions and respawn_zone

### Community 65 - "Air/Fire GPU Fields"
Cohesion: 0.29
Nodes (5): air_w fragment pass (pass 36), AirField (analytic air fronts and elements), AirParticles (mist, steam, rain), fd fire owner texture (OW, TS, SF, SH), Fluid fire (view/fire, 12 windows of 128x128 cells)

### Community 66 - "Stone Skin & Boulder Shield"
Cohesion: 0.33
Nodes (6): Boulder Shield (E07), Stone Skin (E02), stone_shatter (hero animation), Toughness counter ('n/3'), Boulder Scroll, Granite Skin Scroll

### Community 67 - "Windsteppe Wildlife"
Cohesion: 0.29
Nodes (7): Boar Tusk, Boar (enemy), Stag (enemy), Lash of Embers Scroll, Stag Antler, Stag Hide, Windsteppe

### Community 68 - "Item Database Writer"
Cohesion: 0.38
Nodes (3): header(), main(), widths()

### Community 69 - "Icon Puller"
Cohesion: 0.43
Nodes (3): main(), placeholder(), write_import()

### Community 72 - "Hitbox Shapes"
Cohesion: 0.33
Nodes (5): Hitbox columns (Shape, Range, Angle, Width, Radius, Projectile, Pierce), Aim indicators and red telegraphs, Appendix B: proposed hitboxes for 113 unimplemented abilities, Hitbox geometry (sim/combat/hitbox.gd), HitboxDef (ability hitbox shapes)

### Community 73 - "Map Editor Checklist"
Cohesion: 0.60
Nodes (6): Playtest checklist: map editor, Placing things (enemies, people, doors), Map size and connections, Map editor, Map shapes (non-rectangular maps), Save warnings (ZoneCheck)

### Community 74 - "Starting Kits (Fire, Water)"
Cohesion: 0.27
Nodes (6): Emberstitch Shirt, Emberstitch Trousers, Riverweave Breeches, Riverweave Shirt, Starting kit: Fire, Starting kit: Water

### Community 75 - "Icon Column Script"
Cohesion: 0.47
Nodes (3): col_letter(), col_number(), main()

### Community 76 - "Timing Sheet Script"
Cohesion: 0.53
Nodes (4): Line(), Section(), Style(), Table()

### Community 77 - "Earth Stance Plan Script"
Cohesion: 0.47
Nodes (3): Anim(), Mana(), Row()

### Community 78 - "make_element_set.py"
Cohesion: 0.40
Nodes (3): by_element(), edit_quest(), slug()

### Community 79 - "make_sunscale_drake_sheets.py"
Cohesion: 0.60
Nodes (4): is_shadow(), main(), no_shadow(), shadow_center()

### Community 80 - "Creature sound keys (aggro, attacks, hur"
Cohesion: 0.40
Nodes (5): Creature sound keys (aggro, attacks, hurt, death, step), Mixkit sound library (wolf bite source), Sound effects now (13 files), Creature sound effects (wolf bite, iron wolf bite, Grizzlehide cleave, stag aggro), Wolf sprites

### Community 81 - "Personal loot, boss rolls, binding, trad"
Cohesion: 0.40
Nodes (5): Item_Database.xlsx (generated item list), Personal loot, boss rolls, binding, trading, duels, Milestone 1 (core combat, 2 players), Milestone 2 (core RPG loop: items, loot, quests, saving), Saving (per-player characters, host world.json)

### Community 82 - "Playtest checklist: audio"
Cohesion: 0.50
Nodes (5): Playtest checklist: audio, First sound effects, Volume sliders (Master, Music, Ambience, SFX, Interface), Water ambience near the hero, Healing Touch

### Community 86 - "Decisions Log"
Cohesion: 0.50
Nodes (3): Decisions Log, Final Wars (2D isometric co-op RPG, Godot 4), CLAUDE.md Living Design Doc

### Community 87 - "Windows Desktop export preset (export_pr"
Cohesion: 0.50
Nodes (3): export_probe.gd, test_export_zones.gd, Windows Desktop export preset (export_presets.cfg)

### Community 92 - "DODGE WARNING at load"
Cohesion: 0.67
Nodes (3): Ability spreadsheet import guide (ability-import.md), DODGE WARNING at load, Dodge rule check (telegraph vs escape time)

## Knowledge Gaps
- **182 isolated node(s):** `Final Wars (2D isometric co-op RPG, Godot 4)`, `Milestone 1 (core combat, 2 players)`, `Ability tree importer (ability_tree.json, TreeContent)`, `Controls.xlsx (generated from element_kits.json)`, `Item_Database.xlsx (generated item list)` (+177 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 347 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **49 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Item_Database.xlsx` connect `Element Set Rewards` to `Fire Tree & Ability Sheet`, `Air Abilities`, `Sword Tree`, `Bow Tree`, `Hammer Tree`, `Tier-1 Scrolls & Weapons`, `Earth & Quake Kits`, `Earth Tree & Hybrids`, `Greenfields Enemies & Loot`, `Elite & Dungeon Enemies`, `Water Kit (Water stance)`, `Bloodbending & Ice Plan`, `Water Support Abilities`, `Earth Terrain Abilities`, `Ice Kit (Ice stance)`, `Streams, Jets & Octopus`, `Water Passives (Moon/Blood)`, `Earth Armor & Fortress`, `Unassigned Abilities`, `Potions & Side Quests`, `Stone Skin & Boulder Shield`, `Windsteppe Wildlife`, `Starting Kits (Fire, Water)`?**
  _High betweenness centrality (0.089) - this node is a cross-community bridge._
- **What connects `Final Wars (2D isometric co-op RPG, Godot 4)`, `Milestone 1 (core combat, 2 players)`, `Ability tree importer (ability_tree.json, TreeContent)` to the rest of the system?**
  _182 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Fire Tree & Ability Sheet` be split into smaller, more focused modules?**
  _Cohesion score 0.052429667519181586 - nodes in this community are weakly interconnected._
- **Why does `Ability_Tree.xlsx` connect `Fire Tree & Ability Sheet` to `Air Abilities`, `Sword Tree`, `Bow Tree`, `Hammer Tree`, `Element Set Rewards`, `Earth & Quake Kits`, `Water Passives (Moon/Blood)`, `Earth Tree & Hybrids`, `Bloodbending & Ice Plan`, `Water Support Abilities`?**
  _High betweenness centrality (0.028) - this node is a cross-community bridge._
- **Should `Hand Anchor Tools` be split into smaller, more focused modules?**
  _Cohesion score 0.06826241134751773 - nodes in this community are weakly interconnected._
- **Why does `Water tree` connect `Water Support Abilities` to `Fire Tree & Ability Sheet`, `Ice Kit (Ice stance)`, `Streams, Jets & Octopus`, `Element Set Rewards`, `Starting Kits (Fire, Water)`, `Water Passives (Moon/Blood)`, `Water Kit (Water stance)`, `Bloodbending & Ice Plan`, `Unassigned Abilities`?**
  _High betweenness centrality (0.015) - this node is a cross-community bridge._
- **Should `Air Abilities` be split into smaller, more focused modules?**
  _Cohesion score 0.07342995169082125 - nodes in this community are weakly interconnected._