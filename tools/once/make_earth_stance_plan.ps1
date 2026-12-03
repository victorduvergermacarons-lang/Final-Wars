# One-off (2026-12-03, user request): writes design/Earth_Stance_Plan.xlsx, the Earth version
# of the Water plan: every button of the Earth and Quake stances and the ability it triggers
# today (from content/kits/element_kits.json), empty rows to fill, passives, every Earth ability
# not on a button, and the hero animations Earth uses. The user fills it by hand afterwards:
# don't run it again over an edited copy.
#   powershell -ExecutionPolicy Bypass -File tools/once/make_earth_stance_plan.ps1
param([string]$Out = "design/Earth_Stance_Plan.xlsx")

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$kits = Get-Content -Raw -Encoding UTF8 (Join-Path $root "content/kits/element_kits.json") | ConvertFrom-Json
$tree = Get-Content -Raw -Encoding UTF8 (Join-Path $root "content/tree/ability_tree.json") | ConvertFrom-Json
$earth = $kits.elements.earth
$ab = @{}
foreach ($a in $tree.abilities) { if ($a.tree -eq "Earth") { $ab[[string]$a.id] = $a } }
$behaviors = Join-Path $root "content/tree/behaviors"
function Built($id) { Test-Path (Join-Path $behaviors "$id.tres") }
function Mana($id) {
  $p = Join-Path $behaviors "$id.tres"
  if (-not (Test-Path $p)) { return "" }
  $m = Select-String -Path $p -Pattern '^mana_cost = ([0-9.]+)' | Select-Object -First 1
  if ($m) { return $m.Matches[0].Groups[1].Value } else { return "0" }
}

# Hero animations each Earth ability plays today (content/heroes/pl01_art.tres ability_anims);
# the others play the plain "cast".
$anim = @{ "E01" = "earth_root, earth_hold, then earth_punch"; "E02" = "earth_root (stone_shatter when it ends)";
           "E25" = "earth_punch"; "E04" = "bend_taunt"; "E06" = "bend_press"; "E11" = "bend_press";
           "E20" = "bend_slam"; "E26" = "bend_leap"; "E27" = "earth_root" }
function Anim($id) { if ($anim.ContainsKey($id)) { $anim[$id] } elseif ($id) { "cast (generic)" } else { "" } }

# How each button plays today.
$how = @{
  "E25" = "A 1.4-tile cone in front. Punching your own raised pillar slides it 5 tiles.";
  "E01" = "Two presses: the rock rises and waits (rooted), the second press throws it at the cursor; threat x3.";
  "E02" = "Taps stack up to 3 (a third of +20 Physical Defense each), 10 s; the hero turns to stone a quarter at a time; 'n/3' under the hero.";
  "E04" = "Taunt (forced 4 s) and light damage around you; a red area blinks.";
  "E03" = "On the tile in front; held, +1 level every 0.6 s up to +2 more.";
  "E27" = "Hold R1 past a tap: its timing bar runs (R2 / Space), it goes off when the hold fills.";
  "E11" = "Held: the cone grows longer and wider (from 30%); slows 3 s.";
  "E26" = "Held: the landing point moves forward from you (1.6 s to full); the landing lifts the tiles in a ring.";
  "E06" = "2 tiles in front; the ground sinks 1 level.";
  "E20" = "The 9 tiles 2 in front; hold R1 past a tap, timing bar on R2 / Space.";
}

$buttons = [ordered]@{
  "X" = "Square / X / Left click";
  "Y" = "Triangle / Y / Right click";
  "A" = "Cross / A / Q";
  "B" = "Circle / B / F";
}
$holdSecs = [string]$kits.hold_seconds.element

function Row($stance, $button, $inp, $id, $extraNote) {
  $a = if ($id) { $ab[[string]$id] } else { $null }
  $name = if ($a) { [string]$a.name } else { "" }
  $eff = if ($a) { [string]$a.effect } else { "" }
  $cd = if ($a) { [string]$a.cooldown } else { "" }
  $mana = if ($id) { Mana ([string]$id) } else { "" }
  $note = $extraNote
  if ($id -and $how.ContainsKey([string]$id)) { $note = (@($how[[string]$id], $extraNote) | Where-Object { $_ }) -join " " }
  return ,@($stance, $button, $inp, [string]$id, $name, $eff, $cd, $mana, (Anim ([string]$id)), "", "", $note, "")
}

