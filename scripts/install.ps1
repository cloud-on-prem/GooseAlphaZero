#Requires -Version 5.1

# === GooseAlphaZero One-Line Installer (PowerShell) ===
# Feature: 001-feat-unified-script
# Platform: Windows
# Usage: iwr -useb <url> | iex
# Date: 2025-10-10

$ErrorActionPreference = 'Stop'

# === Configuration ===
$script:RepoUrl = "https://github.com/PaulConyngham/GooseAlphaZero.git"
$script:RepoZipUrl = "https://github.com/PaulConyngham/GooseAlphaZero/archive/refs/heads/main.zip"
$script:LogFile = "$env:USERPROFILE\.goose-alphazero-install.log"
$script:DefaultInstallDir = "$env:USERPROFILE\GooseAlphaZero"

# === Globals ===
$script:HasGit = $false
$script:HasPython = $false
$script:HasUV = $false
$script:PythonVersion = ""
$script:InstallDir = ""
$script:InstallMode = "fresh"  # fresh | update | reinstall

# === Source shared functions ===
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (Test-Path "$scriptDir\lib\common.ps1") {
    . "$scriptDir\lib\common.ps1"
} else {
    # Minimal fallback if common.ps1 not available
    function Write-ErrorMsg { param($Message) Write-Host "ERROR: $Message" -ForegroundColor Red }
    function Write-InfoMsg { param($Message) Write-Host "INFO: $Message" }
    function Write-Success { param($Message) Write-Host "SUCCESS: $Message" -ForegroundColor Green }
    function Write-Warning { param($Message) Write-Host "WARNING: $Message" -ForegroundColor Yellow }
    function Log-Message { param($Level, $Step, $Message) }
    function Print-Banner { Write-Host "=== GooseAlphaZero Installer ===" }
    function Format-Time { param($Seconds) return "${Seconds}s" }
    function Invoke-Cleanup { }
}

# === Check Prerequisites ===
function Check-Prerequisites {
    Log-Message -Level "INFO" -Step "prerequisites" -Message "Checking prerequisites" -Display 1

    Write-InfoMsg "Checking prerequisites..." "prerequisites"
    Write-Host ""

    # Check for Git
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($gitCmd) {
        $script:HasGit = $true
        Write-Success "Git found" "prerequisites"
    } else {
        $script:HasGit = $false
        Write-Warning "Git not found - will use ZIP download fallback" "prerequisites"
    }

    # Check for Python 3.10+
    $pythonCmd = Get-Command python3 -ErrorAction SilentlyContinue
    if (-not $pythonCmd) {
        $pythonCmd = Get-Command python -ErrorAction SilentlyContinue
    }

    if ($pythonCmd) {
        $pythonVersionOutput = & $pythonCmd.Source --version 2>&1
        if ($pythonVersionOutput -match '(\d+)\.(\d+)\.(\d+)') {
            $script:PythonVersion = "$($matches[1]).$($matches[2]).$($matches[3])"
            $major = [int]$matches[1]
            $minor = [int]$matches[2]

            if ($major -ge 3 -and $minor -ge 10) {
                $script:HasPython = $true
                Write-Success "Python $script:PythonVersion found" "prerequisites"
            } else {
                $script:HasPython = $false
                Write-ErrorMsg "Python $script:PythonVersion found, but 3.10+ required" "prerequisites"
                Write-Host ""
                Write-Host "Please install Python 3.10 or newer from:"
                Write-Host "  https://python.org/downloads"
                Write-Host ""
                return $false
            }
        }
    } else {
        $script:HasPython = $false
        Write-ErrorMsg "Python not found" "prerequisites"
        Write-Host ""
        Write-Host "Please install Python 3.10+ from:"
        Write-Host "  https://python.org/downloads"
        Write-Host ""
        return $false
    }

    # Check for uv
    $uvCmd = Get-Command uv -ErrorAction SilentlyContinue
    if ($uvCmd) {
        $script:HasUV = $true
        Write-Success "uv package manager found" "prerequisites"
    } else {
        $script:HasUV = $false
        Write-InfoMsg "uv not found - will install automatically" "prerequisites"
    }

    Write-Host ""
    Log-Message -Level "INFO" -Step "prerequisites" -Message "Prerequisites check complete" -Display 0
    return $true
}

