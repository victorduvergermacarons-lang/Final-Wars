# One-off (2026-11-29), kept for the record: user requests after the fire / water merge.
# Air Step a third as long (5 -> 1.7 tiles). Through Excel so formatting and formulas stay.
# Second round (same day): Air Step 3 charges of 2 s; Flame Dash 2/3 as long (6 -> 4);
# Combustion Blast 30% smaller (2.5 -> 1.75); Air Blast half the area.
#   powershell -ExecutionPolicy Bypass -File tools/once/kit_tweaks_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A03" = @{ "Hitbox Range" = 1.7; "Targeting Details" = "Dash up to 1.7 tiles where you walk"; "Cooldown (s)" = 2;
             "Effect" = "Short dash (1.7 tiles) where you walk that glides over gaps. 3 charges, each back 2 s after use. Each dash fills a wind charge (up to 3), spent by Air Palm and Air Blast." };
  "F05" = @{ "Hitbox Range" = 4; "Targeting Details" = "Dash where you walk: 1.3 tiles on a tap, up to 4 held";
             "Effect" = "Dash where you walk, leaving burning ground: 1.3 tiles on a tap, up to 4 the longer you hold." };
  "F18" = @{ "Hitbox Radius" = 1.75; "Effect" = "Fire ultimate: a fire explosion around you, 1.75 tiles." };
  "A05" = @{ "Projectile Size" = 0.175;
             "Effect" = "A gust of wind flying up to 5 tiles that knocks the first enemy back 3 tiles; bonus damage if it hits a wall or ledge. Spends wind charges for more." };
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
