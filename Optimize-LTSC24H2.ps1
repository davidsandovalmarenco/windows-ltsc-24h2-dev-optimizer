#requires -RunAsAdministrator
<#
.SYNOPSIS
    Optimize-LTSC24H2-DEV.ps1
    Aggressive-but-safe optimizer for Windows 11 Enterprise LTSC 24H2.

.DESCRIPTION
    Goals:
      - Reduce unnecessary background activity, telemetry, consumer content,
        Game DVR capture and selected non-essential scheduled tasks/services.
      - Preserve Windows stability and developer workloads.
      - NEVER modify power plans, CPU power policy, hibernation, Armoury Crate,
        ASUS services, Defender, Windows Update, SysMain, Windows Search,
        networking, audio, Bluetooth, virtualization or developer runtimes.
      - Create auditable logs, snapshots, backups and reversible changes.

    Modes:
      Analyze : Read-only audit. No system changes.
      Apply   : Apply the aggressive-safe profile.
      Restore : Restore registry/service/task state from a previous Apply run.

.EXAMPLE
    .\Optimize-LTSC24H2-DEV.ps1 -Mode Analyze

.EXAMPLE
    .\Optimize-LTSC24H2-DEV.ps1 -Mode Apply

.EXAMPLE
    .\Optimize-LTSC24H2-DEV.ps1 -Mode Apply -DisableXboxServices

.EXAMPLE
    .\Optimize-LTSC24H2-DEV.ps1 -Mode Restore

.NOTES
    Designed for Windows 11 Enterprise LTSC 24H2 (build 26100 family).
    Default Apply profile is intentionally aggressive on background/telemetry,
    but conservative around core OS, development, security and ASUS power control.
#>

[CmdletBinding()]
param(
    [ValidateSet('Analyze','Apply','Restore')]
    [string]$Mode = 'Analyze',

    [string]$RestoreRunId = 'latest',

    [switch]$DisableXboxServices,
    [switch]$KeepBackgroundApps,
    [switch]$KeepGameDVR,
    [switch]$DisableAnimations,
    [switch]$NoTempCleanup,
    [switch]$NoRestorePoint,
    [switch]$ForceUnsupportedOS
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# ============================================================================
# CONSTANTS / PATHS
# ============================================================================
$ToolName   = 'LTSC24H2 Developer Performance Optimizer'
$ToolVer    = '2.0.0'
$BaseDir    = 'C:\LTSC-DEV-OPT'
$RunsDir    = Join-Path $BaseDir 'runs'
$Stamp      = Get-Date -Format 'yyyyMMdd-HHmmss'
$RunId      = $Stamp
$RunDir     = Join-Path $RunsDir $RunId
$BackupDir  = Join-Path $RunDir 'backup'
$ReportDir  = Join-Path $RunDir 'reports'
$LogFile    = Join-Path $RunDir 'run.log'
$ManifestFile = Join-Path $BackupDir 'manifest.json'

$ProtectedServiceNames = @(
    # Windows core / security / update / diagnostics useful to developers
    'WinDefend','SecurityHealthService','mpssvc','wuauserv','BITS','UsoSvc',
    'WaaSMedicSvc','TrustedInstaller','EventLog','Schedule','RpcSs','DcomLaunch',
    'Winmgmt','CryptSvc','SamSs','ProfSvc','Appinfo','gpsvc','LanmanWorkstation',
    'LanmanServer','Dnscache','Dhcp','NlaSvc','WlanSvc','BthServ','Audiosrv',
    'AudioEndpointBuilder','PlugPlay','Power','WSearch','SysMain','VSS','swprv',
    'vmcompute','vmms','LxssManager','hns','HvHost','ssh-agent',
    # ASUS / Armoury Crate common service names. We never target these anyway.
    'ArmouryCrateService','ASUSOptimization','ASUSAppService','AsusCertService',
    'AsusSystemAnalysis','AsusSystemDiagnosis','ROGLiveService'
)

# Registry changes: aggressive on background/noise, not core system behavior.
$RegistryTweaks = @(
    # Consumer / cloud / suggestions
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableWindowsConsumerFeatures'; Type='DWord'; Value=1; Group='Consumer content' },
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableCloudOptimizedContent'; Type='DWord'; Value=1; Group='Consumer content' },
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableConsumerAccountStateContent'; Type='DWord'; Value=1; Group='Consumer content' },

    # Telemetry / feedback: Enterprise LTSC can honor 0 (Security) where supported.
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name='AllowTelemetry'; Type='DWord'; Value=0; Group='Telemetry' },
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name='DoNotShowFeedbackNotifications'; Type='DWord'; Value=1; Group='Telemetry' },

    # Activity history
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='EnableActivityFeed'; Type='DWord'; Value=0; Group='Activity history' },
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='PublishUserActivities'; Type='DWord'; Value=0; Group='Activity history' },
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='UploadUserActivities'; Type='DWord'; Value=0; Group='Activity history' },

    # Per-user privacy / suggestions
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name='TailoredExperiencesWithDiagnosticDataEnabled'; Type='DWord'; Value=0; Group='Privacy' },
    @{ Path='HKCU:\Software\Microsoft\InputPersonalization'; Name='RestrictImplicitTextCollection'; Type='DWord'; Value=1; Group='Privacy' },
    @{ Path='HKCU:\Software\Microsoft\InputPersonalization'; Name='RestrictImplicitInkCollection'; Type='DWord'; Value=1; Group='Privacy' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name='Enabled'; Type='DWord'; Value=0; Group='Privacy' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SystemPaneSuggestionsEnabled'; Type='DWord'; Value=0; Group='Suggestions' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SoftLandingEnabled'; Type='DWord'; Value=0; Group='Suggestions' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338388Enabled'; Type='DWord'; Value=0; Group='Suggestions' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-353694Enabled'; Type='DWord'; Value=0; Group='Suggestions' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-353696Enabled'; Type='DWord'; Value=0; Group='Suggestions' },

    # Widgets / news feed
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name='AllowNewsAndInterests'; Type='DWord'; Value=0; Group='Widgets' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarDa'; Type='DWord'; Value=0; Group='Widgets' },

    # Edge: do not let it remain resident before/after use.
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='BackgroundModeEnabled'; Type='DWord'; Value=0; Group='Edge background' },
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='StartupBoostEnabled'; Type='DWord'; Value=0; Group='Edge background' }
)

