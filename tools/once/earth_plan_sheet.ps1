# One-off (2026-12-12), kept for the record: the user's Earth stance plan (design/Earth_Stance_Plan.xlsx)
# built on the Earth stance: Stone Fist on Square (no weapon), held Stone Punch (new, E28), Rock Throw a
# straight throw, held Boulder Crush, Stone Skin a stacking shield that taunts, held Seismic Shout, a
# 3-high Raise Pillar, held Protection Wall (was Earth Wall), and the Earth Shield ultimate (was
# Unbreakable Defense).
#   powershell -ExecutionPolicy Bypass -File tools/once/earth_plan_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)
$KEY = 'Key (stance ' + [char]0x2192 + ' branch)' # (no arrow in this file: PowerShell 5 reads it as ANSI)

$edits = [ordered]@{
  "E25" = [ordered]@{ "Effect" = "Earth and Quake stances, Square: a slow, heavy punch in front of you. Punching your own pillar slides it 5 tiles, hitting what it meets.";
    "Cooldown (s)" = 1.2; "Wheel Slot" = "X"; "Notes" = "The Earth stance's Square since 2026-12-12 (no weapon there any more)." };
  "E01" = [ordered]@{ "Effect" = "Earth stance, Triangle: hurl a rock in a straight line, range 6; it breaks on the first enemy it hits.";
    "Targeting Details" = "A straight line toward where you aim; the rock stops and breaks at the first enemy.";
    "Hitbox Shape" = "Projectile"; "Hitbox Radius" = ""; "Projectile Speed" = 14; "Projectile Size" = 0.35; "Pierce" = "No";
    "Timing Bar (s)" = "none"; "Timing Zones" = ""; "Timing Notes" = "No bar since 2026-12-12: a straight throw on a tap." };
  "E23" = [ordered]@{ "Effect" = "Earth stance, Triangle held: a boulder grows the longer you hold, then hovers over the nearest enemy, following it, and slams down 1 s later: heavy damage and a 3 s stun to everyone under it. The area grows with the hold.";
    "Targeting Details" = "The nearest enemy within 6 (else where you aim); the boulder follows it until it falls.";
    "Prerequisites" = [string][char]0x2014; "Cooldown (s)" = 12; "Hitbox Range" = 6; "Hitbox Radius" = 1.5;
    "Timing Status" = "Generated (AI, not yet confirmed)"; "Timing Bar (s)" = "none"; "Timing Notes" = "No bar: a held throw."; $KEY = "4 " + [char]0x2192 + " 2" };
  "E02" = [ordered]@{ "Effect" = "Earth stance, Cross: a stone shield worth 20% of your max health, for 10 s; taps stack it up to 3 times (60%). An enemy whose hit lands on the shield is taunted onto you.";
    "Role" = "Self shield"; "Notes" = "No defense bonus since 2026-12-12: the shield is the protection." };
  "E04" = [ordered]@{ "Ability" = "Seismic Shout"; "Effect" = "Earth stance, Cross held: a shout that taunts every enemy within 6 tiles for 10 s (its area shows in red while held). No damage.";
    "Targeting Details" = "Every enemy within 6 tiles of you."; "Cooldown (s)" = 15; "Hitbox Radius" = 6; $KEY = "Kit"; "Notes" = "Was Seismic Stomp (taunt and light damage on the tiles around you)." };
  "E03" = [ordered]@{ "Effect" = "Earth stance, Circle: a stone pillar 3 levels high rises on the tile in front of you for 15 s, hurting enemies it lifts. A Stone Fist or a Stone Punch pushes it.";
    "Targeting Details" = "The tile in front of you. Any unit on it is lifted with the tile." };
  "E05" = [ordered]@{ "Ability" = "Protection Wall"; "Effect" = "Earth stance, Circle held: a 3-tile stone wall, 3 levels high, rises in a line one tile in front of you for 12 s, hurting enemies on it; you and every ally in the 3x3 area behind it get a stone shield worth 20% of max health. A Stone Punch pushes it as one piece.";
    "Targeting Details" = "Crosswise to where you face, one tile ahead; the shield covers the 3x3 tiles behind it.";
    "Prerequisites" = [string][char]0x2014; "Hitbox Range" = 2; $KEY = "4 " + [char]0x2192 + " 3"; "Notes" = "Was Earth Wall (+2 height and a trench)." };
  "E27" = [ordered]@{ "Ability" = "Earth Shield"; "Effect" = "Earth ultimate: three stone shields (20% of max health each) on you and two on every ally within 4 tiles, for 10 s. While a shield holds on you, enemies whose attacks hit you take damage back.";
    "Targeting Details" = "You and every ally within 4 tiles."; "Hitbox Shape" = "Self Circle"; "Hitbox Radius" = 4; "Notes" = "Was Unbreakable Defense (3 s immune, half of each hit thrown back)." };
}

