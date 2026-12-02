# One-off (2026-12-02), kept for the record: the user's second round of answers on the Water
# redesign, in design/Ability_Tree.xlsx (the Effect of W20, W31, W33). Then re-import.
#   powershell -ExecutionPolicy Bypass -File tools/once/water_redesign_sheet_2.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$effects = @{
  "W20" = "Water stance (Square hold): 4 water arms rise round you and wait up to 2 min; each strikes once at the nearest enemy within 3 tiles, pushing it back 1 tile and leaving it Wet, then fades. Cast again for 4 more (8 at most); when the 8th arm rises, every arm out gains a second strike, which it keeps even after other arms have faded.";
  "W31" = "Ice stance (Square hold): freeze a Wet enemy within 5 tiles for 2 s: it can't move or act, and the next hit shatters the ice for a set shatter damage, whatever breaks it. It is no longer Wet. A dry enemy is only slowed.";
  "W33" = "Flight (L3 / Shift), a toggle: glide on ice about 20% faster than walking; water under you freezes so you can skate across rivers, but not over obstacles.";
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
  $done = 0
  for ($r = 2; $r -le $rows; $r++) {
    $id = [string]$ws.Cells.Item($r, $col["ID"]).Text
    if ($effects.ContainsKey($id)) { $ws.Cells.Item($r, $col["Effect"]).Value2 = $effects[$id]; $done++ }
  }
  if ($done -ne $effects.Count) { throw "Found $done of $($effects.Count) rows; nothing saved." }
  $wb.Save()
  "Edited $done abilities."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