# === Prompt for Installation Directory ===
function Prompt-InstallDirectory {
    param(
        [string]$DefaultDir = $script:DefaultInstallDir
    )

    Log-Message -Level "INFO" -Step "directory" -Message "Prompting for installation directory" -Display 0

    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Write-Host ""
    $chosenDir = Read-Host "Install directory [$DefaultDir]"

    # Use default if user pressed Enter
    if ([string]::IsNullOrWhiteSpace($chosenDir)) {
        $chosenDir = $DefaultDir
    }

    # Expand environment variables
    $chosenDir = [System.Environment]::ExpandEnvironmentVariables($chosenDir)

    # Convert to absolute path
    if (-not [System.IO.Path]::IsPathRooted($chosenDir)) {
        $chosenDir = Join-Path $PWD $chosenDir
    }

    # Validate directory
    if (-not (Test-DirectoryPath -Path $chosenDir)) {
        Write-Host ""
        Write-ErrorMsg "Invalid directory path. Please try again." "directory"
        return $null
    }

    Write-Success "Install directory: $chosenDir" "directory"
    return $chosenDir
}

# === Detect Existing Installation ===
function Detect-ExistingInstallation {
    param(
        [Parameter(Mandatory=$true)]
        [string]$InstallDir
    )

    $markerFile = Join-Path $InstallDir "pyproject.toml"

    if (Test-Path $markerFile) {
        Log-Message -Level "INFO" -Step "existing" -Message "Existing installation detected" -Display 1
        Write-Host ""
        Write-Warning "Existing installation detected at: $InstallDir" "existing"
        Write-Host ""
        Write-Host "Options:"
        Write-Host "  (U)pdate  - Pull latest code and update dependencies"
        Write-Host "  (R)einstall - Remove and reinstall from scratch"
        Write-Host "  (C)ancel  - Exit without making changes"
        Write-Host ""

        while ($true) {
            $choice = Read-Host "Choose action [U/R/C]"
            switch ($choice.ToUpper()) {
                "U" {
                    $script:InstallMode = "update"
                    Write-InfoMsg "Will update existing installation" "existing"
                    Log-Message -Level "INFO" -Step "existing" -Message "User chose: update" -Display 0
                    return $true
                }
                "R" {
                    $script:InstallMode = "reinstall"
                    Write-InfoMsg "Will reinstall from scratch" "existing"

                    # Backup .alphazero_user if it exists
                    $userFile = Join-Path $InstallDir "alphazero-student\tools\.alphazero_user"
                    if (Test-Path $userFile) {
                        $backupFile = "$env:TEMP\.alphazero_user.backup.$PID"
                        Copy-Item -Path $userFile -Destination $backupFile -Force
                        Write-InfoMsg "Backed up user configuration to: $backupFile" "existing"
                        Log-Message -Level "INFO" -Step "existing" -Message "Backed up .alphazero_user to $backupFile" -Display 0
                    }

                    # Remove existing installation
                    Remove-Item -Path $InstallDir -Recurse -Force
                    Log-Message -Level "INFO" -Step "existing" -Message "Removed existing installation" -Display 0

                    return $true
                }
                "C" {
                    Write-InfoMsg "Installation cancelled by user" "existing"
                    Log-Message -Level "INFO" -Step "existing" -Message "User cancelled installation" -Display 0
                    return $false
                }
                default {
                    Write-ErrorMsg "Invalid choice. Please enter U, R, or C." "existing"
                }
            }
        }
    }

    # No existing installation found
    Log-Message -Level "INFO" -Step "existing" -Message "No existing installation found (fresh install)" -Display 0
    return $true
}

