# ==============================================================================
# Project: PS-FIM (PowerShell File Integrity Monitor)
# Version: 2.0 (Enhanced)
# Author: Halul Raj A
# Description: A PowerShell script to monitor file integrity in a specified directory with enhanced features.
# ==============================================================================

# 1. DYNAMIC PATH SETUP
$PSScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Definition
$configPath = Join-Path $PSScriptRoot "config.json"
$baselineFilePath = Join-Path $PSScriptRoot "baseline.csv"
$logFilePath = Join-Path $PSScriptRoot "integrity_log.txt"

# 2. LOAD CONFIGURATION
if (-not (Test-Path $configPath)) {
    Write-Host "[ERROR] config.json not found. Creating a default one..." -ForegroundColor Red
    $defaultConfig = @{
        MonitorPath = "C:\TestMonitor"
        ScanInterval = 5
        Exclusions = @(".tmp", ".log", ".csv", ".txt")
    }
    $defaultConfig | ConvertTo-Json | Out-File $configPath
    Write-Host "[!] Default config created. Please edit $configPath and restart."
    exit
}

$config = Get-Content $configPath | ConvertFrom-Json
$folderToMonitor = $config.MonitorPath
$sleepTime = $config.ScanInterval
$exclusions = $config.Exclusions

# 3. LOGGING FUNCTION (With Owner Detection)
function Write-SecurityAlert {
    param([string]$Message, [string]$Type = "ALERT", [string]$Path = "")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    
    # Try to identify the file owner if the file exists
    $ownerInfo = ""
    if ($Path -and (Test-Path $Path)) {
        $owner = (Get-Acl $Path).Owner
        $ownerInfo = " | User: $owner"
    }

    $logEntry = "[$timestamp] [$Type] $Message$ownerInfo"
    $color = switch($Type) { "ALERT" {"Red"} "ERROR" {"Magenta"} default {"Green"} }
    
    Write-Host $logEntry -ForegroundColor $color
    $logEntry | Out-File -FilePath $logFilePath -Append -Encoding utf8
}

# 4. BASELINE FUNCTIONS
function Create-Baseline {
    Write-Host "`n[+] Initializing new baseline for: $folderToMonitor" -ForegroundColor Cyan
    "path,hash,lastWrite" | Out-File -FilePath $baselineFilePath -Encoding utf8

    # Added -Recurse to monitor subdirectories
    Get-ChildItem -Path $folderToMonitor -File -Recurse | ForEach-Object {
        if ($exclusions -contains $_.Extension) { return }
        
        try {
            $hash = Get-FileHash -Path $_.FullName -Algorithm SHA256 -ErrorAction Stop
            "$($_.FullName),$($hash.Hash),$($_.LastWriteTime.Ticks)" | Out-File -FilePath $baselineFilePath -Append -Encoding utf8
        } catch {
            Write-SecurityAlert -Message "Could not hash $($_.Name) (File Locked)" -Type "ERROR"
        }
    }
    Write-Host "[+] Baseline created successfully.`n" -ForegroundColor Green
}

function Load-Baseline {
    $baseline = @{}
    if (Test-Path $baselineFilePath) {
        Import-Csv -Path $baselineFilePath | ForEach-Object {
            $baseline[$_.path] = @{ Hash = $_.hash; LastWrite = [long]$_.lastWrite }
        }
    }
    return $baseline
}

# 5. STARTUP LOGIC
if (!(Test-Path $baselineFilePath)) { Create-Baseline }
$baselineData = Load-Baseline

Write-Host "[*] Monitoring Service Active (Recursion Enabled)..." -ForegroundColor Yellow
Write-Host "[*] Target: $folderToMonitor"
Write-Host "[*] Press CTRL + C to stop.`n"

# 6. MAIN MONITORING LOOP
while ($true) {
    Start-Sleep -Seconds $sleepTime
    
    if (-not (Test-Path $folderToMonitor)) {
        Write-SecurityAlert -Message "Target folder not found: $folderToMonitor" -Type "ERROR"
        continue
    }

    # Recurse through all subfolders
    $currentFiles = Get-ChildItem -Path $folderToMonitor -File -Recurse
    $currentData = @{}

    foreach ($file in $currentFiles) {
        if ($exclusions -contains $file.Extension) { continue }

        $path = $file.FullName
        $lastWrite = $file.LastWriteTime.Ticks
        $currentHash = $null
        
        # Performance check: Only hash if timestamp differs or file is new
        if ($baselineData.ContainsKey($path) -and $baselineData[$path].LastWrite -eq $lastWrite) {
            $currentHash = $baselineData[$path].Hash
        } else {
            try {
                $currentHash = (Get-FileHash -Path $path -Algorithm SHA256 -ErrorAction Stop).Hash
            } catch {
                # Handle files currently being edited/saved
                continue 
            }
        }

        $currentData[$path] = @{ Hash = $currentHash; LastWrite = $lastWrite }

        # Check for NEW or MODIFIED files
        if (-not $baselineData.ContainsKey($path)) {
            Write-SecurityAlert -Message "NEW FILE: $path" -Type "ALERT" -Path $path
        }
        elseif ($baselineData[$path].Hash -ne $currentHash) {
            Write-SecurityAlert -Message "MODIFIED: $path" -Type "ALERT" -Path $path
        }
    }

    # Check for DELETED files
    foreach ($oldPath in $baselineData.Keys) {
        if (-not $currentData.ContainsKey($oldPath)) {
            Write-SecurityAlert -Message "DELETED: $oldPath" -Type "ALERT"
        }
    }

    $baselineData = $currentData
}