$GameDVRTweaks = @(
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name='AllowGameDVR'; Type='DWord'; Value=0; Group='Game DVR' },
    @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_Enabled'; Type='DWord'; Value=0; Group='Game DVR' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name='AppCaptureEnabled'; Type='DWord'; Value=0; Group='Game DVR' }
)

$BackgroundTweaks = @(
    @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name='LetAppsRunInBackground'; Type='DWord'; Value=2; Group='Background apps' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name='GlobalUserDisabled'; Type='DWord'; Value=1; Group='Background apps' }
)

$AnimationTweaks = @(
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name='VisualFXSetting'; Type='DWord'; Value=2; Group='Animations' },
    @{ Path='HKCU:\Control Panel\Desktop\WindowMetrics'; Name='MinAnimate'; Type='String'; Value='0'; Group='Animations' },
    @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAnimations'; Type='DWord'; Value=0; Group='Animations' }
)

# Explicit allowlist only. If a service isn't here, this script will not tune it.
$ServiceTweaks = @(
    @{ Name='DiagTrack'; Startup='Disabled'; Stop=$true; Reason='Connected User Experiences / telemetry' },
    @{ Name='dmwappushservice'; Startup='Manual'; Stop=$false; Reason='WAP push / diagnostics, keep available on demand' },
    @{ Name='Fax'; Startup='Disabled'; Stop=$true; Reason='Fax service' },
    @{ Name='RemoteRegistry'; Startup='Disabled'; Stop=$true; Reason='Remote registry' },
    @{ Name='RetailDemo'; Startup='Disabled'; Stop=$true; Reason='Retail demo mode' },
    @{ Name='MapsBroker'; Startup='Manual'; Stop=$false; Reason='Downloaded Maps Manager, on-demand only' },
    @{ Name='PhoneSvc'; Startup='Manual'; Stop=$false; Reason='Phone integration, on-demand only' }
)

