# One-off (2026-12-06), kept for the record: Air kit round 7 (user request): Hurricane 3 s; Weightless
# hovers over rivers and gaps; the Tornado catches an enemy 3 times at most.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round7_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A15" = @{ "Effect" = "Air ultimate: a 5x5 storm around you for 3 s, following you (you stay in its centre): enemies inside are hurt, slowed and shoved. The wind carries fire, water and shots inside it." };
  "A10" = @{ "Effect" = "Gale stance, Circle held (its path shows as a line while held): a tornado starts a tile ahead and travels straight along your aim for 5 s, hurting enemies it catches: each is spun 0.8 s and thrown 1.5 tiles out, at most 3 times; drag it with the mouse to steer it." };
  "A20" = @{ "Effect" = "Air stance, Cross held a full 4 s (shown blue round you; let go earlier and nothing happens): for 10 s you and your party within 4 tiles glide: easing to top speed, dashing on each new direction, hovering over rivers and gaps (not walls) and dropping from any height without falling." };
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
