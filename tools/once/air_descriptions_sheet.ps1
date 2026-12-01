# One-off (2026-12-01), kept for the record: the Air abilities' Effect text brought in line
# with how they play since the air physics (feature/air-physics), so tooltips describe them (and their Targeting Details where they changed).
#   powershell -ExecutionPolicy Bypass -File tools/once/air_descriptions_sheet.ps1 -Path (Resolve-Path design/Ability_Tree.xlsx).Path
param([string]$Path)

$edits = @{
  "A02" = @{ "Targeting Details" = "Held: the gust flows toward your aim for up to 3 s."; "Effect" = "Held: a gust flows from your hands while the button is held (up to 3 s), following your aim. Light damage and interrupts enemy casts. Enemy flame it hits is turned back at its caster." };
  "A03" = @{ "Targeting Details" = "No target: you glide where you walk."; "Effect" = "Glide for 10 s: you ease up to top speed, dash a little each time you change direction, cross holes and drop from any height without falling. Fills a wind charge." };
  "A06" = @{ "Effect" = "A spinning vortex at a point: enemies within 2 tiles are pulled a tile toward its centre and lightly hurt. Enemy flame is drawn round into it and flung back out." };
  "A07" = @{ "Effect" = "Light damage and silence an enemy for 2 s. Starves the fire around it; never hurts or heats allies." };
  "A09" = @{ "Targeting Details" = "No target: you ride where you walk."; "Effect" = "Ride a ball of air for 12 s: it builds speed, sheds some on sharp turns, glides over water and holes and shoves enemies you run into; a wind charge every 2 s. Any hit knocks you off." };
  "A10" = @{ "Targeting Details" = "A point within 6. While it is up, drag it with the left mouse button."; "Effect" = "Air ultimate: a tornado for 5 s that catches the enemies it reaches, carries them and hurts them. While it is up, hold the left mouse button and drag to send it along that line (faster the longer the drag)." };
  "A11" = @{ "Targeting Details" = "An ally within 6 (else the one nearest your aim, else you); an enemy too."; "Effect" = "A sphere of spinning air for 4 s on the ally you target (else the one nearest your aim, else you): enemy shots at it are turned back at their shooter. On an enemy, its own shots are destroyed. Your next cast flings what it caught out all round." };
  "A14" = @{ "Effect" = "Blink to a spot within 7 tiles, ignoring height, with a burst of wind at both ends that lightly hurts and pushes enemies near them." };
  "A15" = @{ "Effect" = "A 5x5 storm for 6 s: enemies inside are hurt, slowed and shoved. The wind carries fire, water and shots inside it." };
  "A17" = @{ "Effect" = "A rolling wall of storm: enemies it passes are hurt and slowed, allies it passes are hasted. Once it is wet it rains, putting out flames." };
  "A18" = @{ "Targeting Details" = "A point within 6: the ring closes there, then enemies within 2 tiles of it are pinned."; "Effect" = "A ring of pressure closes on the aimed point (range 6); then enemies within 2 tiles of it are pinned (stunned, squashed) for 2 s. Water there is pinned too, below your Air Mastery." };
  "A20" = @{ "Effect" = "For 20 s you and your party glide: easing to top speed, dashing on each new direction, crossing holes and dropping from any height without falling." };
  "A21" = @{ "Effect" = "Hurricane upgrade: enemies inside are carried into the eye at its centre, dropped there and stunned." };
  "A22" = @{ "Effect" = "A fast slicing blade of air, range 6: hits the first enemy in its path and cuts enemy water in two." };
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
