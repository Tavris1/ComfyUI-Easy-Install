#!/bin/bash

# Title ComfyUI-Easy-Install  NEXT by ivo 3.30.8
# Pixaroma Community Edition
# macOS and Linux conversion by VenimK

# Set colors
WARNING='\033[33m'
RED='\033[91m'
GREEN='\033[92m'
YELLOW='\033[93m'
BOLD='\033[1m'
RESET='\033[0m'

# Directory containing this script, used to locate bundled patches
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"

PYTHON_VERSION="3.12"
# And modify the version check to only allow 3.12
if [ "$PYTHON_VERSION" != "3.12" ]; then
    echo ""
    echo -e "${WARNING}WARNING: ${RED}Only Python 3.12 is supported.${RESET}"
    echo ""
    read -p "Press any key to exit"
    exit 1
fi

# Set Ignoring Large File Storage
export GIT_LFS_SKIP_SMUDGE=1
export GIT_TERMINAL_PROMPT=0
export GIT_ASKPASS=echo
export GCM_INTERACTIVE=never

# Homebrew 5.x defaults to an interactive
# "Do you want to proceed with the installation? [y/n]" prompt whenever a
# formula pulls in dependencies. Keep this installer unattended.
export HOMEBREW_NO_ASK=1
export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_AUTO_UPDATE=1

brew_install_noconfirm() {
    if ! command -v brew >/dev/null 2>&1; then
        return 1
    fi
    # --yes is Homebrew 5.x (--no-ask). Older brew has no confirmation prompt
    # and rejects unknown flags, so only pass it when the local brew supports it.
    if brew install --help 2>&1 | grep -q -- '--yes'; then
        brew install --yes "$@"
    else
        brew install "$@"
    fi
}

# Disable IPv6 to prevent hanging in LXC containers
echo -e "${YELLOW}Disabling IPv6 to prevent network hangs...${RESET}"
sysctl -w net.ipv6.conf.all.disable_ipv6=1 >/dev/null 2>&1 || true
sysctl -w net.ipv6.conf.default.disable_ipv6=1 >/dev/null 2>&1 || true

# Keep downloaded package cache when Add-Ons/Tools/Helper-CEI/keep_cache.flag exists
KEEP_CACHE_FLAG="$(pwd -P)/Add-Ons/Tools/Helper-CEI/keep_cache.flag"
PIP_NC="--no-cache-dir"; UV_NC="--no-cache"
if [ -f "$KEEP_CACHE_FLAG" ]; then PIP_NC=""; UV_NC=""; fi

# Set arguments
PIP_ARGS="$PIP_NC --no-warn-script-location --timeout=120 --retries 3 --progress-bar on --root-user-action=ignore --trusted-host pypi.org --trusted-host files.pythonhosted.org --trusted-host pypi.python.org"
CURL_ARGS="--retry 200 --retry-all-errors"
UV_ARGS="--system $UV_NC --link-mode=copy"

# Preflight: writable location + ASCII path (port of Windows v3.26.0 checks)
CEI_TEST=".cei_test_$$"
mkdir "$CEI_TEST" 2>/dev/null && echo test > "$CEI_TEST/write.tmp" 2>/dev/null
if [ ! -f "$CEI_TEST/write.tmp" ]; then
    rm -rf "$CEI_TEST" 2>/dev/null
    echo -e "${WARNING}WARNING:${RESET} No permission to create folders/files here"
    echo -e "${GREEN}Move this file to a folder you own and run it again.${RESET}"
    read -p "Press any key to Exit..."
    exit 1
fi
rm -rf "$CEI_TEST"
if LC_ALL=C grep -q '[^ -~]' <<< "$(pwd)"; then
    echo -e "${RED}WARNING: The installation path contains non-English characters. Installation problems are possible.${RESET}"
    echo -e "${RED}Recommended: use a short English-only path.${RESET}"
    sleep 3
fi

# Check for Existing ComfyUI Folder
if [ -d "ComfyUI-Easy-Install" ]; then
    echo -e "${WARNING}WARNING:${RESET} '${BOLD}ComfyUI-Easy-Install${RESET}' folder already exists!"
    echo -e "${GREEN}Move this file to another folder and run it again.${RESET}"
    read -p "Press any key to Exit..."
    exit 1
fi

# Check for Existing Helper-CEI
HLPR_NAME="Helper-CEI-NEXT-unix.zip"
if [ ! -f "$HLPR_NAME" ]; then
    echo -e "${WARNING}WARNING:${RESET} '${BOLD}${HLPR_NAME}${RESET}' not exists!"
    echo -e "${GREEN}Unzip the entire package and try again.${RESET}"
    read -p "Press any key to Exit..."
    exit 1
fi

# Capture the start time
START_TIME=$(date +%s)

# Clear Pip and uv Cache
clear_pip_uv_cache() {
    echo -e "${GREEN}::::::::::::::: Clearing Pip and uv Cache${GREEN} :::::::::::::::${RESET}"
    
    local cache_size=0
    local pip_cache="$HOME/.cache/pip"
    local uv_cache="$HOME/.cache/uv"
    
    # Calculate and clear pip cache
    if [ -d "$pip_cache" ]; then
        cache_size=$(du -sk "$pip_cache" 2>/dev/null | cut -f1)
        cache_size=$((cache_size * 1024))
        rm -rf "$pip_cache" && mkdir -p "$pip_cache"
    fi
    
    # Calculate and clear uv cache
    if [ -d "$uv_cache" ]; then
        uv_size=$(du -sk "$uv_cache" 2>/dev/null | cut -f1)
        uv_size=$((uv_size * 1024))
        cache_size=$((cache_size + uv_size))
        rm -rf "$uv_cache" && mkdir -p "$uv_cache"
    fi
    
    # Show space cleared
    if [ "$cache_size" -eq 0 ]; then
        echo -e "${GREEN}::::::::::::::: ${YELLOW}Cache is already clean${GREEN} :::::::::::::::${RESET}"
    elif [ "$cache_size" -ge 1073741824 ]; then
        local gb=$((cache_size / 1073741824))
        local remainder=$((cache_size % 1073741824))
        local decimals=$((remainder * 10 / 1073741824))
        echo -e "${GREEN}::::::::::::::: ${YELLOW}Cleared ${gb}.${decimals} GB${GREEN} :::::::::::::::${RESET}"
    else
        local mb=$((cache_size / 1048576))
        echo -e "${GREEN}::::::::::::::: ${YELLOW}Cleared ${mb} MB${GREEN} :::::::::::::::${RESET}"
    fi
    echo ""
}

# Check if git is installed
if ! command -v git &> /dev/null; then
    echo -e "${WARNING}WARNING:${RESET} ${BOLD}'git'${RESET} is NOT installed"
    echo -e "Please install ${BOLD}'git'${RESET} manually and run this installer again"
    read -p "Press any key to Exit..."
    exit 1
else
    echo -e "${BOLD}git${RESET} ${YELLOW}is installed${RESET}"
    echo ""
fi

# System folder?
mkdir ComfyUI-Easy-Install
if [ ! -d "ComfyUI-Easy-Install" ]; then
    clear
    echo -e "${WARNING}WARNING:${RESET} Cannot create folder ${YELLOW}ComfyUI-Easy-Install${RESET}"
    echo -e "Make sure you have write permissions in the current directory."
    echo -e "${GREEN}Move this file to another folder and run it again.${RESET}"
    read -p "Press any key to Exit..."
    exit 1
fi
cd ComfyUI-Easy-Install

# Copy bundled patches (e.g. RMBG SAM3 macOS fix) into the install directory
# before custom nodes are cloned. get_node applies these during the RMBG
# install; the full Helper zip extract happens at the end of the script,
# which is too late. Prefer patches next to the installer, then pull them
# out of the Helper zip if needed.
mkdir -p ./patches
if [ -d "$SCRIPT_DIR/patches" ]; then
    cp -R "$SCRIPT_DIR/patches/." ./patches/ 2>/dev/null || true
