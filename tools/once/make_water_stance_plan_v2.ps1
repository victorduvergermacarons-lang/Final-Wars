# One-off (2026-12-02, user request): rewrites design/Water_Stance_Plan.xlsx from the user's
# filled draft (commit c7c4226d): every planned Water ability with its full information, the
# mechanics to build (wet, freeze, Moon / Blood schemes, octopus arms...), the animations, the
# abilities left over and the open questions. Cells ending in "*" are proposals (filled orange).
# The user edits the result by hand: don't run it again over an edited copy.
#   powershell -ExecutionPolicy Bypass -File tools/once/make_water_stance_plan_v2.ps1
param([string]$Out = "design/Water_Stance_Plan.xlsx")
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

# ---------------------------------------------------------------- 1. The kit
$kitHead = @("Stance", "Scheme", "Button (PS / Xbox / Keyboard)", "Input", "ID", "Ability", "Effect",
  "Status", "Shape / targeting", "Cooldown (s)", "Mana (sheet; x0.25 in game)", "Water cost",
  "Wet / freeze", "Hero animation", "Animation work", "Effects (FX) to make", "Gameplay work", "Questions", "Your notes")
$kit = @(
  # ---- Water stance
  @("Water", "Both", "Stance button (R1 / RB / R), tap", "Enter stance", "", "Water stance",
    "Switch to the water rope (24 points, refilled from the pouch or nearby water).",
    "Built", "-", "-", "-", "Rope: 24", "-", "water_stance_1", "8 directions (SE only today)", "-", "-", "", ""),
  @("Water", "Both", "Square / X / Left click", "Tap", "W02", "Water Whip",
    "Lash the enemy nearest your aim within 5 tiles; it is left Wet. Press again within 1.5 s to call the water back.",
    "Built (moves from Triangle to Square)", "Targeted, range 5", "2", "6", "4", "Wets*", "water_whip", "Keep (8 directions)",
    "-", "Kit: move to Square; apply Wet", "", ""),
  @("Water", "Both", "Square / X / Left click", "Hold (1 s)", "W20", "Octopus Arms",
    "4 water arms rise round you and wait up to 2 min; each strikes once at the nearest enemy within 3 tiles (pushing it back 1 tile, wetting it), then fades. Cast again for 4 more (8 at most); when the 8th arm rises, every arm out gains a second strike, which it keeps even after other arms have faded. They may block projectiles (if it proves easy).",
    "Rework of W20 Octopus Form", "Self; arms reach 3", "10*", "12*", "Large, reserved per arm (balance later)", "Wets*", "octopus_summon (new)* or bend_blessing",
    "New (optional)", "8 arms drawn in code from the water rope (FX-13-21 as reference), each lashing out", "Arm entities on the host (see Mechanics: Octopus arms)", "", ""),
  @("Water", "Both", "Triangle / Y / Right click", "Tap", "W06", "Water Pulse",
    "A wave down a 5-tile line that damages and pushes enemies back 1 tile; leaves the enemies and the tiles Wet.",
    "Built (moves from Cross to Triangle)", "Line 5, width 1.2, pierces", "8", "12", "4", "Wets units and tiles*", "bend_push",
    "8 directions (SE only today)", "Wave front exists (FX-16-25); wet tiles", "Apply Wet; wet tiles", "", ""),
  @("Water", "Both", "Triangle / Y / Right click", "Hold (held)", "W11", "Water Jet",
    "Held: a high-pressure jet that keeps pushing back the first enemy it hits, up to 4 s; damage every 0.25 s*.",
    "Rework of W11", "Held channel, line 5*, stops at the first enemy", "8", "4 a second*", "2 a second*", "Wets*",
    "bend_channel (Fire Stream's)", "8 directions (SE only today; shared with Fire Stream)", "Water jet ribbon exists in code (stream path)",
    "Held channel that pushes each tick (Fire Stream + knockback)", "", ""),
  @("Water", "Both", "Cross / A / Q", "Tap", "W27", "Water Dash",
    "Ride a wave 3 tiles* the way you walk, through enemies; the enemies crossed are left Wet.",
    "New", "Dash 3*, through units", "4*", "6*", "3*", "Wets crossed enemies*", "bend_dash",
    "8 directions (SE only today; shared)", "Wave under the feet, wet trail", "Dash exists (Ice Slide); wet the units crossed", "", ""),
  @("Water", "Moon", "Cross / A / Q", "Hold (1 s)", "W28", "Water Blessing",
    "You and every ally within 4 tiles* gain a water shield for 10 s*, as strong as your rope's water.",
    "New (reuses Water Shield W12's bubble)", "Self circle 4*", "25*", "15*", "Large (balance later)", "-", "bend_blessing",
    "8 directions (drawn SE only, unused today)", "One water bubble per ally (WaterShieldRope exists)", "Shield on every ally in the circle; water held while they last", "", ""),
  @("Water", "Blood", "Cross / A / Q", "Hold (1 s)", "W19", "Bloodbending",
    "Seize one enemy within 6 tiles for 3 s: it attacks the nearest other enemy if one is within 4 tiles*, else runs away from you; it takes damage every second.",
    "Rework of W19", "Targeted, range 6", "30*", "15*", "0*", "Wet: lasts 1 s longer*", "blood_bend (new)",
    "New, 8 directions, held while it lasts", "Red threads from your hand to the enemy, red tint on it", "Enemy AI taken over: flee or turn on its allies", "Q7", ""),
  @("Water", "Both", "Circle / B / F", "Tap", "W01", "Healing Touch",
    "Heal yourself or an ally within 4 tiles with the whole rope; what full health turns away comes back. Two presses: the first picks the ally.",
    "Built", "Targeted ally, range 4", "3", "8", "The whole rope", "-", "water_heal", "Keep (8 directions)", "-", "-", "", ""),
  @("Water", "Both", "Circle / B / F", "Hold (1 s)", "W17", "Healing Rain",
    "A 3x3 rain zone that follows you for 10 s, healing allies inside every second; enemies inside are left Wet.",
    "Rework of W17 (follows you)", "Zone 3x3 on you, follows", "25", "15*", "10*", "Wets enemies and tiles inside*", "rain_call (new)* or water_heal",
    "New (optional)", "Rain drops + wet ground (RAIN tile mode exists; FX-13-17 not approved)", "A zone that follows its caster (as Hurricane does), heal ticks", "", ""),
  @("Water", "Moon", "Ultimate (hold R1 / RB / R)", "Hold + timing bar", "W23", "Tidal Resurgence",
    "Revive every fallen ally within 12 tiles* at 30% health.",
    "Built (range to change)", "Self circle 12* (10-15)", "90", "30", "10", "-", "bend_revive", "8 directions (SE only today)", "Revive FX exists (FX-13-9)", "Range 4 -> about 12 tiles", "", ""),
  @("Water", "Blood", "Ultimate (hold R1 / RB / R)", "Hold + timing bar", "W29", "Life Extraction",
    "A circle of 4 tiles* round you: drains a large share of enemies' health over 3 s*, the ground loses its colour, and your Water Pouch fills up.",
    "New (Leeching Tide W07's drain, in an area)", "Self circle 4*", "90", "30*", "0 (refills the pouch)", "Wet enemies drained 25% more*", "blood_drain (new)",
    "New, 8 directions, held while it drains", "Red streams from each enemy to you; ground desaturated in the circle (shader, like Seismic Sense)", "Drain over time in an area (no heal for now), pouch refill, ground tint", "", ""),
  # ---- Ice stance
  @("Ice", "Both", "Stance button (R1 / RB / R), tap", "Enter stance", "", "Ice stance",
    "Switch to the ice hoop (needs 27 water in all).", "Built", "-", "-", "-", "Hoop: 27-33", "-", "water_stance_2", "8 directions (SE only today)", "-", "-", "", ""),
  @("Ice", "Both", "Square / X / Left click", "Tap", "W30", "Ice Punch",
    "Ice knuckles: a quick punch at the enemies just in front; frozen enemies take the frozen bonus.",
    "New", "Cone 1.4, 90°*", "0.4*", "3*", "1*", "-", "fire_punch (reused)", "None (8 directions exist)", "Ice knuckles on the hands (hand points exist), ice chips", "Melee cone (as Fire Punch); a single punch, no combo for now", "", ""),
  @("Ice", "Both", "Square / X / Left click", "Hold (1 s)", "W31", "Freeze",
    "Freeze a Wet enemy within 5 tiles* for 2 s: it can't move or act, and the next hit shatters the ice for a set shatter damage, whatever breaks it. It is no longer Wet. A dry enemy is only slowed*.",
    "New", "Targeted, range 5*", "8*", "8*", "4*", "Freezes Wet", "bend_control (reused)", "8 directions (SE only today; shared)", "Ice block round the enemy (recolour like Stone Skin's look), shatter", "Frozen state (see Mechanics: Freeze)", "Q3", ""),
  @("Ice", "Both", "Triangle / Y / Right click", "Tap", "W04", "Frost Shard",
    "Range 6; 4 points of the hoop freeze into a shard that damages and slows the target for 2 s.",
    "Built", "Projectile 6.5, 12 tiles/s", "0.5", "8", "4", "-*", "cast (generic)", "Keep, or a new ice_throw (optional)", "Shard drawn in code exists", "-", "", ""),
  @("Ice", "Both", "Triangle / Y / Right click", "Hold (held)", "W32", "Frost Breath",
    "Held, up to 3 s*: a 4-tile* cone of frost; light damage, slows, and freezes Wet enemies it keeps in the cone for 1 s*.",
    "New (Breath of Fire's channel)", "Held channel, cone 60°, 4*", "10*", "10 a second*", "2 a second*", "Freezes Wet*", "bend_breath (Fire Breath's)",
    "8 directions (SE only today; shared)", "Frost cone: particles and frost on the ground (or the fire fluid in a blue ramp)", "Held cone channel exists; slow; freeze check", "", ""),
  @("Ice", "Both", "Cross / A / Q", "Tap", "W25", "Ice Slide",
    "Slide on ice up to 4 tiles the way you walk; Wet enemies you slide through are frozen.",
    "Built (+ freezing)", "Dash 4, through units", "4", "6", "3", "Freezes Wet crossed", "bend_dash", "8 directions (SE only today; shared)", "Ice trail on the ground", "Freeze the Wet units crossed", "", ""),
  @("Ice", "Both", "Cross / A / Q", "Hold (1 s)", "", "(empty)",
    "Free slot, kept for later inspiration. Ideas: Ice Wall on its own (W24); a long slide leaving an ice trail that freezes Wet enemies.",
    "-", "", "", "", "", "", "", "", "", "", "", ""),
  @("Ice", "Both", "Circle / B / F", "Tap", "W26", "Frost Ring",
    "Frost bursts round you, damaging and slowing enemies within 2 tiles for 2 s; freezes Wet ones*.",
    "Built (+ freezing*)", "Self circle 2", "6", "10", "6", "Freezes Wet*", "bend_press", "8 directions (SE only today; shared)", "-", "Freeze check", "", ""),
  @("Ice", "Both", "Circle / B / F", "Hold (1 s)", "W09", "Frost Spikes",
    "Spikes erupt in a 3x3 area: damage and slow 3 s, freezing Wet enemies*; a single ice pillar 3 levels high rises in the middle for 8 s*.",
    "Rework of W09 Ice Spikes + W24 Ice Wall", "Ground, range 6, 3x3", "10", "15", "8*", "Freezes Wet*", "bend_slam (Seismic Blast's)",
    "8 directions (SE only today; shared)", "FX-13-20 spikes and FX-13-12 ice wall (approved stills); ice tile look for the pillar", "Raised ice tile (Raise Pillar's terrain, ice look)", "", ""),
  @("Ice", "Both", "Ultimate (hold R1 / RB / R)", "Hold + timing bar", "W13", "Ice Prison",
    "Freeze every enemy within 3 tiles for 3 s, Wet or not; the next hit on each shatters its ice for the set shatter damage.",
    "Built", "Self circle 3", "45", "20", "10", "Freezes all", "bend_control", "8 directions (SE only today; shared)", "Ice block (same as Freeze)", "Use the shared Frozen state", "", ""),
  # ---- Both
  @("Both", "Both", "Flight (L3 / LS / Shift)", "Toggle", "W33", "Ice Skating",
    "Glide on the ground about 20%* faster than walking; water under you freezes so you can skate across rivers, but not over obstacles (rocks, props, walls).",
    "New", "Toggle (as Jet Propulsion, Air Scooter)", "2*", "0*", "1 a second*", "-", "ice_skate (new, loops)", "New, 8 directions, loop",
    "Ice trail and a frozen strip on water", "Toggle buff + crossing water, not obstacles (hover exists for Air Scooter)", "", ""),
  @("Both", "Moon", "Passive slot (R3 / RS / G, or under the wheel)", "Passive", "W21", "Moon Stance",
    "In both stances: healing, shields, slows and freeze length +20%*. The Water stance uses Water Blessing and Tidal Resurgence. Chosen out of combat only.",
    "Rework of W21 Full Moon", "Passive", "-", "-", "-", "-", "-", "-", "Moon icon under the wheel; a pale glow on the rope*", "Passive picks the scheme (see Mechanics)", "", ""),
  @("Both", "Blood", "Passive slot (R3 / RS / G, or under the wheel)", "Passive", "W34", "Blood Stance",
    "In both stances: damage +20%*. The Water stance uses Bloodbending and Life Extraction. Chosen out of combat only.",
    "New", "Passive", "-", "-", "-", "-", "-", "-", "Blood icon; the rope tinted red*", "Passive picks the scheme", "", ""),
  @("Both", "Both", "Talk / interact (L1 / LB / E)", "Tap", "", "Talk, use, fill the pouch",
    "Also fills the Water Pouch within 2 tiles of water.", "Built", "-", "-", "-", "-", "-", "-", "-", "-", "-", "", "")
)

