# mac-sandbox 🛡️

A simple, understandable, and flexible sandbox wrapper for AI agents on macOS. This project leverages macOS's native Seatbelt (also known as App Sandbox) technology via `sandbox-exec` to provide a secure environment for running untrusted code or agents.

## Why this project?

AI agents often need to execute code, install dependencies, or interact with the file system. Running them directly on your host machine poses security risks. This sandbox aims to:
- **Protect your system:** Limit an agent's access to only what it absolutely needs.
- **Easy to use:** Provide a simple CLI with common toggles (network, write access).
- **Dynamic & Intelligent:** Automatically discover runtime dependencies (like Node.js paths) and generate sandbox profiles on the fly.

## Features

- 🚀 **Dynamic Profiles:** Uses [CUE](https://cuelang.org/) to generate fine-grained sandbox profiles based on the current context.
- 🌐 **Network Toggle:** Easily enable or disable network access for the sandboxed process.
- ✍️ **Write Protection:** Prevent write access to your system while allowing it only in the current workspace if needed.
- 🔍 **Auto-Discovery:** Automatically resolves paths for binaries and runtimes (like Node.js and Homebrew) to ensure they work inside the sandbox without manual configuration.
- 📄 **Static Profiles:** Supports legacy or simple static `.sb` profiles.
- 🪲 **Debug Mode:** Inspect the generated sandbox profile before execution.

## Requirements

- **macOS:** Relies on the native `sandbox-exec` utility.
- **CUE (optional but recommended):** Required for dynamic profile generation.
  ```bash
  brew install cue
  ```

## Installation

1. Clone this repository:
2. (Optional) Add `sandbox.sh` to your `PATH` or alias it:
   ```bash
   alias sandbox='/path/to/mac-sandbox/sandbox.sh'
   ```

## Usage

The `sandbox.sh` script is the primary entry point.

### Basic Execution (Read-Only, No Network)
By default, the sandbox is highly restrictive.
```bash
./sandbox.sh ls -la
```

### Enable Network Access
```bash
./sandbox.sh -n curl https://google.com
```

### Enable Write Access to Workspace
This allows the process to write files in the current directory (and subdirectories).
```bash
./sandbox.sh -w touch test.txt
```

### Use a Static Profile
Use the `-c` flag to specify a pre-defined `.sb` file (e.g., `block-all.sb`).
```bash
./sandbox.sh -c block-all ls
```

### Debug the Profile
To see exactly what rules are being applied:
```bash
./sandbox.sh -d -n -w whoami
```

## Flags Reference

| Flag | Description |
|------|-------------|
| `-c <name>` | Use a static `.sb` profile (looks in current dir or `~/.config/sandbox/`). |
| `-n` | **Network:** Enable outbound/inbound network and DNS resolution. |
| `-w` | **Write:** Enable write access to the current workspace. |
| `-d` | **Debug:** Print the generated profile to stdout before running. |

## How it Works

1. **Discovery:** The script identifies the absolute path of the command you want to run and its runtime dependencies (e.g., Node.js paths if you're running a JS tool).
2. **CUE Templating:** It passes these paths and your flags (network/write) into `sandbox.cue`.
3. **Profile Generation:** CUE generates a macOS Seatbelt profile (`.sb`) that follows the "deny by default" principle.
4. **Execution:** The script calls `sandbox-exec` with the generated profile to run your command.

## File Structure

- `sandbox.sh`: The main wrapper script.
- `sandbox.cue`: The logic for dynamic profile generation.
- `block-all.sb`: A static profile that allows reads but denies almost all writes.
- `minimal.sb`: A template for a wide-open sandbox (use with caution).
