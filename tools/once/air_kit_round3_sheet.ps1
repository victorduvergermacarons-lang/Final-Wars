# One-off (2026-12-06), kept for the record: Air kit round 3 (user request): Storm Front on Air's
# Square held, Airflow on Air's Triangle held (Gust off), Gale: Wind Fists / hold Vortex, Air Blade /
# hold Wind Snare, Wind Walk / hold Weightless on Cross; Suffocating Grip (A26) is the Gale ultimate,
# a 45 s Suffocation state (Suffocate, Pressure Lock, Stolen Breath); Suffocate a 12 s ability.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round3_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A14" = @{ "Effect" = "Gale stance, Cross: Blink to a spot within 7 tiles, ignoring height, with a burst of wind at both ends that lightly hurts and pushes enemies near them." };
  "A20" = @{ "Effect" = "Gale stance, Cross held (the area shows as a circle round you): for 20 s you and your party within 4 tiles glide: easing to top speed, dashing on each new direction, crossing holes and dropping from any height without falling." };
  "A06" = @{ "Effect" = "Gale stance, Square held: A spinning vortex at a point: enemies within 2 tiles are pulled a tile toward its centre and lightly hurt. Enemy flame is drawn round into it and flung back out." };
  "A17" = @{ "Effect" = "Air stance, Square held: A rolling wall of storm: enemies it passes are hurt and slowed, allies it passes are hasted. Once it is wet it rains, putting out flames." };
  "A04" = @{ "Effect" = "Gale stance, Triangle held: A gust flies in a straight line toward where you aim and catches the first enemy it hits: light damage, and the enemy is lifted into the air and rooted for 5s." };
  "A22" = @{ "Effect" = "Gale stance, Triangle: A fast slicing blade of air, range 6: hits the first enemy in its path and cuts enemy water in two." };
  "A25" = @{ "Effect" = "Air stance, Triangle held: A constant airflow in front of you while held, pushing enemies back with small damage." };
  "A18" = @{ "Effect" = "Suffocation state, Triangle: A ring of pressure closes on the aimed point (range 6); then enemies within 2 tiles of it are pinned (stunned, squashed) for 2 s. Water there is pinned too, below your Air Mastery." };
  "A07" = @{ "Effect" = "Suffocation state, Circle: Light damage and silence an enemy for 2 s. Starves the fire around it; never hurts or heats allies." };
  "A24" = @{ "Effect" = "Air and Gale stances, Square: Very quick punches of wind reaching 1.8 tiles." };
  "A12" = @{ "Effect" = "Suffocation state, Square: a 3 s choke on one enemy within 5 tiles: it is stunned and hurt every second."; "Targeting" = "Targeted"; "Cooldown (s)" = 12 };
  "A26" = @{ "Effect" = "Gale ultimate: for 45 s you enter Suffocation: Square becomes Suffocate, Triangle Pressure Lock and Circle Stolen Breath; Cross stays Wind Walk / Weightless."; "Targeting" = "Self"; "Targeting Details" = "You."; "Cooldown (s)" = 60; "Hitbox Shape" = "None"; "Hitbox Range" = ""; "Timing Status" = "Generated (AI, not yet confirmed)"; "Timing Bar (s)" = 2; "Timing Zones" = "Tap 0.8–1.4; Crit 1.05–1.15"; "Timing Notes" = "Ultimate (template): hold R / R1 for 2 s, then Space / R2 in the green zone." };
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