fi
if [ ! -f "./patches/comfyui-rmbg-macos-sam3.patch" ] || [ ! -f "./patches/decord-ffmpeg6-macos.patch" ]; then
    if [ -f "$SCRIPT_DIR/$HLPR_NAME" ]; then
        echo -e "${YELLOW}Extracting bundled patches from ${HLPR_NAME}...${RESET}"
        unzip -o -j "$SCRIPT_DIR/$HLPR_NAME" "ComfyUI-Easy-Install/patches/*" -d ./patches >/dev/null 2>&1 || true
    fi
fi
if [ -f "./patches/comfyui-rmbg-macos-sam3.patch" ] && [ -f "./patches/decord-ffmpeg6-macos.patch" ]; then
    echo -e "${GREEN}Bundled patches ready${RESET}"
else
    echo -e "${YELLOW}Warning: RMBG/Decord patches not found; SAM3 on macOS may not work${RESET}"
fi

# Install ComfyUI
install_comfyui() {
    echo -e "${GREEN}::::::::::::::: Installing${YELLOW} ComfyUI ${GREEN}:::::::::::::::${RESET}"
    echo ""
    if [ -d "ComfyUI" ]; then
        rm -rf ComfyUI
    fi
    git config --global credential.helper ""
    git clone https://github.com/Comfy-Org/ComfyUI ComfyUI
    if [ ! -d "ComfyUI" ]; then
        echo -e "${RED}Failed to clone ComfyUI. Please check your internet connection and git setup.${RESET}"
        exit 1
    fi
    if [ ! -f "ComfyUI/requirements.txt" ]; then
        echo -e "${RED}ComfyUI clone appears incomplete (requirements.txt missing).${RESET}"
        echo -e "${YELLOW}Please remove the ComfyUI directory and try again.${RESET}"
        exit 1
    fi

    # Port of Windows v3.30.7: check out the newest stable release tag
    # instead of sitting on the default branch.
    COMFY_TAG=$(git -C ComfyUI tag --list "v[0-9]*" --sort=-version:refname 2>/dev/null | head -n1)
    if [ -n "$COMFY_TAG" ]; then
        if git -C ComfyUI checkout -q "tags/${COMFY_TAG}" 2>/dev/null; then
            echo -e "${GREEN}Using stable version${YELLOW} ${COMFY_TAG}${RESET}"
        fi
    fi

    # Set Python version and directories
    PYTHON_VER="3.12.10"
    PYTHON_EMBED_DIR="python_embeded"
    
    # Map uname -m output to Python's architecture naming
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64) PYTHON_ARCH="amd64" ;;
        aarch64|arm64) PYTHON_ARCH="arm64" ;;
        *) PYTHON_ARCH="$ARCH" ;;
    esac
    
    PYTHON_EMBED_URL="https://www.python.org/ftp/python/${PYTHON_VER}/python-${PYTHON_VER}-embed-${PYTHON_ARCH}.zip"
    PYTHON_SRC_URL="https://www.python.org/ftp/python/${PYTHON_VER}/Python-${PYTHON_VER}.tgz"
    
    echo -e "${GREEN}::::::::::::::: Setting up Python ${PYTHON_VER} Embedded :::::::::::::::${RESET}"
    
    # Remove existing directory if it exists
    rm -rf "$PYTHON_EMBED_DIR"
    
    # Create and enter the directory
    mkdir -p "$PYTHON_EMBED_DIR"
    cd "$PYTHON_EMBED_DIR"
    
    # Prefer an existing Python 3.12 (venv) over source builds.
    # Source builds also break when the install path contains spaces (common on macOS Downloads).
    find_python312() {
        local candidate=""
        local ver=""

        if command -v python3.12 >/dev/null 2>&1; then
            candidate="$(command -v python3.12)"
            ver="$("$candidate" -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")' 2>/dev/null || true)"
            if [ "$ver" = "3.12" ]; then
                printf '%s\n' "$candidate"
                return 0
            fi
        fi

        if [ "$(uname -s)" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
            echo "Ensuring Homebrew python@3.12 is available..." >&2
            brew_install_noconfirm python@3.12 >/dev/null || true
            for candidate in \
                "$(brew --prefix 2>/dev/null)/opt/python@3.12/bin/python3.12" \
                "$(brew --prefix python@3.12 2>/dev/null)/bin/python3.12"
            do
                if [ -n "$candidate" ] && [ -x "$candidate" ]; then
                    ver="$("$candidate" -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")' 2>/dev/null || true)"
                    if [ "$ver" = "3.12" ]; then
                        printf '%s\n' "$candidate"
                        return 0
                    fi
                fi
            done
        fi

        return 1
    }

    create_python_wrappers() {
        cat > python << 'EOL'
#!/usr/bin/env sh
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
if [ -x "$SCRIPT_DIR/bin/python3" ]; then
    exec "$SCRIPT_DIR/bin/python3" "$@"
elif [ -x "$SCRIPT_DIR/bin/python3.12" ]; then
    exec "$SCRIPT_DIR/bin/python3.12" "$@"
else
    echo "Error: No Python binary found in $SCRIPT_DIR/bin" >&2
    exit 1
fi
EOL
        chmod +x python

        cat > python3 << 'EOL'
#!/usr/bin/env sh
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
if [ -x "$SCRIPT_DIR/bin/python3" ]; then
    exec "$SCRIPT_DIR/bin/python3" "$@"
elif [ -x "$SCRIPT_DIR/bin/python3.12" ]; then
    exec "$SCRIPT_DIR/bin/python3.12" "$@"
else
    echo "Error: No Python binary found in $SCRIPT_DIR/bin" >&2
    exit 1
fi
EOL
        chmod +x python3
    }

    BASE_PYTHON312="$(find_python312 || true)"
    if [ -n "$BASE_PYTHON312" ]; then
        echo -e "${GREEN}Using existing Python 3.12 for a local venv:${RESET} $BASE_PYTHON312"
        if ! "$BASE_PYTHON312" -m venv .; then
            echo -e "${RED}Failed to create Python 3.12 virtual environment${RESET}"
            exit 1
        fi
        create_python_wrappers
        PYTHON_CMD="$(pwd)/python"
    else
        echo -e "${YELLOW}No system/Homebrew Python 3.12 found; building from source${RESET}"
        echo -e "${YELLOW}Embedded Python archive not available/valid for this platform, falling back to building from source${RESET}"
        rm -f python-embed.zip

        echo "Downloading Python ${PYTHON_VER} source..."
        if ! curl -L "$PYTHON_SRC_URL" -o Python-${PYTHON_VER}.tgz; then
            echo -e "${RED}Failed to download Python ${PYTHON_VER} source${RESET}"
            exit 1
        fi

        # Checksum gate (port of Windows Get-FileHash): unpack only after the download
        # matches the hash python.org publishes for 3.12.10.
        PYTHON_SRC_SHA256="15d9c623abfd2165fe816ea1fb385d6ed8cf3c664661ab357f1782e3036a6dac"
        if command -v shasum >/dev/null 2>&1; then
            HASH_TOOL="shasum -a 256"
        elif command -v sha256sum >/dev/null 2>&1; then
            HASH_TOOL="sha256sum"
        else
            HASH_TOOL=""
        fi
        if [ -n "$HASH_TOOL" ]; then
            ACTUAL_HASH=$($HASH_TOOL "Python-${PYTHON_VER}.tgz" 2>/dev/null | cut -d' ' -f1)
            if [ "$ACTUAL_HASH" != "$PYTHON_SRC_SHA256" ]; then
                rm -f "Python-${PYTHON_VER}.tgz"
                echo -e "${RED}Python archive checksum does not match${RESET}"
                echo -e "Actual SHA-256: ${YELLOW}${ACTUAL_HASH}${RESET}"
                echo -e "The download may be corrupted or modified${RESET}"
                echo -e "Delete the ${BOLD}ComfyUI-Easy-Install${RESET} folder and run this script again"
                read -p "Press any key to Exit..."
                exit 1
            fi
            echo -e "${GREEN}✓${RESET} Python source checksum verified"
        else
            echo -e "${YELLOW}No SHA-256 tool available (shasum/sha256sum), skipping the checksum check${RESET}"
        fi

        echo "Installing system dependencies for Python build..."
        if [ "$(uname -s)" = "Darwin" ]; then
            # macOS
            if command -v brew >/dev/null 2>&1; then
                echo "Detected Homebrew, installing dependencies..."
                brew_install_noconfirm openssl readline sqlite3 xz zlib tcl-tk libffi || true
            else
                echo -e "${YELLOW}Warning: Homebrew not found. Please install build dependencies manually.${RESET}"
                echo "Install Homebrew: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
                echo "Then run: brew install openssl readline sqlite3 xz zlib tcl-tk libffi"
            fi
            # Ensure Xcode Command Line Tools are installed
            if ! xcode-select -p >/dev/null 2>&1; then
                echo "Installing Xcode Command Line Tools..."
                xcode-select --install
                echo "Please complete the Xcode Command Line Tools installation and run this script again."
                exit 1
            fi
        elif [ "$(uname -s)" = "Linux" ]; then
            # Use sudo only if not running as root
            SUDO_CMD=""
            if [ "$(id -u)" -ne 0 ]; then
                SUDO_CMD="sudo"
            fi
            
            if command -v apt-get >/dev/null 2>&1; then
                # Debian/Ubuntu
                echo "Detected apt package manager, installing dependencies..."
                $SUDO_CMD apt-get update
                $SUDO_CMD apt-get install -y build-essential zlib1g-dev libncurses5-dev \
                    libgdbm-dev libnss3-dev libssl-dev libreadline-dev libffi-dev \
                    liblzma-dev libbz2-dev libsqlite3-dev uuid-dev libdb-dev \
                    tk-dev libncursesw5-dev unzip
            elif command -v yum >/dev/null 2>&1; then
                # RHEL/CentOS
                echo "Detected yum package manager, installing dependencies..."
                $SUDO_CMD yum groupinstall -y "Development Tools"
                $SUDO_CMD yum install -y zlib-devel bzip2-devel openssl-devel ncurses-devel \
                    sqlite-devel readline-devel xz-devel libffi-devel libuuid-devel
            elif command -v dnf >/dev/null 2>&1; then
                # Fedora
                echo "Detected dnf package manager, installing dependencies..."
                $SUDO_CMD dnf groupinstall -y "Development Tools"
                $SUDO_CMD dnf install -y zlib-devel bzip2-devel openssl-devel ncurses-devel \
                    sqlite-devel readline-devel xz-devel libffi-devel libuuid-devel
            elif command -v zypper >/dev/null 2>&1; then
                # openSUSE
                echo "Detected zypper package manager, installing dependencies..."
                $SUDO_CMD zypper install -y gcc gcc-c++ make zlib-devel bzip2-devel \
                    libopenssl-devel ncurses-devel sqlite3-devel readline-devel \
                    xz-devel libffi-devel libuuid-devel tk-devel
            elif command -v pacman >/dev/null 2>&1; then
                # Arch Linux
                echo "Detected pacman package manager, installing dependencies..."
                $SUDO_CMD pacman -S --needed --noconfirm base-devel zlib bzip2 openssl \
                    ncurses sqlite readline xz libffi
            else
                echo "Warning: Could not determine package manager. You may need to install build dependencies manually."
                echo "Required packages: build-essential, zlib1g-dev, liblzma-dev, libbz2-dev, libsqlite3-dev, libffi-dev, libssl-dev"
            fi
        fi

        echo "Extracting and building Python..."
        tar -xzf Python-${PYTHON_VER}.tgz
        cd Python-${PYTHON_VER}

        # make install breaks when --prefix contains spaces. Always install to a
        # space-free temp prefix, then copy the tree into python_embeded/.
        TARGET_PREFIX="$(CDPATH= cd -- "$(pwd)/.." && pwd)"
        if [[ "$TARGET_PREFIX" == *" "* ]]; then
            CONFIGURE_PREFIX="$(mktemp -d /tmp/comfyui-python-XXXXXX)"
            echo -e "${YELLOW}Install path contains spaces; using temp prefix: ${CONFIGURE_PREFIX}${RESET}"
        else
            CONFIGURE_PREFIX="$TARGET_PREFIX"
        fi

        echo "Configuring Python build..."
        if [ "$(uname -s)" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
            # macOS: must explicitly link OpenSSL from Homebrew
            # Note: --enable-optimizations is disabled on macOS ARM64 due to PGO linking errors
            OPENSSL_PREFIX="$(brew --prefix openssl)"
            XZ_PREFIX="$(brew --prefix xz)"
            READLINE_PREFIX="$(brew --prefix readline)"
            env \
                PKG_CONFIG_PATH="${OPENSSL_PREFIX}/lib/pkgconfig:${XZ_PREFIX}/lib/pkgconfig:${READLINE_PREFIX}/lib/pkgconfig:${PKG_CONFIG_PATH}" \
                LDFLAGS="-L${OPENSSL_PREFIX}/lib -L${XZ_PREFIX}/lib -L${READLINE_PREFIX}/lib" \
                CPPFLAGS="-I${OPENSSL_PREFIX}/include -I${XZ_PREFIX}/include -I${READLINE_PREFIX}/include" \
                LIBS="-llzma" \
                ./configure --prefix="$CONFIGURE_PREFIX" \
                    --with-ensurepip=install \
                    --with-system-ffi \
                    --with-system-libm \
                    --with-openssl="$OPENSSL_PREFIX"
        else
            # Linux: system OpenSSL is usually found automatically
            ./configure --prefix="$CONFIGURE_PREFIX" \
                --enable-optimizations \
                --with-ensurepip=install \
                --with-system-ffi \
                --with-system-libm
        fi

        echo "Building Python (this may take a while)..."
        MAKE_JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
        if [ -z "$MAKE_JOBS" ]; then
            MAKE_JOBS="$(nproc 2>/dev/null || echo 1)"
        fi
        make -j"$MAKE_JOBS"
        make install

        cd ..
        rm -rf Python-${PYTHON_VER} Python-${PYTHON_VER}.tgz

        # If we installed to a temp prefix (path had spaces), copy into place
        if [ "$CONFIGURE_PREFIX" != "$TARGET_PREFIX" ]; then
            echo "Copying Python install into $TARGET_PREFIX ..."
            cp -a "$CONFIGURE_PREFIX"/. "$TARGET_PREFIX"/
            rm -rf "$CONFIGURE_PREFIX"
        fi

        REAL_PYTHON="$(pwd)/bin/python3"
        if [ ! -x "$REAL_PYTHON" ]; then
            echo -e "${RED}Python build did not produce expected binary: $REAL_PYTHON${RESET}"
            exit 1
        fi

        create_python_wrappers
        PYTHON_CMD="$(pwd)/python"
    fi

    if [ ! -x "$PYTHON_CMD" ]; then
        echo -e "${RED}Python setup failed: $PYTHON_CMD not found or not executable${RESET}"
        exit 1
    fi

    "$PYTHON_CMD" -m ensurepip --upgrade >/dev/null 2>&1 || true
    # Upgrade pip with timeout to prevent hanging (skip if it fails)
    echo "Upgrading pip (timeout 60s)..."
    if command -v timeout >/dev/null 2>&1; then
        timeout 60 "$PYTHON_CMD" -m pip install $PIP_NC --timeout=30 --retries=2 --upgrade pip 2>/dev/null || echo -e "${YELLOW}pip upgrade skipped (timeout or network issue)${RESET}"
    else
        "$PYTHON_CMD" -m pip install $PIP_NC --timeout=30 --retries=2 --upgrade pip 2>/dev/null || echo -e "${YELLOW}pip upgrade skipped (timeout or network issue)${RESET}"
    fi

    # Post-install gates (Windows v3.27.1 parity): fail clearly if pip is not usable.
    # The soft skip above only skips the pip upgrade, not the pip install itself.
    if ! "$PYTHON_CMD" -m pip --version >/dev/null 2>&1; then
        echo -e "${RED}Failed to install pip${RESET}"
        echo "Check your date and time and the network connection"
        echo "Delete the ${BOLD}ComfyUI-Easy-Install${RESET} folder and run this script again"
        read -p "Press any key to Exit..."
        exit 1
    fi
    echo -e "${GREEN}✓${RESET} pip verified"

    # Set the full path to the embedded Python
    EMBEDDED_PYTHON="$PYTHON_CMD"
    
    # Add embedded Python's bin to PATH for pip and other scripts
    PYTHON_BIN_DIR="$(dirname "$PYTHON_CMD")"
    if [ -d "$PYTHON_BIN_DIR/bin" ]; then
        export PATH="$PYTHON_BIN_DIR/bin:$PATH"
    else
        export PATH="$PYTHON_BIN_DIR:$PATH"
    fi
    
    # Point uv at this interpreter via env var so paths with spaces work.
    # Do NOT append --python to UV_ARGS: unquoted $UV_ARGS expansion breaks on spaces.
    export UV_PYTHON="$EMBEDDED_PYTHON"
    # venv installs should target the venv (no --system); source-built embeds use --system
    if [ -f "$PYTHON_BIN_DIR/pyvenv.cfg" ] || [ -f "$PYTHON_BIN_DIR/../pyvenv.cfg" ]; then
        UV_ARGS="$UV_NC --link-mode=copy"
    else
        UV_ARGS="--system $UV_NC --link-mode=copy"
    fi
    
    # Return to the original directory
    cd ..
    
    echo -e "${GREEN}Python ${PYTHON_VER} setup complete${RESET}"
    echo -e "Using Python from: $EMBEDDED_PYTHON"

    # Install required packages using the embedded Python
    echo -e "${GREEN}::::::::::::::: Installing required packages :::::::::::::::${RESET}"
    
    echo -e "${YELLOW}[1/6]${RESET} Installing uv package manager..."
    "$EMBEDDED_PYTHON" -m pip install uv $PIP_ARGS
    if ! "$EMBEDDED_PYTHON" -m uv --version >/dev/null 2>&1 && ! command -v uv >/dev/null 2>&1; then
        echo -e "${RED}Failed to install uv${RESET}"
        echo "Check your date and time and the network connection"
        echo "Delete the ${BOLD}ComfyUI-Easy-Install${RESET} folder and run this script again"
        read -p "Press any key to Exit..."
        exit 1
    fi
    echo -e "${GREEN}✓${RESET} uv installed"
    
    # Detect NVIDIA driver on Linux before attempting CUDA install
    check_nvidia_driver() {
        local nvidia_smi=""
        local driver_version=""
        if command -v nvidia-smi >/dev/null 2>&1; then
            nvidia_smi="nvidia-smi"
        elif [ -x "/usr/bin/nvidia-smi" ]; then
            nvidia_smi="/usr/bin/nvidia-smi"
        elif [ -x "/usr/local/bin/nvidia-smi" ]; then
            nvidia_smi="/usr/local/bin/nvidia-smi"
        fi
        if [ -z "$nvidia_smi" ]; then
            echo -e "${YELLOW}Warning: NVIDIA driver not detected (nvidia-smi not found).${RESET}"
            return 1
        fi
        driver_version="$($nvidia_smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -n1 | tr -d '[:space:]')"
        if [ -z "$driver_version" ]; then
            echo -e "${YELLOW}Warning: NVIDIA driver detected but driver version could not be read.${RESET}"
            echo -e "${YELLOW}Make sure the GPU is visible and the driver is loaded.${RESET}"
            return 1
        fi
        echo -e "${GREEN}NVIDIA driver ${driver_version} detected${RESET}"
        return 0
    }

    echo -e "${YELLOW}[2/6]${RESET} Installing PyTorch 2.11.0..."
    # Check if running on macOS and install appropriate PyTorch
    if [ "$(uname)" = "Darwin" ]; then
        echo -e "${YELLOW}Installing PyTorch 2.11.0 for macOS (CPU/MPS)...${RESET}"
        # For macOS, install without CUDA index
        uv pip install $UV_ARGS torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0
        echo -e "${GREEN}✓${RESET} PyTorch installed (macOS version)"
    else
        echo -e "${YELLOW}Installing PyTorch 2.11.0 + CUDA 13.0...${RESET}"
        if ! check_nvidia_driver; then
            echo -e "${YELLOW}Continuing with the CUDA build of PyTorch. ComfyUI will run on CPU until an NVIDIA driver is installed.${RESET}"
        fi
        # Retry up to 3 times — nvidia packages from pypi.nvidia.com can timeout
        TORCH_INSTALL_RETRIES=3
        TORCH_INSTALLED=false
        for attempt in $(seq 1 $TORCH_INSTALL_RETRIES); do
            if uv pip install $UV_ARGS torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0 --index-url https://download.pytorch.org/whl/cu130; then
                echo -e "${GREEN}✓${RESET} PyTorch installed (CUDA version)"
                TORCH_INSTALLED=true
                break
            else
                echo -e "${YELLOW}Attempt $attempt failed (pytorch.org index), retrying... (${attempt}/${TORCH_INSTALL_RETRIES})${RESET}"
                sleep 5
            fi
        done
        # Fallback: use PyPI as extra index so nvidia packages download from pypi.org instead of pypi.nvidia.com
        if [ "$TORCH_INSTALLED" = false ]; then
            echo -e "${YELLOW}PyTorch.org index failed. Trying with PyPI fallback for nvidia packages...${RESET}"
            for attempt in $(seq 1 $TORCH_INSTALL_RETRIES); do
                if uv pip install $UV_ARGS torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0 \
                    --index-url https://download.pytorch.org/whl/cu130 \
                    --extra-index-url https://pypi.org/simple; then
                    echo -e "${GREEN}✓${RESET} PyTorch installed (CUDA version via PyPI fallback)"
                    TORCH_INSTALLED=true
                    break
                else
                    echo -e "${YELLOW}Attempt $attempt failed (PyPI fallback), retrying... (${attempt}/${TORCH_INSTALL_RETRIES})${RESET}"
                    sleep 5
                fi
            done
        fi
        if [ "$TORCH_INSTALLED" = false ]; then
            echo -e "${RED}✗ Failed to install PyTorch after $TORCH_INSTALL_RETRIES attempts${RESET}"
            echo -e "${YELLOW}This is usually a network timeout downloading nvidia packages${RESET}"
            echo -e "${YELLOW}Try again, or install manually:${RESET}"
            echo -e "  ${BOLD}uv pip install torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0 --index-url https://download.pytorch.org/whl/cu130 --extra-index-url https://pypi.org/simple${RESET}"
            exit 1
        fi
    fi
    
    echo -e "${GREEN}::::::::::::::: ${YELLOW}Pre-installation of required modules${GREEN} :::::::::::::::${RESET}"
    echo
    uv pip install scikit-build-core $UV_ARGS
    
    # Handle onnxruntime based on platform
    if [ "$(uname)" = "Darwin" ]; then
        echo -e "${YELLOW}Installing onnxruntime (CPU version for macOS)...${RESET}"
        uv pip install onnxruntime $UV_ARGS
    else
        echo -e "${YELLOW}Installing onnxruntime (GPU version for Linux)...${RESET}"
        uv pip install onnxruntime-gpu $UV_ARGS
    fi
    
    uv pip install onnx $UV_ARGS
    uv pip install flet $UV_ARGS
    uv pip install chardet==5.2.0 $UV_ARGS
    uv pip install kornia==0.7.4 $UV_ARGS

    
    # Install llama-cpp-python (platform-specific) - JamePeng's fork
    if [ "$(uname)" = "Darwin" ]; then
        # macOS version - install from source with Metal support
        echo -e "${YELLOW}Installing llama-cpp-python v0.4.5 with Metal support for macOS...${RESET}"
        CMAKE_ARGS="-DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_APPLE_SILICON_PROCESSOR=arm64 -DGGML_METAL=on" uv pip install --upgrade --force-reinstall "llama-cpp-python @ git+https://github.com/JamePeng/llama-cpp-python.git" $UV_ARGS
    else
        # Linux version - try different CUDA versions
        # Note: JamePeng v0.4.5 has cu130, cu128 and cu126 Linux release folders (asset names confirmed 2026-10-25)
        echo -e "${YELLOW}Installing llama-cpp-python v0.4.5 with CUDA support for Linux...${RESET}"

        # Try CUDA 13.0 first
        uv pip install https://github.com/JamePeng/llama-cpp-python/releases/download/v0.4.5-cu130-linux-20261025/llama_cpp_python-0.4.5+cu130-cp312-cp312-linux_x86_64.whl $UV_ARGS || {
            # Fallback to CUDA 12.8
            uv pip install https://github.com/JamePeng/llama-cpp-python/releases/download/v0.4.5-cu128-linux-20261025/llama_cpp_python-0.4.5+cu128-cp312-cp312-linux_x86_64.whl $UV_ARGS || {
                # Fallback to CUDA 12.6
                uv pip install https://github.com/JamePeng/llama-cpp-python/releases/download/v0.4.5-cu126-linux-20261025/llama_cpp_python-0.4.5+cu126-cp312-cp312-linux_x86_64.whl $UV_ARGS || {
                    # Final fallback to source build
                    echo -e "${YELLOW}Falling back to source build with CUDA...${RESET}"
                    CMAKE_ARGS="-DGGML_CUDA=on" uv pip install --upgrade --force-reinstall "llama-cpp-python @ git+https://github.com/JamePeng/llama-cpp-python.git" $UV_ARGS || {
                        echo -e "${YELLOW}Final fallback to CPU-only llama-cpp-python...${RESET}"
                        CMAKE_ARGS="-DGGML_BLAS=ON -DGGML_BLAS_VENDOR=OpenBLAS" uv pip install --upgrade --force-reinstall "llama-cpp-python @ git+https://github.com/JamePeng/llama-cpp-python.git" $UV_ARGS
                    }
                }
            }
        }
    fi

    # Install working version of stringzilla (damn it)
    uv pip install stringzilla==3.12.6 $UV_ARGS
    # Install working version of transformers (damn it again)
    uv pip install transformers==4.57.6 $UV_ARGS
    uv pip install descript-audio-codec $UV_ARGS
    uv pip install scipy==1.17.1 $UV_ARGS
    echo
    
    echo -e "${YELLOW}[3/6]${RESET} Installing pygit2..."
    uv pip install $UV_ARGS pygit2
    echo -e "${GREEN}✓${RESET} pygit2 installed"
    
    echo -e "${YELLOW}[4/6]${RESET} Installing av==18.0.0 (Thx @Ivo)..."
    # Repair a half-installed av (dist-info without RECORD) before reinstalling
    VENV_SITE_PACKAGES=$("$EMBEDDED_PYTHON" -c "import site; print(site.getsitepackages()[0])")
    for av_dist in "$VENV_SITE_PACKAGES"/av-*.dist-info; do
        if [ -d "$av_dist" ] && [ ! -f "$av_dist/RECORD" ]; then
            echo -e "${YELLOW}Repairing a half-installed av...${RESET}"
            rm -rf "$VENV_SITE_PACKAGES"/av "$VENV_SITE_PACKAGES"/av.libs "$av_dist" 2>/dev/null || true
        fi
    done
    uv pip install $UV_ARGS av==18.0.0 || {
        echo -e "${RED}Could not install av 18.0.0. Close every ComfyUI window and run this installer again.${RESET}"
    }
    echo -e "${GREEN}✓${RESET} av installed"
    
    # Install ComfyUI requirements
    echo -e "${YELLOW}[5/6]${RESET} Installing ComfyUI requirements..."
    cd ComfyUI
    # Install requirements.txt if it exists, otherwise install essential packages
    # Filter out torch/torchvision/torchaudio to prevent upgrading our pinned versions
    if [ -f "requirements.txt" ]; then
        grep -viE "^(torch|torchvision|torchaudio)([<>=!~]|$)" requirements.txt > /tmp/comfyui_req_filtered.txt 2>/dev/null || true
        if [ -s "/tmp/comfyui_req_filtered.txt" ]; then
            if ! uv pip install -r /tmp/comfyui_req_filtered.txt $UV_ARGS; then
                REQ_ERR=1
            fi
        fi
        rm -f /tmp/comfyui_req_filtered.txt
    else
        echo -e "${YELLOW}requirements.txt not found, installing essential packages...${RESET}"
        if ! uv pip install $UV_ARGS sqlalchemy alembic aiohttp pillow numpy opencv-python-headless sounddevice; then
            REQ_ERR=1
        fi
    fi
    # Install manager requirements if available (also filter torch to be safe)
    if [ -f "custom_nodes/comfyui-manager/requirements.txt" ] || [ -f "manager_requirements.txt" ]; then
        echo -e "${YELLOW}Installing ComfyUI Manager requirements...${RESET}"
        if [ -f "manager_requirements.txt" ]; then
            grep -viE "^(torch|torchvision|torchaudio)([<>=!~]|$)" manager_requirements.txt > /tmp/manager_req_filtered.txt 2>/dev/null || true
            if [ -s "/tmp/manager_req_filtered.txt" ]; then
                if ! uv pip install -r /tmp/manager_req_filtered.txt $UV_ARGS; then
                    REQ_ERR=1
                fi
            fi
            rm -f /tmp/manager_req_filtered.txt
        elif [ -f "custom_nodes/comfyui-manager/requirements.txt" ]; then
            grep -viE "^(torch|torchvision|torchaudio)([<>=!~]|$)" custom_nodes/comfyui-manager/requirements.txt > /tmp/manager_req_filtered.txt 2>/dev/null || true
            if [ -s "/tmp/manager_req_filtered.txt" ]; then
                if ! uv pip install -r /tmp/manager_req_filtered.txt $UV_ARGS; then
                    REQ_ERR=1
                fi
            fi
            rm -f /tmp/manager_req_filtered.txt
        fi
    fi
    # Port of Windows v3.30.7: surface requirement install failures instead of
    # silently continuing with a broken environment.
    if [ "${REQ_ERR:-0}" = "1" ]; then
        echo -e "${RED}::::::::::::::: ComfyUI requirements installation FAILED :::::::::::::::${RESET}"
        echo -e "${YELLOW}Check the messages above and your internet connection, then try again.${RESET}"
        exit 1
    fi
    echo -e "${GREEN}✓${RESET} ComfyUI requirements installed"
    cd ..
    
    echo -e "${YELLOW}[6/6]${RESET} Base packages complete!"
    echo ""
}