$edits["E20"] = [ordered]@{ "Prerequisites" = "Protection Wall" } # it named Earth Wall

$newRow = [ordered]@{
  "ID" = "E28"; "Tree" = "Earth"; "Branch" = "Seismic"; "Tier" = 1; "Ability" = "Stone Punch"; "Role" = "Damage";
  "Prerequisites" = [string][char]0x2014; "Item Type" = "Scroll"; "Taught By" = "Stone Punch Scroll"; "Scales With" = "Phys Atk";
  "Effect" = "Earth stance, Square held: a punch that hits an area in front of you; a pillar or wall in it is pushed 3 tiles the way you punch, hurting and knocking back the enemies it hits.";
  "Targeting" = "Skillshot"; "Targeting Details" = "Cone in front, 2 tiles, 120 degrees."; "Cooldown (s)" = 4;
  "Mastery on Learn" = 5; "Mastery per Use" = 0.2; "Mastery Cap" = 50;
  "Mastery Contribution" = "+5 Earth Mastery when learned, +0.2 per use vs. enemies near your level, up to 50";
  "Notes" = "NEW (2026-12-12): the user's Earth stance plan."; "Timing Status" = "Generated (AI, not yet confirmed)";
  "Timing Bar (s)" = "none"; "Timing Notes" = "No bar: a held punch."; "Hitbox Shape" = "Cone"; "Hitbox Range" = 2;
  "Hitbox Angle" = 120; "Pierce" = "No"; "Cast Move Speed (%)" = 0; $KEY = "Kit";
  "Icon" = "assets/icons/abilities/E28.png"; "Wheel Slot" = "X"; "Manual Aim" = "Yes"
}

function Set-Cell($ws, [int]$r, [int]$c, $v) {
  $cell = $ws.Cells.Item($r, $c)
  if ($v -is [string]) { $cell.NumberFormat = "@"; $cell.Value2 = [string]$v; if ($v -eq "") { $cell.ClearContents() | Out-Null } }
  else { $cell.Value2 = [double]$v }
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
  foreach ($id in $edits.Keys) {
    if (-not $rowOf.ContainsKey($id)) { throw "No row for $id" }
    foreach ($h in $edits[$id].Keys) {
      if (-not $col.ContainsKey($h)) { throw "No column $h" }
      Set-Cell $ws $rowOf[$id] $col[$h] $edits[$id][$h]
    }
  }
  if (-not $rowOf.ContainsKey("E28")) {
    $src = $rowOf["E25"]
    $r = $rows + 1
    $ws.Rows.Item($src).Copy($ws.Rows.Item($r)) | Out-Null # the formats and the Mastery Required formula
    for ($c = 1; $c -le $cols; $c++) {
      $h = [string]$ws.Cells.Item(1, $c).Text
      if ($h -ne "Mastery Required") { $ws.Cells.Item($r, $c).ClearContents() | Out-Null }
    }
    foreach ($h in $newRow.Keys) { Set-Cell $ws $r $col[$h] $newRow[$h] }
    "Added E28 at row $r."
  }
  $wb.Save()
  "Edited $($edits.Count) abilities."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
