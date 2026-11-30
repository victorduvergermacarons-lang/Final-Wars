# One-off (2026-11-29), kept for the record: the merge of the fire and water physics
# branch (fire-optimization) into feature/stances-ultimates. Their sheet (5 stances x 4
# branches, Key column) is the base; this replays my sheet edits on it: the action kits
# (tools/once/action_kits_sheet.ps1, without Water Whip and Leeching Tide, which stay
# targeted for the water rope), the held abilities (held_abilities_sheet.ps1) and the two
# stances with their ultimates (stances_ultimates_sheet.ps1). My new rows get new ids
# (theirs took E21, E22, W24, A22, A23; E10 is removed there): Stone Fist E25, Earth Leap
# E26, Unbreakable Defense E27, Ice Slide W25, Frost Ring W26, Wind Fists A24, Airflow A25,
# Suffocating Grip A26; they and Tidal Resurgence (W23, a passive upgrade there) take the
# key "Kit": an element kit move outside the 5 x 4 grid. Run after add_wheel_slot_column.ps1
# and add_manual_aim_column.ps1:
#   powershell -ExecutionPolicy Bypass -File tools/once/merge_fire_water_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$KEY = "Key (stance " + [char]0x2192 + " branch)"
$ult = @{ "Timing Status" = "Generated (AI, not yet confirmed)"; "Timing Bar (s)" = 2; "Timing Zones" = "Tap 0.8" + [char]0x2013 + "1.4; Crit 1.05" + [char]0x2013 + "1.15";
          "Timing Notes" = "Ultimate (template): hold R / R1 for 2 s, then Space / R2 in the green zone." }
$none = @{ "Timing Status" = "Not implemented"; "Timing Bar (s)" = ""; "Timing Zones" = ""; "Timing Notes" = "" }
$nohit = @{ "Hitbox Range" = ""; "Hitbox Angle" = ""; "Hitbox Width" = ""; "Hitbox Radius" = ""; "Projectile Speed" = ""; "Projectile Size" = ""; "Pierce" = "No" }

function Merge($a, $b) { $o = @{}; foreach ($k in $a.Keys) { $o[$k] = $a[$k] }; foreach ($k in $b.Keys) { $o[$k] = $b[$k] }; return $o }


