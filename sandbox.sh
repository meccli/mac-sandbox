#!/bin/bash

# Default configuration directory
CONFIG_DIR="$HOME/.config/sandbox"

usage() {
    echo "Usage: $0 [-d] [-n] [-w] [-c <config_name>] <command> [args...]"
    echo "Options:"
    echo "  -c <config_name>   Name of the pre-defined .sb profile to use."
    echo "  -n                 Enable network access (CUE mode)."
    echo "  -w                 Enable write access to current workspace (CUE mode)."
    echo "  -d                 Debug mode: show the generated sandbox profile."
    exit 1
}

DEBUG_MODE=false
NETWORK_ENABLED=false
WRITE_ENABLED=false
CONFIG_NAME=""

# Parse arguments
while getopts "c:dnw" opt; do
  case $opt in
    c) CONFIG_NAME="$OPTARG" ;;
    d) DEBUG_MODE=true ;;
    n) NETWORK_ENABLED=true ;;
    w) WRITE_ENABLED=true ;;
    *) usage ;;
  esac
done
shift $((OPTIND-1))

if [ -z "$1" ]; then
    echo "Error: No command specified."
    usage
fi

CMD_BIN="$1"

# Helper to get real absolute path (resolving symlinks)
get_real_path() {
    local TARGET="$1"
    # Resolve the command if it's in PATH
    if ! [[ "$TARGET" == /* ]] && ! [[ "$TARGET" == ./* ]]; then
        TARGET=$(command -v "$TARGET")
    fi
    
    if [ -z "$TARGET" ]; then return 1; fi

    # Follow symlinks to the source
    local SOURCE="$TARGET"
    while [ -h "$SOURCE" ]; do
        local DIR="$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )"
        SOURCE="$(readlink "$SOURCE")"
        [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE"
    done
    echo "$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )/$(basename "$SOURCE")"
}

# Resolve script path
ABS_SCRIPT_PATH=$(get_real_path "$0")
ABS_SCRIPT_DIR="$(dirname "$ABS_SCRIPT_PATH")"

# Dependency Discovery
EXTRA_READS=()
AGENT_HOME=""

# 1. Resolve target command path
REAL_CMD_PATH=$(get_real_path "$CMD_BIN")
CMD_NAME=$(basename "$CMD_BIN")

if [ -n "$REAL_CMD_PATH" ]; then
    # Allow the directory containing the binary
    # If it's a node/npm script, the directory often contains required libs
    EXTRA_READS+=("$(dirname "$REAL_CMD_PATH")")
    # Also allow the parent directory for symlinked assets (like in homebrew/nvm)
    EXTRA_READS+=("$(dirname "$(dirname "$REAL_CMD_PATH")")")
fi

# 2. Agent-specific discovery
case "$CMD_NAME" in
    gemini|codex|opencode)
        AGENT_HOME="$HOME/.$CMD_NAME"
        ;;
esac

# 3. Resolve Node.js runtime path if applicable
if command -v node &> /dev/null; then
    NODE_REAL_PATH=$(get_real_path "node")
    # Allow node root (e.g. /usr/local or ~/.nvm/versions/node/vX.Y.Z)
    NODE_ROOT=$(dirname "$(dirname "$NODE_REAL_PATH")")
    EXTRA_READS+=("$NODE_ROOT")
fi

# Format EXTRA_READS for CUE (comma-separated string)
JOINED_READS=""
for r in "${EXTRA_READS[@]}"; do
    if [ -n "$r" ]; then
        if [ -z "$JOINED_READS" ]; then
            JOINED_READS="\"$r\""
        else
            JOINED_READS="$JOINED_READS,\"$r\""
        fi
    fi
done

TEMP_SB=$(mktemp -t "sandbox_XXXXXX.sb")
trap 'rm -f "$TEMP_SB"' EXIT

GEN_MODE=""

if [ -n "$CONFIG_NAME" ]; then
    GEN_MODE="Static (-c)"
    if [ -f "./${CONFIG_NAME}.sb" ]; then
        RESOLVED_PATH="./${CONFIG_NAME}.sb"
    elif [ -f "${CONFIG_DIR}/${CONFIG_NAME}.sb" ]; then
        RESOLVED_PATH="${CONFIG_DIR}/${CONFIG_NAME}.sb"
    else
        echo "Error: Config '${CONFIG_NAME}.sb' not found."
        exit 1
    fi
    echo "(version 1)" > "$TEMP_SB"
    grep -v "^(version 1)" "$RESOLVED_PATH" >> "$TEMP_SB"
    echo "(deny file-write* (path \"$(get_real_path "$RESOLVED_PATH")\"))" >> "$TEMP_SB"

elif [ -z "$CONFIG_NAME" ] && [ -f "${ABS_SCRIPT_DIR}/sandbox.cue" ]; then
    GEN_MODE="Dynamic (CUE)"
    if ! command -v cue &> /dev/null; then
        echo "Error: 'cue' command not found. Please install it to use dynamic profiles."
        exit 1
    fi
    
    cue export "${ABS_SCRIPT_DIR}/sandbox.cue" \
        -t "workspace=$PWD" \
        -t "agent_home=$AGENT_HOME" \
        -t "network=$NETWORK_ENABLED" \
        -t "write=$WRITE_ENABLED" \
        -t "extra_reads=[$JOINED_READS]" \
        -e 'out' --out text > "$TEMP_SB" || { echo "Error generating profile with CUE"; exit 1; }

elif [ -n "$SANDBOX_CONFIG_PATH" ]; then
    GEN_MODE="Static (ENV)"
    echo "(version 1)" > "$TEMP_SB"
    grep -v "^(version 1)" "$SANDBOX_CONFIG_PATH" >> "$TEMP_SB"
else
    echo "Error: No configuration found."
    exit 1
fi

# Universal self-protection for the script
echo "(deny file-write* (path \"$ABS_SCRIPT_PATH\"))" >> "$TEMP_SB"

if [ "$DEBUG_MODE" = true ]; then
    echo "------------------------------------------------"
    echo "Active Mode: $GEN_MODE"
    echo "Workspace:   $PWD"
    echo "Dependencies: $JOINED_READS"
    echo "------------------------------------------------"
    echo "--- DEBUG PROFILE ---"
    cat "$TEMP_SB"
    echo "--------------------"
fi

exec sandbox-exec -f "$TEMP_SB" "$@"
--------------"
    echo "--- DEBUG PROFILE ---"
    cat "$TEMP_SB"
    echo "--------------------"
fi

exec sandbox-exec -f "$TEMP_SB" "$@"