$XboxServiceTweaks = @(
    @{ Name='XblAuthManager'; Startup='Disabled'; Stop=$true; Reason='Xbox Live authentication' },
    @{ Name='XblGameSave'; Startup='Disabled'; Stop=$true; Reason='Xbox Live game saves' },
    @{ Name='XboxNetApiSvc'; Startup='Disabled'; Stop=$true; Reason='Xbox Live networking' }
)

$TaskTweaks = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask',
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Autochk\Proxy',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
    '\Microsoft\Windows\Maps\MapsToastTask',
    '\Microsoft\Windows\Maps\MapsUpdateTask'
)

# ============================================================================
# RUNTIME STATE
# ============================================================================
$script:Manifest = [ordered]@{
    Tool          = $ToolName
    Version       = $ToolVer
    RunId         = $RunId
    Created       = (Get-Date).ToString('o')
    ComputerName  = $env:COMPUTERNAME
    Registry      = @()
    Services      = @()
    Tasks         = @()
    Notes         = @()
}

# ============================================================================
# LOGGING / UI
# ============================================================================
function Initialize-Directories {
    New-Item -ItemType Directory -Path $BaseDir -Force | Out-Null
    New-Item -ItemType Directory -Path $RunsDir -Force | Out-Null
    New-Item -ItemType Directory -Path $RunDir -Force | Out-Null
    New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
    New-Item -ItemType Directory -Path $ReportDir -Force | Out-Null
}

function Write-Log {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('INFO','OK','WARN','ERROR','SKIP','PROTECT')]
        [string]$Level = 'INFO'
    )

    $line = '[{0}] [{1,-7}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    $line | Out-File -FilePath $LogFile -Append -Encoding utf8

    $color = switch ($Level) {
        'OK'      { 'Green' }
        'WARN'    { 'Yellow' }
        'ERROR'   { 'Red' }
        'SKIP'    { 'DarkGray' }
        'PROTECT' { 'Cyan' }
        default   { 'Gray' }
    }
    Write-Host $line -ForegroundColor $color
}

function Show-Banner {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host " $ToolName v$ToolVer" -ForegroundColor Cyan
    Write-Host ' Aggressive background tuning. Core/developer-safe by design.' -ForegroundColor White
    Write-Host ' POWER / ARMOURY CRATE: PROTECTED - NEVER MODIFIED' -ForegroundColor Green
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ''
}

# ============================================================================
# PLATFORM / SAFETY
# ============================================================================
function Get-SystemIdentity {
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu = Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, AdapterRAM

    [pscustomobject]@{
        OSCaption    = $os.Caption
        OSVersion    = $os.Version
        BuildNumber  = [int]$os.BuildNumber
        Manufacturer = $cs.Manufacturer
        Model        = $cs.Model
        CPU          = $cpu.Name
        RAMGB        = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        GPU          = ($gpu | ForEach-Object { $_.Name }) -join ' | '
    }
}

function Test-SupportedOS {
    param([Parameter(Mandatory)]$System)

    $isWindows11 = $System.OSCaption -match 'Windows 11'
    $isLTSC      = $System.OSCaption -match 'LTSC'
    $is24H2Build = $System.BuildNumber -ge 26100 -and $System.BuildNumber -lt 26200

    if ($isWindows11 -and $isLTSC -and $is24H2Build) {
        Write-Log "Supported OS detected -> $($System.OSCaption) build $($System.BuildNumber)" 'OK'
        return $true
    }

    $msg = "Expected Windows 11 Enterprise LTSC 24H2 (26100.x). Detected: $($System.OSCaption), build $($System.BuildNumber)."
    if ($ForceUnsupportedOS) {
        Write-Log "$msg Continuing because -ForceUnsupportedOS was specified." 'WARN'
        return $true
    }

    Write-Log $msg 'ERROR'
    return $false
}