# ---------------------------------------------------------------- 2. Mechanics
$mechHead = @("Mechanic", "Rules (proposal*)", "Abilities that use it", "Engine work", "Look (FX)", "Questions", "Your notes")
$mech = @(
  @("Wet", "Water abilities that hit an enemy leave it Wet; Water Pulse, Water Jet, Water Dash and Healing Rain also wet the tiles they cover. Wet lasts as long as burning ground does (6 s, like Burning Ground*). An enemy standing on a wet tile becomes Wet*. An ice ability hitting wet tiles turns them into frozen tiles, which slow enemies on them (x1.5*) for the time the wet tile had left*. Freezing an enemy removes its Wet. Allies are never Wet*. Fire on a Wet enemy dries it instead of burning it the first time*; wet tiles don't catch fire.",
    "Water Whip, Octopus Arms, Water Pulse, Water Jet, Water Dash, Healing Rain, Life Extraction (bonus)", "A 'wet' debuff; wet and frozen tiles on the host with an end time, sent in snapshots (like ground zones); 'wets' and 'freezes' flags on abilities", "Dark sheen and drips on the unit; wet ground (WET tile mode exists); frosted ground for frozen tiles", "", ""),
  @("Freeze", "A freezing ability turns a Wet enemy Frozen for 2 s: it can't move or act. Freezing removes Wet. The next hit on a frozen enemy shatters the ice: it deals the same shatter damage whatever the source, set by the freezer when it froze (40 + 1.0 x its Magic Attack*), on top of the hit itself, and the freeze ends*. Bosses freeze as long as other enemies. After a freeze, the enemy can't be frozen again for 4 s*.",
    "Freeze, Ice Slide, Frost Breath, Frost Ring*, Frost Spikes*, Ice Prison (any enemy)", "A 'frozen' debuff (stun; the next hit shatters it for a bonus); a 'freezes_wet' flag; immunity timer", "Ice block over the unit (recolour shader, as Stone Skin's look), shatter burst on the big hit", "Q3", ""),
  @("Moon / Blood schemes", "The two passives are the scheme, in both stances: Moon (healing, shields, slows and freeze length +20%*) or Blood (damage +20%*). The kit has a second entry for the Water stance's Cross hold and ultimate, used while Blood is chosen. Chosen under the wheel or with R3 / G, out of combat only.",
    "Cross hold, ultimate (Water stance); Moon Stance, Blood Stance", "Kit file: per-passive alternates (e.g. 'blood': {'hold': 'W19'}, 'ultimate_blood': 'W29'); the wheel shows the scheme's ability; passive effects", "Moon / blood icon; rope tinted by scheme*", "", ""),
  @("Octopus arms", "Arms belong to their caster and follow him: 4 per cast, 8 at most, up to 2 min. Each arm waits for an enemy within 3 tiles, strikes once (damage, push 1 tile, Wet) and fades; when the 8th arm rises, every arm out gets a second strike and keeps it even as the others fade. They take a large amount of water, held while they last (balance later). They may block projectiles, if it proves easy.",
    "Octopus Arms", "Host entities attached to a hero (like Hurricane's follow), auto-targeting, strikes left per arm, stacking, water reserved, in snapshots", "8 short water ropes (the rope's physics), lashing toward their target", "", ""),
  @("Bloodbending control", "For 3 s the enemy's brain is taken over: if another enemy is within 4 tiles it attacks it (its damage counts as yours*), else it runs away from you. Damage every second.",
    "Bloodbending", "EnemyBrain override: 'turned' (hostile to its allies) and 'fleeing' modes", "Red threads, red tint on the enemy, a held pose", "Q7", ""),
  @("Zones that follow their caster", "Healing Rain stays centred on you for 10 s.", "Healing Rain", "Zone moved to the caster each tick (Hurricane does this)", "Rain drops, wet ground", "", ""),
  @("Area shields", "Water Blessing gives every ally in the circle a water shield; it takes a large amount of water (balance later).", "Water Blessing", "Shield buff on each ally; water cost", "One bubble per ally (WaterShieldRope)", "", ""),
  @("Drain", "Life Extraction drains every enemy in the circle over 3 s and fills the Water Pouch; it doesn't heal (for now).", "Life Extraction", "Drain over time in an area; pouch refill", "Red streams; desaturated ground", "", ""),
  @("Ice terrain", "Frost Spikes raises an ice pillar 3 levels high for 8 s*. Ice Skating freezes water under the hero into a strip you can cross while skating; obstacles still stop it.", "Frost Spikes, Ice Skating", "Raised tile with an ice look; temporary walkable ice over water", "Ice tiles; ice pillar", "Q9, Q12", ""),
  @("Fog (later)", "When fire meets water (a wet enemy or wet tiles hit by fire), a fog / steam cloud rises. Not built now: an idea for when Water or the cross-element effects are built.", "Wet + any Fire ability", "Later", "Steam / fog (the air physics already turns flame into steam with rain)", "Q15", ""),
  @("Held channels that push", "Water Jet pushes the first enemy it hits a little every tick while held.", "Water Jet", "Channel tick with knockback (Fire Stream's held channel exists)", "Water jet ribbon", "", "")
)