$edits = [ordered]@{
  "F01|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.4; "Hitbox Angle" = 90; "Cooldown (s)" = 0.4;
             "Effect" = "Quick flaming jab in front of you (a short cone)." };
  "F02|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.5; "Hitbox Angle" = 110; "Cooldown (s)" = 1.2;
             "Effect" = "Flaming kick in front of you (a wide short cone); applies a short burn." };
  "F09|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.4; "Hitbox Angle" = 90;
             "Effect" = "Three-hit combo in front of you; the last hit knocks enemies back 1 tile." };
  "A01|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.4; "Hitbox Angle" = 90;
             "Effect" = "Light damage and knock enemies in front of you back 1 tile. Spends wind charges for more." };
  "A02|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Projectile"; "Hitbox Range" = 5.5; "Projectile Speed" = 18; "Projectile Size" = 0.3;
             "Effect" = "A gust flying up to 5 tiles: light damage and interrupts the first enemy's cast." };
  "A05|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Projectile"; "Hitbox Range" = 5.5; "Projectile Speed" = 16; "Projectile Size" = 0.35;
             "Effect" = "A blast flying up to 5 tiles that knocks the first enemy back 3 tiles; bonus damage if it hits a wall or ledge. Spends wind charges for more." };
  "B01|action kits" = @{ "Targeting" = "Skillshot"; "Hitbox Shape" = "Projectile"; "Hitbox Range" = 7.5; "Projectile Speed" = 18; "Projectile Size" = 0.2;
             "Effect" = "A quick arrow flying up to 7 tiles." };
  "A03|action kits" = @{ "Targeting" = "Ground"; "Hitbox Shape" = "Dash"; "Hitbox Range" = 5; "Hitbox Width" = 0.6; "Cooldown (s)" = 2.5;
             "Effect" = "Long dash up to 5 tiles. Each dash fills a wind charge (up to 3), spent by Air Palm and Air Blast." };
  "E02|action kits" = @{ "Cooldown (s)" = 0.3;
             "Effect" = "Stacks up to 3 times: each use adds a third of +20 Physical Defense, for 10s." };
  "E03|action kits" = @{ "Hitbox Range" = 1;
             "Effect" = "Raise a pillar on the tile in front of you for 15s: 1 level, up to 3 the longer you hold. A Stone Fist slides it 5 tiles." };
  "F05|held abilities" = @{ "Hitbox Range" = 6; "Targeting Details" = "Dash where you walk: 2 tiles on a tap, up to 6 held";
             "Effect" = "Dash where you walk, leaving burning ground: 2 tiles on a tap, up to 6 the longer you hold." };
  "F01|held abilities" = @{ "Effect" = "Quick flaming jab in front of you (a short cone); you step a little forward." };
  "F02|held abilities" = @{ "Effect" = "Flaming kick in front of you (a wide short cone) with a longer step forward; applies a short burn." };
  "F04|stances and ultimates" = Merge $none @{ "Cooldown (s)" = 0; "Targeting" = "Self"; "Effect" = "Blaze stance: breathe in fire; your next attack deals +50% damage. No cooldown, no mana." };
  "F09|stances and ultimates" = @{ "Cooldown (s)" = 1.5; "Effect" = "Blaze stance (Square, placeholder): three-hit combo in front of you; the last hit knocks enemies back 1 tile." };
  "F12|stances and ultimates" = @{ "Effect" = "Blaze stance: a stream of fire in front of you as long as the button is held (up to 4 s); its reach grows with Fire Mastery." };
  "F17|stances and ultimates" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Targeted"; "Hitbox Shape" = "Targeted"; "Hitbox Range" = 7;
           "Effect" = "Blaze ultimate: lightning strikes the nearest enemy and ricochets to up to 5 more." };
  "F18|stances and ultimates" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 2.5;
           "Effect" = "Fire ultimate: a fire explosion around you, 2.5 tiles." };
  "W23|stances and ultimates" = Merge (Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 90; "Targeting" = "Self"; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 4;
           "Effect" = "Water ultimate: revive every fallen ally within 4 tiles at 30% health." }) @{ "KEY" = "Kit"; "Stance" = ""; "Unlock Step" = ""; "Prerequisites" = "" };
  "W13|stances and ultimates" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 3;
           "Effect" = "Ice ultimate: freeze every enemy within 3 tiles for 3 s; frozen enemies take 25% more damage." };
  "E20|stances and ultimates" = Merge (Merge $ult $nohit) @{ "Ability" = "Seismic Blast"; "Cooldown (s)" = 45; "Targeting" = "Ground"; "Hitbox Shape" = "Tiles"; "Hitbox Range" = 2; "Hitbox Radius" = 1;
           "Effect" = "Quake ultimate: the 9 tiles in front of you heave up and down, damaging and stunning enemies on them for 2 s." };
  "E06|stances and ultimates" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 8; "Targeting" = "Ground"; "Hitbox Shape" = "Circle"; "Hitbox Range" = 2.5; "Hitbox Radius" = 1.2;
           "Effect" = "Quake stance: the ground opens in front of you; enemies there are stuck for 2 s." };
  "E11|stances and ultimates" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 8; "Targeting" = "Skillshot"; "Hitbox Shape" = "Cone"; "Hitbox Range" = 5; "Hitbox Angle" = 70;
           "Effect" = "Quake stance: held, a seismic wave in front of you grows wider and longer; enemies caught are damaged and slowed for 3 s." };
  "A09|stances and ultimates" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 1; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Gale stance: toggle the air scooter: +80% speed, glide over water and holes, a wind charge every 2 s; any hit knocks you off." };
  "A10|stances and ultimates" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Air ultimate: a tornado around you for 5 s pulls enemies within 4 tiles toward you and hurts them." };
  "A12|stances and ultimates" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 60; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Gale ultimate: for 10 s, holding Square drains the health of one enemy into you (Suffocating Grip)." };
  "A13|stances and ultimates" = @{ "Cooldown (s)" = 5; "Effect" = "Gale stance: spin, damaging and knocking back every adjacent enemy 2 tiles." };
}

