# Writes design/Controls.xlsx: every control and the ability each button triggers, per
# element and stance, and every built ability of each element with where it sits (or
# "not on a button": the Testers' grid only, 2026-12-01), read from content/kits/element_kits.json (the game's own data) and
# the ability names in content/tree/ability_tree.json. Run it again after changing the
# kits; never edit the sheet by hand. Needs Excel (COM).
#   powershell -ExecutionPolicy Bypass -File tools/write_controls_sheet.ps1
param([string]$Out = "design/Controls.xlsx")

$root = Split-Path -Parent $PSScriptRoot
$kits = Get-Content -Raw -Encoding UTF8 (Join-Path $root "content/kits/element_kits.json") | ConvertFrom-Json
$tree = Get-Content -Raw -Encoding UTF8 (Join-Path $root "content/tree/ability_tree.json") | ConvertFrom-Json
$names = @{}
foreach ($a in $tree.abilities) { $names[[string]$a.id] = [string]$a.name }
function N($id) { if ($names.ContainsKey([string]$id)) { "$($names[[string]$id]) ($id)" } else { [string]$id } }

# Each wheel button: PlayStation, Xbox, keyboard / mouse (input/input_actions.gd).
$buttons = [ordered]@{
  "X" = @("Square", "X", "Left click");
  "Y" = @("Triangle", "Y", "Right click");
  "A" = @("Cross", "A", "Q");
  "B" = @("Circle", "B", "F");
}
$holdElem = $kits.hold_seconds.element
$holdWeapon = $kits.hold_seconds.weapon

# What a button entry does: [press, hold, notes].
function Describe($e) {
  $press = ""; $hold = ""; $notes = @()
  if (@($e.PSObject.Properties).Count -eq 0) { return @("(nothing: left empty)", "", "") }
  if ($e.combo) { $press = (($e.combo | ForEach-Object { $names[[string]$_] }) -join ", ") + " (presses in a row)"
                  $notes += "combo: " + (($e.combo | ForEach-Object { [string]$_ }) -join ", ") + "; resets after $($kits.combo_reset_seconds) s" }
  if ($e.tap) { $press = N $e.tap }
  $secs = $holdElem
  if ($e.seconds) { $secs = $e.seconds }
  if ($e.hold) { $hold = (N $e.hold) + " (held $secs s; area grows, let go early: smaller)" }
  if ($e.grow) { $press = N $e.grow; $hold = "same, growing the longer it is held (full after $secs s)" }
  if ($e.held -and $e.tap) { $hold = (N $e.held) + " flows while held (let go: stops)" }
  elseif ($e.held) { $press = N $e.held; $hold = "flows while held (let go: stops)" }
  foreach ($k in @("tap_aim", "hold_aim", "held_aim")) {
    $v = $e.$k
    if ($v -eq "enemy") { $notes += ($k -replace "_aim", "") + ": at the nearest enemy, else the way you walk" }
    elseif ($v -eq "self") { $notes += ($k -replace "_aim", "") + ": around you" }
  }
  if ($e.charge) { $press = N $e.charge; $hold = "held: charges, let go to cast (longer = stronger)" }
  if ($e.in_front) { $notes += "aimed at the tile(s) in front" }
  if ($e.forward) { $notes += "landing moves forward while held" }
  if ($e.while_buff) { foreach ($p in $e.while_buff.PSObject.Properties) { $notes += "while $($p.Name) is on: $(N $p.Value.held) (held)" } }
  return @($press, $hold, ($notes -join "; "))
}

