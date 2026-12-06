# One-off (2026-12-06), kept for the record: Air kit round 5 (user request): Vortex on Square held in
# both stances, Storm Front on Wind Walk held, Weightless held 4 s; Suffocate a drain on each press;
# Pressure Lock's cooldown halved; Cyclone Spin on Circle in the Suffocation state (Stolen Breath off).
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round5_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A06" = @{ "Effect" = "Air and Gale stances, Square held: A spinning vortex a tile ahead: enemies within 2 tiles are pulled a tile toward its centre and lightly hurt. Enemy flame is drawn round into it and flung back out." };
  "A17" = @{ "Effect" = "Gale stance, Cross held: A rolling wall of storm: enemies it passes are hurt and slowed, allies it passes are hasted. Once it is wet it rains, putting out flames." };
  "A20" = @{ "Effect" = "Air stance, Cross held 4 s (the area shows blue round you; holding never sets off Air Step): for 20 s you and your party within 4 tiles glide: easing to top speed, dashing on each new direction, crossing holes and dropping from any height without falling." };
  "A12" = @{ "Effect" = "Suffocation state, Square: each press draws the breath out of one enemy within 5 tiles: light damage, all of it healing you. No cooldown and no mana: keep pressing to keep draining."; "Targeting Details" = "One enemy within 5 tiles (the one nearest your aim)." };
  "A18" = @{ "Cooldown (s)" = 17.5 };
  "A26" = @{ "Effect" = "Gale ultimate: for 45 s you enter Suffocation: Square becomes Suffocate (a drain on each press, no cooldown), Triangle Pressure Lock; Circle stays Cyclone Spin (every enemy round you knocked back), Cross Wind Walk." };
  "A13" = @{ "Effect" = "Gale stance, Circle (also in Suffocation): spin, damaging and knocking back every enemy round you 2 tiles." };
  "A07" = @{ "Effect" = "Not on a button (Test grid): Light damage and silence an enemy for 2 s. Starves the fire around it; never hurts or heats allies." };
  "A24" = @{ "Effect" = "Air and Gale stances, Square: very quick punches of wind reaching 1.8 tiles, each a fifth of Fire Punch's damage, with a puff of air." };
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
