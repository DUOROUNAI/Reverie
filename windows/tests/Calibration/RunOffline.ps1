# Run the WPF calibration entry point only, in fresh, disposable preference folders.
[CmdletBinding()]
param([string]$Output='_shots/offline',[switch]$SkipBuild,[switch]$Bundled,[int]$TimeoutSeconds=120)
$ErrorActionPreference='Stop'
Push-Location (Join-Path $PSScriptRoot '..\..')
try {
    if (Get-Command node -ErrorAction SilentlyContinue) {
        node distribution/sync-design.mjs --check
        if ($LASTEXITCODE) {throw 'macOS design inputs changed. Inspect the Swift diff before syncing.'}
    } else { Write-Warning 'Node unavailable. Run the macOS design check separately.' }
    # Join-Path also prefixes drive-qualified paths, producing e.g. C:\repo\D:\checks.
    if(![IO.Path]::IsPathRooted($Output)) { $Output=Join-Path $PWD $Output }
    $root=[IO.Path]::GetFullPath($Output)
    $check=Join-Path $root 'check'
    if($Bundled -and !$SkipBuild){
        dotnet publish ReverieWin -c Release -p:ReverieBundle=true -p:Calibration=true -o $check -v:q
        if ($LASTEXITCODE){throw 'Bundled calibration build failed'}
    }elseif(!$SkipBuild){
        dotnet build ReverieWin --no-restore -c Release -p:Calibration=true -o $check -v:q
        if ($LASTEXITCODE){throw 'Calibration build failed'}
    }
    $app=Join-Path $check $(if($Bundled){'audit/ReverieWin.dll'}else{'ReverieWin.dll'})
    $runner=if($Bundled){Join-Path $check 'ReverieWin.exe'}else{'dotnet'}
    if (!(Test-Path $app) -or ![Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($app)).Contains('CheckDaily')){
        throw 'Expected a CALIBRATION build'
    }
    $suite=Join-Path $root 'suite'
    if($Bundled -and $env:DOTNET_BUNDLE_EXTRACT_BASE_DIR){
        New-Item -ItemType Directory -Path $env:DOTNET_BUNDLE_EXTRACT_BASE_DIR -Force | Out-Null
    }
    New-Item -ItemType Directory -Path $suite -Force | Out-Null
    $failed=@()
    $all=@('music-rest','music-layout','shared-quota','artwork','storage','first-run','library','music-tint','quota-rings',
        'framing','transparency','scroll-position','tone','caption','finishes','inline-settings','wizard-dialogs',
        'responsiveness','parity','daily','desk','motion','simulator-check','live-simulator','baseline')
    foreach($name in $all) {
        $folder=Join-Path $suite $name
        $a=@(('"'+$app+'"'))
        if($Bundled){$a=@()}
        if($name -ne 'baseline'){$a+="--$name"}
        $a+=('"'+$folder+'"')
        $p=Start-Process $runner -ArgumentList $a -PassThru -WindowStyle Hidden -RedirectStandardOutput "$folder.log" -RedirectStandardError "$folder.err"
        if(!$p.WaitForExit($TimeoutSeconds*1000)){
            $p.Kill()
            $p.WaitForExit()
            $failed+=$name
            Write-Host "$name TIMEOUT"
        }else{
            $p.WaitForExit()
            if($p.ExitCode -ne 0){
                $failed+=$name
                Write-Host "$name FAILED ($($p.ExitCode)) $(Get-Content "$folder.err" -First 1)"
            }else{
                Write-Host "$name OK $(Get-Content "$folder.log" -Tail 1)"
            }
        }
        $p.Dispose()
    }
    if($failed.Count){throw "Failed $failed"}
    Write-Host "PASS $($all.Count) offline suites"
} finally { Pop-Location }