# ---------------------------------------------------------------- 3. Animations
$animHead = @("Hero animation", "Used by (Water)", "Also used by", "Exists today", "Work needed", "Priority*", "Your notes")
$anims = @(
  @("water_stance_1", "Enter the Water stance", "-", "SE only", "Draw 8 directions", "High", ""),
  @("water_stance_2", "Enter the Ice stance", "-", "SE only", "Draw 8 directions", "High", ""),
  @("water_whip", "Water Whip", "-", "8 directions", "None", "-", ""),
  @("water_heal", "Healing Touch (and Healing Rain if no rain_call*)", "-", "8 directions", "None", "-", ""),
  @("fire_punch", "Ice Punch", "Fire Punch", "8 directions", "None (ice knuckles drawn in code)", "-", ""),
  @("cast", "Frost Shard", "every ability without its own", "8 directions", "None", "-", ""),
  @("bend_push", "Water Pulse", "Air Blast, Airflow", "SE only", "Draw 8 directions", "High", ""),
  @("bend_channel", "Water Jet", "Fire Stream", "SE only", "Draw 8 directions", "High", ""),
  @("bend_dash", "Water Dash, Ice Slide", "Flame Dash, Air Step", "SE only", "Draw 8 directions", "High", ""),
  @("bend_blessing", "Water Blessing", "-", "SE only, unused", "Draw 8 directions", "Medium", ""),
  @("bend_revive", "Tidal Resurgence", "-", "SE only", "Draw 8 directions", "Medium", ""),
  @("bend_control", "Freeze, Ice Prison", "Suffocate, Suffocating Grip", "SE only", "Draw 8 directions", "High", ""),
  @("bend_press", "Frost Ring", "Sinkhole, Earthquake", "SE only", "Draw 8 directions", "Medium", ""),
  @("bend_breath", "Frost Breath", "Breath of Fire", "SE only", "Draw 8 directions", "Medium", ""),
  @("bend_slam", "Frost Spikes", "Seismic Blast", "SE only", "Draw 8 directions", "Medium", ""),
  @("blood_bend", "Bloodbending", "-", "No", "New: 8 directions, a held pose (claw hand)", "High", ""),
  @("blood_drain", "Life Extraction", "-", "No", "New: 8 directions, a held pose while it drains", "High", ""),
  @("ice_skate", "Ice Skating", "-", "No", "New: 8 directions, a loop", "High", ""),
  @("octopus_summon", "Octopus Arms", "-", "No", "Optional new (else bend_blessing)", "Low", ""),
  @("rain_call", "Healing Rain", "-", "No", "Optional new (else water_heal)", "Low", ""),
  @("water_stance_3 / 4 / 5", "Drafts of the old 5-stance poses", "-", "Drafts", "Not needed any more", "-", "")
)

