# One-off (2026-12-02, user request): writes design/Water_Stance_Plan.xlsx, a sheet to plan
# the Water element on two stances (Water, Ice): every button and the ability it triggers today
# (from content/kits/element_kits.json), empty rows to fill, passives, every Water ability not on
# a button, and the hero animations Water uses. The user fills it by hand afterwards: don't run
# it again over an edited copy.
#   powershell -ExecutionPolicy Bypass -File tools/once/make_water_stance_plan.ps1
param([string]$Out = "design/Water_Stance_Plan.xlsx")

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$kits = Get-Content -Raw -Encoding UTF8 (Join-Path $root "content/kits/element_kits.json") | ConvertFrom-Json
$tree = Get-Content -Raw -Encoding UTF8 (Join-Path $root "content/tree/ability_tree.json") | ConvertFrom-Json
$water = $kits.elements.water
$ab = @{}
foreach ($a in $tree.abilities) { if ($a.tree -eq "Water") { $ab[[string]$a.id] = $a } }
$behaviors = Join-Path $root "content/tree/behaviors"
function Built($id) { Test-Path (Join-Path $behaviors "$id.tres") }

# Hero animations each Water ability plays today (content/heroes/pl01_art.tres ability_anims);
# the others play the plain "cast".
$anim = @{ "W01" = "water_heal"; "W02" = "water_whip"; "W23" = "bend_revive"; "W13" = "bend_control";
           "W06" = "bend_push"; "W25" = "bend_dash"; "W26" = "bend_press" }
function Anim($id) { if ($anim.ContainsKey($id)) { $anim[$id] } elseif ($id) { "cast (generic)" } else { "" } }

# Extra notes on how the button plays today.
$how = @{
  "W01" = "Two presses: the first picks the ally (you by default), the second heals. The whole rope winds round the target.";
  "W02" = "Targeted: the enemy nearest your aim. Press again within 1.5 s to call the water back.";
  "W04" = "Thrown from the ice hoop: 4 of its points break off.";
  "W23" = "Hold R1 past a tap: its timing bar runs (R2 / Space), it goes off when the hold fills.";
  "W13" = "Hold R1 past a tap: its timing bar runs (R2 / Space), it goes off when the hold fills.";
  "W25" = "Goes the way you walk.";
}

$buttons = [ordered]@{
  "X" = "Square / X / Left click";
  "Y" = "Triangle / Y / Right click";
  "A" = "Cross / A / Q";
  "B" = "Circle / B / F";
}

function Row($stance, $button, $inp, $id, $extraNote) {
  $a = if ($id) { $ab[[string]$id] } else { $null }
  $name = if ($a) { [string]$a.name } else { "" }
  $eff = if ($a) { [string]$a.effect } else { "" }
  $cd = if ($a) { [string]$a.cooldown } else { "" }
  $note = $extraNote
  if ($id -and $how.ContainsKey([string]$id)) { $note = (@($how[[string]$id], $extraNote) | Where-Object { $_ }) -join " " }
  return ,@($stance, $button, $inp, [string]$id, $name, $eff, $cd, (Anim ([string]$id)), "", $note)
}

$layout = @()
foreach ($mode in $water.modes) {
  $m = $water.$mode
  $layout += ,@("$mode stance", "Stance button (R1 / RB / R, tap)", "Enter stance", "", "", "Switches to this stance; the hero strikes its pose.",
                "", "water_stance_$(if ($mode -eq 'Water') { 1 } else { 2 })", "", $(if ($mode -eq 'Ice') { "Needs 27 water in all (the hoop)." } else { "The water rope (24 points)." }))
  foreach ($b in $buttons.Keys) {
    $e = $m.$b
    $tap = if ($e -and $e.tap) { [string]$e.tap } else { "" }
    $hold = if ($e -and $e.hold) { [string]$e.hold } else { "" }
    $tapNote = if ($b -eq "X" -and -not $e) { "Empty today: the weapon in hand (Sword Slash, Bow Quick Shot, Hammer Smash)." } else { "" }
    $holdNote = if ($b -eq "X" -and -not $e) { "Empty today: the weapon's hold (Lunge, Aimed Shot, Ground Slam), 2 s." } else { "" }
    $layout += ,(Row "$mode stance" $buttons[$b] "Tap" $tap $tapNote)
    $layout += ,(Row "$mode stance" $buttons[$b] "Hold (1 s)" $hold $holdNote)
  }
  $layout += ,(Row "$mode stance" "Ultimate (hold R1 / RB / R)" "Hold + timing bar" ([string]$m.ultimate) "")
}
$layout += ,(Row "Both stances" "Flight / fast travel (L3 / LS / Shift)" "Toggle" "" "Water has none today (Fire: Jet Propulsion, Air: Air Scooter).")
$layout += ,(Row "Both stances" "Passive slot 1 (R3 / RS / G, or click under the wheel)" "Passive" "" "Water has none today (Fire: Scorch / Overheat).")
$layout += ,(Row "Both stances" "Passive slot 2" "Passive" "" "")
$layout += ,(Row "Both stances" "Talk / interact (L1 / LB / E)" "Tap" "" "Also fills the Water Pouch within 2 tiles of water.")

