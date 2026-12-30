#!/bin/bash
# ComfyUI Updater with Rollback — port of Windows v3.30.8 update logic
# Part of ComfyUI-Easy-Install by ivo / Pixaroma / VenimK
#
# Updates ComfyUI (stable tag by default, master with --nightly), installs
# requirements, updates custom nodes, then launches the desktop app.
# If the ComfyUI update itself fails, the repo is returned to the exact
# commit it was on before the update started.
#
# Usage:
#   ./Update_Comfy_and_RUN.sh [--nightly] [--no-nodes] [--no-run] [extra ComfyUI args...]

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Colors (match installer style)
GREEN='\033[92m'
YELLOW='\033[93m'
RED='\033[91m'
BOLD='\033[1m'
RESET='\033[0m'

UV_NC="--no-config"

# Detect the embedded Python the same way the installer does, and point uv at
# it via UV_PYTHON + PATH so installs target the embedded environment (not the
# system python). Mirrors ComfyUI-Easy-Install.sh's python setup block.
EMBEDDED_PYTHON=""
for cand in "python_embeded/python" "python_embeded/bin/python3" "python_embeded/bin/python"; do
    if [ -x "$SCRIPT_DIR/$cand" ]; then
        EMBEDDED_PYTHON="$SCRIPT_DIR/$cand"
        break
    fi
done

if [ -n "$EMBEDDED_PYTHON" ]; then
    export UV_PYTHON="$EMBEDDED_PYTHON"
    PYTHON_BIN_DIR="$(dirname "$EMBEDDED_PYTHON")"
    if [ -d "$PYTHON_BIN_DIR/bin" ]; then
        export PATH="$PYTHON_BIN_DIR/bin:$PATH"
    else
        export PATH="$PYTHON_BIN_DIR:$PATH"
    fi
    # venv installs should target the venv (no --system); source-built embeds use --system
    if [ -f "$PYTHON_BIN_DIR/pyvenv.cfg" ] || [ -f "$PYTHON_BIN_DIR/../pyvenv.cfg" ]; then
        UV_ARGS="$UV_NC --link-mode=copy"
    else
        UV_ARGS="--system $UV_NC --link-mode=copy"
    fi
else
    echo -e "${YELLOW}No embedded Python found — using system uv/python.${RESET}"
    UV_ARGS="--system $UV_NC --link-mode=copy"
fi

MODE="stable"
DO_NODES=1
DO_RUN=1
EXTRA_ARGS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --nightly) MODE="nightly"; shift ;;
        --no-nodes) DO_NODES=0; shift ;;
        --no-run) DO_RUN=0; shift ;;
        *) EXTRA_ARGS+=("$1"); shift ;;
    esac
done

if [ ! -d "ComfyUI/.git" ]; then
    echo -e "${RED}ComfyUI repository not found here. Run ComfyUI-Easy-Install.sh first.${RESET}"
    exit 1
fi

# ---------------------------------------------------------------- rollback --
# Port of Windows v3.30.8 :COMFY_BEFORE / :COMFY_AFTER / :COMFY_RESTORE /
# :COMFY_HEAD. Record the current commit before touching anything.
COMFY_OLD=""

comfy_head() {
    git -c safe.directory='*' -C ComfyUI rev-parse HEAD 2>/dev/null || true
}

comfy_before() {
    [ -n "$COMFY_OLD" ] && return 0
    COMFY_OLD=$(comfy_head)
    # Drop the narrow fetch refspec so `git fetch --tags` works from a
    # detached/tag checkout (mirrors the Windows config --unset-all step).
    git -c safe.directory='*' -C ComfyUI config --unset-all remote.origin.fetch >/dev/null 2>&1 || true
}

comfy_restore() {
    [ -z "$COMFY_OLD" ] && return 0
    git -c safe.directory='*' -C ComfyUI merge --abort >/dev/null 2>&1 || true
    local now
    now=$(comfy_head)
    [ "$now" = "$COMFY_OLD" ] && return 0
    if git -c safe.directory='*' -c advice.detachedHead=false -C ComfyUI checkout -q "$COMFY_OLD"; then
        echo ""
        echo -e "${YELLOW}The update failed. ComfyUI was returned to its previous version (${COMFY_OLD:0:8}).${RESET}"
    fi
}

# ------------------------------------------------------------------ comfyui --
echo -e "${GREEN}::::::::::::::: Updating ComfyUI (${MODE}) :::::::::::::::${RESET}"
echo ""

comfy_before

COMFY_ERR=0
if ! git -c credential.interactive=never -C ComfyUI fetch --tags --force origin; then
    COMFY_ERR=1
else
    if [ "$MODE" = "nightly" ]; then
        if ! git -C ComfyUI checkout -q master 2>/dev/null && ! git -C ComfyUI checkout -q main 2>/dev/null; then
            COMFY_ERR=1
        elif ! git -C ComfyUI reset -q --hard "origin/$(git -C ComfyUI rev-parse --abbrev-ref HEAD 2>/dev/null || echo master)"; then
            COMFY_ERR=1
        fi
    else
        COMFY_TAG=$(git -C ComfyUI tag --list "v[0-9]*" --sort=-version:refname | head -n1)
        if [ -n "$COMFY_TAG" ]; then
            if ! git -C ComfyUI checkout -q "tags/${COMFY_TAG}"; then
                COMFY_ERR=1
            else
                echo -e "${GREEN}Using stable version${YELLOW} ${COMFY_TAG}${RESET}"
            fi
        else
            echo -e "${YELLOW}No version tags found; staying on current commit.${RESET}"
        fi
    fi
fi

