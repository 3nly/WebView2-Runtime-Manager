param (
    [Parameter(Mandatory=$false, ParameterSetName="Download")]
    [ValidateSet("x64", "x86", "arm64")]
    [string]$arch,

    [Parameter(Mandatory=$false, ParameterSetName="Download")]
    [string]$dlpath = $env:TEMP,

    [Parameter(Mandatory=$false, ParameterSetName="Download")]
    [string]$ver,

    [Parameter(Mandatory=$true, ParameterSetName="Download")]
    [Parameter(Mandatory=$false, ParameterSetName="Remove")]
    [string]$ptpath,

    [Parameter(Mandatory=$false, ParameterSetName="Download")]
    [string]$cab,

    [Parameter(Mandatory=$false, ParameterSetName="CheckVersion")]
    [switch]$cv,

    [Parameter(Mandatory=$false, ParameterSetName="Remove")]
    [switch]$remove,

    [Parameter(Mandatory=$false, ParameterSetName="Status")]
    [switch]$status,

    [Parameter(Mandatory=$false, ParameterSetName="Help")]
    [switch]$h
)

$ProgressPreference = 'SilentlyContinue'

if ($h -or $PSCmdlet.ParameterSetName -eq "Help") {
    Write-Host "Usage:"
    Write-Host "  .\WebView2-Manager.ps1 -cv"
    Write-Host "  .\WebView2-Manager.ps1 -cab <cabfile> -ptpath <path>"
    Write-Host "  .\WebView2-Manager.ps1 -arch <x64|x86|arm64> -ptpath <path> [-ver <version>] [-dlpath <path>]"
    Write-Host "  .\WebView2-Manager.ps1 -remove [-ptpath <path>]"
    Write-Host "  .\WebView2-Manager.ps1 -status"
    Write-Host ""
    Write-Host "Parameters:"
    Write-Host "  -cv         Show available versions."
    Write-Host "  -cab        Use an existing WebView2 CAB."
    Write-Host "  -arch       Architecture (download mode)."
    Write-Host "  -dlpath     Download folder."
    Write-Host "  -ver        Version to download."
    Write-Host "  -ptpath     Install/remove path."
    Write-Host "  -remove     Remove installed WebView2 runtime."
    Write-Host "  -status     Check WebView2 installation status."
    Write-Host "  -h          Show help."
    exit
}

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Error: Script must be run as Administrator."
    exit
}

# =========================
# Remove
# =========================
if ($remove -or $PSCmdlet.ParameterSetName -eq "Remove") {
    $policyFile = "$env:SystemRoot\System32\GroupPolicy\Machine\registry.pol"
    $policyPath = "Software\Policies\Microsoft\Edge\WebView2\BrowserExecutableFolder"

    $installPath = $ptpath
    if (-not $installPath) {
        if (Test-Path $policyFile) {
            try {
                $pol = Get-Content $policyFile -Raw -Encoding Unicode
                if ($pol -match [regex]::Escape($policyPath) -and $pol -match '(?s).+?BrowserExecutableFolder\0\0(.+?)\0') {
                    $installPath = $matches[1] -replace '\0.*', ''
                }
            } catch {}
        }
    }

    if (-not $installPath -or -not (Test-Path $installPath)) {
        $regPaths = @(
            "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
            "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
        )
        foreach ($rp in $regPaths) {
            if (Test-Path $rp) {
                try {
                    $v = (Get-ItemProperty -Path $rp -Name "pv" -ErrorAction Stop).pv
                    Write-Host "Found registry version: $v (but install path unknown)"
                } catch {}
            }
        }
    }

    if ($installPath -and (Test-Path $installPath)) {
        Write-Host "Removing $installPath ..."
        $processes = Get-Process -Name "msedgewebview2" -ErrorAction SilentlyContinue
        if ($processes) {
            $processes | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 3
        }
        Remove-Item -Path $installPath -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Removed."
    } else {
        Write-Host "No installation found at $installPath" -and $installPath -ne ""
    }

    if (Test-Path $policyFile) {
        try {
            Import-Module PolicyFileEditor -ErrorAction Stop
            Remove-PolicyFileEntry -Path $policyFile -Key $policyPath -ValueName "*" -ErrorAction SilentlyContinue
            Write-Host "Group policy entry removed."
        } catch {
            Write-Host "Group policy entry could not be removed automatically."
        }
    }

    $regPaths = @(
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
        "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
    )
    foreach ($rp in $regPaths) {
        if (Test-Path $rp) {
            Remove-Item -Path $rp -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "Registry key removed: $rp"
        }
    }

    Start-Process -FilePath "gpupdate.exe" -ArgumentList "/force" -NoNewWindow -Wait
    Write-Host "WebView2 runtime removed successfully."
    exit
}