$layout = @()
foreach ($mode in $earth.modes) {
  $m = $earth.$mode
  $pose = if ($mode -eq "Earth") { "earth_root" } else { "earth_stance_2" }
  $layout += ,@("$mode stance", "Stance button (R1 / RB / R, tap)", "Enter stance", "", "", "Switches to this stance; the hero strikes its pose.",
                "", "", $pose, "", "", "Earth's stances are kit modes on the client (no stance on the host, unlike Water).", "")
  foreach ($b in $buttons.Keys) {
    $e = $m.$b
    if ($null -eq $e) {
      $layout += ,(Row "$mode stance" $buttons[$b] "Tap" "" "Empty today: the weapon in hand (Sword Slash, Bow Quick Shot, Hammer Smash).")
      $layout += ,(Row "$mode stance" $buttons[$b] "Hold ($holdSecs s)" "" "Empty today: the weapon's hold (Lunge, Aimed Shot, Ground Slam), 2 s.")
      continue
    }
    if ($e.charge) {
      $layout += ,(Row "$mode stance" $buttons[$b] "Charge (tap: 1 level, held: higher)" ([string]$e.charge) "")
      $layout += ,(Row "$mode stance" $buttons[$b] "Hold ($holdSecs s)" "" "Taken by the charge above (holding raises the pillar).")
      continue
    }
    if ($e.grow) {
      $secs = if ($e.seconds) { [string]$e.seconds } else { $holdSecs }
      $layout += ,(Row "$mode stance" $buttons[$b] "Grow (a press: small, held $secs s: full)" ([string]$e.grow) "")
      $layout += ,(Row "$mode stance" $buttons[$b] "Hold ($holdSecs s)" "" "Taken by the grow above (holding makes it bigger).")
      continue
    }
    $tap = if ($e.tap) { [string]$e.tap } else { "" }
    $hold = if ($e.hold) { [string]$e.hold } else { "" }
    $layout += ,(Row "$mode stance" $buttons[$b] "Tap" $tap "")
    $layout += ,(Row "$mode stance" $buttons[$b] "Hold ($holdSecs s)" $hold "")
  }
  $layout += ,(Row "$mode stance" "Ultimate (hold R1 / RB / R)" "Hold + timing bar" ([string]$m.ultimate) "")
}
$layout += ,(Row "Both stances" "Flight / fast travel (L3 / LS / Shift)" "Toggle" "" "Earth has none today (Fire: Jet Propulsion, Air: Air Scooter, Water plan: Ice Skating).")
$layout += ,(Row "Both stances" "Passive slot 1 (R3 / RS / G, or click under the wheel)" "Passive" "" "Earth has none today (Fire: Scorch / Overheat; Water plan: Moon / Blood).")
$layout += ,(Row "Both stances" "Passive slot 2" "Passive" "" "")
$layout += ,(Row "Both stances" "Talk / interact (L1 / LB / E)" "Tap" "" "")

$used = @{}
foreach ($r in $layout) { if ($r[3]) { $used[$r[3]] = $true } }
$unused = @()
foreach ($a in ($tree.abilities | Where-Object { $_.tree -eq "Earth" } | Sort-Object tier, id)) {
  $id = [string]$a.id
  if ($used.ContainsKey($id)) { continue }
  $old = if ($a.stance) { "stance $($a.stance)" + $(if ($a.branch_key) { " -> $($a.branch_key)" } else { " (entry cast)" }) } else { "" }
  $kind = if ($a.passive) { "Passive" } else { [string]$a.role }
  $unused += ,@($id, [string]$a.name, [string]$a.tier, $kind, [string]$a.cooldown, $(if (Built $id) { "Yes" } else { "No" }),
                (Anim $id), $old, [string]$a.effect, "", "", "", "")
}

