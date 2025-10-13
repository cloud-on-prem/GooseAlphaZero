#!/usr/bin/env bash

# === GooseAlphaZero One-Line Installer (Bash) ===
# Feature: 001-feat-unified-script
# Platform: Unix/macOS/Linux
# Usage: curl -fsSL <url> | bash
# Date: 2025-10-10

set -euo pipefail # Exit on error, undefined vars, pipe failures

# === Configuration ===
readonly REPO_URL="https://github.com/PaulConyngham/GooseAlphaZero.git"
readonly REPO_ZIP_URL="https://github.com/PaulConyngham/GooseAlphaZero/archive/refs/heads/main.zip"
readonly LOG_FILE="${HOME}/.goose-alphazero-install.log"
readonly DEFAULT_INSTALL_DIR="${HOME}/GooseAlphaZero"

# === Globals (set by functions) ===
HAS_GIT=0
HAS_PYTHON=0
HAS_UV=0
PYTHON_VERSION=""
INSTALL_DIR=""
INSTALL_MODE="fresh" # fresh | update | reinstall

# === Source shared functions ===
# Check if BASH_SOURCE is available (not available when piped via curl | bash)
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
  SCRIPT_DIR="$(dirname "${BASH_SOURCE[0]}")"
fi

# Try to source common.sh if available
if [[ -n "${SCRIPT_DIR}" ]] && [[ -f "${SCRIPT_DIR}/lib/common.sh" ]]; then
  # shellcheck source=lib/common.sh
  source "${SCRIPT_DIR}/lib/common.sh"
