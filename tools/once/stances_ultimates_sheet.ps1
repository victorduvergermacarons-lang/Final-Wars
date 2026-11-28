# One-off (2026-11-28), kept for the record: the spreadsheet side of the two
# stances per element and their ultimates (user brief). Through Excel so
# formatting and formulas stay. Run from the project folder:
#   powershell -ExecutionPolicy Bypass -File tools/once/stances_ultimates_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$ult = @{ "Timing Status" = "Generated (AI, not yet confirmed)"; "Timing Bar (s)" = 2; "Timing Zones" = "Tap 0.8" + [char]0x2013 + "1.4; Crit 1.05" + [char]0x2013 + "1.15";
          "Timing Notes" = "Ultimate (template): hold R / R1 for 2 s, then Space / R2 in the green zone." }
$none = @{ "Timing Status" = "Not implemented"; "Timing Bar (s)" = ""; "Timing Zones" = ""; "Timing Notes" = "" }
$nohit = @{ "Hitbox Range" = ""; "Hitbox Angle" = ""; "Hitbox Width" = ""; "Hitbox Radius" = ""; "Projectile Speed" = ""; "Projectile Size" = ""; "Pierce" = "No" }

function Merge($a, $b) { $o = @{}; foreach ($k in $a.Keys) { $o[$k] = $a[$k] }; foreach ($k in $b.Keys) { $o[$k] = $b[$k] }; return $o }

$edits = @{
  # Fire
  "F04" = Merge $none @{ "Cooldown (s)" = 0; "Targeting" = "Self"; "Effect" = "Blaze stance: breathe in fire; your next attack deals +50% damage. No cooldown, no mana." };
  "F09" = @{ "Cooldown (s)" = 1.5; "Effect" = "Blaze stance (Square, placeholder): three-hit combo in front of you; the last hit knocks enemies back 1 tile." };
  "F11" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 1; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Blaze stance: toggle fire jets on or off: +40% speed, and you glide over rivers, water and holes." };
  "F12" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 1; "Targeting" = "Skillshot"; "Hitbox Shape" = "Line"; "Hitbox Range" = 5; "Hitbox Width" = 0.8; "Pierce" = "Yes";
           "Effect" = "Blaze stance: a stream of fire in front of you as long as the button is held (up to 4 s)." };
  "F17" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Targeted"; "Hitbox Shape" = "Targeted"; "Hitbox Range" = 7;
           "Effect" = "Blaze ultimate: lightning strikes the nearest enemy and ricochets to up to 5 more." };
  "F18" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 2.5;
           "Effect" = "Fire ultimate: a fire explosion around you, 2.5 tiles." };
  # Water
  "W23" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 90; "Targeting" = "Self"; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 4;
           "Effect" = "Water ultimate: revive every fallen ally within 4 tiles at 30% health." };
  "W13" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 3;
           "Effect" = "Ice ultimate: freeze every enemy within 3 tiles for 3 s; frozen enemies take 25% more damage." };
  # Earth
  "E10" = Merge (Merge $ult $nohit) @{ "Ability" = "Unbreakable Defense"; "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Earth ultimate: for 3 s you take no damage, and half of every hit is thrown back at its attacker." };
  "E20" = Merge (Merge $ult $nohit) @{ "Ability" = "Seismic Blast"; "Cooldown (s)" = 45; "Targeting" = "Ground"; "Hitbox Shape" = "Tiles"; "Hitbox Range" = 2; "Hitbox Radius" = 1;
           "Effect" = "Quake ultimate: the 9 tiles in front of you heave up and down, damaging and stunning enemies on them for 2 s." };
  "E06" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 8; "Targeting" = "Ground"; "Hitbox Shape" = "Circle"; "Hitbox Range" = 2.5; "Hitbox Radius" = 1.2;
           "Effect" = "Quake stance: the ground opens in front of you; enemies there are stuck for 2 s." };
  "E11" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 8; "Targeting" = "Skillshot"; "Hitbox Shape" = "Cone"; "Hitbox Range" = 5; "Hitbox Angle" = 70;
           "Effect" = "Quake stance: held, a seismic wave in front of you grows wider and longer; enemies caught are damaged and slowed for 3 s." };
  # Air
  "A09" = Merge (Merge $none $nohit) @{ "Cooldown (s)" = 1; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Gale stance: toggle the air scooter: +80% speed, glide over water and holes, a wind charge every 2 s; any hit knocks you off." };
  "A10" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 45; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Air ultimate: a tornado around you for 5 s pulls enemies within 4 tiles toward you and hurts them." };
  "A12" = Merge (Merge $ult $nohit) @{ "Cooldown (s)" = 60; "Targeting" = "Self"; "Hitbox Shape" = "None";
           "Effect" = "Gale ultimate: for 10 s, holding Square drains the health of one enemy into you (Suffocating Grip)." };
  "A13" = @{ "Cooldown (s)" = 5; "Effect" = "Gale stance: spin, damaging and knocking back every adjacent enemy 2 tiles." };
}