$anims = @(
  @("earth_root", "Enter the Earth stance; Stone Skin; Unbreakable Defense; Rock Throw's rise", "-", "8 directions"),
  @("earth_hold", "Rock Throw while the rock waits (loops)", "-", "8 directions"),
  @("earth_punch", "Stone Fist; Rock Throw's throw", "-", "8 directions"),
  @("stone_shatter", "Stone Skin ending (the stone breaks off)", "-", "8 directions"),
  @("earth_stance_2", "Enter the Quake stance", "-", "8 directions"),
  @("bend_taunt", "Seismic Stomp", "-", "SE only (left side mirrored)"),
  @("bend_press", "Sinkhole, Earthquake", "Frost Ring", "SE only (left side mirrored)"),
  @("bend_slam", "Seismic Blast", "(Water plan: Frost Spikes)", "SE only (left side mirrored)"),
  @("bend_leap", "Earth Leap", "-", "SE only (left side mirrored)"),
  @("cast", "Generic cast: every other Earth ability (Raise Pillar, Boulder Shield, Rumbling Taunt, Metalbending, Earth Armor, Earth Wall...)", "every ability without its own", "8 directions"),
  @("earth_stance_3 / 4 / 5", "Drafts of the old 5-stance poses, not used", "-", "drafts")
)
$looks = @(
  @("Stone look", "Stone Skin turns the hero to stone a quarter at a time (stone_25 / 50 / 75 / full, a recolour shader); Earth Armor would be full stone", "Stone Skin, (Earth Armor)"),
  @("Toughness counter", "'n/3' under the hero while Stone Skin stacks", "Stone Skin"),
  @("Blinking red area", "Seismic Stomp's taunt area (taunt_area)", "Seismic Stomp"),
  @("Lifting ring", "The tiles lift and brighten in a ring (stomp_ring)", "Earth Leap's landing, Rumbling Taunt"),
  @("The rock", "Rises beside the hero, bobs, flies in an arc, rock_impact where it lands", "Rock Throw"),
  @("Terrain", "Raised and sunk tiles drawn by the map itself (pillars, walls, sinkholes, the heaving tiles)", "Raise Pillar, Earth Wall, Sinkhole, Seismic Blast"),
  @("Cracks and shaking", "Code-drawn cracks on the ground", "Earthquake")
)

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false
$xl.DisplayAlerts = $false

function Write-Table($ws, $head, $rows, $widths, $wrapCols, $userCols) {
  $n = $rows.Count + 1; $m = $head.Count
  $data = New-Object 'object[,]' $n, $m
  for ($c = 0; $c -lt $m; $c++) { $data[0, $c] = $head[$c] }
  for ($r = 0; $r -lt $rows.Count; $r++) { for ($c = 0; $c -lt $m; $c++) { $data[($r + 1), $c] = [string]$rows[$r][$c] } }
  $rng = $ws.Range($ws.Cells.Item(1, 1), $ws.Cells.Item($n, $m))
  $rng.Value2 = $data
  $rng.Borders.LineStyle = 1
  $rng.VerticalAlignment = -4160
  $rng.WrapText = $true
  $hdr = $ws.Range($ws.Cells.Item(1, 1), $ws.Cells.Item(1, $m))
  $hdr.Font.Bold = $true; $hdr.Interior.Color = 0x2F4F6F; $hdr.Font.Color = 0xFFFFFF
  for ($c = 0; $c -lt $m; $c++) { $ws.Columns.Item($c + 1).ColumnWidth = $widths[$c] }
  foreach ($c in $userCols) { $ws.Range($ws.Cells.Item(2, $c), $ws.Cells.Item($n + 20, $c)).Interior.Color = 0xCCFFFF }
  $ws.Activate(); $xl.ActiveWindow.SplitRow = 1; $xl.ActiveWindow.FreezePanes = $true
  return $n
}