# Port of Windows :COMFY_AFTER — roll back on update failure.
if [ "$COMFY_ERR" = "1" ]; then
    echo -e "${RED}ComfyUI update FAILED — check the messages above.${RESET}"
    comfy_restore
    exit 1
fi

# ------------------------------------------------------------- requirements --
REQ_ERR=0
cd ComfyUI
if [ -f "requirements.txt" ]; then
    # Filter out torch/torchvision/torchaudio to protect the pinned versions
    grep -viE "^(torch|torchvision|torchaudio)([<>=!~]|$)" requirements.txt > /tmp/comfyui_req_filtered.txt 2>/dev/null || true
    if [ -s "/tmp/comfyui_req_filtered.txt" ]; then
        if ! uv pip install -r /tmp/comfyui_req_filtered.txt $UV_ARGS; then
            REQ_ERR=1
        fi
    fi
    rm -f /tmp/comfyui_req_filtered.txt
fi
if [ -f "custom_nodes/comfyui-manager/requirements.txt" ]; then
    grep -viE "^(torch|torchvision|torchaudio)([<>=!~]|$)" custom_nodes/comfyui-manager/requirements.txt > /tmp/manager_req_filtered.txt 2>/dev/null || true
    if [ -s "/tmp/manager_req_filtered.txt" ]; then
        if ! uv pip install -r /tmp/manager_req_filtered.txt $UV_ARGS; then
            REQ_ERR=1
        fi
    fi
    rm -f /tmp/manager_req_filtered.txt
fi
cd "$SCRIPT_DIR"

if [ "$REQ_ERR" = "1" ]; then
    echo -e "${RED}::::::::::::::: Requirements installation FAILED :::::::::::::::${RESET}"
    echo -e "${YELLOW}Check the messages above and your internet connection, then try again.${RESET}"
    exit 1
fi
echo -e "${GREEN}✓${RESET} ComfyUI requirements installed"

# ------------------------------------------------------------ custom nodes --
NODES_ERR=0
if [ "$DO_NODES" = "1" ]; then
    echo ""
    echo -e "${GREEN}::::::::::::::: Updating custom nodes :::::::::::::::${RESET}"
    echo ""

    # Port of Windows :MANAGER_TO_GIT — a zip-installed ComfyUI-Manager
    # (marked with .cei_zip) has no git history to pull, so convert it.
    CM_DIR="ComfyUI/custom_nodes/comfyui-manager"
    if [ -f "$CM_DIR/.cei_zip" ] && [ ! -d "$CM_DIR/.git" ]; then
        echo -e "${GREEN}Preparing${YELLOW} ComfyUI-Manager ${GREEN}for updates${RESET}"
        rm -rf "$CM_DIR/.git"
        git -C "$CM_DIR" init -q
        git -C "$CM_DIR" remote add origin https://github.com/Comfy-Org/ComfyUI-Manager
        if git -c credential.interactive=never -C "$CM_DIR" fetch -q origin main &&
           git -C "$CM_DIR" reset -q --hard origin/main &&
           git -C "$CM_DIR" branch -q -M main &&
           git -C "$CM_DIR" branch -q --set-upstream-to=origin/main main; then
            rm -f "$CM_DIR/.cei_zip"
        else
            rm -rf "$CM_DIR/.git"
            echo -e "${YELLOW}ComfyUI-Manager could not be converted for updates.${RESET}"
        fi
    fi

    for dir in ComfyUI/custom_nodes/*/; do
        [ -d "$dir/.git" ] || continue
        name=$(basename "$dir")
        branch=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)
        if [ "$branch" = "HEAD" ] || [ -z "$branch" ]; then
            # Detached (e.g. tag checkout) — nothing sensible to pull
            continue
        fi
        # Nodes with local changes (e.g. the installer's macOS SAM3 patch on
        # comfyui-rmbg) block a plain pull. Stash, update, then reapply.
        local_stashed=0
        if ! git -C "$dir" diff --quiet || ! git -C "$dir" diff --cached --quiet; then
            if git -C "$dir" stash push -q -m "CEI auto-update"; then
                local_stashed=1
            fi
        fi
        if git -c credential.interactive=never -C "$dir" pull --ff-only -q; then
            if [ "$local_stashed" = "1" ] && ! git -C "$dir" stash pop -q; then
                echo -e "${YELLOW}[PATCH CONFLICT]${RESET} ${name} — updated, but local changes could not be reapplied."
                echo -e "${YELLOW}  Fix manually: cd ${dir} && git stash pop (or git checkout -- . to drop them)${RESET}"
                NODES_ERR=1
            fi
        else
            echo -e "${YELLOW}[FAILED]${RESET} ${name} — check the messages above."
            [ "$local_stashed" = "1" ] && git -C "$dir" stash pop -q 2>/dev/null
            NODES_ERR=1
        fi
    done
fi

# ------------------------------------------------------------------ summary --
echo ""
if [ "$NODES_ERR" = "1" ]; then
    echo -e "${YELLOW}Some nodes were not updated — ComfyUI itself is fine.${RESET}"
fi
echo -e "${GREEN}::::::::::::::: Update completed :::::::::::::::${RESET}"

# --------------------------------------------------------------------- run --
if [ "$DO_RUN" = "1" ]; then
    if [ -x "run_comfyui_desktop.sh" ]; then
        if [ ${#EXTRA_ARGS[@]} -gt 0 ]; then
            exec ./run_comfyui_desktop.sh "${EXTRA_ARGS[@]}"
        fi
        exec ./run_comfyui_desktop.sh
    fi
    echo -e "${YELLOW}run_comfyui_desktop.sh not found — start ComfyUI manually.${RESET}"
fi