function Write-ProtectionSummary {
    Write-Log 'Power configuration -> UNTOUCHED. No powercfg, no CPU min/max, no plan switching.' 'PROTECT'
    Write-Log 'ASUS / Armoury Crate services -> UNTOUCHED.' 'PROTECT'
    Write-Log 'Defender / Firewall / Windows Update -> UNTOUCHED.' 'PROTECT'
    Write-Log 'SysMain / Windows Search -> UNTOUCHED.' 'PROTECT'
    Write-Log 'WSL / Hyper-V / Docker plumbing / virtualization -> UNTOUCHED.' 'PROTECT'
    Write-Log 'Networking / audio / Bluetooth / storage drivers -> UNTOUCHED.' 'PROTECT'
}

# ============================================================================
# SNAPSHOTS / ANALYSIS
# ============================================================================
function Capture-SystemSnapshot {
    param([Parameter(Mandatory)][string]$Suffix)

    Get-CimInstance Win32_OperatingSystem |
        Select-Object CSName, Caption, Version, BuildNumber, LastBootUpTime,
            @{n='FreeRAM_MB';e={[math]::Round($_.FreePhysicalMemory/1024,0)}},
            @{n='TotalRAM_MB';e={[math]::Round($_.TotalVisibleMemorySize/1024,0)}} |
        Export-Csv (Join-Path $ReportDir "os-$Suffix.csv") -NoTypeInformation -Encoding UTF8

    Get-Process |
        Sort-Object WorkingSet64 -Descending |
        Select-Object -First 80 Name, Id,
            @{n='RAM_MB';e={[math]::Round($_.WorkingSet64/1MB,1)}}, CPU, Handles |
        Export-Csv (Join-Path $ReportDir "processes-$Suffix.csv") -NoTypeInformation -Encoding UTF8

    Get-Service |
        Sort-Object Status, DisplayName |
        Select-Object Name, DisplayName, Status, StartType |
        Export-Csv (Join-Path $ReportDir "services-$Suffix.csv") -NoTypeInformation -Encoding UTF8

    Get-CimInstance Win32_StartupCommand |
        Select-Object Name, Command, Location, User |
        Export-Csv (Join-Path $ReportDir "startup-$Suffix.csv") -NoTypeInformation -Encoding UTF8

    Write-Log "Snapshot captured -> $Suffix" 'OK'
}

function Show-AnalyzeReport {
    param([Parameter(Mandatory)]$System)

    Write-Host ''
    Write-Host 'SYSTEM' -ForegroundColor Cyan
    Write-Host "  OS       : $($System.OSCaption) $($System.OSVersion) build $($System.BuildNumber)"
    Write-Host "  Device   : $($System.Manufacturer) $($System.Model)"
    Write-Host "  CPU      : $($System.CPU)"
    Write-Host "  RAM      : $($System.RAMGB) GB"
    Write-Host "  GPU      : $($System.GPU)"

    $os = Get-CimInstance Win32_OperatingSystem
    $usedRamGB = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
    $freeRamGB = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    $procCount = (Get-Process).Count
    $runningSvc = (Get-Service | Where-Object Status -eq 'Running').Count

    Write-Host ''
    Write-Host 'CURRENT LOAD' -ForegroundColor Cyan
    Write-Host "  Processes         : $procCount"
    Write-Host "  Running services  : $runningSvc"
    Write-Host "  RAM used          : $usedRamGB GB"
    Write-Host "  RAM free          : $freeRamGB GB"

    Write-Host ''
    Write-Host 'TOP RAM PROCESSES' -ForegroundColor Cyan
    Get-Process |
        Sort-Object WorkingSet64 -Descending |
        Select-Object -First 12 Name, @{n='RAM_MB';e={[math]::Round($_.WorkingSet64/1MB,1)}} |
        Format-Table -AutoSize

    Write-Host 'TARGET SERVICE STATUS' -ForegroundColor Cyan
    $targets = @($ServiceTweaks)
    if ($DisableXboxServices) { $targets += $XboxServiceTweaks }
    foreach ($target in $targets) {
        $svc = Get-CimInstance Win32_Service -Filter "Name='$($target.Name)'" -ErrorAction SilentlyContinue
        if ($null -ne $svc) {
            Write-Host ('  {0,-22} Start={1,-9} State={2,-8} -> target {3}' -f $svc.Name,$svc.StartMode,$svc.State,$target.Startup)
        }
    }

    Write-Host ''
    Write-Host 'AGGRESSIVE-SAFE APPLY WILL:' -ForegroundColor Yellow
    Write-Host '  + Disable telemetry/consumer suggestions/activity history where supported'
    Write-Host '  + Stop Edge background mode/startup boost'
    if (-not $KeepBackgroundApps) { Write-Host '  + Restrict Store/UWP background apps' }
    if (-not $KeepGameDVR)       { Write-Host '  + Disable Game DVR background capture' }
    Write-Host '  + Disable selected CEIP/feedback/compatibility scheduled tasks'
    Write-Host '  + Tune only an explicit allowlist of non-core services'
    if ($DisableXboxServices)    { Write-Host '  + Disable Xbox Live services (explicitly requested)' }
    if ($DisableAnimations)      { Write-Host '  + Disable selected UI animations (explicitly requested)' }
    if (-not $NoTempCleanup)     { Write-Host '  + Clean standard temporary folders' }

    Write-Host ''
    Write-Host 'WILL NOT TOUCH:' -ForegroundColor Green
    Write-Host '  Power plans / Armoury Crate / ASUS control / CPU power policy'
    Write-Host '  Defender / Firewall / Windows Update / SysMain / Windows Search'
    Write-Host '  WSL / Hyper-V / Docker / networking / audio / Bluetooth / drivers'
    Write-Host ''
}