# ComfyUI-Manager zip fallback (port of Windows v3.30.7 :manager_zip)
manager_zip() {
    echo -e "${YELLOW}Git download failed, trying the zip file...${RESET}"
    rm -rf "ComfyUI/custom_nodes/comfyui-manager" "CM_tmp"
    mkdir -p "CM_tmp"
    if ! curl -fL $CURL_ARGS -o "CM_tmp/cm.zip" "https://github.com/Comfy-Org/ComfyUI-Manager/archive/refs/heads/main.zip"; then
        manager_failed
        return 0
    fi
    "$EMBEDDED_PYTHON" -m zipfile -e "CM_tmp/cm.zip" "CM_tmp" >/dev/null 2>&1 || unzip -q "CM_tmp/cm.zip" -d "CM_tmp"
    if [ -d "CM_tmp/ComfyUI-Manager-main" ]; then
        mv "CM_tmp/ComfyUI-Manager-main" "ComfyUI/custom_nodes/comfyui-manager"
    fi
    rm -rf "CM_tmp"
    if [ ! -f "ComfyUI/custom_nodes/comfyui-manager/__init__.py" ]; then
        manager_failed
        return 0
    fi
    # Marker so update tooling can tell this install came from a zip
    touch "ComfyUI/custom_nodes/comfyui-manager/.cei_zip"
    if [ -f "ComfyUI/custom_nodes/comfyui-manager/requirements.txt" ]; then
        (cd "ComfyUI/custom_nodes/comfyui-manager" && uv pip install -r requirements.txt $UV_ARGS) || echo -e "${YELLOW}ComfyUI-Manager requirements install failed${RESET}"
    fi
    echo ""
}

