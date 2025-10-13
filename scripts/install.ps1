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
# Check if running from a file or piped (iwr | iex)
$scriptDir = $null
if ($MyInvocation.MyCommand.Path) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
}

if ($scriptDir -and (Test-Path "$scriptDir\lib\common.ps1")) {
    . "$scriptDir\lib\common.ps1"
} else {
    # Complete fallback definitions for iwr | iex execution
    $script:SupportsColor = $Host.UI.SupportsVirtualTerminal -or $env:TERM -ne $null

    function Write-ErrorMsg {
        param($Message, $Step = "general")
        if ($script:SupportsColor) {
            Write-Host "✗ " -ForegroundColor Red -NoNewline
            Write-Host $Message
        } else {
            Write-Host "[ERROR] $Message" -ForegroundColor Red
        }
    }

    function Write-InfoMsg {
        param($Message, $Step = "general")
        if ($script:SupportsColor) {
            Write-Host "ℹ " -ForegroundColor Blue -NoNewline
            Write-Host $Message
        } else {
            Write-Host "[INFO] $Message"
        }
    }

    function Write-Success {
        param($Message, $Step = "general")
        if ($script:SupportsColor) {
            Write-Host "✓ " -ForegroundColor Green -NoNewline
            Write-Host $Message
        } else {
            Write-Host "[OK] $Message"
        }
    }

    function Write-Warning {
        param($Message, $Step = "general")
        if ($script:SupportsColor) {
            Write-Host "⚠ " -ForegroundColor Yellow -NoNewline
            Write-Host $Message
        } else {
            Write-Host "[WARNING] $Message"
        }
    }

    function Log-Message {
        param($Level, $Step, $Message, $Display = 0)
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        $logLine = "[$timestamp] [$Level] [$Step] $Message"

        # Ensure log directory exists
        $logDir = Split-Path -Parent $script:LogFile
        if (-not (Test-Path $logDir)) {
            New-Item -ItemType Directory -Path $logDir -Force | Out-Null
        }

        # Write to log file
        Add-Content -Path $script:LogFile -Value $logLine -ErrorAction SilentlyContinue

        # Optionally display to terminal
        if ($Display -eq 1) {
            Write-Host $logLine
        }
    }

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

    function Format-Time {
        param($Seconds)
        $minutes = [math]::Floor($Seconds / 60)
        $remainingSeconds = $Seconds % 60
        if ($minutes -gt 0) {
            return "${minutes}m ${remainingSeconds}s"
        } else {
            return "${remainingSeconds}s"
        }
    }

    function Invoke-Cleanup {
        param($ExitCode = 0)
        Log-Message -Level "INFO" -Step "cleanup" -Message "Running cleanup (exit code: $ExitCode)" -Display 0

        # Remove temporary files
        Get-ChildItem -Path $env:TEMP -Filter "goose-install-*" -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

        Log-Message -Level "INFO" -Step "cleanup" -Message "Cleanup complete" -Display 0
    }

    function Test-DirectoryPath {
        param([string]$Path)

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

        # Check if parent directory exists and offer to create it
        if (-not (Test-Path $parentDir)) {
            Write-Host ""
            $createParent = Read-Host "Parent directory '$parentDir' does not exist. Create it? [Y/n]"
            if ($createParent -match '^[nN]') {
                return $false
            }
            # Create parent directories
            try {
                New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
            } catch {
                Write-ErrorMsg "Failed to create parent directory: $parentDir"
                return $false
            }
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

    # Check for uv in common installation locations FIRST
    # We need uv to manage Python if it's missing or too old
    $potentialUVPaths = @(
        "$env:USERPROFILE\.cargo\bin",
        "$env:USERPROFILE\.local\bin",
        "$env:LOCALAPPDATA\Programs\uv",
        "$env:ProgramFiles\uv\bin",
        "C:\Program Files\uv\bin"
    )

    foreach ($path in $potentialUVPaths) {
        if (Test-Path $path) {
            $env:Path = "$path;$env:Path"
        }
    }

    # Check for uv
    $uvCmd = Get-Command uv -ErrorAction SilentlyContinue
    if ($uvCmd) {
        $script:HasUV = $true
        $uvVersion = & uv --version 2>&1 | Select-Object -First 1
        Write-Success "uv package manager found ($uvVersion)" "prerequisites"
    } else {
        $script:HasUV = $false
        Write-InfoMsg "uv not found - will install automatically" "prerequisites"
        # Install uv right away since we might need it for Python
        if (-not (Install-UVIfMissing)) {
            Write-ErrorMsg "Failed to install uv package manager" "prerequisites"
            return $false
        }
        $script:HasUV = $true
    }

    # Now check for Python 3.10+
    $pythonCmd = Get-Command python3 -ErrorAction SilentlyContinue
    if (-not $pythonCmd) {
        $pythonCmd = Get-Command python -ErrorAction SilentlyContinue
    }

    $needPythonInstall = $false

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
                Write-Warning "Python $script:PythonVersion found, but 3.10+ required" "prerequisites"
                $needPythonInstall = $true
            }
        }
    } else {
        Write-Warning "Python not found" "prerequisites"
        $needPythonInstall = $true
    }

    # If Python is missing or too old, use uv to install it
    if ($needPythonInstall) {
        Write-Host ""
        Write-InfoMsg "Installing Python 3.12 using uv (this may take a minute)..." "prerequisites"

        try {
            Write-Host "Installing Python 3.12..." -NoNewline
            $pythonInstallOutput = & uv python install 3.12 2>&1
            Write-Host "`r$(' ' * 80)`r" -NoNewline

            # Check if Python is now available
            $pythonCmd = Get-Command python3 -ErrorAction SilentlyContinue
            if (-not $pythonCmd) {
                $pythonCmd = Get-Command python -ErrorAction SilentlyContinue
            }

            if ($pythonCmd) {
                $pythonVersionOutput = & $pythonCmd.Source --version 2>&1
                if ($pythonVersionOutput -match '(\d+)\.(\d+)\.(\d+)') {
                    $script:PythonVersion = "$($matches[1]).$($matches[2]).$($matches[3])"
                }
            } else {
                # If python still not in PATH, we'll let uv handle it during uv sync
                $script:PythonVersion = "3.12 (managed by uv)"
            }

            $script:HasPython = $true
            Write-Success "Python $script:PythonVersion ready" "prerequisites"
        } catch {
            Write-ErrorMsg "Failed to install Python via uv" "prerequisites"
            Write-Host ""
            Write-Host "Error details:"
            Write-Host $_.Exception.Message
            Write-Host ""
            Write-Host "You can try manually installing Python 3.10+ from:"
            Write-Host "  https://python.org/downloads"
            Write-Host ""
            return $false
        }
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
    # GitHub ZIP creates a subdirectory with repo name + branch
    $extractedDir = Get-ChildItem -Path $tempDir -Directory | Select-Object -First 1

    # Debug: Check what was extracted
    Log-Message -Level "INFO" -Step "repository" -Message "Extracted directory: $($extractedDir.FullName)" -Display 0

    if (-not $extractedDir) {
        Write-ErrorMsg "Failed to find extracted directory in $tempDir" "repository"
        Log-Message -Level "ERROR" -Step "repository" -Message "No extracted directory found" -Display 0
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        return $false
    }

    # Debug: Check for pyproject.toml in extracted directory
    $pyprojectPath = Join-Path $extractedDir.FullName "pyproject.toml"
    if (-not (Test-Path $pyprojectPath)) {
        Write-Warning "pyproject.toml not found in extracted directory, checking subdirectories..." "repository"
        # Sometimes there might be an extra nested directory
        $nestedPyproject = Get-ChildItem -Path $extractedDir.FullName -Filter "pyproject.toml" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($nestedPyproject) {
            $extractedDir = Get-Item $nestedPyproject.Directory.FullName
            Log-Message -Level "INFO" -Step "repository" -Message "Found pyproject.toml in: $($extractedDir.FullName)" -Display 0
        } else {
            Write-ErrorMsg "pyproject.toml not found in extracted repository" "repository"
            Log-Message -Level "ERROR" -Step "repository" -Message "pyproject.toml missing from extraction" -Display 0
            Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
            return $false
        }
    }

    if ($script:InstallMode -eq "update") {
        # Copy files over existing installation
        Copy-Item -Path "$($extractedDir.FullName)\*" -Destination $InstallDir -Recurse -Force
    } else {
        # Fresh install - handle existing directory properly
        $parentDir = Split-Path -Parent $InstallDir
        if (-not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }

        # If install_dir already exists (from validation), handle it properly
        if (Test-Path $InstallDir) {
            # Check if directory is empty
            $contents = Get-ChildItem -Path $InstallDir -Force -ErrorAction SilentlyContinue
            if ($contents.Count -eq 0) {
                # Empty directory, remove it first
                Remove-Item -Path $InstallDir -Force
                Move-Item -Path $extractedDir.FullName -Destination $InstallDir -Force
            } else {
                # Directory not empty, copy contents instead
                Copy-Item -Path "$($extractedDir.FullName)\*" -Destination $InstallDir -Recurse -Force
            }
        } else {
            # Move the extracted directory to become the install directory
            Move-Item -Path $extractedDir.FullName -Destination $InstallDir -Force
        }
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
        $installScript = Invoke-WebRequest -UseBasicParsing https://astral.sh/uv/install.ps1
        Invoke-Expression $installScript.Content | Out-Null
        Write-Host "`r$(' ' * 80)`r" -NoNewline
    } catch {
        Write-ErrorMsg "Failed to install uv" "uv"
        Write-Host "Error: $_"
        Log-Message -Level "ERROR" -Step "uv" -Message "uv installation failed: $_" -Display 0
        return $false
    }

    # Verify installation
    # The uv installer can install to multiple locations depending on environment
    # Check all common locations and update PATH accordingly
    $potentialPaths = @(
        "$env:USERPROFILE\.cargo\bin",
        "$env:USERPROFILE\.local\bin",
        "$env:LOCALAPPDATA\Programs\uv",
        "$env:ProgramFiles\uv\bin",
        "C:\Program Files\uv\bin"
    )

    foreach ($path in $potentialPaths) {
        if (Test-Path $path) {
            $env:Path = "$path;$env:Path"
        }
    }

    # Also refresh system PATH
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

    $uvCmd = Get-Command uv -ErrorAction SilentlyContinue
    if ($uvCmd) {
        $uvVersion = & uv --version 2>&1 | Select-Object -First 1
        Write-Success "uv installed successfully ($uvVersion)" "uv"
        Log-Message -Level "SUCCESS" -Step "uv" -Message "uv installed: $uvVersion" -Display 0
        $script:HasUV = $true
        return $true
    } else {
        Write-ErrorMsg "uv installation verification failed" "uv"
        Log-Message -Level "ERROR" -Step "uv" -Message "uv not found after installation" -Display 0

        # Show paths checked for debugging
        Write-Host "Checked paths:"
        foreach ($path in $potentialPaths) {
            Write-Host "  - $path"
            if (Test-Path $path) {
                $uvExe = Join-Path $path "uv.exe"
                if (Test-Path $uvExe) {
                    Write-Host "    Found: $uvExe"
                }
            }
        }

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
    Write-Host "⚠️  IMPORTANT: Copy this MCP command (you'll need it when setting up Goose)" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "   ┌────────────────────────────────────────────────────────────────────────────────┐"
    Write-Host "   │ uvx --from `"$InstallDir\alphazero-mcp`" alphazero-mcp"
    Write-Host "   └────────────────────────────────────────────────────────────────────────────────┘"
    Write-Host ""
    Write-Host "Next: Set up OpenRouter and configure Goose"
    Write-Host "👉 https://github.com/PaulConyngham/GooseAlphaZero#-setting-up-openrouter"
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
