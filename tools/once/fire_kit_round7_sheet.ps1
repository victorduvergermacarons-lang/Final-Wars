# One-off (2026-12-05), kept for the record: user requests, Fire kit round 7.
# Flame Wheel: one spin throwing one round of flames, a bigger circle (1.5 -> 2 tiles).
#   powershell -ExecutionPolicy Bypass -File tools/once/fire_kit_round7_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "F10" = @{ "Hitbox Radius" = 2;
             "Targeting Details" = "Around you, up to 2 tiles; grows while held (full after 2.5 s)";
             "Effect" = "One spin throwing a round of flames around you, up to 2 tiles, larger the longer the button is held (full size after 2.5 s)." };
  "F02" = @{ "Effect" = "Flaming kick in front of you (a wide short cone) with a longer step forward; applies a short burn. It ends the Punch, Punch, Kick combo: then 1.5 s before you can punch again." };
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
    foreach ($h in $edits[$id].Keys) {
      if (-not $col.ContainsKey($h)) { throw "No column $h" }
      Set-Cell $ws $rowOf[$id] $col[$h] $edits[$id][$h]
    }
  }
  $wb.Save()
  "Edited $($edits.Count) abilities."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
