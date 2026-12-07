param(
    [string]$Godot = 'C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe',
    [ValidateSet('de_slop', 'overhaul')][string]$Checkpoint = 'de_slop',
    [string]$LogPrefix = 'final',
    [switch]$AllowSterlingAtlasRepack,
    [switch]$AllowSterlingRework
)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -ne 5) { throw 'Use Windows PowerShell 5.1' }
$Root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $Root
$Base = Join-Path $Root ".dream-loop/goal_$Checkpoint"
if ($AllowSterlingAtlasRepack -and ($Checkpoint -ne 'overhaul' -or $LogPrefix -ne 'p1b-p2')) {
    throw 'The verified Sterling exception is only for overhaul / p1b-p2.'
}
if ($AllowSterlingRework -and ($Checkpoint -ne 'overhaul' -or $LogPrefix -ne 'sterling-rework' -or $AllowSterlingAtlasRepack)) {
    throw 'The mesh rebuild exception is only for overhaul / sterling-rework.'
}
$protectedCount = if ($Checkpoint -eq 'overhaul') { 13 } else { 12 }
$Utf8 = [Text.UTF8Encoding]::new($false)
$results = [Collections.Generic.List[string]]::new()
$fail = 0
$passTotal = 0
$prefix = @('--headless','--audio-driver','Dummy','--path',$Root)
$names = (Select-String -Encoding UTF8 '^   - `(tests/.+_test\.gd)`' 'docs/plans/next/GOAL_P2_3_SHERIFF_AND_P3_CORE.md' | ForEach-Object {$_.Matches[0].Groups[1].Value})
$names = @($names) + @(
    'tests/npc/psx_npc_pipeline_test.gd', 'tests/dialogue/living_cinema_dialogue_test.gd',
    'tests/town/copper_mule_saloon_stability_test.gd', 'tests/town/saloon_bar_service_test.gd',
    'tests/town/m2a_dawn_lodging_flow_test.gd', 'tests/town/saloon_craft_foundation_test.gd',
    'tests/town/mercantile_and_assay_test.gd', 'tests/town/chronicle_and_clinic_test.gd',
    'tests/town/town_exterior_foundation_test.gd', 'tests/town/world_foundation_cast_test.gd',
    'tests/town/de_slop_art_polish_test.gd'
)
if (($names | Select-Object -Unique).Count -ne 31) { throw "Expected 31 unique suites, found $($names.Count)" }
function Record([string]$Line) { $results.Add($Line); Write-Host $Line }
function Invoke-Godot([string]$Log, [string[]]$Arguments) {
    # Keep known dummy-renderer stderr in the log; explicit script/shader errors still fail the gate.
    $ErrorActionPreference = 'Continue'
    & $Godot @prefix @Arguments *> $Log
    return $LASTEXITCODE
}
$importLog = Join-Path $Base ("$LogPrefix-import.log")
$code = Invoke-Godot $importLog @('--import')
$bad = @(Select-String -LiteralPath $importLog 'SCRIPT ERROR|SHADER ERROR').Count
Record "import | $code | $bad SCRIPT/SHADER ERROR"
if ($code -ne 0 -or $bad -gt 0) { exit 1 }
& '.venv-tools/Scripts/gdlint.exe' scripts/
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$long = @(Get-ChildItem -LiteralPath scripts -Recurse -Filter '*.gd' | Where-Object {[IO.File]::ReadAllLines($_.FullName).Length -ge 1000})
if ($long.Count -gt 0) { $long | Select-Object FullName; exit 1 }
Record 'gdlint clean; all production GDScript files under 1000 lines'
foreach ($suite in $names) {
    $stem = [IO.Path]::GetFileNameWithoutExtension($suite)
    $env:DEAD_WIRE_SETTINGS_PATH = "user://${Checkpoint}_final_$stem.ini"
    $log = Join-Path $Base "$LogPrefix-suite-$stem.log"
    $code = Invoke-Godot $log @('--script', $suite)
    $count = @(Select-String -LiteralPath $log '^\s*PASS:').Count
    $bad = @(Select-String -LiteralPath $log '^\s*FAIL:|SCRIPT ERROR|SHADER ERROR').Count
    $passTotal += $count
    if ($code -ne 0 -or $bad -gt 0 -or $count -eq 0) { $fail++ }
    Record "$suite | $code | $count PASS | $bad FAIL/ERROR"
}
$smokes = @('office/m1_office','town/black_creek_exterior','town/interiors/boarding_house_room',
    'town/interiors/copper_mule_saloon','town/interiors/chapel_interior','town/interiors/sheriff_office',
    'town/interiors/miller_mercantile','town/interiors/bcw_assay_office','town/interiors/chronicle_print_shop',
    'town/interiors/crane_clinic')