# =========================
# Status
# =========================
if ($status -or $PSCmdlet.ParameterSetName -eq "Status") {
    Write-Host "WebView2 Runtime Status"
    Write-Host "======================="

    $policyFile = "$env:SystemRoot\System32\GroupPolicy\Machine\registry.pol"
    $policyPath = "Software\Policies\Microsoft\Edge\WebView2\BrowserExecutableFolder"
    $installPath = $null

    $policyReg = "HKLM:\Software\Policies\Microsoft\Edge\WebView2"
    if (Test-Path $policyReg) {
        try {
            $v = (Get-ItemProperty -Path $policyReg -Name "BrowserExecutableFolder" -ErrorAction Stop).BrowserExecutableFolder
            if ($v) { $installPath = $v; Write-Host "Group Policy (registry): BrowserExecutableFolder = $v" }
        } catch {}
    }

    if (-not $installPath -and (Get-Module -ListAvailable -Name PolicyFileEditor)) {
        Import-Module PolicyFileEditor -ErrorAction SilentlyContinue
        try {
            $v = Get-PolicyFileEntry -Path $policyFile -Key "Software\Policies\Microsoft\Edge\WebView2" -ValueName "BrowserExecutableFolder" -ErrorAction Stop
            if ($v) { $installPath = $v; Write-Host "Group Policy (PolicyFileEditor): BrowserExecutableFolder = $v" }
        } catch {}
    }

    if (-not $installPath -and (Test-Path $policyFile)) {
        try {
            $bytes = [System.IO.File]::ReadAllBytes($policyFile)
            $text = [System.Text.Encoding]::Unicode.GetString($bytes)
            $pattern = [regex]::Escape("Software\Policies\Microsoft\Edge\WebView2\BrowserExecutableFolder")
            if ($text -match "$pattern\0[^\0]+\0\0[^\0]+\0\0(.+?)\0") {
                $installPath = $matches[1]
                Write-Host "Group Policy (raw): BrowserExecutableFolder = $installPath"
            }
        } catch { Write-Host "Group Policy: could not read" }
    }

    if (-not $installPath) {
        Write-Host "Group Policy: not configured"
    }

    if ($installPath -and (Test-Path $installPath)) {
        Write-Host "Install Folder: $installPath (exists)"
        $manifest = Get-ChildItem -Path $installPath -Filter "*.manifest" -File | Select-Object -First 1
        if ($manifest) {
            if ($manifest.Name -match '^(\d+\.\d+\.\d+\.\d+)') {
                Write-Host "Version: $($matches[1])"
            }
        }
        $exe = Get-ChildItem -Path $installPath -Filter "msedgewebview2.exe" -Recurse -File | Select-Object -First 1
        if ($exe) {
            Write-Host "Runtime: $($exe.FullName)"
        }
    } elseif ($installPath) {
        Write-Host "Install Folder: $installPath (NOT found)"
    } else {
        Write-Host "Install Folder: not configured"
    }

    $regPaths = @(
        @{ Path = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"; Arch = "x64" },
        @{ Path = "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"; Arch = "x86" }
    )
    foreach ($rp in $regPaths) {
        if (Test-Path $rp.Path) {
            try {
                $v = (Get-ItemProperty -Path $rp.Path -Name "pv" -ErrorAction Stop).pv
                Write-Host "Registry ($($rp.Arch)): version $v"
            } catch {}
        }
    }

    $running = Get-Process -Name "msedgewebview2" -ErrorAction SilentlyContinue
    if ($running) {
        Write-Host "Running processes: $($running.Count)"
    } else {
        Write-Host "Running processes: none"
    }

    exit
}

# =========================
# Install
# =========================
$skipPolicyEditor = $false

try {

if ($cab) {

    if (!(Test-Path $cab)) {
        Write-Host "CAB not found."
        exit
    }

    $outputPath = (Resolve-Path $cab).Path

    if ($outputPath -match 'Microsoft\.WebView2\.FixedVersionRuntime\.(\d+\.\d+\.\d+\.\d+)\.(x86|x64|arm64)\.cab') {

        $selectedVersion = $matches[1]
        $arch = $matches[2]

        Write-Host "Using local CAB:"
        Write-Host $outputPath
        Write-Host "Version: $selectedVersion"
        Write-Host "Architecture: $arch"

    } else {

        Write-Host "Invalid CAB filename."
        exit

    }

} else {

    $url = "https://developer.microsoft.com/en-us/microsoft-edge/webview2"

    $response = Invoke-WebRequest $url -UseBasicParsing

    $pattern='https://msedge\.sf\.dl\.delivery\.mp\.microsoft\.com/filestreamingservice/files/[a-z0-9\-]+/Microsoft\.WebView2\.FixedVersionRuntime\.\d+\.\d+\.\d+\.\d+\.(x86|x64|arm64)\.cab'

    $urls=[regex]::Matches($response.Content,$pattern)|ForEach{$_.Value}

    if(!$urls){
        Write-Host "No download URLs found."
        exit
    }

    $versions=$urls|ForEach{

        if($_ -match 'Microsoft\.WebView2\.FixedVersionRuntime\.(\d+\.\d+\.\d+\.\d+)\.'){
            $matches[1]
        }

    }|Sort -Descending -Unique

    if($cv){
        $versions
        exit
    }

    if(!$ver){
        $selectedVersion=$versions[0]
    }
    else{
        $selectedVersion=$ver
    }

    $selectedUrl=$urls|Where{
        $_ -match "Microsoft\.WebView2\.FixedVersionRuntime\.$selectedVersion\.$arch\.cab"
    }

    $fileName="Microsoft.WebView2.FixedVersionRuntime.$selectedVersion.$arch.cab"

    $outputPath=Join-Path $dlpath $fileName

    Invoke-WebRequest $selectedUrl -OutFile $outputPath

}

    if (Test-Path -Path $ptpath -PathType Container) {
        $manifestFile = Get-ChildItem -Path $ptpath -Filter "*.manifest" -File | Select-Object -First 1
        if ($manifestFile -and $manifestFile.Name -match '^(\d+\.\d+\.\d+\.\d+)\.manifest$') {
            $existingVersion = $matches[1]
            if ($existingVersion -eq $selectedVersion) {
                Write-Host "Selected version $selectedVersion already exists in $ptpath."
                exit
            }
            $skipPolicyEditor = $true
        }
    }

    if (-not $skipPolicyEditor) {
        if (-not (Get-Module -ListAvailable -Name PolicyFileEditor)) {
            try {
                Write-Host "PolicyFileEditor module not found. Installing PolicyFileEditor..."
                Install-Module -Name PolicyFileEditor -Force -Scope AllUsers -ErrorAction Stop
                Write-Host "PolicyFileEditor module installed successfully."
            } catch {
                Write-Host "Error: Failed to install PolicyFileEditor module. Details: $_"
                Write-Host "Please install it manually using: Install-Module -Name PolicyFileEditor"
                exit
            }
        }
        Import-Module PolicyFileEditor
    }

    if (-not (Test-Path -Path $dlpath -PathType Container)) {
        New-Item -Path $dlpath -ItemType Directory -Force | Out-Null
    }

    $processes = Get-Process -Name "msedgewebview2" -ErrorAction SilentlyContinue
    if ($processes) {
        $processes | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 5
        if (Get-Process -Name "msedgewebview2" -ErrorAction SilentlyContinue) {
            Write-Host "Error: msedgewebview2.exe still running. Manually terminate via Task Manager (Ctrl+Shift+Esc) and retry."
            exit
        }
    }

    if (Test-Path $outputPath) {
        if (Test-Path -Path $ptpath -PathType Container) {
            Remove-Item -Path $ptpath -Recurse -Force
        }
        New-Item -Path $ptpath -ItemType Directory -Force | Out-Null

        $tempExtractPath = Join-Path -Path $env:TEMP -ChildPath ([System.Guid]::NewGuid().ToString())
        New-Item -Path $tempExtractPath -ItemType Directory -Force | Out-Null
        & expand -F:* $outputPath $tempExtractPath > $null 2>&1

        $topLevelFolder = "Microsoft.WebView2.FixedVersionRuntime.$selectedVersion.$arch"
        $topLevelFolderPath = Join-Path -Path $tempExtractPath -ChildPath $topLevelFolder
        if (Test-Path -Path $topLevelFolderPath) {
            Get-ChildItem -Path $topLevelFolderPath | Move-Item -Destination $ptpath -Force
            Write-Host "Extracted to $ptpath"

            if (-not $skipPolicyEditor) {
                $policyFile = "$env:SystemRoot\System32\GroupPolicy\Machine\registry.pol"
                $policyPath = "Software\Policies\Microsoft\Edge\WebView2\BrowserExecutableFolder"

                try {
                    Set-PolicyFileEntry -Path $policyFile -Key $policyPath -ValueName "*" -Data $ptpath -Type String -ErrorAction Stop
                    Write-Host "Browser executable folder set to $ptpath"
                } catch {
                    Write-Host "Error: Failed to set group policy using PolicyFileEditor. Details: $_"
                    exit
                }

                Start-Process -FilePath "gpupdate.exe" -ArgumentList "/force" -NoNewWindow -Wait
            }

            $is64Bit = [Environment]::Is64BitOperatingSystem
            $regPath = if ($is64Bit) {
                "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
            } else {
                "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
            }
            if (-not (Test-Path -Path $regPath)) {
                New-Item -Path $regPath -Force | Out-Null
            }
            New-ItemProperty -Path $regPath -Name "pv" -Value $selectedVersion -PropertyType String -Force | Out-Null
            Write-Host "Set pv to $selectedVersion"

            Remove-Item -Path $tempExtractPath -Recurse -Force
        } else {
            Write-Host "Error: Top-level folder $topLevelFolder not found."
        }
    } else {
        Write-Host "Error: File not found at $outputPath"
    }
} catch {
    Write-Host "Error: Failed to process request. Details: $_"
}