try {
  $wb = $xl.Workbooks.Add()
  while ($wb.Worksheets.Count -gt 1) { $wb.Worksheets.Item($wb.Worksheets.Count).Delete() }

  $s1 = $wb.Worksheets.Item(1); $s1.Name = "Buttons per stance"
  $h1 = @("Stance", "Button (PlayStation / Xbox / Keyboard)", "Input", "Ability ID (today)", "Ability (today)", "Effect (sheet)",
          "Cooldown (s)", "Mana (sheet; x0.25 in game)", "Hero animation today", "NEW ability (your plan)", "NEW effect (your plan)", "Notes (how it plays today)", "Your notes")
  $n1 = Write-Table $s1 $h1 $layout @(13, 26, 18, 9, 18, 46, 9, 10, 22, 22, 40, 44, 24) @() @(10, 11, 13)
  for ($r = 0; $r -lt $layout.Count; $r++) {
    $st = [string]$layout[$r][0]
    $col = if ($st -like "Earth*") { 0xD7E4EE } elseif ($st -like "Quake*") { 0xE6EEF4 } else { 0xEEEEEE }
    for ($c = 1; $c -le 9; $c++) { $s1.Cells.Item($r + 2, $c).Interior.Color = $col }
    $s1.Cells.Item($r + 2, 5).Font.Bold = $true
  }
  $v = $s1.Range("C2:C$($n1 + 20)").Validation; $v.Delete()
  $v.Add(3, 1, 1, "Tap,Hold (1 s),Held (channel),Combo,Charge,Grow,Toggle,Passive,Hold + timing bar,Enter stance") | Out-Null; $v.ShowError = $false

  $s2 = $wb.Worksheets.Add([Type]::Missing, $s1); $s2.Name = "Not on a button"
  $h2 = @("ID", "Ability", "Tier", "Role / passive", "Cooldown (s)", "Built in game?", "Hero animation today", "Old 5-stance place (sheet)",
          "Effect (sheet)", "Keep? (Yes / No / Later)", "Move to stance", "Move to button + input", "Animation needed")
  $n2 = Write-Table $s2 $h2 $unused @(7, 18, 6, 18, 9, 9, 16, 14, 55, 12, 14, 22, 22) @(9) @(10, 11, 12, 13)
  $v = $s2.Range("J2:J$($n2 + 20)").Validation; $v.Delete(); $v.Add(3, 1, 1, "Yes,No,Later") | Out-Null; $v.ShowError = $false
  $v = $s2.Range("K2:K$($n2 + 20)").Validation; $v.Delete(); $v.Add(3, 1, 1, "Earth,Quake,Both,Passive") | Out-Null; $v.ShowError = $false

  $s3 = $wb.Worksheets.Add([Type]::Missing, $s2); $s3.Name = "Animations"
  $h3 = @("Hero animation", "Used by (Earth)", "Also used by", "Directions drawn", "Keep / redo / new (your plan)", "Notes")
  [void](Write-Table $s3 $h3 $anims @(20, 50, 22, 24, 26, 30) @() @(5, 6))

  $s4 = $wb.Worksheets.Add([Type]::Missing, $s3); $s4.Name = "Looks and effects"
  $h4 = @("Look", "What it is today", "Used by", "Keep / change (your plan)")
  [void](Write-Table $s4 $h4 $looks @(20, 70, 34, 34) @() @(4))

  $s5 = $wb.Worksheets.Add([Type]::Missing, $s4); $s5.Name = "How to fill"
  $legend = @(
    @("Tap", "A quick press (under 0.2 s)."),
    @("Hold (1 s)", "Held past 0.2 s: its area shows in red and grows; it goes off by itself at 1 s, or at the size reached when let go."),
    @("Held (channel)", "Flows while the button is held (like Fire Stream, Breath of Fire); stops when let go."),
    @("Combo", "Presses in a row play different abilities (like Fire's Punch, Punch, Kick); resets after 1 s."),
    @("Charge", "Let go to cast; the longer it was held, the stronger (like Raise Pillar)."),
    @("Grow", "No tap: goes off on release, bigger the longer it was held (like Earthquake, Earth Leap, Flame Dash)."),
    @("Toggle", "First press on, second press off (like Jet Propulsion, Air Scooter)."),
    @("Passive", "Always on; one at a time, chosen under the wheel or with R3 / G (like Fire's Scorch / Overheat)."),
    @("Hold + timing bar", "The ultimate: hold R1, play its bar on R2 / Space, it goes off when the hold fills."),
    @("", ""),
    @("Yellow columns", "Yours to fill. Every other column is what the game does today (branch feature/stances-ultimates, 2026-12-03)."),
    @("Square today", "The Earth stance leaves Square empty, so it uses the weapon in hand; the Quake stance puts Stone Fist there."),
    @("Spare rows", "Add rows under any table; the Input dropdown reaches 20 rows past the last one."),
    @("Ideas from the Water plan", "Two schemes chosen by a passive (Moon / Blood), a status other moves build on (Wet / Freeze), a flight, auto-attacking summons (Octopus Arms)."),
    @("Source", "Buttons: content/kits/element_kits.json. Abilities and effects: design/Ability_Tree.xlsx. Animations: content/heroes/pl01_art.tres.")
  )
  [void](Write-Table $s5 @("Term", "Meaning") $legend @(24, 100) @() @())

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