foreach ($scene in $smokes) {
    $stem = [IO.Path]::GetFileName($scene)
    $log = Join-Path $Base "$LogPrefix-smoke-$stem.log"
    $code = Invoke-Godot $log @('--quit-after','120',"res://scenes/$scene.tscn")
    $bad = @(Select-String -LiteralPath $log 'SCRIPT ERROR|SHADER ERROR').Count
    if ($code -ne 0 -or $bad -gt 0) { $fail++ }
    Record "smoke $scene | $code | $bad SCRIPT/SHADER ERROR"
}
$protected = @(Import-Csv -LiteralPath (Join-Path $Base 'sha256-before.csv'))
if ($protected.Count -ne $protectedCount) { throw "Expected $protectedCount protected models" }
$sterlingVerified = $false
if ($AllowSterlingAtlasRepack) {
    $proofLog = Join-Path $Base "$LogPrefix-sterling-glb.log"
    & '.venv-tools/Scripts/python.exe' tools/fix_sterling_nape_atlas.py --verify *> $proofLog
    $proofExit = $LASTEXITCODE
    $backupHash = (Get-FileHash -LiteralPath (Join-Path $Base 'sterling-before-atlas-fix.glb')).Hash
    $sterlingBaseline = $protected | Where-Object { $_.Path -ceq 'assets/models/npc/arthur_sterling.glb' }
    $sterlingVerified = $proofExit -eq 0 -and $backupHash -ceq $sterlingBaseline.Hash
    Record "Sterling PNG-only repack proof | $sterlingVerified"
}
$after = @(foreach ($file in $protected) {
    $hash = (Get-FileHash -LiteralPath $file.Path -Algorithm SHA256).Hash
    $ok = $hash -eq $file.Hash
    if ($AllowSterlingAtlasRepack -and $file.Path -ceq 'assets/models/npc/arthur_sterling.glb') {
        $ok = !$ok -and $sterlingVerified
    }
    if ($AllowSterlingRework -and $file.Path -ceq 'assets/models/npc/arthur_sterling.glb') {
        $manifest = Get-Content -Raw -LiteralPath 'assets/models/npc/arthur_sterling_manifest.json' | ConvertFrom-Json
        $ok = !$ok -and $manifest.bones.Count -eq 23 -and $manifest.triangles -le 1800 -and
            $manifest.head_triangles -ge 500 -and $manifest.head_triangles -le 560 -and
            $manifest.bone_roll.neck -eq 0 -and $manifest.bone_roll.head -eq 0 -and
            $manifest.shoulder_distance_m -lt .36 -and [Math]::Abs($manifest.aabb_godot[1]) -le .003
        Record "Sterling permitted rebuild | $ok"
    }
    if (!$ok) { $fail++ }
    Record "SHA-256 $([IO.Path]::GetFileName($file.Path)) | $ok | $hash"
    [pscustomobject]@{Path=$file.Path;Hash=$hash}
})
[IO.File]::WriteAllText((Join-Path $Base ("sha256-after" + $(if ($LogPrefix -ne "final") { "-$LogPrefix" }) + ".csv")), (($after | ConvertTo-Csv -NoTypeInformation) -join "`n") + "`n", $Utf8)
Record "Total | 31 suites + 10 smokes + $protectedCount SHA checks | $passTotal PASS | $fail failed checks"
[IO.File]::WriteAllText((Join-Path $Base ("$LogPrefix-gate.log")), ($results -join "`n") + "`n", $Utf8)
exit [int]($fail -gt 0)