else
  # Complete fallback definitions for curl | bash execution
  readonly GREEN='\033[0;32m'
  readonly YELLOW='\033[0;33m'
  readonly RED='\033[0;31m'
  readonly BLUE='\033[0;34m'
  readonly RESET='\033[0m'

  print_error() { echo -e "${RED}✗${RESET} $1" >&2; }
  print_info() { echo -e "${BLUE}ℹ${RESET} $1" >&2; }
  print_success() { echo -e "${GREEN}✓${RESET} $1" >&2; }
  print_warning() { echo -e "${YELLOW}⚠${RESET} $1" >&2; }

  log_message() {
    local level="$1"
    local step="$2"
    local message="$3"
    local display="${4:-0}"

    # Create log directory if needed
    mkdir -p "$(dirname "${LOG_FILE}")" 2>/dev/null || true

    # Write to log file
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[${timestamp}] [${level}] [${step}] ${message}" >> "${LOG_FILE}"

    # Optionally display to terminal
    if [[ ${display} -eq 1 ]]; then
      echo "[${timestamp}] [${level}] [${step}] ${message}"
    fi
  }

  print_banner() {
    cat <<'EOF' >&2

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

EOF
    log_message "INFO" "start" "Installation started" 0
  }

  format_time() {
    local seconds="$1"
    local minutes=$((seconds / 60))
    local remaining_seconds=$((seconds % 60))

    if [[ ${minutes} -gt 0 ]]; then
      echo "${minutes}m ${remaining_seconds}s"
    else
      echo "${remaining_seconds}s"
    fi
  }

  cleanup_on_exit() {
    local exit_code=$?
    log_message "INFO" "cleanup" "Running cleanup (exit code: ${exit_code})" 0

    # Remove temporary files
    rm -rf /tmp/goose-install-$$ 2>/dev/null || true
    rm -rf /tmp/uv-install-$$.log 2>/dev/null || true
    rm -rf /tmp/uv-sync-$$.log 2>/dev/null || true
    rm -rf /tmp/uv-python-install-$$.log 2>/dev/null || true

    log_message "INFO" "cleanup" "Cleanup complete" 0
  }

  show_spinner() {
    local pid="$1"
    local message="$2"
    local frames=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    local frame_count=${#frames[@]}
    local frame_idx=0

    # Hide cursor
    tput civis 2>/dev/null || true

    while kill -0 "${pid}" 2>/dev/null; do
      printf "\r%s %s" "${frames[$frame_idx]}" "${message}"
      frame_idx=$(( (frame_idx + 1) % frame_count ))
      sleep 0.1
    done

    # Clear spinner line
    printf "\r%-80s\r" ""

    # Show cursor
    tput cnorm 2>/dev/null || true

    # Wait for process and return its exit code
    wait "${pid}"
    return $?
  }

  validate_directory_path() {
    local dir="$1"

    # Expand ~ to $HOME
    dir="${dir/#\~/$HOME}"

    # Check for shell metacharacters (security check)
    if [[ "${dir}" =~ [\|\&\;\$\`\\\<\>] ]]; then
      print_error "Directory path contains unsafe characters: ${dir}"
      return 1
    fi

    # Get parent directory
    local parent_dir
    parent_dir=$(dirname "${dir}")

    # Check if parent directory exists
    if [[ ! -d "${parent_dir}" ]]; then
      # Offer to create parent directories
      echo "" >&2
      read -rp "Parent directory '${parent_dir}' does not exist. Create it? [Y/n]: " create_parent </dev/tty >&2
      # Use a portable way to check for 'n' or 'N'
      case "${create_parent}" in
        [nN]|[nN][oO])
          return 1
          ;;
      esac
      # Create parent directories
      if ! mkdir -p "${parent_dir}" 2>/dev/null; then
        print_error "Failed to create parent directory: ${parent_dir}"
        return 1
      fi
    fi

    # Create directory if it doesn't exist
    if [[ ! -d "${dir}" ]]; then
      if ! mkdir -p "${dir}" 2>/dev/null; then
        print_error "Cannot create directory (permission denied): ${dir}"
        return 1
      fi
    fi

    # Test write permissions with temp file
    if ! touch "${dir}/.test-write-$$" 2>/dev/null; then
      print_error "No write permissions for directory: ${dir}"
      return 1
    fi
    rm -f "${dir}/.test-write-$$"

    # Check free disk space (require at least 500MB = 512000 KB)
    if command -v df >/dev/null 2>&1; then
      local free_space
      free_space=$(df -k "${dir}" 2>/dev/null | awk 'NR==2 {print $4}')
      if [[ -n "${free_space}" ]] && [[ ${free_space} -lt 512000 ]]; then
        local free_mb=$((free_space / 1024))
        print_error "Insufficient disk space: ${free_mb}MB available, 500MB required"
        return 1
      fi
    fi

    # All validation passed
    log_message "INFO" "validation" "Directory validated: ${dir}" 0
    return 0
  }
fi

# === Check Prerequisites ===
check_prerequisites() {
  log_message "INFO" "prerequisites" "Checking prerequisites" 1

  print_info "Checking prerequisites..."
  echo "" >&2

  # Check for Git
  if command -v git >/dev/null 2>&1; then
    HAS_GIT=1
    print_success "Git found" "prerequisites"
  else
    HAS_GIT=0
    print_warning "Git not found - will use ZIP download fallback" "prerequisites"

    # If Git is not available, we need unzip for the ZIP fallback
    if ! command -v unzip >/dev/null 2>&1; then
      print_error "Neither Git nor unzip found" "prerequisites"
      echo "" >&2
      echo "Please install one of these packages before continuing:" >&2
      echo "" >&2
      echo "Option 1 - Install Git (recommended):" >&2
      echo "  Ubuntu/Debian: apt-get update && apt-get install -y git" >&2
      echo "  RHEL/CentOS:   yum install -y git" >&2
      echo "  Alpine:        apk add git" >&2
      echo "  macOS:         brew install git" >&2
      echo "" >&2
      echo "Option 2 - Install unzip:" >&2
      echo "  Ubuntu/Debian: apt-get update && apt-get install -y unzip" >&2
      echo "  RHEL/CentOS:   yum install -y unzip" >&2
      echo "  Alpine:        apk add unzip" >&2
      echo "  macOS:         brew install unzip" >&2
      echo "" >&2
      return 1
    fi
    print_success "unzip found for ZIP fallback" "prerequisites"
  fi

  # Check for curl or wget (required for uv installation and ZIP fallback)
  if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    print_error "Neither curl nor wget found - at least one is required" "prerequisites"
    return 1
  fi

  # Check for uv in common installation locations FIRST
  # We need uv to manage Python if it's missing or too old
  local potential_uv_paths=(
    "${HOME}/.cargo/bin"
    "${HOME}/.local/bin"
    "/usr/local/bin"
    "${HOME}/.uv/bin"
  )

  for path in "${potential_uv_paths[@]}"; do
    if [[ -d "${path}" ]]; then
      export PATH="${path}:${PATH}"
    fi
  done

  # Also source cargo env if it exists (uv installer creates this)
  if [[ -f "${HOME}/.cargo/env" ]]; then
    source "${HOME}/.cargo/env"
  fi

  # Check for uv
  if command -v uv >/dev/null 2>&1; then
    HAS_UV=1
    local uv_version
    uv_version=$(uv --version 2>&1 | head -1 || echo "version unknown")
    print_success "uv package manager found (${uv_version})" "prerequisites"
  else
    HAS_UV=0
    print_info "uv not found - will install automatically" "prerequisites"
    # Install uv right away since we might need it for Python
    if ! install_uv_if_missing; then
      print_error "Failed to install uv package manager" "prerequisites"
      return 1
    fi
    HAS_UV=1
  fi

  # Now check for Python 3.10+
  local python_cmd=""
  local need_python_install=0

  if command -v python3 >/dev/null 2>&1; then
    python_cmd="python3"
  elif command -v python >/dev/null 2>&1; then
    python_cmd="python"
  fi

  if [[ -n "${python_cmd}" ]]; then
    PYTHON_VERSION=$("${python_cmd}" --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    local python_major
    local python_minor
    python_major=$(echo "${PYTHON_VERSION}" | cut -d. -f1)
    python_minor=$(echo "${PYTHON_VERSION}" | cut -d. -f2)

    if [[ ${python_major} -ge 3 ]] && [[ ${python_minor} -ge 10 ]]; then
      HAS_PYTHON=1
      print_success "Python ${PYTHON_VERSION} found" "prerequisites"
    else
      print_warning "Python ${PYTHON_VERSION} found, but 3.10+ required" "prerequisites"
      need_python_install=1
    fi
  else
    print_warning "Python not found" "prerequisites"
    need_python_install=1
  fi

  # If Python is missing or too old, use uv to install it
  if [[ ${need_python_install} -eq 1 ]]; then
    echo "" >&2
    print_info "Installing Python 3.12 using uv (this may take a minute)..." "prerequisites"

    # Run uv python install in background with spinner
    local python_install_output="/tmp/uv-python-install-$$.log"
    (uv python install 3.12 >"${python_install_output}" 2>&1) &
    local python_pid=$!

    if show_spinner ${python_pid} "Installing Python 3.12..."; then
      print_success "Python 3.12 installed successfully via uv" "prerequisites"

      # Update our Python detection after installation
      # uv installs Python in a way that it manages, we need to use uv's Python
      if command -v python3 >/dev/null 2>&1; then
        PYTHON_VERSION=$(python3 --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
        HAS_PYTHON=1
      else
        # If python3 still not in PATH, we'll let uv handle it during uv sync
        HAS_PYTHON=1  # Trust that uv will manage Python for us
        PYTHON_VERSION="3.12 (managed by uv)"
      fi
      print_success "Python ${PYTHON_VERSION} ready" "prerequisites"
      rm -f "${python_install_output}"
    else
      print_error "Failed to install Python via uv" "prerequisites"

      # Show error details
      if [[ -f "${python_install_output}" ]]; then
        echo "" >&2
        echo "Error details:" >&2
        cat "${python_install_output}" >&2
        rm -f "${python_install_output}"
      fi

      echo "" >&2
      echo "You can try manually installing Python 3.10+ from:" >&2
      echo "  https://python.org/downloads" >&2
      echo "" >&2
      return 1
    fi
  fi

  echo "" >&2
  log_message "INFO" "prerequisites" "Prerequisites check complete" 0
  return 0
}

# === Prompt for Installation Directory ===
prompt_install_directory() {
  local default_dir="${1:-${DEFAULT_INSTALL_DIR}}"

  log_message "INFO" "directory" "Prompting for installation directory" 0

  # Print UI elements to stderr so they don't get captured
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
  echo "" >&2
  # read command also needs to use stderr for the prompt
  read -rp "Install directory [${default_dir}]: " chosen_dir </dev/tty >&2

  # Use default if user pressed Enter
  if [[ -z "${chosen_dir}" ]]; then
    chosen_dir="${default_dir}"
  fi

  # Expand ~ to $HOME
  chosen_dir="${chosen_dir/#\~/$HOME}"

  # Convert to absolute path
  if [[ "${chosen_dir}" != /* ]]; then
    chosen_dir="${PWD}/${chosen_dir}"
  fi

  # Validate directory
  if ! validate_directory_path "${chosen_dir}"; then
    echo "" >&2
    print_error "Invalid directory path. Please try again." "directory"
    return 1
  fi

  print_success "Install directory: ${chosen_dir}" "directory"
  # Output only the directory path to stdout for the caller to capture
  echo "${chosen_dir}"
  return 0
}

# === Detect Existing Installation ===
detect_existing_installation() {
  local install_dir="$1"

  if [[ -f "${install_dir}/pyproject.toml" ]]; then
    log_message "INFO" "existing" "Existing installation detected" 1
    echo "" >&2
    print_warning "Existing installation detected at: ${install_dir}" "existing"
    echo "" >&2
    echo "Options:" >&2
    echo "  (U)pdate  - Pull latest code and update dependencies" >&2
    echo "  (R)einstall - Remove and reinstall from scratch" >&2
    echo "  (C)ancel  - Exit without making changes" >&2
    echo "" >&2

    while true; do
      read -rp "Choose action [U/R/C]: " choice </dev/tty >&2
      case "${choice}" in
      [Uu])
        INSTALL_MODE="update"
        print_info "Will update existing installation" "existing"
        log_message "INFO" "existing" "User chose: update" 0
        return 0
        ;;
      [Rr])
        INSTALL_MODE="reinstall"
        print_info "Will reinstall from scratch" "existing"

        # Backup .alphazero_user if it exists
        if [[ -f "${install_dir}/alphazero-student/tools/.alphazero_user" ]]; then
          local backup_file="/tmp/.alphazero_user.backup.$$"
          cp "${install_dir}/alphazero-student/tools/.alphazero_user" "${backup_file}"
          print_info "Backed up user configuration to: ${backup_file}" "existing"
          log_message "INFO" "existing" "Backed up .alphazero_user to ${backup_file}" 0
        fi

        # Remove existing installation
        rm -rf "${install_dir}"
        log_message "INFO" "existing" "Removed existing installation" 0

        return 0
        ;;
      [Cc])
        print_info "Installation cancelled by user" "existing"
        log_message "INFO" "existing" "User cancelled installation" 0
        return 1
        ;;
      *)
        print_error "Invalid choice. Please enter U, R, or C." "existing"
        ;;
      esac
    done
  fi

  # No existing installation found
  log_message "INFO" "existing" "No existing installation found (fresh install)" 0
  return 0
}

# === Clone or Download Repository ===
clone_or_download_repository() {
  local install_dir="$1"
  local repo_url="$2"

  log_message "INFO" "repository" "Acquiring repository" 1

  echo "" >&2
  print_info "Acquiring repository..." "repository"

  # Try Git clone if available
  if [[ ${HAS_GIT} -eq 1 ]] && [[ "${INSTALL_MODE}" != "update" ]]; then
    log_message "INFO" "repository" "Attempting git clone" 0

    # Run git clone in background
    git clone "${repo_url}" "${install_dir}" >/dev/null 2>&1 &
    local git_pid=$!

    # Show spinner
    if show_spinner ${git_pid} "Cloning repository via Git..."; then
      print_success "Repository cloned via Git" "repository"
      log_message "SUCCESS" "repository" "Git clone successful" 0
      return 0
    else
      print_warning "Git clone failed, falling back to ZIP download" "repository"
      log_message "WARNING" "repository" "Git clone failed, using ZIP fallback" 0
      rm -rf "${install_dir}" 2>/dev/null || true
    fi
  elif [[ "${INSTALL_MODE}" == "update" ]] && [[ -d "${install_dir}/.git" ]]; then
    # Update existing Git repository
    log_message "INFO" "repository" "Updating via git pull" 0
    cd "${install_dir}"

    git pull >/dev/null 2>&1 &
    local pull_pid=$!

    if show_spinner ${pull_pid} "Pulling latest changes..."; then
      print_success "Repository updated via Git" "repository"
      log_message "SUCCESS" "repository" "Git pull successful" 0
      return 0
    else
      print_error "Git pull failed" "repository"
      log_message "ERROR" "repository" "Git pull failed" 0
      return 1
    fi
  fi

  # Download ZIP fallback
  log_message "INFO" "repository" "Downloading ZIP archive" 0

  local temp_dir="/tmp/goose-install-$$"
  mkdir -p "${temp_dir}"

  local zip_file="${temp_dir}/repo.zip"

  # Download with curl or wget
  (
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL "${REPO_ZIP_URL}" -o "${zip_file}"
    else
      wget -q "${REPO_ZIP_URL}" -O "${zip_file}"
    fi
  ) &
  local download_pid=$!

  if ! show_spinner ${download_pid} "Downloading repository ZIP..."; then
    print_error "Failed to download repository" "repository"
    log_message "ERROR" "repository" "ZIP download failed" 0
    rm -rf "${temp_dir}"
    return 1
  fi

  # Extract ZIP (unzip availability already checked in prerequisites)
  log_message "INFO" "repository" "Extracting ZIP archive" 0

  (unzip -q "${zip_file}" -d "${temp_dir}") &
  local unzip_pid=$!

  if ! show_spinner ${unzip_pid} "Extracting repository..."; then
    print_error "Failed to extract repository" "repository"
    log_message "ERROR" "repository" "ZIP extraction failed" 0
    rm -rf "${temp_dir}"
    return 1
  fi

  # Move extracted contents to install directory
  # GitHub ZIP creates a subdirectory with repo name + branch
  local extracted_dir
  extracted_dir=$(find "${temp_dir}" -mindepth 1 -maxdepth 1 -type d | head -1)

  # Debug: Check what was extracted
  log_message "INFO" "repository" "Extracted directory: ${extracted_dir}" 0

  if [[ -z "${extracted_dir}" ]] || [[ ! -d "${extracted_dir}" ]]; then
    print_error "Failed to find extracted directory in ${temp_dir}" "repository"
    log_message "ERROR" "repository" "No extracted directory found" 0
    rm -rf "${temp_dir}"
    return 1
  fi

  # Debug: Check for pyproject.toml in extracted directory
  if [[ ! -f "${extracted_dir}/pyproject.toml" ]]; then
    print_warning "pyproject.toml not found in extracted directory, checking subdirectories..." "repository"
    # Sometimes there might be an extra nested directory
    local nested_dir
    nested_dir=$(find "${extracted_dir}" -name "pyproject.toml" -type f 2>/dev/null | head -1)
    if [[ -n "${nested_dir}" ]]; then
      extracted_dir=$(dirname "${nested_dir}")
      log_message "INFO" "repository" "Found pyproject.toml in: ${extracted_dir}" 0
    else
      print_error "pyproject.toml not found in extracted repository" "repository"
      log_message "ERROR" "repository" "pyproject.toml missing from extraction" 0
      rm -rf "${temp_dir}"
      return 1
    fi
  fi

  if [[ "${INSTALL_MODE}" == "update" ]]; then
    # Copy files over existing installation (preserve .alphazero_user)
    cp -r "${extracted_dir}"/* "${install_dir}/"
  else
    # Fresh install - move contents, not the directory itself
    # First ensure parent directory exists
    mkdir -p "$(dirname "${install_dir}")"

    # If install_dir already exists (from validation), remove it if empty
    if [[ -d "${install_dir}" ]]; then
      # Check if directory is empty (only has . and ..)
      if [[ $(ls -A "${install_dir}" 2>/dev/null | wc -l) -eq 0 ]]; then
        rmdir "${install_dir}"
      else
        # Directory not empty, copy contents instead
        cp -r "${extracted_dir}"/* "${install_dir}/"
        cp -r "${extracted_dir}"/.[!.]* "${install_dir}/" 2>/dev/null || true  # Copy hidden files
        rm -rf "${temp_dir}"
        print_success "Repository acquired via ZIP download" "repository"
        log_message "SUCCESS" "repository" "ZIP download and extraction successful" 0
        return 0
      fi
    fi

    # Move the extracted directory to become the install directory
    mv "${extracted_dir}" "${install_dir}"
  fi

  # Clean up temp files
  rm -rf "${temp_dir}"

  print_success "Repository acquired via ZIP download" "repository"
  log_message "SUCCESS" "repository" "ZIP download and extraction successful" 0
  return 0
}

# === Install uv if Missing ===
install_uv_if_missing() {
  if [[ ${HAS_UV} -eq 1 ]]; then
    print_info "uv already installed, skipping" "uv"
    log_message "INFO" "uv" "uv already installed" 0
    return 0
  fi

  log_message "INFO" "uv" "Installing uv package manager" 1

  echo "" >&2
  print_info "Installing uv package manager..." "uv"

  # Run official uv installer
  local install_output="/tmp/uv-install-$$.log"
  (curl -LsSf https://astral.sh/uv/install.sh | sh >"${install_output}" 2>&1) &
  local uv_pid=$!

  if ! show_spinner ${uv_pid} "Installing uv..."; then
    print_error "Failed to install uv" "uv"
    log_message "ERROR" "uv" "uv installation failed" 0

    # Show installation output for debugging
    if [[ -f "${install_output}" ]]; then
      echo "Installation output:" >&2
      cat "${install_output}" >&2
      rm -f "${install_output}"
    fi
    return 1
  fi

  # Verify installation
  # The uv installer can install to multiple locations depending on environment
  # Check all common locations and update PATH accordingly
  local potential_paths=(
    "${HOME}/.cargo/bin"
    "${HOME}/.local/bin"
    "/usr/local/bin"
    "${HOME}/.uv/bin"
  )

  for path in "${potential_paths[@]}"; do
    if [[ -d "${path}" ]]; then
      export PATH="${path}:${PATH}"
    fi
  done

  # Also source the installer's environment setup if it exists
  if [[ -f "${HOME}/.cargo/env" ]]; then
    source "${HOME}/.cargo/env"
  fi

  if command -v uv >/dev/null 2>&1; then
    local uv_version
    uv_version=$(uv --version 2>&1 || echo "unknown")
    print_success "uv installed successfully (${uv_version})" "uv"
    log_message "SUCCESS" "uv" "uv installed: ${uv_version}" 0
    HAS_UV=1

    # Clean up install log
    rm -f "${install_output}"
    return 0
  else
    print_error "uv installation verification failed" "uv"
    log_message "ERROR" "uv" "uv not found after installation" 0

    # Show paths checked for debugging
    echo "Checked paths:" >&2
    for path in "${potential_paths[@]}"; do
      echo "  - ${path}" >&2
      if [[ -d "${path}" ]]; then
        echo "    Contents: $(ls -la ${path} 2>/dev/null | grep -c uv)" >&2
      fi
    done

    # Show installation output for debugging
    if [[ -f "${install_output}" ]]; then
      echo "Installation output:" >&2
      cat "${install_output}" >&2
      rm -f "${install_output}"
    fi

    return 1
  fi
}

# === Install Dependencies ===
install_dependencies() {
  local install_dir="$1"

  log_message "INFO" "dependencies" "Installing dependencies" 1

  echo "" >&2
  print_info "Installing dependencies (this may take 1-2 minutes)..." "dependencies"

  # Change to installation directory
  cd "${install_dir}"

  # Create temp file for uv sync output
  local sync_output="/tmp/uv-sync-$$.log"

  # Run uv sync in background, capturing output
  uv sync >"${sync_output}" 2>&1 &
  local sync_pid=$!

  if ! show_spinner ${sync_pid} "Installing dependencies via uv sync..."; then
    print_error "Failed to install dependencies" "dependencies"
    echo "" >&2

    # Show the actual error to the user
    if [[ -f "${sync_output}" ]]; then
      echo "Error details:" >&2
      echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
      cat "${sync_output}" >&2
      echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
      echo "" >&2

      # Also append to log file
      echo "=== uv sync error output ===" >>"${LOG_FILE}"
      cat "${sync_output}" >>"${LOG_FILE}"
      echo "=== end uv sync error ===" >>"${LOG_FILE}"
    fi

    echo "Troubleshooting tips:" >&2
    echo "  1. Check Python version: python3 --version (needs 3.10+)" >&2
    echo "  2. Verify pyproject.toml exists: ls -la ${install_dir}/pyproject.toml" >&2
    echo "  3. Try running manually: cd ${install_dir} && uv sync" >&2
    echo "" >&2
    echo "Full log: ${LOG_FILE}" >&2
    echo "" >&2

    log_message "ERROR" "dependencies" "uv sync failed" 0

    # Clean up temp file
    rm -f "${sync_output}"
    return 1
  fi

  # Clean up temp file on success
  rm -f "${sync_output}"

  print_success "Dependencies installed successfully" "dependencies"
  log_message "SUCCESS" "dependencies" "uv sync completed" 0
  return 0
}

# === Generate Completion Message ===
generate_completion_message() {
  local install_dir="$1"
  local elapsed_seconds="$2"

  local formatted_time
  formatted_time=$(format_time "${elapsed_seconds}")

  log_message "SUCCESS" "complete" "Installation completed in ${formatted_time}" 1

  echo "" >&2
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
  echo "✅ Installation complete! (${formatted_time})" >&2
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
  echo "" >&2
  echo "⚠️  IMPORTANT: Copy this MCP command (you'll need it when setting up Goose)" >&2
  echo "" >&2
  echo "   ┌────────────────────────────────────────────────────────────────────────────────┐" >&2
  echo "   │ uvx --from \"${install_dir}/alphazero-mcp\" alphazero-mcp" >&2
  echo "   └────────────────────────────────────────────────────────────────────────────────┘" >&2
  echo "" >&2
  echo "Next: Set up OpenRouter and configure Goose" >&2
  echo "👉 https://github.com/PaulConyngham/GooseAlphaZero#-setting-up-openrouter" >&2
  echo "" >&2
  echo "Installation log: ${LOG_FILE}" >&2
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
  echo "" >&2
}

# === Main Installation Flow ===
main() {
  # Start timing
  local start_time=${SECONDS}

  # Print banner
  print_banner

  # Check prerequisites
  if ! check_prerequisites; then
    log_message "ERROR" "main" "Prerequisites check failed" 0
    exit 1
  fi

  # Prompt for installation directory
  INSTALL_DIR=$(prompt_install_directory "${DEFAULT_INSTALL_DIR}")
  if [[ $? -ne 0 ]] || [[ -z "${INSTALL_DIR}" ]]; then
    print_error "Installation cancelled" "main"
    exit 1
  fi

  # Detect existing installation
  if ! detect_existing_installation "${INSTALL_DIR}"; then
    log_message "INFO" "main" "Installation cancelled by user" 0
    exit 0
  fi

  # Clone or download repository
  if ! clone_or_download_repository "${INSTALL_DIR}" "${REPO_URL}"; then
    print_error "Failed to acquire repository" "main"
    exit 1
  fi

  # uv is already installed during prerequisites check if needed
  # Just verify it's still available
  if [[ ${HAS_UV} -eq 0 ]]; then
    if ! install_uv_if_missing; then
      print_error "Failed to install uv package manager" "main"
      exit 1
    fi
  fi

  # Install dependencies
  if ! install_dependencies "${INSTALL_DIR}"; then
    print_error "Failed to install dependencies" "main"
    exit 1
  fi

  # Calculate elapsed time
  local elapsed=$((SECONDS - start_time))

  # Generate completion message
  generate_completion_message "${INSTALL_DIR}" "${elapsed}"

  log_message "SUCCESS" "main" "Installation completed successfully" 0
}

# === Cleanup Trap ===
trap cleanup_on_exit EXIT

# === Run Main ===
main "$@"
