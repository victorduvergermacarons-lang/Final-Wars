# One-off (2026-12-02), kept for the record: the Water redesign (design/Water_Stance_Plan.xlsx)
# in design/Ability_Tree.xlsx. Adds W27-W34 (user: "yes, add them") and rewrites the text of the
# reworked abilities that aren't built yet (W11, W17, W19, W20, W21). Built abilities (W09 Frost
# Spikes, the wet / freeze additions) keep their text until their gameplay is built. New rows
# take the Key "Kit" (outside the old 5 x 4 grid) or "Passive". Through Excel so formatting and
# formulas stay. Run from the project folder, then re-import:
#   powershell -ExecutionPolicy Bypass -File tools/once/water_redesign_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$ult = @{ "Timing Status" = "Generated (AI, not yet confirmed)"; "Timing Bar (s)" = 2; "Timing Zones" = "Tap 0.8" + [char]0x2013 + "1.4; Crit 1.05" + [char]0x2013 + "1.15";
          "Timing Notes" = "Ultimate (template): hold R / R1, Space / R2 in the green zone; it goes off when the hold fills." }
$none = @{ "Timing Status" = "Not implemented"; "Timing Bar (s)" = ""; "Timing Zones" = ""; "Timing Notes" = "" }
$nohit = @{ "Hitbox Range" = ""; "Hitbox Angle" = ""; "Hitbox Width" = ""; "Hitbox Radius" = ""; "Projectile Speed" = ""; "Projectile Size" = ""; "Pierce" = "No" }
$blank = @{ "Prerequisites" = ""; "Icon" = ""; "Unlock Step" = ""; "Stance" = ""; "Wheel Slot" = ""; "Manual Aim" = ""; "Notes" = "Water redesign (2026-12-02): see design/Water_Stance_Plan.xlsx." }
function Merge($a, $b) { $o = @{}; foreach ($k in $a.Keys) { $o[$k] = $a[$k] }; foreach ($k in $b.Keys) { $o[$k] = $b[$k] }; return $o }
function NewRow($copy, $fields, $timing = $none) { return Merge (Merge (Merge (Merge $timing $nohit) $blank) @{ "copy" = $copy }) $fields }

$edits = @{
  "W20" = @{ "Ability" = "Octopus Arms"; "Cooldown (s)" = 10; "Notes" = "Water redesign (2026-12-02): Water stance, Square hold.";
             "Effect" = "Water stance (Square hold): 4 water arms rise round you and wait up to 2 min; each strikes once at the nearest enemy within 3 tiles, pushing it back 1 tile and leaving it Wet, then fades. Cast again for 4 more (8 at most); while 8 are out each strikes twice.";
             "Targeting Details" = "Arms round you strike enemies within 3 tiles on their own." };
  "W11" = @{ "Cooldown (s)" = 8; "Notes" = "Water redesign (2026-12-02): Water stance, Triangle held.";
             "Effect" = "Water stance (Triangle held): a high-pressure jet that keeps pushing back the first enemy it hits, up to 4 s, leaving it Wet.";
             "Targeting Details" = "Line of 5 in front, stops at the first enemy; flows while held." };
  "W19" = @{ "Cooldown (s)" = 30; "Notes" = "Water redesign (2026-12-02): Water stance, Cross hold with the Blood scheme.";
             "Effect" = "Water stance, Blood scheme (Cross hold): seize one enemy within 6 tiles for 3 s; it attacks the nearest other enemy within 4 tiles, else runs away from you, taking damage every second.";
             "Targeting Details" = "Enemy within 6." };
  "W17" = @{ "Cooldown (s)" = 25; "Notes" = "Water redesign (2026-12-02): Water stance, Circle hold.";
             "Effect" = "Water stance (Circle hold): a 3x3 rain zone that follows you for 10 s, healing allies inside every second; enemies inside are left Wet.";
             "Targeting Details" = "Centred on you; it follows you." };
  "W21" = @{ "Ability" = "Moon Stance"; "Mastery Required" = "Water Mastery 100"; "Notes" = "Water redesign (2026-12-02): the Moon scheme (was Full Moon).";
             "Effect" = "Passive, Moon scheme: healing, shields, slows and freeze length +20% in both stances; the Water stance's Cross hold is Water Blessing and its ultimate Tidal Resurgence. Chosen out of combat.";
             "Targeting Details" = "Always on while chosen." };
}