# ---------------------------------------------------------------- 4. Left over
$leftHead = @("ID", "Ability", "Built?", "Effect (sheet)", "Suggestion*", "Your decision")
$left = @(
  @("W12", "Water Shield", "Yes", "Absorb shield on you or an ally for 20 s; it splashes when it breaks.", "Folded into Water Blessing (its bubble and code are reused)*", ""),
  @("W07", "Leeching Tide", "Yes", "Latch onto an enemy for 3 s; each tick draws water into your pouch.", "Folded into Life Extraction (its drain and pouch refill)*", ""),
  @("W24", "Ice Wall", "No", "A 3-tile ice wall for 8 s.", "Folded into Frost Spikes' pillar; or the free Ice Cross hold*", ""),
  @("W14", "Revive", "No", "Resurrect one fallen ally at 30%.", "Covered by Tidal Resurgence: retire*", ""),
  @("W22", "Ocean Spirit", "No", "10% of water damage heals the lowest ally.", "Could be part of Blood Stance (damage heals a little)*", ""),
  @("W05", "Soothing Mist", "Yes", "Heal over 12 s.", "Retire, or later*", ""),
  @("W08", "Tidal Blessing", "Yes", "Physical and Magic Defense for 45 s.", "Retire (Water Blessing gives the defence)*", ""),
  @("W03", "Flow State", "Yes", "Haste for 30 s.", "Later*", ""),
  @("W10", "Spirit Water", "No", "Big heal and removes a debuff.", "Later*", ""),
  @("W18", "Steam Veil", "No", "Scalding fog: allies Evasion, enemies damage.", "Later (a fire + water combo?)*", ""),
  @("W15", "Tidal Wave", "No", "A 3-wide wave rolling 5 tiles.", "Later*", ""),
  @("W16", "Rising Tide", "No", "Party Crit and Haste for 60 s.", "Later*", "")
)