# ============================================================================
# MANIFEST / BACKUP
# ============================================================================
function Save-Manifest {
    $script:Manifest | ConvertTo-Json -Depth 12 | Out-File -FilePath $ManifestFile -Encoding UTF8
}

function Ensure-RegistryPath {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }
}

function Get-RegistryValueState {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name
    )

    if (-not (Test-Path $Path)) {
        return [pscustomobject]@{ Path=$Path; Name=$Name; Existed=$false; Type=$null; Value=$null }
    }

    $key = Get-Item -Path $Path
    $names = @($key.GetValueNames())
    if ($names -notcontains $Name) {
        return [pscustomobject]@{ Path=$Path; Name=$Name; Existed=$false; Type=$null; Value=$null }
    }

    $value = $key.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $kind = $key.GetValueKind($Name).ToString()
    [pscustomobject]@{ Path=$Path; Name=$Name; Existed=$true; Type=$kind; Value=$value }
}

function Set-RegistryTweak {
    param([Parameter(Mandatory)][hashtable]$Tweak)

    try {
        $before = Get-RegistryValueState -Path $Tweak.Path -Name $Tweak.Name
        $script:Manifest.Registry += $before

        Ensure-RegistryPath -Path $Tweak.Path
        New-ItemProperty -Path $Tweak.Path -Name $Tweak.Name -PropertyType $Tweak.Type -Value $Tweak.Value -Force | Out-Null
        Write-Log "REG [$($Tweak.Group)] -> $($Tweak.Path) :: $($Tweak.Name) = $($Tweak.Value)" 'OK'
    }
    catch {
        Write-Log "REG failed -> $($Tweak.Path) :: $($Tweak.Name) :: $($_.Exception.Message)" 'ERROR'
    }
}

function Set-ServiceTweak {
    param([Parameter(Mandatory)][hashtable]$Tweak)

    if ($ProtectedServiceNames -contains $Tweak.Name) {
        Write-Log "Service protection blocked target -> $($Tweak.Name)" 'PROTECT'
        return
    }

    try {
        $svc = Get-CimInstance Win32_Service -Filter "Name='$($Tweak.Name)'" -ErrorAction Stop
        if ($null -eq $svc) {
            Write-Log "Service not present -> $($Tweak.Name)" 'SKIP'
            return
        }

        $script:Manifest.Services += [pscustomobject]@{
            Name      = $svc.Name
            StartMode = $svc.StartMode
            State     = $svc.State
        }

        Set-Service -Name $Tweak.Name -StartupType $Tweak.Startup -ErrorAction Stop
        if ($Tweak.Stop -and $svc.State -ne 'Stopped') {
            Stop-Service -Name $Tweak.Name -Force -ErrorAction Stop
        }
        Write-Log "SERVICE -> $($Tweak.Name) = $($Tweak.Startup) | $($Tweak.Reason)" 'OK'
    }
    catch {
        Write-Log "SERVICE skip/fail -> $($Tweak.Name) :: $($_.Exception.Message)" 'WARN'
    }
}

