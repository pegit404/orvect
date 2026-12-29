param([string]$Godot = 'godot', [string]$Blender = 'blender', [switch]$Voice)
$root=Split-Path $PSScriptRoot
$oldData=$env:APPDATA
$oldLocal=$env:LOCALAPPDATA
$Godot=(Get-Command $Godot -ErrorAction Stop).Source
$Blender=(Get-Command $Blender -ErrorAction Stop).Source
Push-Location $root
try {
    $env:APPDATA=Join-Path $env:TEMP ('orvect_test_'+[guid]::NewGuid())
    $env:LOCALAPPDATA=Join-Path $env:APPDATA 'local'
    New-Item -ItemType Directory -Path $env:LOCALAPPDATA -Force | Out-Null
    git lfs fsck
    if($LASTEXITCODE){throw 'Git LFS 檢查失敗'}
    & $Blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/check_blend.py
    if($LASTEXITCODE){throw 'Blender 檔案或路徑檢查失敗'}
    if($Voice){
        powershell.exe -NoProfile -File ./build_voice_cache.ps1
        if($LASTEXITCODE){throw '語音快取建立失敗'}
    }
    foreach($project in 'game','fleet','ORVECT_Preview'){
        foreach($task in 'import','launch'){
            $params=@('--headless','--path',$project)
            if($task -eq 'import'){$params+='--import'}else{$params+=@('--quit-after','40')}
            $log=& $Godot @params 2>&1
            if($LASTEXITCODE -or ($log | Select-String 'ERROR|Failed to load')){
                $log | Select-Object -Last 20
                throw "$project $task 失敗"
            }
            Write-Output "$project $task PASS"
        }
    }

    $failed=0
    foreach($name in 'voyage_rules','flight_model','walk','flight','main_menu','save','prologue_rules','prologue','pause_return','local_task_fuel','mock_task_sync'){
        $params=@('--headless','--path','game')
        if($name -in 'walk','flight'){$params+=@('--fixed-fps','60')}
        if(Test-Path "game/tests/test_$name.tscn"){$params+="res://tests/test_$name.tscn"}else{$params+=@('--script',"res://tests/test_$name.gd")}
        $log=& $godot @params 2>&1
        $code=$LASTEXITCODE
        $issues=$log | Select-String 'ERROR|FAIL|WARNING'
        Write-Output "$name exit=$code $($log[-1])"
        if($code -or $issues){$issues | Select-Object -First 6; $failed++}
    }
    if($failed){throw "測試異常 $failed 組"}
    Write-Output 'ORVECT PASS'
} finally {
    $env:APPDATA=$oldData
    $env:LOCALAPPDATA=$oldLocal
    Pop-Location
}
