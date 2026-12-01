# One-off (2026-12-01), kept for the record: Air kit round 2 (user request): Hurricane centred
# on the hero and following him, Tornado sent straight ahead, Gust on Triangle held, Wind Walk /
# Weightless on Gale's Square, the scooter 20% faster; targeted spells need no target.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round2_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A02" = @{ "Effect" = "Air stance, Triangle held: a gust flows from your hands while the button is held (up to 3 s), at the nearest enemy. Light damage and interrupts enemy casts. Enemy flame it hits is turned back at its caster." };
  "A09" = @{ "Effect" = "Toggle: ride a ball of air, half again as fast as walking, standing on the ball, gliding over water and holes and shoving enemies you run into; a wind charge every 2 s. Pressing it again, casting any ability or taking a hit ends the ride." };
  "A10" = @{ "Targeting Details" = "No target: sent straight ahead from you."; "Effect" = "Gale stance, Circle held: a tornado sent straight ahead from you for 5 s, catching, carrying and hurting the enemies it reaches. Hold the left mouse button and drag to steer it." };
  "A14" = @{ "Effect" = "Gale stance, Square: blink to a spot within 7 tiles, ignoring height, with a burst of wind at both ends that lightly hurts and pushes enemies near them." };
  "A15" = @{ "Targeting Details" = "Around you: it follows you."; "Effect" = "Air ultimate: a 5x5 storm around you for 6 s, following you (you stay in its centre): enemies inside are hurt, slowed and shoved. The wind carries fire, water and shots inside it." };
  "A20" = @{ "Effect" = "Gale stance, Square held: for 20 s you and your party glide: easing to top speed, dashing on each new direction, crossing holes and dropping from any height without falling." };
}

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
  foreach ($id in $edits.Keys) {
    foreach ($h in $edits[$id].Keys) { Set-Cell $ws $rowOf[$id] $col[$h] $edits[$id][$h] }
  }
  $wb.Save()
  "Edited $($edits.Count) abilities."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
