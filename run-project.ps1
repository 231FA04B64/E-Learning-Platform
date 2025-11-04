Param(
    [switch]$StartBackend
)

function Test-CommandExists {
    param([string]$cmd)
    return (Get-Command $cmd -ErrorAction SilentlyContinue) -ne $null
}

Write-Host "Run-project helper started. This script will try to install Node.js (if missing) and start frontend/backend windows."

if (-not (Test-CommandExists npm)) {
    Write-Host "npm not found. Attempting to install Node.js LTS via winget..."
    if (Test-CommandExists winget) {
        $args = 'install OpenJS.NodeJS.LTS -e --accept-source-agreements --accept-package-agreements'
        Write-Host "Launching winget installer as Administrator. You will be prompted by UAC."
        # Use Start-Process to elevate
        Start-Process -FilePath "powershell" -ArgumentList "-NoProfile -Command winget $args" -Verb RunAs -Wait
        Start-Sleep -Seconds 2
    } else {
        Write-Host "winget not found. Please install Node.js manually from https://nodejs.org and re-run this script." -ForegroundColor Yellow
        exit 1
    }
}

# Try to refresh the PATH for this process so newly installed node/npm can be found
$machinePath = [System.Environment]::GetEnvironmentVariable('PATH', 'Machine')
$userPath = [System.Environment]::GetEnvironmentVariable('PATH', 'User')
$combined = $machinePath + ';' + $userPath
[System.Environment]::SetEnvironmentVariable('PATH', $combined, 'Process')

if (-not (Test-CommandExists npm)) {
    Write-Host "npm still not found in this session. Close and reopen PowerShell (or run this script in a new elevated shell) and try again." -ForegroundColor Red
    exit 1
}

$projectRoot = Split-Path -Path $MyInvocation.MyCommand.Definition -Parent
Set-Location $projectRoot

Write-Host "Running 'npm install' in project root: $projectRoot"
npm install
if ($LASTEXITCODE -ne 0) {
    Write-Host "npm install failed. See output above. Exiting." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "Starting frontend (Vite) in a new PowerShell window..."
Start-Process -FilePath "powershell" -ArgumentList "-NoProfile -NoExit -Command cd '$projectRoot'; npm run dev"

if ($StartBackend) {
    $backendDir = Join-Path $projectRoot 'back-end'
    if (-not (Test-Path $backendDir)) {
        Write-Host "back-end directory not found at $backendDir" -ForegroundColor Yellow
    } else {
        Write-Host "Starting backend in a new PowerShell window (will run npm install then node index.js)."
        $backendCommand = "cd '$backendDir'; npm install; if (-not (Test-Path '.env')) { 'DB_URL=mongodb://127.0.0.1:27017/eLearning' | Out-File -FilePath .env -Encoding utf8 }; node index.js"
        Start-Process -FilePath "powershell" -ArgumentList "-NoProfile -NoExit -Command $backendCommand"
    }
}

Write-Host "All done. Check the new windows for server output. The frontend dev server usually shows a URL like http://localhost:5173."