$new = @(
  (Merge (Merge $none $nohit) @{ "copy" = "E21"; "ID" = "E22"; "Ability" = "Earth Leap"; "Taught By" = "Earth Leap Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "Quake stance: leap where you aim (up to 4 tiles) and crash down, damaging enemies within 1.5 tiles of the landing.";
     "Targeting" = "Ground"; "Targeting Details" = "Leap up to 4 tiles"; "Cooldown (s)" = 5; "Hitbox Shape" = "Leap"; "Hitbox Range" = 4; "Hitbox Radius" = 1.5 }),
  (Merge (Merge $none $nohit) @{ "copy" = "A01"; "ID" = "A22"; "Ability" = "Wind Fists"; "Taught By" = "Wind Fists Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "Gale stance: very quick punches of wind reaching 1.8 tiles."; "Targeting" = "Skillshot"; "Targeting Details" = "Cone in front, 1.8 tiles";
     "Cooldown (s)" = 0.3; "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.8; "Hitbox Angle" = 70 }),
  (Merge (Merge $none $nohit) @{ "copy" = "A01"; "ID" = "A23"; "Ability" = "Airflow"; "Taught By" = "Airflow Scroll"; "Prerequisites" = ""; "Scales With" = "0.6 Phys Atk, 0.4 Magic Def";
     "Effect" = "Gale stance: a constant airflow in front of you while held, pushing enemies back with small damage."; "Targeting" = "Skillshot"; "Targeting Details" = "Line in front, 4 tiles";
     "Cooldown (s)" = 1; "Hitbox Shape" = "Line"; "Hitbox Range" = 4; "Hitbox Width" = 1.2; "Pierce" = "Yes" }),
  (Merge (Merge $none $nohit) @{ "copy" = "A01"; "ID" = "A24"; "Ability" = "Suffocating Grip"; "Taught By" = "Suffocating Grip Scroll"; "Prerequisites" = ""; "Scales With" = "Phys Atk";
     "Effect" = "During Suffocate: hold Square to drain the health of one enemy within 4 tiles into you."; "Targeting" = "Targeted"; "Targeting Details" = "Enemy within 4";
     "Cooldown (s)" = 0.5; "Hitbox Shape" = "Targeted"; "Hitbox Range" = 4 })
)

function Set-Cell($ws, [int]$r, [int]$c, $v) {
  $cell = $ws.Range($ws.Cells.Item($r, $c), $ws.Cells.Item($r, $c))
  if ($v -is [string]) { $cell.Value2 = [string]$v } else { $cell.Value2 = [double]$v }
}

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
  foreach ($id in $edits.Keys) {
    $r = $rowOf[$id]
    foreach ($h in $edits[$id].Keys) {
      if (-not $col.ContainsKey($h)) { throw "No column $h" }
      Set-Cell $ws $r $col[$h] $edits[$id][$h]
    }
  }
  $next = $rows + 1
  foreach ($n in $new) {
    [void]$ws.Rows.Item($rowOf[$n["copy"]]).Copy()
    [void]$ws.Rows.Item($next).PasteSpecial(-4104)
    foreach ($h in $n.Keys) {
      if ($h -eq "copy") { continue }
      if (-not $col.ContainsKey($h)) { throw "No column $h" }
      Set-Cell $ws $next $col[$h] $n[$h]
    }
    $next++
  }
  $wb.Save()
  "Edited $($edits.Count) abilities; added $($new.Count) (rows $($rows + 1)-$($next - 1))."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