# ---------------------------------------------------------------- 5. Questions
$qHead = @("#", "Question", "My suggestion*", "Your answer")
$qs = @(
  @("Q1", "Wet: how long does it last, do wet tiles wet enemies standing on them, and can allies be Wet?", "6 s; yes; no*", "Wet lasts as long as burning tiles. Wet tiles become frozen tiles (slowing enemies) when an ice ability hits them. Wet is gone once frozen."),
  @("Q2", "Freeze 'bonus damage': +X% on every hit for the 2 s, or one big hit that shatters the ice?", "+25% on every hit for 2 s*", "One big hit when the ice shatters, always the same damage whatever breaks it."),
  @("Q3", "Freeze on bosses and repeated freezes: a lockout so an enemy can't stay frozen forever?", "Bosses 1 s; no new freeze for 4 s after one*", "Bosses freeze as long as other enemies, for now. (The 4 s lockout is still my proposal.)"),
  @("Q4", "Moon / Blood: do the passives also count in the Ice stance (+20%), and can they be switched in combat?", "Yes they count everywhere; switching out of combat only*", "No switch in combat. Counts in the Ice stance too. Moon: more slow and freeze; Blood: more damage."),
  @("Q5", "Octopus Arms: duration, water cost, do they block projectiles (the old Octopus Form did), and does the whole set fade after the 8-arm finisher?", "12 s, 2 water per arm, no blocking, yes all fade*", "Up to 2 min. A large amount of water (amounts and reserve for the balancing step). Block projectiles if easy. Arms fade after 1 strike; when the 8th rises, every arm out gets a 2nd strike and keeps it even after others fade."),
  @("Q6", "Water Blessing: does it take the whole rope (shared between bubbles), or a fixed amount per ally?", "The whole rope, shared*", "A large amount of water, adjusted in the balancing step."),
  @("Q7", "Bloodbending (reworded): when you seize an enemy, what should it do? (a) attack another enemy if one is close, else run away from you; (b) always run away; (c) always attack another enemy; (d) you choose (e.g. tap or hold). And does it work on bosses?", "Attack if another enemy is within 4 tiles, else flee; bosses only slowed*", "(Didn't understand: reworded in the chat.)"),
  @("Q8", "Life Extraction: does it also heal you (or the party) with what it drains?", "Heals you 50% of the damage*", "No, for now."),
  @("Q9", "Frost Spikes' ice: a single 3-level pillar in the middle, or a 3-tile wall?", "A single pillar*", "Yes: Frost Spikes with a pillar in the middle."),
  @("Q10", "The Ice stance's Cross hold is empty: leave it, or put Ice Wall (or another move) there?", "Ice Wall there, and Frost Spikes without the pillar*", "Leave it empty, for future inspiration."),
  @("Q11", "Tidal Resurgence: you removed 'within 4 tiles'. Every fallen ally in the zone?", "Every fallen ally in the zone*", "A very long range, around 10-15 tiles."),
  @("Q12", "Ice Skating: may it cross water (freezing it), and does it cost water?", "Yes; 1 water a second*", "Yes, but not over obstacles."),
  @("Q13", "Ice Punch: a single punch, or a combo like Fire's (punch, punch, kick)?", "Punch, punch, then a heavier ice uppercut*", "Not for now: a single punch."),
  @("Q14", "New IDs: W27 Water Dash, W28 Water Blessing, W29 Life Extraction, W30 Ice Punch, W31 Freeze, W32 Frost Breath, W33 Ice Skating, W34 Blood Stance. OK to add them to Ability_Tree.xlsx?", "Yes*", "Yes, add them to Ability_Tree.xlsx."),
  @("Q15", "LATER (raise when Water is built, or when cross-element effects are built): fire meeting water (a wet enemy or wet tiles hit by fire) makes a fog / steam cloud. What does the fog do (hide, slow, scald)?", "Not now: keep the idea*", "Keep the idea; ask again later.")
)

