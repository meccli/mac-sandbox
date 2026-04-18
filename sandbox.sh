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
    echo ""
    echo "Note: If no -c flag is provided, the script uses 'sandbox.cue' for dynamic generation."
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

# Function to get absolute path
get_abs_path() {
    local PARENT_DIR=$(cd "$(dirname "$1")" && pwd)
    echo "$PARENT_DIR/$(basename "$1")"
}

# Resolve script path
SOURCE="${BASH_SOURCE[0]:-$0}"
while [ -h "$SOURCE" ]; do
  DIR="$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )"
  SOURCE="$(readlink "$SOURCE")"
  [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE"
done
ABS_SCRIPT_PATH="$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )/$(basename "$SOURCE")"
ABS_SCRIPT_DIR="$(dirname "$ABS_SCRIPT_PATH")"

TEMP_SB=$(mktemp -t "sandbox_XXXXXX.sb")
trap 'rm -f "$TEMP_SB"' EXIT

GEN_MODE=""

# Logic for choosing between Static and Dynamic mode:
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
    ABS_CONFIG_PATH=$(get_abs_path "$RESOLVED_PATH")
    echo "(version 1)" > "$TEMP_SB"
    grep -v "^(version 1)" "$ABS_CONFIG_PATH" >> "$TEMP_SB"
    echo "(deny file-write* (path \"$ABS_CONFIG_PATH\"))" >> "$TEMP_SB"

elif [ -z "$CONFIG_NAME" ] && [ -f "${ABS_SCRIPT_DIR}/sandbox.cue" ]; then
    GEN_MODE="Dynamic (CUE)"
    if ! command -v cue &> /dev/null; then
        echo "Error: 'cue' command not found. Please install it to use dynamic profiles."
        exit 1
    fi
    
    # Use -t for tags. Boolean strings "true"/"false" are handled by CUE.
    cue export "${ABS_SCRIPT_DIR}/sandbox.cue" \
        -t "workspace=$PWD" \
        -t "network=$NETWORK_ENABLED" \
        -t "write=$WRITE_ENABLED" \
        -e 'out' --out text > "$TEMP_SB" || { echo "Error generating profile with CUE"; exit 1; }

elif [ -n "$SANDBOX_CONFIG_PATH" ]; then
    GEN_MODE="Static (ENV)"
    ABS_CONFIG_PATH=$(get_abs_path "$SANDBOX_CONFIG_PATH")
    echo "(version 1)" > "$TEMP_SB"
    grep -v "^(version 1)" "$ABS_CONFIG_PATH" >> "$TEMP_SB"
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
    echo "Network:     $NETWORK_ENABLED"
    echo "Write:       $WRITE_ENABLED"
    echo "------------------------------------------------"
    echo "--- DEBUG PROFILE ---"
    cat "$TEMP_SB"
    echo "--------------------"
fi

exec sandbox-exec -f "$TEMP_SB" "$@"
