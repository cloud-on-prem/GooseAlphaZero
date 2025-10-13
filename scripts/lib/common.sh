#!/usr/bin/env bash

# === GooseAlphaZero Installation - Shared Bash Functions ===
# Feature: 001-feat-unified-script
# Date: 2025-10-10

# === Color Constants ===
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[0;33m'
readonly RED='\033[0;31m'
readonly BLUE='\033[0;34m'
readonly RESET='\033[0m'

# === Logging Function ===
log_message() {
    local level="$1"
    local step="$2"
    local message="$3"
    local display="${4:-1}"

    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local log_line="[${timestamp}] [${level}] [${step}] ${message}"

    # Ensure log directory exists
    mkdir -p "$(dirname "${LOG_FILE}")"

    # Write to log file
    echo "${log_line}" >> "${LOG_FILE}"

    # Optionally display to terminal
    if [[ ${display} -eq 1 ]]; then
        echo "${log_line}"
    fi
}

# === Output Functions ===
print_success() {
    # Output to stderr so it doesn't interfere with function return values
    echo -e "${GREEN}✓${RESET} $1" >&2
    log_message "SUCCESS" "${2:-general}" "$1" 0
}

print_warning() {
    # Output to stderr so it doesn't interfere with function return values
    echo -e "${YELLOW}⚠${RESET} $1" >&2
    log_message "WARNING" "${2:-general}" "$1" 0
}

print_error() {
    echo -e "${RED}✗${RESET} $1" >&2
    log_message "ERROR" "${2:-general}" "$1" 0
}

print_info() {
    # Output to stderr so it doesn't interfere with function return values
    echo -e "${BLUE}ℹ${RESET} $1" >&2
    log_message "INFO" "${2:-general}" "$1" 0
}

# === Spinner Animation ===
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

# === Path Validation ===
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

    # Check if parent directory exists or can be created
    if [[ ! -d "${parent_dir}" ]]; then
        print_error "Parent directory does not exist: ${parent_dir}"
        return 1
    fi

    # Check write permissions by attempting to create directory
    if ! mkdir -p "${dir}" 2>/dev/null; then
        print_error "Cannot create directory (permission denied): ${dir}"
        return 1
    fi

    # Test write permissions with temp file
    if ! touch "${dir}/.test-write-$$" 2>/dev/null; then
        print_error "No write permissions for directory: ${dir}"
        return 1
    fi
    rm -f "${dir}/.test-write-$$"

    # Check free disk space (require at least 500MB = 512000 KB)
    local free_space
    if command -v df >/dev/null 2>&1; then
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

# === Cleanup Function ===
cleanup_on_exit() {
    local exit_code=$?

    log_message "INFO" "cleanup" "Running cleanup (exit code: ${exit_code})" 0

    # Remove temporary files
    rm -rf /tmp/goose-install-$$ 2>/dev/null || true

    # If installation was not completed successfully, remove partial installation
    if [[ ${exit_code} -ne 0 ]] && [[ -n "${INSTALL_DIR}" ]] && [[ -d "${INSTALL_DIR}" ]]; then
        if [[ ! -f "${INSTALL_DIR}/pyproject.toml" ]]; then
            print_warning "Removing incomplete installation: ${INSTALL_DIR}" "cleanup"
            rm -rf "${INSTALL_DIR}" 2>/dev/null || true
        fi
    fi

    log_message "INFO" "cleanup" "Cleanup complete" 0
}

# === Print Banner ===
print_banner() {
    cat <<'EOF'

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

# === Format elapsed time ===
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
