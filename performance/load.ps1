param()

$ErrorActionPreference = 'Stop'
$workspace = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $workspace
$jmeterHome = Join-Path $workspace 'outputs\tools\apache-jmeter-5.6.3'
$guiOut = Join-Path $workspace 'outputs\load-test\gui'
New-Item -ItemType Directory -Path $guiOut -Force | Out-Null
$stamp = (Get-Date).ToUniversalTime().ToString("yyyyMMdd't'HHmmss'Z'")
$runDir = Join-Path $guiOut $stamp
New-Item -ItemType Directory -Path $runDir -Force | Out-Null

function Show-LauncherError([string]$message) {
    $log = Join-Path $guiOut 'launcher-error.log'
    "$(Get-Date -Format o) $message" | Set-Content -LiteralPath $log -Encoding UTF8
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show($message, 'Pandora 性能测试') | Out-Null
    } catch {}
}

try {
    $javaCommand = (Get-Command java.exe -CommandType Application | Select-Object -First 1).Source
    $javaBin = Split-Path -Parent $javaCommand
    if ($env:JAVA_HOME) { $javaBin = Join-Path $env:JAVA_HOME 'bin' }
    $env:JAVA_HOME = Split-Path -Parent $javaBin
    $env:NO_PROXY = '127.0.0.1,localhost'

    $planFile = Join-Path $workspace 'performance\gui\完整性能测试.jmx'
    if (-not (Test-Path -LiteralPath $planFile)) { throw "缺少完整测试计划: $planFile" }
    $jmeterCmd = Join-Path $jmeterHome 'bin\jmeter.bat'
    if (-not (Test-Path -LiteralPath $jmeterCmd)) { throw "未找到 JMeter: $jmeterCmd" }

    $propsFile = Join-Path $runDir 'session.properties'
    $lines = @(
        ('guiRepo=' + ($workspace -replace '\\', '/'))
        ('guiRunDir=' + ($runDir -replace '\\', '/'))
        ('guiJtl=' + ((Join-Path $runDir 'results.jtl') -replace '\\', '/'))
    )
    [IO.File]::WriteAllText($propsFile, ($lines -join "`n") + "`n", (New-Object Text.UTF8Encoding($false)))

    $env:Path = "$javaBin;$env:Path"
    $env:JM_START = 'start'
    $env:JM_LAUNCH = 'javaw.exe'
    $arguments = '-t "{0}" -q "{1}" -j "{2}"' -f $planFile, $propsFile, (Join-Path $runDir 'jmeter.log')
    Start-Process -FilePath $jmeterCmd -ArgumentList $arguments `
        -WorkingDirectory $workspace -WindowStyle Hidden | Out-Null
} catch {
    Show-LauncherError $_.Exception.Message
    exit 1
}