function Split-TaskFullPath {
    param([Parameter(Mandatory)][string]$FullPath)

    $normalized = $FullPath.Trim()
    $lastSlash = $normalized.LastIndexOf('\')
    if ($lastSlash -lt 1) { throw "Invalid scheduled task path: $FullPath" }

    $taskPath = $normalized.Substring(0, $lastSlash + 1)
    $taskName = $normalized.Substring($lastSlash + 1)
    [pscustomobject]@{ TaskPath=$taskPath; TaskName=$taskName }
}

function Disable-TaskTweak {
    param([Parameter(Mandatory)][string]$FullPath)

    try {
        $p = Split-TaskFullPath -FullPath $FullPath
        $task = Get-ScheduledTask -TaskPath $p.TaskPath -TaskName $p.TaskName -ErrorAction Stop
        $wasEnabled = [bool]$task.Settings.Enabled

        $script:Manifest.Tasks += [pscustomobject]@{
            FullPath   = $FullPath
            TaskPath   = $p.TaskPath
            TaskName   = $p.TaskName
            WasEnabled = $wasEnabled
        }

        if ($wasEnabled) {
            Disable-ScheduledTask -InputObject $task -ErrorAction Stop | Out-Null
            Write-Log "TASK disabled -> $FullPath" 'OK'
        }
        else {
            Write-Log "TASK already disabled -> $FullPath" 'SKIP'
        }
    }
    catch {
        Write-Log "TASK absent/skip -> $FullPath" 'SKIP'
    }
}

# ============================================================================
# RESTORE POINT / CLEANUP
# ============================================================================
function Try-CreateRestorePoint {
    if ($NoRestorePoint) {
        Write-Log 'Restore point skipped by -NoRestorePoint.' 'SKIP'
        return
    }

    try {
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" | Out-Null
        Checkpoint-Computer -Description "Before $ToolName $RunId" -RestorePointType 'MODIFY_SETTINGS' | Out-Null
        Write-Log 'System Restore point created.' 'OK'
    }
    catch {
        Write-Log "Restore point unavailable -> $($_.Exception.Message). Manifest backup still active." 'WARN'
    }
}

function Clear-TempSafe {
    if ($NoTempCleanup) {
        Write-Log 'Temporary-file cleanup skipped by -NoTempCleanup.' 'SKIP'
        return
    }

    $targets = @(
        $env:TEMP,
        "$env:LOCALAPPDATA\Temp",
        "$env:WINDIR\Temp"
    ) | Select-Object -Unique

    foreach ($target in $targets) {
        if ([string]::IsNullOrWhiteSpace($target) -or -not (Test-Path $target)) { continue }
        try {
            Get-ChildItem -LiteralPath $target -Force -ErrorAction SilentlyContinue |
                Remove-Item -Force -Recurse -ErrorAction SilentlyContinue
            Write-Log "TEMP cleaned -> $target" 'OK'
        }
        catch {
            Write-Log "TEMP partial/skip -> $target" 'WARN'
        }
    }
}

# ============================================================================
# RESTORE
# ============================================================================
function Resolve-RestoreManifest {
    param([Parameter(Mandatory)][string]$RequestedRunId)

    if (-not (Test-Path $RunsDir)) {
        throw "No previous runs found in $RunsDir"
    }

    if ($RequestedRunId -eq 'latest') {
        $candidate = Get-ChildItem -Path $RunsDir -Directory |
            Sort-Object Name -Descending |
            ForEach-Object {
                $m = Join-Path $_.FullName 'backup\manifest.json'
                if (Test-Path $m) { $m }
            } |
            Select-Object -First 1

        if (-not $candidate) { throw 'No manifest.json found in previous runs.' }
        return $candidate
    }

    $path = Join-Path (Join-Path $RunsDir $RequestedRunId) 'backup\manifest.json'
    if (-not (Test-Path $path)) { throw "Manifest not found for RunId: $RequestedRunId" }
    return $path
}

function Restore-RegistryEntry {
    param([Parameter(Mandatory)]$Entry)

    try {
        if (-not [bool]$Entry.Existed) {
            if (Test-Path $Entry.Path) {
                Remove-ItemProperty -Path $Entry.Path -Name $Entry.Name -ErrorAction SilentlyContinue
            }
            Write-Log "RESTORE REG removed newly-created value -> $($Entry.Path) :: $($Entry.Name)" 'OK'
            return
        }

        Ensure-RegistryPath -Path $Entry.Path
        New-ItemProperty -Path $Entry.Path -Name $Entry.Name -PropertyType $Entry.Type -Value $Entry.Value -Force | Out-Null
        Write-Log "RESTORE REG -> $($Entry.Path) :: $($Entry.Name)" 'OK'
    }
    catch {
        Write-Log "RESTORE REG failed -> $($Entry.Path) :: $($Entry.Name) :: $($_.Exception.Message)" 'ERROR'
    }
}

function Restore-ServiceEntry {
    param([Parameter(Mandatory)]$Entry)

    if ($ProtectedServiceNames -contains [string]$Entry.Name) {
        Write-Log "RESTORE service protection -> $($Entry.Name) was never expected to be changed." 'PROTECT'
        return
    }

    try {
        $startup = switch ([string]$Entry.StartMode) {
            'Auto'     { 'Automatic' }
            'Automatic'{ 'Automatic' }
            'Manual'   { 'Manual' }
            'Disabled' { 'Disabled' }
            default    { 'Manual' }
        }

        Set-Service -Name $Entry.Name -StartupType $startup -ErrorAction Stop
        if ([string]$Entry.State -eq 'Running') {
            Start-Service -Name $Entry.Name -ErrorAction SilentlyContinue
        }
        elseif ([string]$Entry.State -eq 'Stopped') {
            Stop-Service -Name $Entry.Name -Force -ErrorAction SilentlyContinue
        }
        Write-Log "RESTORE SERVICE -> $($Entry.Name) = $startup / $($Entry.State)" 'OK'
    }
    catch {
        Write-Log "RESTORE SERVICE failed -> $($Entry.Name) :: $($_.Exception.Message)" 'WARN'
    }
}

function Restore-TaskEntry {
    param([Parameter(Mandatory)]$Entry)

    try {
        $task = Get-ScheduledTask -TaskPath $Entry.TaskPath -TaskName $Entry.TaskName -ErrorAction Stop
        if ([bool]$Entry.WasEnabled) {
            Enable-ScheduledTask -InputObject $task -ErrorAction Stop | Out-Null
            Write-Log "RESTORE TASK enabled -> $($Entry.FullPath)" 'OK'
        }
        else {
            Disable-ScheduledTask -InputObject $task -ErrorAction Stop | Out-Null
            Write-Log "RESTORE TASK kept disabled -> $($Entry.FullPath)" 'OK'
        }
    }
    catch {
        Write-Log "RESTORE TASK skip/fail -> $($Entry.FullPath)" 'WARN'
    }
}

function Invoke-Restore {
    $manifestPath = Resolve-RestoreManifest -RequestedRunId $RestoreRunId
    Write-Log "Restoring from -> $manifestPath" 'INFO'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json

    # Reverse registry order in case values depend on earlier parent policy state.
    $registryEntries = @($manifest.Registry)
    if ($registryEntries.Count -gt 0) {
        [array]::Reverse($registryEntries)
        foreach ($entry in $registryEntries) {
            Restore-RegistryEntry -Entry $entry
        }
    }
    foreach ($entry in @($manifest.Services)) {
        Restore-ServiceEntry -Entry $entry
    }
    foreach ($entry in @($manifest.Tasks)) {
        Restore-TaskEntry -Entry $entry
    }

    Write-Log "Restore completed from RunId $($manifest.RunId). Restart Windows." 'OK'
}

# ============================================================================
# APPLY
# ============================================================================
function Invoke-Apply {
    param([Parameter(Mandatory)]$System)

    Capture-SystemSnapshot -Suffix 'before'
    Try-CreateRestorePoint

    Write-Log 'Applying registry profile...' 'INFO'
    foreach ($tweak in $RegistryTweaks) { Set-RegistryTweak -Tweak $tweak }

    if (-not $KeepBackgroundApps) {
        foreach ($tweak in $BackgroundTweaks) { Set-RegistryTweak -Tweak $tweak }
    }
    else {
        Write-Log 'Background-app restriction skipped by -KeepBackgroundApps.' 'SKIP'
    }

    if (-not $KeepGameDVR) {
        foreach ($tweak in $GameDVRTweaks) { Set-RegistryTweak -Tweak $tweak }
    }
    else {
        Write-Log 'Game DVR changes skipped by -KeepGameDVR.' 'SKIP'
    }

    if ($DisableAnimations) {
        foreach ($tweak in $AnimationTweaks) { Set-RegistryTweak -Tweak $tweak }
    }
    else {
        Write-Log 'Animations left untouched (use -DisableAnimations to opt in).' 'PROTECT'
    }

    Write-Log 'Applying explicit service allowlist...' 'INFO'
    foreach ($tweak in $ServiceTweaks) { Set-ServiceTweak -Tweak $tweak }

    if ($DisableXboxServices) {
        foreach ($tweak in $XboxServiceTweaks) { Set-ServiceTweak -Tweak $tweak }
    }
    else {
        Write-Log 'Xbox services left untouched (use -DisableXboxServices to opt in).' 'PROTECT'
    }

    Write-Log 'Applying scheduled-task allowlist...' 'INFO'
    foreach ($task in $TaskTweaks) { Disable-TaskTweak -FullPath $task }

    Clear-TempSafe

    Save-Manifest
    Capture-SystemSnapshot -Suffix 'after'

    Write-Log "Manifest -> $ManifestFile" 'OK'
    Write-Log "Reports  -> $ReportDir" 'OK'
    Write-Log 'POWER / ARMOURY CRATE remained untouched.' 'PROTECT'
    Write-Log 'Apply completed. Restart Windows for a clean baseline.' 'OK'
}

# ============================================================================
# MAIN
# ============================================================================
Initialize-Directories
Show-Banner

try {
    $system = Get-SystemIdentity
    Write-Log "Device -> $($system.Manufacturer) $($system.Model)" 'INFO'
    Write-Log "CPU -> $($system.CPU) | RAM -> $($system.RAMGB) GB | GPU -> $($system.GPU)" 'INFO'
    Write-ProtectionSummary

    if ($Mode -ne 'Restore') {
        if (-not (Test-SupportedOS -System $system)) {
            throw 'Unsupported OS/build. Use -ForceUnsupportedOS only if you understand the risk.'
        }
    }

    switch ($Mode) {
        'Analyze' {
            Capture-SystemSnapshot -Suffix 'analyze'
            Show-AnalyzeReport -System $system
            Write-Log "Analyze completed. No settings were changed. Reports -> $ReportDir" 'OK'
        }
        'Apply' {
            Invoke-Apply -System $system
        }
        'Restore' {
            Invoke-Restore
        }
    }
}
catch {
    Write-Log "FATAL -> $($_.Exception.Message)" 'ERROR'
    Write-Host ''
    Write-Host 'The script stopped before continuing because a safety check or fatal error occurred.' -ForegroundColor Red
    exit 1
}

Write-Host ''
Write-Host 'Done.' -ForegroundColor Green
Write-Host "Mode: $Mode" -ForegroundColor Cyan
Write-Host "Logs: $LogFile" -ForegroundColor Cyan
if ($Mode -eq 'Apply') {
    Write-Host 'Restart Windows, then compare the before/after CSV reports.' -ForegroundColor Yellow
}
