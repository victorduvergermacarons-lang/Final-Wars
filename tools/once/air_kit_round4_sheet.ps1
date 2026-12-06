# One-off (2026-12-06), kept for the record: Air kit round 4 (user request): the Gale ultimate (A26)
# renamed Suffocation; Suffocate free of cooldown in its state; Weightless on Air's Cross held (Gale's
# Cross only Wind Walk); Airflow an 8 s cooldown; Tornado shows its path; icons for Wind Fists and Air Blade.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round4_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A26" = @{ "Ability" = "Suffocation"; "Taught By" = "Suffocation Scroll"; "Effect" = "Gale ultimate: for 45 s you enter Suffocation: Square becomes Suffocate (no cooldown, press after press), Triangle Pressure Lock and Circle Stolen Breath; Cross stays Wind Walk." };
  "A12" = @{ "Effect" = "Suffocation state, Square: a 3 s choke on one enemy within 5 tiles: it is stunned and hurt every second. No cooldown during Suffocation: press it again on another enemy, or keep pressing on the same one." };
  "A20" = @{ "Effect" = "Air stance, Cross held (the area shows as a circle round you; holding never sets off Air Step): for 20 s you and your party within 4 tiles glide: easing to top speed, dashing on each new direction, crossing holes and dropping from any height without falling." };
  "A14" = @{ "Effect" = "Gale stance, Cross: Blink to a spot within 7 tiles, ignoring height, with a burst of wind at both ends that lightly hurts and pushes enemies near them." };
  "A25" = @{ "Effect" = "Air stance, Triangle held: A constant airflow in front of you while held (up to 4 s), pushing enemies back with small damage."; "Cooldown (s)" = 8 };
  "A10" = @{ "Effect" = "Gale stance, Circle held (its path shows as a line while held): a tornado starts a tile ahead and travels straight along your aim for 5 s, catching, carrying and hurting enemies; drag it with the mouse to steer it." };
  "A22" = @{ "Icon" = "assets/icons/abilities/A22.png" };
  "A24" = @{ "Icon" = "assets/icons/abilities/A24.png" };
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