$new = @(
  (NewRow "W25" @{ "ID" = "W27"; "Ability" = "Water Dash"; "Branch" = "Currents"; "Tier" = 1; "Mastery Required" = "Water Mastery 0"; "Role" = "Mobility";
     "Taught By" = "Water Dash Scroll"; "Scales With" = ""; "Targeting" = "Ground"; "Targeting Details" = "Dash up to 3 tiles the way you walk"; "Cooldown (s)" = 4;
     "Effect" = "Water stance (Cross): ride a wave 3 tiles the way you walk, through enemies; the enemies crossed are left Wet.";
     "Hitbox Shape" = "Dash"; "Hitbox Range" = 3; "Hitbox Width" = 0.6; "KEY" = "Kit" }),
  (NewRow "W26" @{ "ID" = "W28"; "Ability" = "Water Blessing"; "Branch" = "Blessings"; "Tier" = 2; "Mastery Required" = "Water Mastery 100"; "Role" = "Party shield";
     "Taught By" = "Water Blessing Scroll"; "Scales With" = "Water Mastery, 0.45 Magic Atk, 0.55 Phys Def"; "Targeting" = "Self"; "Targeting Details" = "You and allies within 4 tiles"; "Cooldown (s)" = 25;
     "Effect" = "Water stance, Moon scheme (Cross hold): you and every ally within 4 tiles gain a water shield for 10 s, as strong as your rope's water.";
     "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 4; "KEY" = "Kit" }),
  (NewRow "W23" @{ "ID" = "W29"; "Ability" = "Life Extraction"; "Branch" = "Currents"; "Tier" = 5; "Mastery Required" = "Water Mastery 550"; "Role" = "Ultimate / Drain";
     "Taught By" = "Life Extraction Codex"; "Scales With" = "Water Mastery, Magic Atk"; "Targeting" = "Self"; "Targeting Details" = "Circle of 4 around you"; "Cooldown (s)" = 90;
     "Effect" = "Water ultimate, Blood scheme: drains a large share of the health of every enemy within 4 tiles over 3 s; the ground loses its colour and your Water Pouch fills up.";
     "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 4; "KEY" = "Kit" } $ult),
  (NewRow "W26" @{ "ID" = "W30"; "Ability" = "Ice Punch"; "Branch" = "Ice"; "Tier" = 1; "Mastery Required" = "Water Mastery 0"; "Role" = "Damage";
     "Taught By" = "Ice Knuckles Scroll"; "Scales With" = "Water Mastery, Magic Atk"; "Targeting" = "Skillshot"; "Targeting Details" = "Cone in front, 1.4 tiles"; "Cooldown (s)" = 0.4;
     "Effect" = "Ice stance (Square): ice knuckles, a quick punch at the enemies just in front.";
     "Hitbox Shape" = "Cone"; "Hitbox Range" = 1.4; "Hitbox Angle" = 90; "KEY" = "Kit" }),
  (NewRow "W26" @{ "ID" = "W31"; "Ability" = "Freeze"; "Branch" = "Ice"; "Tier" = 2; "Mastery Required" = "Water Mastery 100"; "Role" = "CC";
     "Taught By" = "Freeze Scroll"; "Scales With" = "Water Mastery, Magic Atk"; "Targeting" = "Targeted"; "Targeting Details" = "Enemy within 5"; "Cooldown (s)" = 8;
     "Effect" = "Ice stance (Square hold): freeze a Wet enemy within 5 tiles for 2 s: it can't move or act, and the next hit shatters the ice for one big hit. It is no longer Wet. A dry enemy is only slowed.";
     "Hitbox Shape" = "Targeted"; "Hitbox Range" = 5; "KEY" = "Kit" }),
  (NewRow "W26" @{ "ID" = "W32"; "Ability" = "Frost Breath"; "Branch" = "Ice"; "Tier" = 2; "Mastery Required" = "Water Mastery 100"; "Role" = "Damage / CC";
     "Taught By" = "Frost Breath Scroll"; "Scales With" = "Water Mastery, Magic Atk"; "Targeting" = "Skillshot"; "Targeting Details" = "Cone in front, 4 tiles, while held"; "Cooldown (s)" = 10;
     "Effect" = "Ice stance (Triangle held): up to 3 s, a 4-tile cone of frost: light damage, slows, and freezes Wet enemies it keeps in the cone for 1 s.";
     "Hitbox Shape" = "Cone"; "Hitbox Range" = 4; "Hitbox Angle" = 60; "KEY" = "Kit" }),
  (NewRow "W26" @{ "ID" = "W33"; "Ability" = "Ice Skating"; "Branch" = "Ice"; "Tier" = 1; "Mastery Required" = "Water Mastery 0"; "Role" = "Mobility";
     "Taught By" = "Ice Skates Scroll"; "Scales With" = ""; "Targeting" = "Self"; "Targeting Details" = "Toggle (flight button)"; "Cooldown (s)" = 2;
     "Effect" = "Flight (L3 / Shift), a toggle: glide on ice about 20% faster than walking; water under you freezes so you can skate across rivers.";
     "Hitbox Shape" = "None"; "KEY" = "Kit" }),
  (NewRow "W21" @{ "ID" = "W34"; "Ability" = "Blood Stance"; "Branch" = "Blessings"; "Tier" = 2; "Mastery Required" = "Water Mastery 100"; "Role" = "Passive";
     "Taught By" = "Blood Moon Codex"; "Scales With" = "Water Mastery, Magic Atk"; "Targeting" = "Self"; "Targeting Details" = "Always on while chosen."; "Cooldown (s)" = 0;
     "Effect" = "Passive, Blood scheme: damage +20% in both stances; the Water stance's Cross hold is Bloodbending and its ultimate Life Extraction. Chosen out of combat.";
     "Hitbox Shape" = "None"; "KEY" = "Passive" })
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
  $keyCol = 0
  foreach ($k in $col.Keys) { if ($k -like "Key (stance*") { $keyCol = $col[$k] } }
  if ($keyCol -eq 0) { throw "No Key column" }
  $rowOf = @{}
  for ($r = 2; $r -le $rows; $r++) { $id = [string]$ws.Cells.Item($r, $col["ID"]).Text; if ($id -ne "") { $rowOf[$id] = $r } }
  foreach ($n in $new) { if ($rowOf.ContainsKey($n["ID"])) { throw "$($n["ID"]) is already in the sheet; nothing changed." } }
  $last = 1
  foreach ($r in $rowOf.Values) { if ($r -gt $last) { $last = $r } }
  foreach ($id in $edits.Keys) {
    foreach ($h in $edits[$id].Keys) {
      if (-not $col.ContainsKey($h)) { throw "No column $h" }
      Set-Cell $ws $rowOf[$id] $col[$h] $edits[$id][$h]
    }
  }
  $next = $last + 1
  foreach ($n in $new) {
    [void]$ws.Rows.Item($rowOf[$n["copy"]]).Copy()
    [void]$ws.Rows.Item($next).PasteSpecial(-4104)
    foreach ($h in $n.Keys) {
      if ($h -eq "copy") { continue }
      if ($h -eq "KEY") { Set-Cell $ws $next $keyCol $n[$h]; continue }
      if (-not $col.ContainsKey($h)) { throw "No column $h" }
      Set-Cell $ws $next $col[$h] $n[$h]
    }
    $next++
  }
  $wb.Save()
  "Edited $($edits.Count) abilities; added $($new.Count) (rows $($last + 1)-$($next - 1))."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
