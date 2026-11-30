# One-off (2026-11-30), kept for the record: user requests, Fire kit round 4.
# Burning Ground quicker (4 s) in a plus of 5 tiles; Breath of Fire held; Flame Wheel and Inferno grow.
#   powershell -ExecutionPolicy Bypass -File tools/once/fire_kit_round4_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "F11" = @{ "Targeting Details" = "Self: press to take off, press again to land";
             "Effect" = "Fly (press L3 / Shift; press again to land), a little faster than walking, over rocks, props and water; draws a little mana each second. Landing (or running out of mana) bursts fire around you." };
  "F08" = @{ "Cooldown (s)" = 4; "Targeting Details" = "At the nearest enemy (else 3 tiles the way you walk): a plus of 5 tiles";
             "Effect" = "The ground burns in a plus of 5 tiles (the enemy's tile and the 4 beside it) for 6 s." };
  "F14" = @{ "Targeting Details" = "Held, up to 5 s: a cone at the nearest enemy, else the way you walk";
             "Effect" = "Breathe fire while the button is held (up to 5 s): damage every 0.25 s in a 5-tile cone, Magic Defense -15. Draws mana while it flows." };
  "F10" = @{ "Targeting Details" = "Around you; grows while held (full after 5 s)";
             "Effect" = "A ring of fire around you, larger the longer the button is held (full size after 5 s)." };
  "F16" = @{ "Targeting Details" = "Around you; grows while held (full after 5 s)";
             "Effect" = "A circle of burning ground around you, larger the longer the button is held (full size after 5 s), after a 0.75 s warning." };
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