$general = @(
  @("Move", "Left stick", "Left stick", "WASD", "Any angle; speed follows the push"),
  @("Aim", "Right stick (or Auto-lock)", "Right stick", "Mouse", "Gameplay test tab: Controller aim"),
  @("Switch stance", "R1 (tap)", "RB (tap)", "R (tap)", "Cycles the element's stances (Testers: + Test)"),
  @("Ultimate", "R1 (hold)", "RB (hold)", "R (hold)", "Held past a tap, the ultimate's timing bar runs (play it on R2 / Space); it goes off when the hold fills; let go early: cancelled"),
  @("Timing bar (tap / hold)", "R2", "RT", "Space", "Ultimates' bars; Water Whip: call the water back"),
  @("Flight (toggle)", "L3", "LS", "Shift", "Fire: Jet Propulsion; Air: Air Scooter. Press to start, again to stop"),
  @("Next passive", "R3", "RS", "G", "Fire: Scorch / Overheat (or click it under the wheel); Air: no passives, so it toggles Air Scooter too"),
  @("Talk, use, pick up; release when dead", "L1 (Square out of combat)", "LB", "E", ""),
  @("Next target", "L2, D-pad right", "LT, D-pad right", "Tab", ""),
  @("Clear target, cancel aim", "D-pad left", "D-pad left", "Esc", ""),
  @("Health / mana potion", "D-pad up / down", "D-pad up / down", "1 / 2", ""),
  @("Menu book (inventory)", "Share / touchpad", "View", "B (C, L, T, P)", ""),
  @("Escape menu, cancel cast", "Options", "Menu", "Esc", "")
)

$rows = @()
foreach ($el in $kits.elements.PSObject.Properties) {
  $kit = $el.Value
  $element = (Get-Culture).TextInfo.ToTitleCase($el.Name)
  foreach ($mode in $kit.modes) {
    $m = $kit.$mode
    foreach ($b in $buttons.Keys) {
      $e = $m.$b
      if ($null -eq $e) {
        if ($b -eq "X") { $rows += ,@($element, $mode, $b, "Weapon in hand (Sword: Slash, Bow: Quick Shot, Hammer: Smash)", "Sword: Lunge, Bow: Aimed Shot, Hammer: Ground Slam (held $holdWeapon s)", "no weapon: the wheel's own slot") }
        continue
      }
      $d = Describe $e
      $rows += ,@($element, $mode, $b, $d[0], $d[1], $d[2])
    }
    if ($m.ultimate) { $rows += ,@($element, $mode, "Ultimate", (N $m.ultimate), "", "hold R1 / RB / R: its timing bar runs (R2 / Space), it goes off when the hold fills") }
  }
  if ($kit.flight) { $rows += ,@($element, "every stance", "Flight", (N $kit.flight), "press to start, press again to stop", "L3 / LS / Shift" + $(if ($kit.passives) { "" } else { " (and R3 / RS / G)" })) }
  if ($kit.passives) { $rows += ,@($element, "every stance", "Passive", (($kit.passives | ForEach-Object { N $_ }) -join " or "), "", "one at a time, applied by every hit of the element's abilities; R3 / RS / G or click under the wheel") }
  $rows += ,@($element, $kits.test_stance, "Grid", "every built ability of the element", "", "Testers only: click a square (aims at the nearest enemy)")
}