manager_failed() {
    echo -e "${RED}ComfyUI-Manager could not be downloaded${RESET}"
    echo -e "${YELLOW}Turn on the built-in one: EZi Desktop - Easy menu - Manager - Interface - Legacy UI${RESET}"
    echo ""
}

# Get Node
get_node() {
    GIT_URL=$1
    GIT_FOLDER=$2
    # NODE_TRIES mirrors Windows v3.30.7: 3 attempts (with a wait between)
    # for ComfyUI-Manager, 1 for everything else.
    local node_tries="${NODE_TRIES:-1}"
    local node_try=0
    local reachable=false

    echo -e "${GREEN}::::::::::::::: Installing${YELLOW} ${GIT_FOLDER} ${GREEN}:::::::::::::::${RESET}"
    echo ""

    while true; do
        node_try=$((node_try + 1))
        if git -c credential.interactive=never ls-remote --exit-code "$GIT_URL" HEAD >/dev/null 2>&1; then
            reachable=true
            if git -c credential.interactive=never clone "$GIT_URL" "ComfyUI/custom_nodes/${GIT_FOLDER}"; then
                break
            fi
        fi
        if [ "$node_try" -lt "$node_tries" ]; then
            echo -e "${YELLOW}${GIT_FOLDER} could not be downloaded, trying again... (${node_try}/${node_tries})${RESET}"
            rm -rf "ComfyUI/custom_nodes/${GIT_FOLDER}"
            sleep 6
            continue
        fi
        if [ "$reachable" = false ]; then
            echo -e "${YELLOW}[SKIPPED]${RESET} ${GIT_FOLDER} - repository not reachable, skipping."
        else
            echo -e "${YELLOW}[SKIPPED]${RESET} ${GIT_FOLDER} could not be downloaded, skipping."
        fi
        echo ""
        return 0
    done

    local RMBG_DECORD_BUILT=false
    if [ "$(uname -s)" = "Darwin" ] && [ "$GIT_FOLDER" = "comfyui-rmbg" ]; then
        RMBG_SAM3_FILE="./ComfyUI/custom_nodes/${GIT_FOLDER}/py/AILab_SAM3Segment.py"
        if [ -f "$RMBG_SAM3_FILE" ]; then
            # The upstream file is shipped with CRLF line endings; normalize before
            # applying the text patch so hunks apply cleanly.
            "$EMBEDDED_PYTHON" -c "from pathlib import Path; p=Path('$RMBG_SAM3_FILE'); p.write_text(p.read_text())"

            RMBG_PATCH="./patches/comfyui-rmbg-macos-sam3.patch"
            if [ ! -f "$RMBG_PATCH" ] && [ -f "$SCRIPT_DIR/patches/comfyui-rmbg-macos-sam3.patch" ]; then
                RMBG_PATCH="$SCRIPT_DIR/patches/comfyui-rmbg-macos-sam3.patch"
            fi
            if [ -f "$RMBG_PATCH" ]; then
                if patch -d "ComfyUI/custom_nodes/${GIT_FOLDER}" -p1 < "$RMBG_PATCH"; then
                    echo -e "${GREEN}Applied RMBG SAM3 macOS patch${RESET}"
                else
                    echo -e "${YELLOW}RMBG SAM3 macOS patch failed to apply; SAM3 may not work on MPS${RESET}"
                fi
            else
                echo -e "${YELLOW}RMBG SAM3 macOS patch not found at $RMBG_PATCH${RESET}"
            fi
        fi

        # Build native Decord wheel for embedded Python 3.12 on macOS.
        # PyPI has no Apple Silicon wheel, so it must be compiled against ffmpeg@6.
        # Skip formulae that are already present so Homebrew does not offer to
        # upgrade unrelated outdated deps (and prompt y/n).
        if command -v brew >/dev/null 2>&1; then
            local brew_pkgs=()
            if ! command -v cmake >/dev/null 2>&1; then
                brew_pkgs+=(cmake)
            fi
            if [ ! -d "/opt/homebrew/opt/ffmpeg@6" ] && [ ! -d "/usr/local/opt/ffmpeg@6" ]; then
                brew_pkgs+=(ffmpeg@6)
            fi
            if [ ${#brew_pkgs[@]} -gt 0 ]; then
                echo -e "${YELLOW}Installing Decord build dependencies (${brew_pkgs[*]})...${RESET}"
                brew_install_noconfirm "${brew_pkgs[@]}" || true
            else
                echo -e "${GREEN}Decord build dependencies already present (cmake, ffmpeg@6)${RESET}"
            fi
        fi

        DECORD_PATCH="./patches/decord-ffmpeg6-macos.patch"
        if [ ! -f "$DECORD_PATCH" ] && [ -f "$SCRIPT_DIR/patches/decord-ffmpeg6-macos.patch" ]; then
            DECORD_PATCH="$SCRIPT_DIR/patches/decord-ffmpeg6-macos.patch"
        fi
        FFMPEG6_PREFIX=""
        if [ -d "/opt/homebrew/opt/ffmpeg@6" ]; then
            FFMPEG6_PREFIX="/opt/homebrew/opt/ffmpeg@6"
        elif [ -d "/usr/local/opt/ffmpeg@6" ]; then
            FFMPEG6_PREFIX="/usr/local/opt/ffmpeg@6"
        fi

        if [ -f "$DECORD_PATCH" ] && command -v cmake >/dev/null 2>&1 && [ -n "$FFMPEG6_PREFIX" ]; then
            DECORD_PARENT_DIR=$(mktemp -d)
            DECORD_BUILD_DIR="$DECORD_PARENT_DIR/decord"
            if [ -z "$DECORD_PARENT_DIR" ]; then
                echo -e "${YELLOW}Failed to create temporary build directory; SAM3 video may not work${RESET}"
            elif git clone --depth 1 --recursive https://github.com/dmlc/decord.git "$DECORD_BUILD_DIR"; then
                if patch -d "$DECORD_BUILD_DIR" -p1 < "$DECORD_PATCH"; then
                    CMAKE_ARCH=$("$EMBEDDED_PYTHON" -c "import platform; print(platform.machine())" 2>/dev/null || uname -m)
                    if cmake -S "$DECORD_BUILD_DIR" -B "$DECORD_BUILD_DIR/build" \
                        -DUSE_CUDA=OFF \
                        -DFFMPEG_DIR="$FFMPEG6_PREFIX" \
                        -DCMAKE_BUILD_TYPE=Release \
                        -DCMAKE_OSX_ARCHITECTURES="$CMAKE_ARCH" \
                        -DCMAKE_INSTALL_RPATH="$FFMPEG6_PREFIX/lib" 2>&1; then
                        if cmake --build "$DECORD_BUILD_DIR/build" --parallel 2>&1; then
                            # Decord's --no-build-isolation wheel needs these in the active env
                            "$EMBEDDED_PYTHON" -m pip install $PIP_NC setuptools wheel pybind11 numpy 2>/dev/null || true
                            if "$EMBEDDED_PYTHON" -m pip wheel "$DECORD_BUILD_DIR/python" \
                                --no-deps --no-build-isolation --wheel-dir "$DECORD_BUILD_DIR/wheels"; then
                                DECORD_WHEEL=$(find "$DECORD_BUILD_DIR/wheels" -name 'decord-*.whl' | head -n1)
                                if [ -n "$DECORD_WHEEL" ]; then
                                    "$EMBEDDED_PYTHON" -m pip install --no-deps "$DECORD_WHEEL"
                                    echo -e "${GREEN}Installed native Decord wheel for macOS${RESET}"
                                    RMBG_DECORD_BUILT=true
                                else
                                    echo -e "${YELLOW}Decord wheel build did not produce expected output; SAM3 video may not work${RESET}"
                                fi
                            else
                                echo -e "${YELLOW}Decord wheel build failed; SAM3 video may not work${RESET}"
                            fi
                        else
                            echo -e "${YELLOW}Decord C++ build failed; SAM3 video may not work${RESET}"
                        fi
                    else
                        echo -e "${YELLOW}Decord CMake configuration failed; SAM3 video may not work${RESET}"
                    fi
                else
                    echo -e "${YELLOW}Decord FFmpeg 6 patch failed to apply; SAM3 video may not work${RESET}"
                fi
            else
                echo -e "${YELLOW}Failed to clone Decord source; SAM3 video may not work${RESET}"
            fi
            rm -rf "$DECORD_PARENT_DIR"
        else
            echo -e "${YELLOW}Skipping native Decord build (missing patch, cmake, or ffmpeg@6); SAM3 video may not work${RESET}"
        fi
    fi

    # Install requirements from requirements.txt
    if [ -f "./ComfyUI/custom_nodes/${GIT_FOLDER}/requirements.txt" ]; then
        if [ -s "./ComfyUI/custom_nodes/${GIT_FOLDER}/requirements.txt" ]; then
            if [ "$(uname)" = "Darwin" ]; then
                # macOS: filter out packages that have no macOS wheels
                if [ "$GIT_FOLDER" = "comfyui-rmbg" ] && [ "$RMBG_DECORD_BUILT" = "true" ]; then
                    # Native Decord was built above; keep its requirement so dependencies are satisfied
                    grep -vi "onnxruntime-gpu" "./ComfyUI/custom_nodes/${GIT_FOLDER}/requirements.txt" | \
                    grep -vi "onnxruntime-openvino" | \
                    grep -vi "triton" > "/tmp/requirements_temp.txt" 2>/dev/null || true
                else
                    # onnxruntime-openvino has no Apple Silicon wheel (only manylinux_2_28_x86_64
                    # and win_amd64 on PyPI), so the whole batch fails to resolve on macOS.
                    # CPU onnxruntime is installed below, which is what the nodes actually use.
                    grep -vi "onnxruntime-gpu" "./ComfyUI/custom_nodes/${GIT_FOLDER}/requirements.txt" | \
                    grep -vi "onnxruntime-openvino" | \
                    grep -vi "decord" | \
                    grep -vi "triton" > "/tmp/requirements_temp.txt" 2>/dev/null || true
                fi
                if [ -s "/tmp/requirements_temp.txt" ]; then
                    uv pip install -r "/tmp/requirements_temp.txt" $UV_ARGS
                fi
                rm -f "/tmp/requirements_temp.txt"
                # Replace onnxruntime-gpu with CPU version if needed
                if grep -qi "onnxruntime" "./ComfyUI/custom_nodes/${GIT_FOLDER}/requirements.txt"; then
                    uv pip install onnxruntime $UV_ARGS
                fi
            else
                # Linux: install as-is but filter torch to prevent upgrading pinned version
                grep -viE "^(torch|torchvision|torchaudio)([<>=!~]|$)" "./ComfyUI/custom_nodes/${GIT_FOLDER}/requirements.txt" > "/tmp/requirements_temp.txt" 2>/dev/null || true
                if [ -s "/tmp/requirements_temp.txt" ]; then
                    uv pip install -r "/tmp/requirements_temp.txt" $UV_ARGS
                fi
                rm -f "/tmp/requirements_temp.txt"
            fi
        fi
    fi

    if [ -f "./ComfyUI/custom_nodes/${GIT_FOLDER}/install.py" ]; then
        if [ -s "./ComfyUI/custom_nodes/${GIT_FOLDER}/install.py" ]; then
            "$EMBEDDED_PYTHON" "./ComfyUI/custom_nodes/${GIT_FOLDER}/install.py"
        fi
    fi
    echo ""
}

# Copy files
copy_files() {
    if [ -f "../$1" ]; then
        if [ -d "./$2" ]; then
            cp "../$1" "./$2/"
        fi
    fi
}

# Main script execution
# clear_pip_uv_cache  # Disabled to avoid slow connection issues
install_comfyui

# Install Pixaroma's Related Nodes
# Use the already set PYTHON_CMD
NODE_TRIES=3
get_node https://github.com/Comfy-Org/ComfyUI-Manager comfyui-manager
NODE_TRIES=1
if [ ! -f "ComfyUI/custom_nodes/comfyui-manager/__init__.py" ]; then
    manager_zip
fi
get_node https://github.com/yolain/ComfyUI-Easy-Use ComfyUI-Easy-Use
get_node https://github.com/Fannovel16/comfyui_controlnet_aux comfyui_controlnet_aux
get_node https://github.com/rgthree/rgthree-comfy rgthree-comfy
get_node https://github.com/MohammadAboulEla/ComfyUI-iTools comfyui-itools
get_node https://github.com/city96/ComfyUI-GGUF ComfyUI-GGUF
get_node https://github.com/gseth/ControlAltAI-Nodes controlaltai-nodes
get_node https://github.com/lquesada/ComfyUI-Inpaint-CropAndStitch comfyui-inpaint-cropandstitch
get_node https://github.com/1038lab/ComfyUI-RMBG comfyui-rmbg
get_node https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite comfyui-videohelpersuite
get_node https://github.com/shiimizu/ComfyUI-TiledDiffusion ComfyUI-TiledDiffusion
get_node https://github.com/kijai/ComfyUI-KJNodes comfyui-kjnodes
get_node https://github.com/kijai/ComfyUI-WanVideoWrapper ComfyUI-WanVideoWrapper
get_node https://github.com/1038lab/ComfyUI-QwenVL ComfyUI-QwenVL
get_node https://github.com/flybirdxx/ComfyUI-Qwen-TTS qwen3-tts-comfyui
get_node https://github.com/numz/ComfyUI-SeedVR2_VideoUpscaler seedvr2_videoupscaler
get_node https://github.com/chflame163/ComfyUI_LayerStyle comfyui_layerstyle
get_node https://github.com/kijai/ComfyUI-WanAnimatePreprocess ComfyUI-WanAnimatePreprocess
get_node https://gitlab.com/pixaroma/ComfyUI-Pixaroma.git ComfyUI-Pixaroma
if [ "$(uname -s)" = "Darwin" ]; then
    echo -e "${YELLOW}Skipping comfyui-easy-sam3 on macOS (requires triton/CUDA).${RESET}"
else
    get_node https://github.com/yolain/ComfyUI-Easy-Sam3 comfyui-easy-sam3
fi
get_node https://github.com/kijai/ComfyUI-SCAIL-Pose ComfyUI-SCAIL-Pose
get_node https://github.com/kijai/ComfyUI-MelBandRoFormer ComfyUI-MelBandRoFormer
# get_node https://github.com/capitan01R/ComfyUI-Krea2T-Enhancer ComfyUI-Krea2T-Enhancer
get_node https://github.com/lbouaraba/comfyui-krea2edit ComfyUI-Krea2Edit

if [ ! -d "ComfyUI/custom_nodes/.disabled" ]; then
    mkdir -p "ComfyUI/custom_nodes/.disabled"
fi

# INSTALLING Add-Ons :::
# Installing Nunchaku ::
# bash Add-Ons/Nunchaku-NEXT.sh NoPause
# Installing Insightface ::
# bash Add-Ons/Insightface-NEXT.sh NoPause
# Installing SageAttention ::
# bash Add-Ons/SageAttention-NEXT.sh NoPause

# Install SoX (required by some audio/TTS nodes)
if command -v sox >/dev/null 2>&1; then
    echo -e "${GREEN}::::::::::::::: ${YELLOW}SoX${GREEN} already installed — skipping${RESET}"
else
    echo -e "${GREEN}::::::::::::::: Installing ${YELLOW}SoX${GREEN} :::::::::::::::${RESET}"
    if [ "$(uname -s)" = "Darwin" ]; then
        if command -v brew >/dev/null 2>&1; then
            brew_install_noconfirm sox || true
        else
            echo -e "${YELLOW}Homebrew not found. Please install SoX manually.${RESET}"
        fi
    elif [ "$(uname -s)" = "Linux" ]; then
        SUDO_CMD=""
        if [ "$(id -u)" -ne 0 ]; then
            SUDO_CMD="sudo"
        fi

        if command -v apt-get >/dev/null 2>&1; then
            $SUDO_CMD apt-get update
            $SUDO_CMD apt-get install -y sox || true
        elif command -v dnf >/dev/null 2>&1; then
            $SUDO_CMD dnf install -y sox || true
        elif command -v yum >/dev/null 2>&1; then
            $SUDO_CMD yum install -y sox || true
        elif command -v pacman >/dev/null 2>&1; then
            $SUDO_CMD pacman -S --needed --noconfirm sox || true
        elif command -v zypper >/dev/null 2>&1; then
            $SUDO_CMD zypper --non-interactive install sox || true
        else
            echo -e "${YELLOW}Could not determine package manager. Please install SoX manually.${RESET}"
        fi
    fi
fi
echo

# Install remaining dependencies (only packages NOT already installed above)
echo -e "${GREEN}::::::::::::::: Installing ${YELLOW}Required Dependencies${GREEN} :::::::::::::::${RESET}"
echo ""

echo -e "${YELLOW}[1/2]${RESET} Installing pylatexenc (for kokoro)..."
uv pip install pylatexenc $UV_ARGS
echo -e "${GREEN}✓${RESET} pylatexenc installed"

echo -e "${YELLOW}[2/2]${RESET} Installing python-ffmpeg..."
uv pip install python-ffmpeg $UV_ARGS
echo -e "${GREEN}✓${RESET} python-ffmpeg installed"

if [ "$(uname -s)" = "Darwin" ]; then
    echo -e "${YELLOW}Installing opencv-contrib-python for LayerStyle (ximgproc)...${RESET}"
    # uninstall does not accept --link-mode; keep only compatible flags
    uv pip uninstall $UV_NC opencv-python-headless opencv-python opencv-contrib-python 2>/dev/null || true
    uv pip install --force-reinstall opencv-contrib-python $UV_ARGS
fi

# Extracting helper folders
cd ../
unzip -o ./"$HLPR_NAME" -d ./
cd ComfyUI-Easy-Install

# Remove Windows-specific embedded Python directories
if [ -d "python_embeded_3.11" ]; then
    rm -rf "python_embeded_3.11"
fi
if [ -d "python_embeded_3.12" ]; then
    rm -rf "python_embeded_3.12"
fi

# Remove all .bat files after extraction
find . -type f -name "*.bat" -delete

# Make all .sh files executable
find . -type f -name "*.sh" -exec chmod +x {} +

# Safety net: re-pin torch in case any custom node install.py upgraded it
echo -e "${GREEN}::::::::::::::: Verifying ${YELLOW}PyTorch version${GREEN} :::::::::::::::${RESET}"
CURRENT_TORCH=$("$EMBEDDED_PYTHON" -c "import torch; print(torch.__version__)" 2>/dev/null || echo "unknown")
echo -e "${YELLOW}Current torch: ${CURRENT_TORCH}${RESET}"
if [ "$(uname)" = "Darwin" ]; then
    EXPECTED_TORCH="2.11.0"
else
    EXPECTED_TORCH="2.11.0+cu130"
fi
if [ "$CURRENT_TORCH" != "$EXPECTED_TORCH" ]; then
    echo -e "${YELLOW}Torch was changed to ${CURRENT_TORCH}, re-pinning to ${EXPECTED_TORCH}...${RESET}"
    if [ "$(uname)" = "Darwin" ]; then
        uv pip install $UV_ARGS torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0
    else
        uv pip install $UV_ARGS torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0 --index-url https://download.pytorch.org/whl/cu130
    fi
    echo -e "${GREEN}✓${RESET} Torch re-pinned to ${EXPECTED_TORCH}"
else
    echo -e "${GREEN}✓${RESET} Torch version is correct"
fi
echo ""

# Install Triton matching Torch requirements (Linux only)
if [ "$(uname -s)" = "Linux" ]; then
    echo -e "${GREEN}::::::::::::::: Installing ${YELLOW}Triton${GREEN} :::::::::::::::${RESET}"
    TRITON_VER=$("$EMBEDDED_PYTHON" -c "import importlib.metadata; dist = importlib.metadata.metadata('torch'); reqs = [r for r in (dist.get_all('Requires-Dist') or []) if r.startswith('triton')]; ver = reqs[0].split('==')[1].split(';')[0].strip() if reqs and '==' in reqs[0] else ''; print(ver)" 2>/dev/null)
    if [ -n "$TRITON_VER" ]; then
        echo -e "${YELLOW}Torch requires triton==${TRITON_VER}${RESET}"
        "$EMBEDDED_PYTHON" -m pip install --upgrade --force-reinstall "triton==${TRITON_VER}" $PIP_ARGS || echo -e "${YELLOW}Triton install skipped${RESET}"
    else
        echo -e "${YELLOW}Could not determine triton version from torch metadata, skipping${RESET}"
    fi
    echo ""
fi

# Postinstall: resync pydantic stack to avoid version mismatch issues
uv pip uninstall $UV_NC pydantic pydantic-core || true
uv pip install $UV_ARGS pydantic

# Copy additional files if they exist
copy_files run_nvidia_gpu.sh .
copy_files run_nvidia_gpu_SageAttention.sh .
copy_files extra_model_paths.yaml ComfyUI
copy_files comfy.settings.json ComfyUI/user/default

# Clear Pip and uv Cache (moved to end in v2.02.0) - Disabled for slow connections
# clear_pip_uv_cache

# ─── Flatten folder structure ───
# The installation created a nested ComfyUI-Easy-Install/ComfyUI-Easy-Install/ structure.
# Move all child contents to the parent directory and clean up installer-only files.
echo ""
echo -e "${GREEN}::::::::::::::: Cleaning up installation files...${RESET}"

# Move to parent directory (where the git clone and Helper zip live)
cd ..

# Remove installer-only files from parent BEFORE copying child contents.
# This includes the running script itself — bash keeps running from memory after the file is deleted.
# If we cp over the running script, bash silently terminates on macOS.
rm -f ComfyUI-Easy-Install.sh
rm -f Helper-CEI-NEXT-unix.zip
rm -f comfyui-lxc-custom-install.sh
rm -f comfyui-lxc-diagnostic.sh
rm -f comfyui-lxc-standalone-no-clone.sh
rm -f comfyui-lxc-standalone.sh
rm -f proxmox-comfyui-install.sh
rm -f proxmoxinstall.md
rm -f setup-gpu-passthrough.sh
rm -f testinstaller
rm -f testinstaller_linux.sh
rm -f mac_use_brew_python312.sh
rm -f generate_icon.py
rm -f LICENSE
rm -f fix-nunchaku-qwenimage.md
rm -rf .git .gitignore .devin .DS_Store

# Copy all child contents into parent (child has ComfyUI/, python_embeded/, Add-Ons/, run scripts, etc.)
cp -a ComfyUI-Easy-Install/. .

# Install EZi Console Filter single-file node (removes [DEPRECATION WARNING] noise)
rm -rf "ComfyUI/custom_nodes/ComfyUI-EZi-Console-Filter" "ComfyUI/custom_nodes/.disabled/ComfyUI-EZi-Console-Filter" 2>/dev/null
if [ -f "Add-Ons/Tools/Helper-CEI/EZi_Console_Filter.py" ]; then
    cp -f "Add-Ons/Tools/Helper-CEI/EZi_Console_Filter.py" "ComfyUI/custom_nodes/"
fi

# Enable the package cache by default (v3.27.0 parity); remove the flag to disable
mkdir -p "Add-Ons/Tools/Helper-CEI" 2>/dev/null
touch "Add-Ons/Tools/Helper-CEI/keep_cache.flag" 2>/dev/null || true

# Remove the now-redundant child folder
rm -rf ComfyUI-Easy-Install

# Remove installer files that were copied from the child (Helper zip includes old versions)
rm -f ComfyUI-Easy-Install.sh
rm -f Helper-CEI-NEXT-unix.zip
rm -f comfyui-lxc-custom-install.sh
rm -f comfyui-lxc-diagnostic.sh
rm -f comfyui-lxc-standalone-no-clone.sh
rm -f comfyui-lxc-standalone.sh
rm -f proxmox-comfyui-install.sh
rm -f proxmoxinstall.md
rm -f mac_use_brew_python312.sh
rm -f generate_icon.py
rm -f LICENSE
rm -f fix-nunchaku-qwenimage.md
rm -rf .git .gitignore .devin .DS_Store

# Capture the end time
END_TIME=$(date +%s)
DIFF=$(($END_TIME - $START_TIME))

# Final Messages
echo ""
echo -e "${GREEN}::::::::::::::: Installation Complete :::::::::::::::${RESET}"
echo -e "${GREEN}::::::::::::::: Total Running Time:${RED} ${DIFF} ${GREEN}seconds${RESET}"
echo -e "${YELLOW}Installation files cleaned up. ComfyUI is ready in this folder.${RESET}"
read -p "Press any key to exit"
