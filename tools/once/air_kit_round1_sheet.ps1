# One-off (2026-12-01), kept for the record: the Air kit round (user request): Air Step back
# to a dash (3 charges, each back in 3 s), Air Scooter a toggle cancelled by casting, a hit
# or pressing again, Hurricane the Air ultimate, Updraft on Circle's hold.
#   powershell -ExecutionPolicy Bypass -File tools/once/air_kit_round1_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A03" = @{ "Cooldown (s)" = 3; "Targeting Details" = "No target: the way you walk (else the way you face)."; "Effect" = "Dash 1.7 tiles the way you walk, passing through units. 3 charges, each back 3 s after use. Fills a wind charge." };
  "A09" = @{ "Targeting Details" = "No target: you ride where you walk. On L3 / R3 / Shift."; "Effect" = "Toggle: ride a ball of air, a quarter faster than walking, gliding over water and holes and shoving enemies you run into; a wind charge every 2 s. Pressing it again, casting any ability or taking a hit ends the ride." };
  "A15" = @{ "Effect" = "Air ultimate: a 5x5 storm for 6 s: enemies inside are hurt, slowed and shoved. The wind carries fire, water and shots inside it." };
  "A10" = @{ "Effect" = "A tornado for 5 s that catches the enemies it reaches, carries them and hurts them. While it is up, hold the left mouse button and drag to send it along that line (faster the longer the drag)." };
  "A16" = @{ "Effect" = "Air stance, Circle held: throw the nearest enemy into the air for 2 s (stunned, untargetable), then slam it down for damage." };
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
      if (-not $col.ContainsKey($h)) { throw "No column $h. Columns: $($col.Keys -join ', ')" }
      Set-Cell $ws $rowOf[$id] $col[$h] $edits[$id][$h]
    }
  }
  # Hurricane takes the ultimate's timing bar from Tornado (their four timing cells swapped).
  foreach ($h in @("Timing Status", "Timing Bar (s)", "Timing Zones", "Timing Notes")) {
    $a = $ws.Cells.Item($rowOf["A10"], $col[$h]).Value2
    $b = $ws.Cells.Item($rowOf["A15"], $col[$h]).Value2
    Set-Cell $ws $rowOf["A10"] $col[$h] $(if ($null -eq $b) { "" } else { $b })
    Set-Cell $ws $rowOf["A15"] $col[$h] $(if ($null -eq $a) { "" } else { $a })
  }
  $wb.Save()
  "Edited $($edits.Count) abilities."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
