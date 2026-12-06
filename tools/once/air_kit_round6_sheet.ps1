# One-off (2026-12-06), kept for the record: Air kit round 6 (user request): Vortex pulls three times;
# Air Blast knocks back 2; Weightless only at a full 4 s hold, 10 s; Tornado and Pressure Lock cooldowns
# halved; Suffocate held to drain (10% back); Suffocation 30 s.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round6_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A06" = @{ "Effect" = "Air and Gale stances, Square held: A spinning vortex at the aimed point (within 7 tiles): enemies within 2.5 tiles are pulled a tile toward its centre three times, 0.8 s apart, each pull hurting a little more (x1, x1.25, x1.5). Enemy flame is drawn round into it and flung back out." };
  "A05" = @{ "Effect" = "Air stance, Triangle: A blast of air: light damage, knocks the enemy back 2 tiles (+25 damage if it hits a wall)." };
  "A20" = @{ "Effect" = "Air stance, Cross held a full 4 s (shown blue round you; let go earlier and nothing happens): for 10 s you and your party within 4 tiles glide: easing to top speed, dashing on each new direction, crossing holes and dropping from any height without falling." };
  "A10" = @{ "Cooldown (s)" = 22.5 };
  "A18" = @{ "Cooldown (s)" = 8.75 };
  "A12" = @{ "Effect" = "Suffocation state, Square held: draws the breath out of one enemy within 5 tiles while held: damage every 0.5 s, a tenth of it healing you. No cooldown and no mana in Suffocation."; "Targeting Details" = "One enemy within 5 tiles (the one nearest your aim); held up to 30 s." };
  "A26" = @{ "Effect" = "Gale ultimate: for 30 s you enter Suffocation: Square held drains an enemy (Suffocate), Triangle is Pressure Lock; Circle stays Cyclone Spin, Cross Wind Walk." };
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