# Where each ability sits: id -> places ("Air stance: Circle hold").
$label = @{ "X" = "Square"; "Y" = "Triangle"; "A" = "Cross"; "B" = "Circle" }
$where = @{}
function Put($id, $place) { if (-not $id) { return }; $k = [string]$id; if (-not $where.ContainsKey($k)) { $where[$k] = @() }; $where[$k] += $place }
foreach ($el in $kits.elements.PSObject.Properties) {
  $kit = $el.Value
  foreach ($mode in $kit.modes) {
    $m = $kit.$mode
    foreach ($b in $buttons.Keys) {
      $e = $m.$b
      if ($null -eq $e) { continue }
      $at = "$mode stance: $($label[$b])"
      Put $e.tap "$at"; Put $e.hold "$at hold"; Put $e.held "$at held"; Put $e.grow "$at"; Put $e.charge "$at"
      if ($e.combo) { foreach ($c in $e.combo) { Put $c "$at (combo)" } }
      if ($e.while_buff) { foreach ($p in $e.while_buff.PSObject.Properties) { Put $p.Value.held "$at while $($p.Name)" } }
    }
    Put $m.ultimate "$mode stance: Ultimate"
  }
  Put $kit.flight "Flight (every stance)"
  if ($kit.passives) { foreach ($p in $kit.passives) { Put $p "Passive (every stance)" } }
}
$behaviors = Join-Path $root "content/tree/behaviors"
$abilityRows = @()
foreach ($tr in @("Fire", "Water", "Earth", "Air")) {
  $on = @(); $off = @()
  foreach ($a in ($tree.abilities | Where-Object { $_.tree -eq $tr } | Sort-Object tier, id)) {
    if (-not (Test-Path (Join-Path $behaviors "$($a.id).tres"))) { continue } # not built
    $kind = if ($a.passive) { "passive" } else { "" }
    $id = [string]$a.id
    if ($where.ContainsKey($id)) { $on += ,@($tr, ($where[$id] -join "; "), $id, [string]$a.name, [string]$a.tier, [string]$a.cooldown, [string]$a.effect) }
    else { $off += ,@($tr, $(if ($kind) { "Not on a button (passive)" } else { "Not on a button" }), $id, [string]$a.name, [string]$a.tier, [string]$a.cooldown, [string]$a.effect) }
  }
  $abilityRows += $on | Sort-Object { $_[1] }
  $abilityRows += $off
}

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false
try {
  $wb = $xl.Workbooks.Add()
  while ($wb.Worksheets.Count -gt 1) { $wb.Worksheets.Item($wb.Worksheets.Count).Delete() }
  $ws = $wb.Worksheets.Item(1)
  $ws.Name = "Element buttons"
  $head = @("Element", "Stance", "Button", "Press", "Hold", "Notes")
  for ($c = 0; $c -lt $head.Count; $c++) { $ws.Cells.Item(1, $c + 1).Value2 = $head[$c] }
  $ws.Cells.Item(1, 7).Value2 = "PlayStation / Xbox / Keyboard"
  $r = 2
  foreach ($row in $rows) {
    for ($c = 0; $c -lt 6; $c++) { $ws.Cells.Item($r, $c + 1).Value2 = [string]$row[$c] }
    if ($buttons.Contains($row[2])) { $ws.Cells.Item($r, 7).Value2 = ($buttons[$row[2]] -join " / ") }
    $r++
  }
  $ws.Range("A1:G1").Font.Bold = $true
  $ws.Columns.Item("A:G").AutoFit() | Out-Null
  $ws.Application.ActiveWindow.SplitRow = 1
  $ws.Application.ActiveWindow.FreezePanes = $true

  $g = $wb.Worksheets.Add([Type]::Missing, $ws)
  $g.Name = "General"
  $gh = @("Control", "PlayStation", "Xbox", "Keyboard / mouse", "Notes")
  for ($c = 0; $c -lt $gh.Count; $c++) { $g.Cells.Item(1, $c + 1).Value2 = $gh[$c] }
  $r = 2
  foreach ($row in $general) {
    for ($c = 0; $c -lt 5; $c++) { $g.Cells.Item($r, $c + 1).Value2 = [string]$row[$c] }
    $r++
  }
  $g.Range("A1:E1").Font.Bold = $true
  $g.Columns.Item("A:E").AutoFit() | Out-Null
  $ab = $wb.Worksheets.Add([Type]::Missing, $g)
  $ab.Name = "Abilities"
  $ah = @("Element", "Where", "ID", "Ability", "Tier", "Cooldown (s)", "What it does")
  for ($c = 0; $c -lt $ah.Count; $c++) { $ab.Cells.Item(1, $c + 1).Value2 = $ah[$c] }
  $r = 2
  foreach ($row in $abilityRows) {
    for ($c = 0; $c -lt 7; $c++) { $ab.Cells.Item($r, $c + 1).Value2 = [string]$row[$c] }
    $r++
  }
  $ab.Range("A1:G1").Font.Bold = $true
  $ab.Columns.Item("A:F").AutoFit() | Out-Null
  $ab.Columns.Item("G").ColumnWidth = 100
  $ab.Columns.Item("G").WrapText = $true
  $ws.Activate()
  $path = Join-Path $root $Out
  if (Test-Path $path) { Remove-Item $path }
  $wb.SaveAs($path, 51)
  "Wrote $path ($($rows.Count) button rows, $($abilityRows.Count) abilities)."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}