# ---------------------------------------------------------------- 6. Build order
$planHead = @("Step", "What", "Needs", "Your notes")
$plan = @(
  @("1", "Wet and Freeze (the debuffs, wet and frozen tiles, the shatter, flags on abilities, looks)", "Q3 (lockout)", ""),
  @("2", "Kit layout: buttons as in sheet 1; abilities already built moved (Whip, Pulse, Slide, Ring, ultimates)", "-", ""),
  @("3", "Moon / Blood passives and the per-scheme alternates", "-", ""),
  @("4", "Quick new moves: Water Dash, Ice Punch, Freeze, Frost Breath, Water Jet, Frost Spikes", "-", ""),
  @("5", "Healing Rain following you, Water Blessing", "-", ""),
  @("6", "Octopus Arms (new entity type)", "-", ""),
  @("7", "Bloodbending (AI takeover), Life Extraction", "Q7", ""),
  @("8", "Ice Skating", "-", ""),
  @("9", "Animations: hook up each new sheet as the art arrives (the placeholders until then)", "Sheet 3", "")
)

$legend = @(
  @("Orange cell / *", "My proposal: change it freely."),
  @("Scheme", "Both = always; Moon / Blood = only while that passive is chosen (Water stance's Cross hold and ultimate)."),
  @("Tap", "A quick press (under 0.2 s)."),
  @("Hold (1 s)", "Held past 0.2 s: its area shows in red and grows; it goes off at 1 s, or at the size reached when let go."),
  @("Hold (held)", "A channel that flows while the button is held (like Fire Stream, Breath of Fire)."),
  @("Toggle", "First press on, second press off (like Jet Propulsion)."),
  @("Passive", "Always on; one at a time, chosen under the wheel or with R3 / G."),
  @("Hold + timing bar", "The ultimate: hold R1, play its bar on R2 / Space; it goes off when the hold fills."),
  @("Mana", "As in Ability_Tree.xlsx; the game charges a quarter of it (mana_cost_scale 0.25)."),
  @("Your draft", "Your filled version is in git (commit c7c4226d) if anything needs checking.")
)

