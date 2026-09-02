# WebView2 Runtime Manager

A local installer/remover/status checker for the Microsoft Edge WebView2 **Fixed Version Runtime**.\
Useful for when you removed **Edge** or have **Windows Update** disabled.

### Latest release: [Download](https://github.com/3nly/WebView2-Runtime-Manager/releases/latest)

## Features

- **Install** from a local `.cab` file or download the latest from Microsoft
- **Remove** the runtime cleanly (files, group policy, registry keys)
- **Status** check - shows install path, version, and running processes
- Interactive `.bat` menu wrapper with auto-elevation (UAC)

## Requirements

- Windows 7+
- PowerShell 5.1+

## Files

| File | Description |
|---|---|
| `WebView2-Manager.bat` | Interactive menu - just double-click |
| `WebView2-Manager.ps1` | Core script, usable standalone |

## Usage

### Interactive menu

```
Double-click WebView2-Manager.bat
```

Select an option:

1. **Install** - scans the folder for `.cab` files matching `Microsoft.WebView2.FixedVersionRuntime.*.cab`.\
If one is found it's selected automatically; if multiple you pick by number. If none found, it offers to download from Microsoft (prompts for architecture and optional version). Then asks for an install path.
2. **Remove** - kills any running `msedgewebview2.exe` processes, deletes the install folder, removes the group policy entry and registry key, and runs `gpupdate`.
3. **Check Status** - shows the current install path (from group policy), version, runtime exe, registry values, and running processes.

### Direct PowerShell

```powershell
# Download and install from Microsoft
.\WebView2-Manager.ps1 -arch x64 -ptpath "C:\WebView2"

# Install from a local CAB
.\WebView2-Manager.ps1 -cab "Microsoft.WebView2.FixedVersionRuntime.150.0.4078.83.x64.cab" -ptpath "C:\WebView2"

# Check the latest available versions
.\WebView2-Manager.ps1 -cv

# Check installation status
.\WebView2-Manager.ps1 -status

# Remove installation
.\WebView2-Manager.ps1 -remove
```

### Parameters (`WebView2-Manager.ps1`)

| Parameter | Description |
|---|---|
| `-cab <path>` | Path to a local `.cab` file |
| `-arch <x64\|x86\|arm64>` | Architecture (download mode) |
| `-ptpath <path>` | Install/remove path |
| `-ver <version>` | Version to download (default: latest) |
| `-dlpath <path>` | Download folder (default: `%TEMP%`) |
| `-cv` | Show available versions |
| `-status` | Check installation status |
| `-remove` | Remove installed runtime |
| `-h` | Show help |

## How it works

1. Extracts the CAB using `expand.exe`
2. Moves the runtime files to your chosen path
3. Sets a **Group Policy** (`BrowserExecutableFolder`) pointing to that path via `PolicyFileEditor`, so WebView2-aware apps know where to find the runtime
4. Writes a registry key (`pv`) under `EdgeUpdate\Clients` so the version is discoverable
5. Runs `gpupdate /force` to apply the policy

On removal it reverses all of the above.

## License

MIT