$new = @(

  @{ "copy" = "E01"; "ID" = "E25"; "Ability" = "Stone Fist"; "Taught By" = "Stone Fist Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "Short-range punch in front of you. Punching your own pillar slides it 5 tiles, hitting what it meets.";
     "Targeting" = "Skillshot"; "Targeting Details" = "Cone in front, 1.4 tiles"; "Cooldown (s)" = 0.6;
     "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.4; "Hitbox Angle" = 90; "Hitbox Width" = ""; "Hitbox Radius" = ""; "Projectile Speed" = ""; "Projectile Size" = "";
     "Pierce" = "No"; "Timing Status" = "Not implemented"; "Timing Bar (s)" = ""; "Timing Zones" = ""; "Timing Notes" = "" },
  @{ "copy" = "W01"; "ID" = "W25"; "Ability" = "Ice Slide"; "Taught By" = "Ice Slide Scroll"; "Prerequisites" = ""; "Scales With" = "";
     "Effect" = "Ice mode: slide on ice up to 4 tiles where you aim."; "Role" = "Mobility";
     "Targeting" = "Ground"; "Targeting Details" = "Dash up to 4 tiles"; "Cooldown (s)" = 4;
     "Hitbox Shape" = "Dash"; "Hitbox Range" = 4; "Hitbox Width" = 0.6; "Hitbox Angle" = ""; "Hitbox Radius" = ""; "Projectile Speed" = ""; "Projectile Size" = "";
     "Pierce" = "No"; "Timing Status" = "Not implemented"; "Timing Bar (s)" = ""; "Timing Zones" = ""; "Timing Notes" = "" },
  @{ "copy" = "W01"; "ID" = "W26"; "Ability" = "Frost Ring"; "Taught By" = "Frost Ring Scroll"; "Prerequisites" = ""; "Scales With" = "0.8 Magic Atk";
     "Effect" = "Ice mode: frost bursts around you, damaging and slowing enemies within 2 tiles for 2s."; "Role" = "Damage";
     "Targeting" = "Self"; "Targeting Details" = "Circle of 2 tiles around you"; "Cooldown (s)" = 6;
     "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 2; "Hitbox Range" = ""; "Hitbox Angle" = ""; "Hitbox Width" = ""; "Projectile Speed" = ""; "Projectile Size" = "";
     "Pierce" = "No"; "Timing Status" = "Not implemented"; "Timing Bar (s)" = ""; "Timing Zones" = ""; "Timing Notes" = "" },

  (Merge (Merge $none $nohit) @{ "copy" = "E01"; "ID" = "E26"; "Ability" = "Earth Leap"; "Taught By" = "Earth Leap Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "Quake stance: leap where you aim (up to 4 tiles) and crash down, damaging enemies within 1.5 tiles of the landing.";
     "Targeting" = "Ground"; "Targeting Details" = "Leap up to 4 tiles"; "Cooldown (s)" = 5; "Hitbox Shape" = "Leap"; "Hitbox Range" = 4; "Hitbox Radius" = 1.5 }),
  (Merge (Merge $none $nohit) @{ "copy" = "A01"; "ID" = "A24"; "Ability" = "Wind Fists"; "Taught By" = "Wind Fists Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "Gale stance: very quick punches of wind reaching 1.8 tiles."; "Targeting" = "Skillshot"; "Targeting Details" = "Cone in front, 1.8 tiles";
     "Cooldown (s)" = 0.3; "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.8; "Hitbox Angle" = 70 }),
  (Merge (Merge $none $nohit) @{ "copy" = "A01"; "ID" = "A25"; "Ability" = "Airflow"; "Taught By" = "Airflow Scroll"; "Prerequisites" = ""; "Scales With" = "0.6 Phys Atk, 0.4 Magic Def";
     "Effect" = "Gale stance: a constant airflow in front of you while held, pushing enemies back with small damage."; "Targeting" = "Skillshot"; "Targeting Details" = "Line in front, 4 tiles";
     "Cooldown (s)" = 1; "Hitbox Shape" = "Line"; "Hitbox Range" = 4; "Hitbox Width" = 1.2; "Pierce" = "Yes" }),
  (Merge (Merge $none $nohit) @{ "copy" = "A01"; "ID" = "A26"; "Ability" = "Suffocating Grip"; "Taught By" = "Suffocating Grip Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "During Suffocate: hold Square to drain the health of one enemy within 4 tiles into you."; "Targeting" = "Targeted"; "Targeting Details" = "Enemy within 4";
     "Cooldown (s)" = 0.5; "Hitbox Shape" = "Targeted"; "Hitbox Range" = 4 }),
  (Merge (Merge $ult $nohit) @{ "copy" = "E19"; "ID" = "E27"; "Taught By" = "Unbreakable Defense Scroll"; "Prerequisites" = ""; "Scales With" = ""; "Ability" = "Unbreakable Defense"; "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Earth ultimate: for 3 s you take no damage, and half of every hit is thrown back at its attacker." })
)

function Set-Cell($ws, [int]$r, [int]$c, $v) {
  $cell = $ws.Range($ws.Cells.Item($r, $c), $ws.Cells.Item($r, $c))
  if ($v -is [string]) { $cell.Value2 = [string]$v } else { $cell.Value2 = [double]$v }
}
function Col($col, $h) { if ($h -eq "KEY") { $h = $KEY }; if (-not $col.ContainsKey($h)) { throw "No column $h" }; return $col[$h] }

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false
try {
  $wb = $xl.Workbooks.Open($Path)
  $ws = $wb.Worksheets.Item("Abilities")
  $rows = $ws.UsedRange.Rows.Count
  $cols = $ws.UsedRange.Columns.Count
  $col = @{}
  for ($c = 1; $c -le $cols; $c++) { $col[[string]$ws.Cells.Item(1, $c).Text] = $c }
  $rowOf = @{}
  for ($r = 2; $r -le $rows; $r++) { $id = [string]$ws.Cells.Item($r, $col["ID"]).Text; if ($id -ne "") { $rowOf[$id] = $r } }
  foreach ($n in $new) { if ($rowOf.ContainsKey($n["ID"])) { throw "$($n["ID"]) is already in the sheet; nothing changed." } }
  foreach ($k in $edits.Keys) {
    $id = $k.Split("|")[0]
    if (-not $rowOf.ContainsKey($id)) { throw "No row $id" }
    foreach ($h in $edits[$k].Keys) { Set-Cell $ws $rowOf[$id] (Col $col $h) $edits[$k][$h] }
  }
  $next = $rows + 1
  foreach ($n in $new) {
    [void]$ws.Rows.Item($rowOf[$n["copy"]]).Copy()
    [void]$ws.Rows.Item($next).PasteSpecial(-4104)
    $n["KEY"] = "Kit"; $n["Stance"] = ""; $n["Unlock Step"] = ""; $n["Icon"] = ""
    foreach ($h in $n.Keys) {
      if ($h -eq "copy") { continue }
      Set-Cell $ws $next (Col $col $h) $n[$h]
    }
    $next++
  }
  $wb.Save()
  "Edited $($edits.Count) rows; added $($new.Count) (rows $($rows + 1)-$($next - 1))."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