# ---------------------------------------------------------------- Writing
$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false

function Write-Table($ws, $head, $rows, $widths, $wrapCols, $userCols) {
  $n = $rows.Count + 1; $m = $head.Count
  $data = New-Object 'object[,]' $n, $m
  for ($c = 0; $c -lt $m; $c++) { $data[0, $c] = $head[$c] }
  for ($r = 0; $r -lt $rows.Count; $r++) { for ($c = 0; $c -lt $m; $c++) { $data[($r + 1), $c] = [string]$rows[$r][$c] } }
  $rng = $ws.Range($ws.Cells.Item(1, 1), $ws.Cells.Item($n, $m))
  $rng.Value2 = $data
  $rng.Borders.LineStyle = 1
  $rng.VerticalAlignment = -4160
  $rng.WrapText = $true
  $hdr = $ws.Range($ws.Cells.Item(1, 1), $ws.Cells.Item(1, $m))
  $hdr.Font.Bold = $true; $hdr.Interior.Color = 0x7A4A1F; $hdr.Font.Color = 0xFFFFFF
  for ($c = 0; $c -lt $m; $c++) { $ws.Columns.Item($c + 1).ColumnWidth = $widths[$c] }
  foreach ($c in $userCols) { $ws.Range($ws.Cells.Item(2, $c), $ws.Cells.Item($n + 15, $c)).Interior.Color = 0xCCFFFF }
  # Proposals (a cell ending in *, or holding "*" after a word) in orange
  for ($r = 0; $r -lt $rows.Count; $r++) {
    for ($c = 0; $c -lt $m; $c++) {
      $v = [string]$rows[$r][$c]
      if ($v -match '\*') { $ws.Cells.Item($r + 2, $c + 1).Interior.Color = 0x9CD5FF }
    }
  }
  $ws.Activate(); $xl.ActiveWindow.SplitRow = 1; $xl.ActiveWindow.FreezePanes = $true
}