# === Clone or Download Repository ===
function Clone-OrDownloadRepository {
    param(
        [Parameter(Mandatory=$true)]
        [string]$InstallDir,

        [Parameter(Mandatory=$true)]
        [string]$RepoUrl
    )

    Log-Message -Level "INFO" -Step "repository" -Message "Acquiring repository" -Display 1

    Write-Host ""
    Write-InfoMsg "Acquiring repository..." "repository"

    # Try Git clone if available
    if ($script:HasGit -and $script:InstallMode -ne "update") {
        Log-Message -Level "INFO" -Step "repository" -Message "Attempting git clone" -Display 0

        try {
            Write-Host "Cloning repository via Git..." -NoNewline
            git clone $RepoUrl $InstallDir *>&1 | Out-Null
            Write-Host "`r$(' ' * 80)`r" -NoNewline
            Write-Success "Repository cloned via Git" "repository"
            Log-Message -Level "SUCCESS" -Step "repository" -Message "Git clone successful" -Display 0
            return $true
        } catch {
            Write-Warning "Git clone failed, falling back to ZIP download" "repository"
            Log-Message -Level "WARNING" -Step "repository" -Message "Git clone failed, using ZIP fallback" -Display 0
            if (Test-Path $InstallDir) {
                Remove-Item -Path $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    } elseif ($script:InstallMode -eq "update" -and (Test-Path (Join-Path $InstallDir ".git"))) {
        # Update existing Git repository
        Log-Message -Level "INFO" -Step "repository" -Message "Updating via git pull" -Display 0

        try {
            Push-Location $InstallDir
            Write-Host "Pulling latest changes..." -NoNewline
            git pull *>&1 | Out-Null
            Pop-Location
            Write-Host "`r$(' ' * 80)`r" -NoNewline
            Write-Success "Repository updated via Git" "repository"
            Log-Message -Level "SUCCESS" -Step "repository" -Message "Git pull successful" -Display 0
            return $true
        } catch {
            Pop-Location
            Write-ErrorMsg "Git pull failed" "repository"
            Log-Message -Level "ERROR" -Step "repository" -Message "Git pull failed" -Display 0
            return $false
        }
    }

    # Download ZIP fallback
    Log-Message -Level "INFO" -Step "repository" -Message "Downloading ZIP archive" -Display 0

    $tempDir = "$env:TEMP\goose-install-$PID"
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

    $zipFile = Join-Path $tempDir "repo.zip"

    try {
        Write-Host "Downloading repository ZIP..." -NoNewline
        Invoke-WebRequest -Uri $script:RepoZipUrl -OutFile $zipFile -UseBasicParsing
        Write-Host "`r$(' ' * 80)`r" -NoNewline
    } catch {
        Write-ErrorMsg "Failed to download repository" "repository"
        Log-Message -Level "ERROR" -Step "repository" -Message "ZIP download failed" -Display 0
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        return $false
    }

    # Extract ZIP
    Log-Message -Level "INFO" -Step "repository" -Message "Extracting ZIP archive" -Display 0

    try {
        Write-Host "Extracting repository..." -NoNewline
        Expand-Archive -Path $zipFile -DestinationPath $tempDir -Force
        Write-Host "`r$(' ' * 80)`r" -NoNewline
    } catch {
        Write-ErrorMsg "Failed to extract repository" "repository"
        Log-Message -Level "ERROR" -Step "repository" -Message "ZIP extraction failed" -Display 0
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        return $false
    }

    # Move extracted contents to install directory
    $extractedDir = Get-ChildItem -Path $tempDir -Directory | Select-Object -First 1

    if ($script:InstallMode -eq "update") {
        # Copy files over existing installation
        Copy-Item -Path "$($extractedDir.FullName)\*" -Destination $InstallDir -Recurse -Force
    } else {
        # Fresh install - move everything
        $parentDir = Split-Path -Parent $InstallDir
        if (-not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }
        Move-Item -Path $extractedDir.FullName -Destination $InstallDir -Force
    }

    # Clean up temp files
    Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue

    Write-Success "Repository acquired via ZIP download" "repository"
    Log-Message -Level "SUCCESS" -Step "repository" -Message "ZIP download and extraction successful" -Display 0
    return $true
}

# === Install uv if Missing ===
function Install-UVIfMissing {
    if ($script:HasUV) {
        Write-InfoMsg "uv already installed, skipping" "uv"
        Log-Message -Level "INFO" -Step "uv" -Message "uv already installed" -Display 0
        return $true
    }

    Log-Message -Level "INFO" -Step "uv" -Message "Installing uv package manager" -Display 1

    Write-Host ""
    Write-InfoMsg "Installing uv package manager..." "uv"

    try {
        Write-Host "Installing uv..." -NoNewline
        Invoke-RestMethod https://astral.sh/uv/install.ps1 | Invoke-Expression *>&1 | Out-Null
        Write-Host "`r$(' ' * 80)`r" -NoNewline
    } catch {
        Write-ErrorMsg "Failed to install uv" "uv"
        Log-Message -Level "ERROR" -Step "uv" -Message "uv installation failed" -Display 0
        return $false
    }

    # Verify installation
    # Need to refresh PATH
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

    $uvCmd = Get-Command uv -ErrorAction SilentlyContinue
    if ($uvCmd) {
        $uvVersion = & uv --version 2>&1
        Write-Success "uv installed successfully ($uvVersion)" "uv"
        Log-Message -Level "SUCCESS" -Step "uv" -Message "uv installed: $uvVersion" -Display 0
        $script:HasUV = $true
        return $true
    } else {
        Write-ErrorMsg "uv installation verification failed" "uv"
        Log-Message -Level "ERROR" -Step "uv" -Message "uv not found after installation" -Display 0
        return $false
    }
}

# === Install Dependencies ===
function Install-Dependencies {
    param(
        [Parameter(Mandatory=$true)]
        [string]$InstallDir
    )

    Log-Message -Level "INFO" -Step "dependencies" -Message "Installing dependencies" -Display 1

    Write-Host ""
    Write-InfoMsg "Installing dependencies (this may take 1-2 minutes)..." "dependencies"

    # Change to installation directory
    Push-Location $InstallDir

    try {
        Write-Host "Installing dependencies via uv sync..." -NoNewline
        uv sync *>&1 | Out-Null
        Write-Host "`r$(' ' * 80)`r" -NoNewline

        Pop-Location

        Write-Success "Dependencies installed successfully" "dependencies"
        Log-Message -Level "SUCCESS" -Step "dependencies" -Message "uv sync completed" -Display 0
        return $true
    } catch {
        Pop-Location

        Write-ErrorMsg "Failed to install dependencies" "dependencies"
        Write-Host ""
        Write-Host "Check the log file for details:"
        Write-Host "  $script:LogFile"
        Write-Host ""
        Log-Message -Level "ERROR" -Step "dependencies" -Message "uv sync failed" -Display 0

        # Log the actual uv sync output for debugging
        uv sync *>> $script:LogFile

        return $false
    }
}

# === Generate Completion Message ===
function Generate-CompletionMessage {
    param(
        [Parameter(Mandatory=$true)]
        [string]$InstallDir,

        [Parameter(Mandatory=$true)]
        [int]$ElapsedSeconds
    )

    $formattedTime = Format-Time -Seconds $ElapsedSeconds

    Log-Message -Level "SUCCESS" -Step "complete" -Message "Installation completed in $formattedTime" -Display 1

    Write-Host ""
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Write-Host "✅ Installation complete! ($formattedTime)"
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Write-Host ""
    Write-Host "Next steps:"
    Write-Host ""
    Write-Host "1. Open Goose Desktop → Settings → Extensions"
    Write-Host ""
    Write-Host "2. Add Custom Extension with:"
    Write-Host "   Name: alphazero_api"
    Write-Host "   Type: STDIO"
    Write-Host "   Command: uvx --from `"$InstallDir\alphazero-mcp`" alphazero-mcp"
    Write-Host ""
    Write-Host "3. Follow the full setup guide:"
    Write-Host "   https://github.com/PaulConyngham/GooseAlphaZero#setup"
    Write-Host ""
    Write-Host "Installation log: $script:LogFile"
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    Write-Host ""
}

# === Main Installation Flow ===
function Main {
    # Start timing
    $startTime = Get-Date

    # Print banner
    Print-Banner

    # Check prerequisites
    if (-not (Check-Prerequisites)) {
        Log-Message -Level "ERROR" -Step "main" -Message "Prerequisites check failed" -Display 0
        exit 1
    }

    # Prompt for installation directory
    $script:InstallDir = Prompt-InstallDirectory -DefaultDir $script:DefaultInstallDir
    if (-not $script:InstallDir) {
        Write-ErrorMsg "Installation cancelled" "main"
        exit 1
    }

    # Detect existing installation
    if (-not (Detect-ExistingInstallation -InstallDir $script:InstallDir)) {
        Log-Message -Level "INFO" -Step "main" -Message "Installation cancelled by user" -Display 0
        exit 0
    }

    # Clone or download repository
    if (-not (Clone-OrDownloadRepository -InstallDir $script:InstallDir -RepoUrl $script:RepoUrl)) {
        Write-ErrorMsg "Failed to acquire repository" "main"
        exit 1
    }

    # Install uv if needed
    if (-not (Install-UVIfMissing)) {
        Write-ErrorMsg "Failed to install uv package manager" "main"
        exit 1
    }

    # Install dependencies
    if (-not (Install-Dependencies -InstallDir $script:InstallDir)) {
        Write-ErrorMsg "Failed to install dependencies" "main"
        exit 1
    }

    # Calculate elapsed time
    $endTime = Get-Date
    $elapsed = [int](($endTime - $startTime).TotalSeconds)

    # Generate completion message
    Generate-CompletionMessage -InstallDir $script:InstallDir -ElapsedSeconds $elapsed

    Log-Message -Level "SUCCESS" -Step "main" -Message "Installation completed successfully" -Display 0
}

# === Run with Cleanup ===
try {
    Main
} catch {
    Write-ErrorMsg "Installation failed: $_" "main"
    Log-Message -Level "ERROR" -Step "main" -Message "Installation failed: $_" -Display 0
    exit 1
} finally {
    Invoke-Cleanup -ExitCode $LASTEXITCODE
}
