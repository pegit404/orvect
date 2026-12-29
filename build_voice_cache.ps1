param([string[]]$Keys)
# 本機測試用。透過 Windows 已安裝的英文女聲建立個人快取，不隨遊戲散布。
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech
$source = Get-Content -Raw -Encoding UTF8 "$PSScriptRoot/game/data/ai_voice.json" | ConvertFrom-Json
$rules = Get-Content -Raw -Encoding UTF8 "$PSScriptRoot/game/data/voyage_rules.json" | ConvertFrom-Json
$folder = Join-Path $env:APPDATA 'Godot/app_userdata/ORVECT/ai_zira'
[System.IO.Directory]::CreateDirectory($folder) | Out-Null
$speaker = New-Object System.Speech.Synthesis.SpeechSynthesizer
try {
    $speaker.SelectVoice('Microsoft Zira Desktop')
    $clips = @{}
    foreach ($line in $source.lines.PSObject.Properties) {
        $clips[$line.Name] = $line.Value[0]
    }
    $amounts = @{}
    $amounts[0] = $true
    for ($i=0; $i -lt $rules.daily_distance_fuel_cap; $i++) {
        if (!$amounts.ContainsKey($i)) { continue }
        foreach ($item in $rules.fuel_by_task_size.PSObject.Properties) {
            $added = [Math]::Min([int]$item.Value, [int]($rules.daily_distance_fuel_cap - $i))
            $amounts[($i + $added)] = $true
            $clips["task_$added"] = $source.task.Replace('{fuel}', "$added")
        }
    }
    foreach ($key in $clips.Keys) {
        if ($Keys -and $key -notin $Keys) { continue }
        $speaker.Rate = 1
        $speaker.SetOutputToWaveFile((Join-Path $folder "$key.wav"))
        $speaker.Speak($clips[$key])
        $speaker.SetOutputToNull()
    }
    Write-Output "Voice cache ready in $folder"
} finally {
    $speaker.Dispose()
}