try {
  $wb = $xl.Workbooks.Add()
  while ($wb.Worksheets.Count -gt 1) { $wb.Worksheets.Item($wb.Worksheets.Count).Delete() }

  $s1 = $wb.Worksheets.Item(1); $s1.Name = "Water kit"
  Write-Table $s1 $kitHead $kit @(8, 8, 22, 12, 7, 16, 48, 18, 18, 9, 11, 11, 14, 18, 20, 30, 30, 9, 24) @() @(19)
  # Shade the stances (columns A-F) and keep the orange proposals elsewhere
  for ($r = 0; $r -lt $kit.Count; $r++) {
    $st = [string]$kit[$r][0]; $sch = [string]$kit[$r][1]
    $col = switch ($st) { "Water" { 0xF7E3CC } "Ice" { 0xFBF2E3 } default { 0xEEEEEE } }
    for ($c = 1; $c -le 4; $c++) { $s1.Cells.Item($r + 2, $c).Interior.Color = $col }
    if ($sch -eq "Moon") { $s1.Cells.Item($r + 2, 2).Interior.Color = 0xF5E6E6 }
    if ($sch -eq "Blood") { $s1.Cells.Item($r + 2, 2).Interior.Color = 0xC8C8F4 }
    $s1.Cells.Item($r + 2, 6).Font.Bold = $true
  }
  $v = $s1.Range("D2:D60").Validation; $v.Delete()
  $v.Add(3, 1, 1, "Tap,Hold (1 s),Hold (held),Combo,Charge,Grow,Toggle,Passive,Hold + timing bar,Enter stance") | Out-Null; $v.ShowError = $false
  $v = $s1.Range("B2:B60").Validation; $v.Delete(); $v.Add(3, 1, 1, "Both,Moon,Blood") | Out-Null; $v.ShowError = $false

  $s2 = $wb.Worksheets.Add([Type]::Missing, $s1); $s2.Name = "Mechanics"
  Write-Table $s2 $mechHead $mech @(18, 60, 30, 40, 32, 10, 24) @() @(7)
  $s3 = $wb.Worksheets.Add([Type]::Missing, $s2); $s3.Name = "Animations"
  Write-Table $s3 $animHead $anims @(20, 30, 26, 16, 34, 10, 24) @() @(7)
  $s4 = $wb.Worksheets.Add([Type]::Missing, $s3); $s4.Name = "Left over"
  Write-Table $s4 $leftHead $left @(7, 16, 8, 50, 44, 26) @() @(6)
  $v = $s4.Range("F2:F40").Validation; $v.Delete(); $v.Add(3, 1, 1, "Keep as suggested,Retire,Later,Use it (say where)") | Out-Null; $v.ShowError = $false
  $s5 = $wb.Worksheets.Add([Type]::Missing, $s4); $s5.Name = "Questions"
  Write-Table $s5 $qHead $qs @(6, 70, 40, 40) @() @(4)
  $s6 = $wb.Worksheets.Add([Type]::Missing, $s5); $s6.Name = "Build order"
  Write-Table $s6 $planHead $plan @(6, 70, 14, 30) @() @(4)
  $s7 = $wb.Worksheets.Add([Type]::Missing, $s6); $s7.Name = "How to read"
  Write-Table $s7 @("Term", "Meaning") $legend @(20, 90) @() @()

  $s1.Activate()
  $path = Join-Path $root $Out
  if (Test-Path $path) { Remove-Item $path }
  $wb.SaveAs($path, 51)
  "Wrote $path ($($kit.Count) kit rows, $($mech.Count) mechanics, $($anims.Count) animations, $($qs.Count) questions)."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