$used = @{}
foreach ($r in $layout) { if ($r[3]) { $used[$r[3]] = $true } }
$unused = @()
foreach ($a in ($tree.abilities | Where-Object { $_.tree -eq "Water" } | Sort-Object tier, id)) {
  $id = [string]$a.id
  if ($used.ContainsKey($id)) { continue }
  $old = if ($a.stance) { "stance $($a.stance)" + $(if ($a.branch_key) { " -> $($a.branch_key)" } else { " (entry cast)" }) } else { "" }
  $kind = if ($a.passive) { "Passive" } else { [string]$a.role }
  $unused += ,@($id, [string]$a.name, [string]$a.tier, $kind, [string]$a.cooldown, $(if (Built $id) { "Yes" } else { "No" }),
                (Anim $id), $old, [string]$a.effect, "", "", "", "")
}

$anims = @(
  @("water_stance_1", "Pose entering the Water stance", "pose:Water", "SE only (left side mirrored)"),
  @("water_stance_2", "Pose entering the Ice stance", "pose:Ice", "SE only (left side mirrored)"),
  @("water_heal", "Healing Touch", "W01", "8 directions"),
  @("water_whip", "Water Whip", "W02", "8 directions"),
  @("bend_push", "Water Pulse (also Air Blast, Airflow)", "W06", "SE only (left side mirrored)"),
  @("bend_dash", "Ice Slide (also Flame Dash, Air Step)", "W25", "SE only (left side mirrored)"),
  @("bend_press", "Frost Ring (also Sinkhole, Earthquake)", "W26", "SE only (left side mirrored)"),
  @("bend_control", "Ice Prison (also Suffocate)", "W13", "SE only (left side mirrored)"),
  @("bend_revive", "Tidal Resurgence", "W23", "SE only (left side mirrored)"),
  @("cast", "Generic cast: every other Water ability (Frost Shard, Water Shield, Soothing Mist...)", "", "8 directions"),
  @("bend_blessing", "Drawn, not used yet", "", "SE only"),
  @("water_stance_3 / 4 / 5", "Drafts of the old 5-stance poses, not used", "", "drafts")
)

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false
try {
  $wb = $xl.Workbooks.Add()
  while ($wb.Worksheets.Count -gt 1) { $wb.Worksheets.Item($wb.Worksheets.Count).Delete() }

  function Fill($ws, $head, $rows, $wrapCols, $fillCols) {
    for ($c = 0; $c -lt $head.Count; $c++) { $ws.Cells.Item(1, $c + 1).Value2 = $head[$c] }
    $r = 2
    foreach ($row in $rows) {
      for ($c = 0; $c -lt $head.Count; $c++) { $ws.Cells.Item($r, $c + 1).Value2 = [string]$row[$c] }
      $r++
    }
    $last = $r - 1
    $hdr = $ws.Range($ws.Cells.Item(1, 1), $ws.Cells.Item(1, $head.Count))
    $hdr.Font.Bold = $true
    $hdr.Interior.Color = 0x7A4A1F # dark blue (BGR)
    $hdr.Font.Color = 0xFFFFFF
    $ws.Range($ws.Cells.Item(1, 1), $ws.Cells.Item([Math]::Max($last, 1), $head.Count)).Borders.LineStyle = 1
    $ws.Columns.Item(1).ColumnWidth = 14
    for ($c = 1; $c -le $head.Count; $c++) { $ws.Columns.Item($c).ColumnWidth = 16 }
    foreach ($c in $wrapCols) { $ws.Columns.Item($c).ColumnWidth = 55; $ws.Columns.Item($c).WrapText = $true }
    foreach ($c in $fillCols) { # columns for the user: pale yellow
      $ws.Range($ws.Cells.Item(2, $c), $ws.Cells.Item([Math]::Max($last, 2) + 20, $c)).Interior.Color = 0xCCFFFF
    }
    $ws.Rows.Item(1).WrapText = $true
    $ws.Range("A2:Z500").VerticalAlignment = -4160 # top
    $ws.Activate()
    $xl.ActiveWindow.SplitRow = 1
    $xl.ActiveWindow.FreezePanes = $true
    return $last
  }

  # 1. Buttons per stance
  $s1 = $wb.Worksheets.Item(1)
  $s1.Name = "Buttons per stance"
  $h1 = @("Stance", "Button (PlayStation / Xbox / Keyboard)", "Input", "Ability ID (today)", "Ability (today)", "Effect (sheet)",
          "Cooldown (s)", "Hero animation today", "NEW ability (your plan)", "Notes")
  $last1 = Fill $s1 $h1 $layout @(6, 10) @(9)
  $s1.Columns.Item(2).ColumnWidth = 30
  # Shade each stance's block
  for ($r = 2; $r -le $last1; $r++) {
    $st = [string]$s1.Cells.Item($r, 1).Value2
    $col = if ($st -like "Water*") { 0xF7EBDD } elseif ($st -like "Ice*") { 0xFAF3E6 } else { 0xEEEEEE }
    $s1.Range($s1.Cells.Item($r, 1), $s1.Cells.Item($r, 8)).Interior.Color = $col
  }
  # Input dropdown on every row (and 20 spare rows)
  $inputs = "Tap,Hold (1 s),Held (channel),Combo,Charge,Grow,Toggle,Passive,Hold + timing bar,Enter stance"
  $v = $s1.Range("C2:C$($last1 + 20)").Validation
  $v.Delete(); $v.Add(3, 1, 1, $inputs) | Out-Null
  $v.ShowError = $false

  # 2. Water abilities not on a button
  $s2 = $wb.Worksheets.Add([Type]::Missing, $s1)
  $s2.Name = "Not on a button"
  $h2 = @("ID", "Ability", "Tier", "Role / passive", "Cooldown (s)", "Built in game?", "Hero animation today", "Old 5-stance place (sheet)",
          "Effect (sheet)", "Keep? (Yes / No / Later)", "Move to stance", "Move to button + input", "Animation needed")
  $last2 = Fill $s2 $h2 $unused @(9) @(10, 11, 12, 13)
  $v2 = $s2.Range("J2:J$($last2 + 20)").Validation; $v2.Delete(); $v2.Add(3, 1, 1, "Yes,No,Later") | Out-Null; $v2.ShowError = $false
  $v3 = $s2.Range("K2:K$($last2 + 20)").Validation; $v3.Delete(); $v3.Add(3, 1, 1, "Water,Ice,Both,Passive") | Out-Null; $v3.ShowError = $false

  # 3. Hero animations Water uses
  $s3 = $wb.Worksheets.Add([Type]::Missing, $s2)
  $s3.Name = "Animations"
  $h3 = @("Hero animation", "Used by", "Ability ID", "Directions drawn", "Keep / redo / new (your plan)", "Notes")
  [void](Fill $s3 $h3 $anims @(2, 6) @(5, 6))

  # 4. Legend
  $s4 = $wb.Worksheets.Add([Type]::Missing, $s3)
  $s4.Name = "How to fill"
  $legend = @(
    @("Tap", "A quick press (under 0.2 s)."),
    @("Hold (1 s)", "Held past 0.2 s: its area shows in red and grows; it goes off by itself at 1 s, or at the size reached when let go."),
    @("Held (channel)", "Flows while the button is held (like Fire Stream, Breath of Fire); stops when let go."),
    @("Combo", "Presses in a row play different abilities (like Fire's Punch, Punch, Kick); resets after 1 s."),
    @("Charge", "Let go to cast; the longer it was held, the stronger (like Earth's Raise Pillar)."),
    @("Grow", "No tap: goes off on release, bigger the longer it was held (like Flame Dash)."),
    @("Toggle", "First press on, second press off (like Jet Propulsion, Air Scooter)."),
    @("Passive", "Always on; one at a time, chosen under the wheel or with R3 / G (like Fire's Scorch / Overheat)."),
    @("Hold + timing bar", "The ultimate: hold R1, play its bar on R2 / Space, it goes off when the hold fills."),
    @("", ""),
    @("Yellow columns", "Yours to fill. Every other column is what the game does today (branch feature/stances-ultimates, 2026-12-02)."),
    @("Square today", "Water and Ice leave Square empty, so it uses the weapon in hand. Fire and Air put their own moves there."),
    @("Spare rows", "Add rows under any table; the Input dropdown reaches 20 rows past the last one."),
    @("Source", "Buttons: content/kits/element_kits.json. Abilities and effects: design/Ability_Tree.xlsx. Animations: content/heroes/pl01_art.tres.")
  )
  [void](Fill $s4 @("Term", "Meaning") $legend @(2) @())

  $s1.Activate()
  $path = Join-Path $root $Out
  if (Test-Path $path) { Remove-Item $path }
  $wb.SaveAs($path, 51)
  "Wrote $path ($($layout.Count) button rows, $($unused.Count) abilities not on a button)."
} finally {
  if ($wb) { $wb.Close($false) }
  $xl.Quit()
  [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
}

