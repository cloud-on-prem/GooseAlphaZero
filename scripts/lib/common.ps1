# === GooseAlphaZero Installation - Shared PowerShell Functions ===
# Feature: 001-feat-unified-script
# Date: 2025-10-10

# === Color Support ===
$script:SupportsColor = $Host.UI.SupportsVirtualTerminal -or $env:TERM -ne $null

# === Logging Function ===
function Log-Message {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Level,

        [Parameter(Mandatory=$true)]
        [string]$Step,

        [Parameter(Mandatory=$true)]
        [string]$Message,

        [Parameter(Mandatory=$false)]
        [int]$Display = 1
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logLine = "[$timestamp] [$Level] [$Step] $Message"

    # Ensure log directory exists
    $logDir = Split-Path -Parent $script:LogFile
    if (-not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }

    # Write to log file
    Add-Content -Path $script:LogFile -Value $logLine

    # Optionally display to terminal
    if ($Display -eq 1) {
        Write-Host $logLine
    }
}

# === Output Functions ===
function Write-Success {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,

        [Parameter(Mandatory=$false)]
        [string]$Step = "general"
    )

    if ($script:SupportsColor) {
        Write-Host "✓ " -ForegroundColor Green -NoNewline
        Write-Host $Message
    } else {
        Write-Host "[OK] $Message"
    }
    Log-Message -Level "SUCCESS" -Step $Step -Message $Message -Display 0
}

function Write-Warning {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,

        [Parameter(Mandatory=$false)]
        [string]$Step = "general"
    )

    if ($script:SupportsColor) {
        Write-Host "⚠ " -ForegroundColor Yellow -NoNewline
        Write-Host $Message
    } else {
        Write-Host "[WARNING] $Message"
    }
    Log-Message -Level "WARNING" -Step $Step -Message $Message -Display 0
}

function Write-ErrorMsg {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,

        [Parameter(Mandatory=$false)]
        [string]$Step = "general"
    )

    if ($script:SupportsColor) {
        Write-Host "✗ " -ForegroundColor Red -NoNewline
        Write-Host $Message
    } else {
        Write-Host "[ERROR] $Message" -ForegroundColor Red
    }
    Log-Message -Level "ERROR" -Step $Step -Message $Message -Display 0
}

function Write-InfoMsg {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Message,

        [Parameter(Mandatory=$false)]
        [string]$Step = "general"
    )

    if ($script:SupportsColor) {
        Write-Host "ℹ " -ForegroundColor Blue -NoNewline
        Write-Host $Message
    } else {
        Write-Host "[INFO] $Message"
    }
    Log-Message -Level "INFO" -Step $Step -Message $Message -Display 0
}

# === Progress Indicator ===
function Show-Progress {
    param(
        [Parameter(Mandatory=$true)]
        [scriptblock]$ScriptBlock,

        [Parameter(Mandatory=$true)]
        [string]$Message
    )

    $frames = @('⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏')
    $frameIdx = 0

    # Start the script block as a job
    $job = Start-Job -ScriptBlock $ScriptBlock

    # Show spinner while job is running
    while ($job.State -eq 'Running') {
        Write-Host "`r$($frames[$frameIdx]) $Message" -NoNewline
        $frameIdx = ($frameIdx + 1) % $frames.Length
        Start-Sleep -Milliseconds 100
    }

    # Clear spinner line
    Write-Host "`r$(' ' * 80)`r" -NoNewline

    # Wait for job to complete and get result
    $result = Receive-Job -Job $job -Wait -ErrorAction Stop
    Remove-Job -Job $job

    return $result
}

