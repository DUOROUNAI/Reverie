#requires -Version 5.1
<#
.SYNOPSIS
  Create an offline per-user package from a prebuilt, self-contained win-x64 publish.
  The development output folder is never enumerated or zipped as a whole.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ReleaseDir,
    [string]$Version,
    [switch]$Test
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$project = Split-Path -Parent $PSScriptRoot
$source = (Resolve-Path -LiteralPath $ReleaseDir).Path
# Windows owns its version. A command-line value only asserts what we expect
# to package. Never let a new filename turn a preview binary into a stable one.
$csproj = Join-Path $project 'ReverieWin\ReverieWin.csproj'
$versions = @(([xml](Get-Content -Raw -LiteralPath $csproj)).SelectNodes('/Project/PropertyGroup/Version'))
if ($versions.Count -ne 1) { throw 'Expected one Windows project Version.' }
$declared = $versions[0].InnerText
if ($declared.Length -gt 49 -or $declared -cnotmatch '\A(?:0|[1-9][0-9]{0,8})(?:\.(?:0|[1-9][0-9]{0,8})){2}(?:-[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*)?\z') {
    throw 'Use a Windows X.Y.Z release version or a prerelease such as X.Y.Z-preview.N.'
}
if ($PSBoundParameters.ContainsKey('Version') -and $Version -cne $declared) {
    throw "Package version differs from Windows project version $declared."
}
$Version = $declared
$audit = Join-Path $source 'audit'
$bundle = Join-Path $source 'ReverieWin.exe'
if ((Get-FileHash -LiteralPath $bundle -Algorithm SHA256).Hash -ne (Get-Content (Join-Path $audit 'bundle.sha256') -Raw).Trim()) {
    throw 'Rebuild the self-contained executable. Bundle digest does not match the publish output.'
}
$productVersion = $null
foreach ($binary in 'audit/ReverieWin.dll','ReverieWin.exe') {
    $info = [Diagnostics.FileVersionInfo]::GetVersionInfo((Join-Path $source $binary))
    if (!$info.ProductVersion -or $info.ProductVersion.Split('+')[0] -cne $Version) {
        throw "Rebuild $binary for Windows $Version before packaging."
    }
    if ($productVersion -and $productVersion -cne $info.ProductVersion) {
        throw 'ReverieWin.exe and ReverieWin.dll have different build metadata.'
    }
    $productVersion = $info.ProductVersion
}
# Keep .NET Framework rehearsal paths below MAX_PATH in nested checkouts.
$build = Join-Path $project ('_shots\release-test\' + [IO.Path]::GetRandomFileName())
$destination = Join-Path $project '_shots\packages'
$null = New-Item -ItemType Directory -Path $build
$utf8 = New-Object System.Text.UTF8Encoding($false)
$csc = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$compression = Join-Path $env:windir 'Microsoft.NET\assembly\GAC_MSIL\System.IO.Compression\v4.0_4.0.0.0__b77a5c561934e089\System.IO.Compression.dll'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

# Keep the old layout available for upgrading and rolling back pre-bundle releases.
$legacy = @(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Files.txt'))
$files = [ordered]@{}
$files.Add('Welcome.txt', (Join-Path $PSScriptRoot 'Welcome.txt'))
$files.Add('Reverie-LICENSE.txt', (Join-Path (Split-Path -Parent $project) 'LICENSE'))
$files.Add('Reverie-MIT.txt', (Join-Path $project 'docs\attribution\Reverie-MIT.txt'))
$files.Add('NAudio-MIT.txt', (Join-Path $PSScriptRoot 'NAudio-MIT.txt'))
$files.Add('Rounded-Mplus-OFL.txt', (Join-Path (Split-Path -Parent $project) 'app\Resources\Fonts\M+Rounded1c-LICENSE.txt'))
$files.Add('CloudMusicPlayer-MIT.txt', (Join-Path $PSScriptRoot 'CloudMusicPlayer-MIT.txt'))

$legacyIndex = Join-Path $build 'legacy.txt'
[IO.File]::WriteAllLines($legacyIndex, [string[]]($legacy + @($files.Keys)), $utf8)
$files.Add('ReverieWin.exe', $bundle)
$files.Add('Resources/Reverie.ico', (Join-Path $source 'Resources/Reverie.ico'))
$files.Add('Reverie-Lab.html', (Join-Path $build 'Reverie-Lab.html'))
& node (Join-Path $PSScriptRoot 'lab.mjs') $files['Reverie-Lab.html']
if ($LASTEXITCODE -ne 0) { throw 'Could not generate the offline product showcase.' }

$deps = Get-Content -Raw -LiteralPath (Join-Path $audit 'ReverieWin.deps.json') | ConvertFrom-Json
$runtime = Get-Content -Raw -LiteralPath (Join-Path $audit 'ReverieWin.runtimeconfig.json') | ConvertFrom-Json
$included = $runtime.runtimeOptions.includedFrameworks
$runtimeVersion = ($included | Where-Object name -eq 'Microsoft.WindowsDesktop.App').version
if ($deps.runtimeTarget.name -cne '.NETCoreApp,Version=v10.0/win-x64' -or
    "ReverieWin/$Version" -cnotin $deps.libraries.PSObject.Properties.Name -or
    'NAudio/2.2.1' -notin $deps.libraries.PSObject.Properties.Name -or
    $runtimeVersion -notmatch '^10\.0\.\d+$' -or
    ($included | Where-Object name -eq 'Microsoft.NETCore.App').version -cne $runtimeVersion) {
    throw 'Expected a self-contained .NET 10 x64 publish with matching application and runtime versions.'
}
# Reject new application files, loose assets and changes to the native or WPF pack sources.
$inputs = @(Get-Content -Encoding UTF8 -LiteralPath (Join-Path $audit 'inputs.txt') |
    ConvertFrom-Csv -Delimiter '|' -Header File,Provider,Version,Source)
$packs = @{}
$application = foreach ($inputFile in $inputs) {
    if ($inputFile.Provider -in 'Microsoft.NETCore.App.Runtime.win-x64','Microsoft.WindowsDesktop.App.Runtime.win-x64') {
        if ($inputFile.Version -ne $runtimeVersion -or
            $inputFile.File -notmatch '^(?:[a-zA-Z-]+[\\/])?[A-Za-z0-9_.-]+\.dll$' -or
            (Split-Path -Leaf $inputFile.Source) -cne (Split-Path -Leaf $inputFile.File)) {
            throw "Unexpected runtime input: $($inputFile.File)"
        }
        $pack = $inputFile.Source.Split([string[]]@('\runtimes\'), [StringSplitOptions]::None)[0]
        if ((Split-Path -Leaf $pack) -ne $runtimeVersion -or
            (Split-Path -Leaf (Split-Path -Parent $pack)) -ne $inputFile.Provider) {throw 'Unexpected runtime package path.'}
        $packs[$inputFile.Provider]=$pack
    } else { $inputFile.File }
}
if (Compare-Object @($legacy | Where-Object { $_ -ne 'Resources/Reverie.ico' }) @($application) -CaseSensitive) {
    throw 'Bundle contains unexpected application files. Review Files.txt.'
}
foreach ($essential in 'System.Private.CoreLib.dll','PresentationFramework.dll','PresentationNative_cor3.dll') {
    if ($essential -notin $inputs.File) {throw "Missing $essential"}
}
# Leave native WPF libraries in the managed installation directory. Verify
# the exact list and bytes against the same runtime pack as the managed code.
$native = @($inputs | Where-Object { $_.Source -like '*\runtimes\win-x64\native\*' })
$required = @('D3DCompiler_47_cor3.dll','PenImc_cor3.dll','PresentationNative_cor3.dll','vcruntime140_cor3.dll','wpfgfx_cor3.dll')
if (Compare-Object $required @($native.File) -CaseSensitive) {throw 'Review the Windows Desktop native library list.'}
foreach ($lib in $native) {
    $file = Join-Path $source $lib.File
    if ($lib.Provider -ne 'Microsoft.WindowsDesktop.App.Runtime.win-x64' -or
        (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -cne (Get-FileHash -LiteralPath $lib.Source -Algorithm SHA256).Hash) {
        throw "Unexpected native library: $($lib.File)"
    }
    $files.Add($lib.File,$file)
}
$core=$packs['Microsoft.NETCore.App.Runtime.win-x64']
$files.Add('DotNet-LICENSE.txt',(Join-Path $core 'LICENSE.TXT'))
$files.Add('DotNet-ThirdParty.txt',(Join-Path $core 'THIRD-PARTY-NOTICES.TXT'))
$files.Add('WindowsDesktop-LICENSE.txt',(Join-Path $packs['Microsoft.WindowsDesktop.App.Runtime.win-x64'] 'LICENSE'))

# The default CodeView record may contain the full local build path even without a .pdb in the package.
$forbidden = '(?i)[A-Z]:[\\/]Users[\\/]|[\\/]home[\\/][a-z0-9_-]+[\\/]|-----BEGIN [A-Z ]*PRIVATE KEY-----|(?:sk-|github_pat_|ghp_)[a-z0-9_-]{22,}'
# Audit the uncompressed application assembly before packaging. The SDK input list
# above covers runtime binaries. Only the checked EXE, icon and notices are copied.
foreach ($item in Get-ChildItem -LiteralPath $audit -File -Filter 'ReverieWin.*') {
    $bytes = [IO.File]::ReadAllBytes($item.FullName)
    $ascii = [Text.Encoding]::ASCII.GetString($bytes)
    if ($ascii -match $forbidden -or [Text.Encoding]::Unicode.GetString($bytes) -match $forbidden -or
        [Text.Encoding]::Unicode.GetString($bytes, 1, $bytes.Length - 1) -match $forbidden -or $ascii.Contains('CheckMusicRest')) {
        throw "Refusing a calibration build or non-distributable application input: $($item.Name)"
    }
}
$manifest = @('Reverie.Windows.3', $Version)
$payload = Join-Path $build 'release.zip'
$archive = [IO.Compression.ZipFile]::Open($payload,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($item in $files.GetEnumerator()) {
        $path = $item.Value
        if ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Refusing a link in place of $($item.Key)"
        }
        if ($item.Key -like '*.html' -or $item.Key -like '*.txt') {
            $bytes = [IO.File]::ReadAllBytes($path)
            $ascii = [Text.Encoding]::ASCII.GetString($bytes)
            if ($ascii -match $forbidden -or [Text.Encoding]::Unicode.GetString($bytes) -match $forbidden -or
                [Text.Encoding]::Unicode.GetString($bytes, 1, $bytes.Length - 1) -match $forbidden) {
                throw "Profile path or credential-like data in $($item.Key). Rebuild with -p:DebugType=None -p:DebugSymbols=false and check source."
            }
        }
        $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $path, $item.Key)
        $manifest += (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash + ' ' + $item.Key
    }
} finally { $archive.Dispose() }
$index = Join-Path $build 'manifest.txt'
[IO.File]::WriteAllLines($index, [string[]]$manifest, $utf8)
$setup = Join-Path $build "Reverie-$Version-win-x64.exe"
$compilerArgs = @('/nologo','/platform:x64','/optimize+','/debug-','/warnaserror','/codepage:65001',
    "/reference:$compression",'/reference:System.Windows.Forms.dll','/reference:System.Drawing.dll','/reference:Microsoft.CSharp.dll',
    "/resource:$payload,Payload","/resource:$index,Manifest","/resource:$legacyIndex,LegacyFiles","/win32icon:$($files['Resources/Reverie.ico'])",
    "/win32manifest:$(Join-Path $project 'ReverieWin\app.manifest')")
$setupCode = Join-Path $PSScriptRoot 'Setup.cs'
if ($Test) {
    $check = Join-Path $build 'Rehearse.exe'
    & $csc @compilerArgs '/target:exe' '/define:REHEARSAL' "/out:$check" $setupCode (Join-Path $PSScriptRoot 'Rehearse.cs')
    if ($LASTEXITCODE -ne 0) { throw 'Rehearsal compilation failed.' }
    & $check
    if ($LASTEXITCODE -ne 0) { throw 'Isolated package rehearsal failed.' }
}
& $csc @compilerArgs '/target:winexe' "/out:$setup" $setupCode
if ($LASTEXITCODE -ne 0) { throw 'Setup compilation failed.' }
if ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($setup)) -match $forbidden) {
    throw 'Unexpected path or secret detected in installer.'
}
$null = New-Item -ItemType Directory -Path $destination -Force
$filename = Split-Path -Leaf $setup
$result = Join-Path $destination $filename
$sha = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
if (Test-Path -LiteralPath $result) { throw "Installer for $Version already exists. Use a unique package version." }
[IO.File]::Copy($setup,$result,$false)
[IO.File]::WriteAllText($result + '.sha256', "$sha  $filename", $utf8)
Write-Output "Package $result"
Write-Output "SHA256 $sha"
Write-Output "Payload $($files.Count) files. Desktop Runtime $runtimeVersion x64, offline showcase and embedded Rounded M+ 1c."
