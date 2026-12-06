# One-off (2026-12-06), kept for the record: Air kit round 8 (user request): Air Blade a third slower
# and shorter; the Tornado goes as far as it is held; bosses and large enemies stunned, not lifted;
# Wind Walk the way you move, past enemies.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round8_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A22" = @{ "Hitbox Range" = 4; "Projectile Speed" = 12; "Effect" = "Gale stance, Triangle: A slicing blade of air, range 4: hits the first enemy in its path and cuts enemy water in two." };
  "A10" = @{ "Effect" = "Gale stance, Circle held at least 1 s (its path shows while held, growing): a tornado starts a tile ahead and travels straight along your aim, 4 tiles at the shortest hold, its whole 13.5 tiles held 3 s more; enemies it catches are spun 0.8 s and thrown 1.5 tiles out, at most 3 times (bosses and large enemies are stunned 0.4 s instead); drag it with the mouse to steer it." };
  "A16" = @{ "Effect" = "Air stance, Circle held: the target (and enemies beside it) is thrown up for 2 s, stunned, then slammed down. Bosses and large enemies stay on the ground, stunned 1 s." };
  "A14" = @{ "Effect" = "Gale stance, Cross: Blink up to 7 tiles the way you move (else the way you face), through enemies (you land behind one in the way), with a burst of wind at both ends that lightly hurts and pushes enemies near them." };
  "A04" = @{ "Effect" = "Gale stance, Triangle held: A white gust of air flies in a straight line toward where you aim and catches the first enemy it hits: light damage, and the enemy is lifted into the air and rooted for 5 s." };
  "A17" = @{ "Effect" = "Gale stance, Cross held (the ground it sweeps shows while held): A rolling wall of storm: enemies it passes are hurt and slowed, allies it passes are hasted. Once it is wet it rains, putting out flames." };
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