# === Path Validation ===
function Test-DirectoryPath {
    param(
        [Parameter(Mandatory=$true)]
        [string]$Path
    )

    # Expand environment variables
    $Path = [System.Environment]::ExpandEnvironmentVariables($Path)

    # Check for unsafe characters
    if ($Path -match '[\|\&\;\$\`\<\>]') {
        Write-ErrorMsg "Directory path contains unsafe characters: $Path"
        return $false
    }

    # Get parent directory
    $parentDir = Split-Path -Parent $Path
    if (-not $parentDir) {
        $parentDir = $Path
    }

    # Check if parent directory exists
    if (-not (Test-Path $parentDir)) {
        Write-ErrorMsg "Parent directory does not exist: $parentDir"
        return $false
    }

    # Create directory if it doesn't exist
    try {
        if (-not (Test-Path $Path)) {
            New-Item -ItemType Directory -Path $Path -Force | Out-Null
        }
    } catch {
        Write-ErrorMsg "Cannot create directory (permission denied): $Path"
        return $false
    }

    # Test write permissions
    try {
        $testFile = Join-Path $Path ".test-write-$PID"
        New-Item -ItemType File -Path $testFile -Force | Out-Null
        Remove-Item -Path $testFile -Force
    } catch {
        Write-ErrorMsg "No write permissions for directory: $Path"
        return $false
    }

    # Check free disk space (require at least 500MB)
    try {
        $drive = (Get-Item $Path).PSDrive
        $freeSpaceMB = [math]::Round($drive.Free / 1MB, 0)

        if ($freeSpaceMB -lt 500) {
            Write-ErrorMsg "Insufficient disk space: ${freeSpaceMB}MB available, 500MB required"
            return $false
        }
    } catch {
        # If we can't check space, proceed anyway (might be network drive)
    }

    Log-Message -Level "INFO" -Step "validation" -Message "Directory validated: $Path" -Display 0
    return $true
}

# === Cleanup Function ===
function Invoke-Cleanup {
    param(
        [Parameter(Mandatory=$false)]
        [int]$ExitCode = 0
    )

    Log-Message -Level "INFO" -Step "cleanup" -Message "Running cleanup (exit code: $ExitCode)" -Display 0

    # Remove temporary files
    Get-ChildItem -Path $env:TEMP -Filter "goose-install-*" -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

    # If installation was not completed successfully, remove partial installation
    if ($ExitCode -ne 0 -and $script:InstallDir -and (Test-Path $script:InstallDir)) {
        $markerFile = Join-Path $script:InstallDir "pyproject.toml"
        if (-not (Test-Path $markerFile)) {
            Write-Warning "Removing incomplete installation: $script:InstallDir" "cleanup"
            Remove-Item -Path $script:InstallDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    Log-Message -Level "INFO" -Step "cleanup" -Message "Cleanup complete" -Display 0
}

# === Print Banner ===
function Print-Banner {
    Write-Host @"

 ██████╗  ██████╗  ██████╗ ███████╗███████╗     █████╗ ██╗     ██████╗ ██╗  ██╗ █████╗     ███████╗███████╗██████╗  ██████╗
██╔════╝ ██╔═══██╗██╔═══██╗██╔════╝██╔════╝    ██╔══██╗██║     ██╔══██╗██║  ██║██╔══██╗    ╚══███╔╝██╔════╝██╔══██╗██╔═══██╗
██║  ███╗██║   ██║██║   ██║███████╗█████╗      ███████║██║     ██████╔╝███████║███████║      ███╔╝ █████╗  ██████╔╝██║   ██║
██║   ██║██║   ██║██║   ██║╚════██║██╔══╝      ██╔══██║██║     ██╔═══╝ ██╔══██║██╔══██║     ███╔╝  ██╔══╝  ██╔══██╗██║   ██║
╚██████╔╝╚██████╔╝╚██████╔╝███████║███████╗    ██║  ██║███████╗██║     ██║  ██║██║  ██║    ███████╗███████╗██║  ██║╚██████╔╝
 ╚═════╝  ╚═════╝  ╚═════╝ ╚══════╝╚══════╝    ╚═╝  ╚═╝╚══════╝╚═╝     ╚═╝  ╚═╝╚═╝  ╚═╝    ╚══════╝╚══════╝╚═╝  ╚═╝ ╚═════╝

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🚀 GooseAlphaZero One-Line Installer
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

This wizard will guide you through installing the GooseAlphaZero MCP extension for Goose Desktop.

Estimated time: 3-5 minutes

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

"@

    Log-Message -Level "INFO" -Step "start" -Message "Installation started" -Display 0
}

# === Format Elapsed Time ===
function Format-Time {
    param(
        [Parameter(Mandatory=$true)]
        [int]$Seconds
    )

    $minutes = [math]::Floor($Seconds / 60)
    $remainingSeconds = $Seconds % 60

    if ($minutes -gt 0) {
        return "${minutes}m ${remainingSeconds}s"
    } else {
        return "${remainingSeconds}s"
    }
}
