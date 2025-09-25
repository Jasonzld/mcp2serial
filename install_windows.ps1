param(
    [string]$Port = "LOOP_BACK",
    [int]$BaudRate = 115200,
    [string]$Venv = ".venv"
)

$ErrorActionPreference = "Stop"

Write-Host "=== MCP2Serial Windows Installer ===" -ForegroundColor Cyan

# Resolve paths
$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$venvPath = Join-Path $repoRoot $Venv
$python = "python"

if (-not (Test-Path $venvPath)) {
    Write-Host "Creating virtual environment at $venvPath" -ForegroundColor Green
    & $python -m venv $venvPath
}

$venvPython = Join-Path $venvPath "Scripts/python.exe"
if (-not (Test-Path $venvPython)) {
    throw "Failed to create virtual environment. Expected $venvPython"
}

Write-Host "Upgrading pip" -ForegroundColor Green
& $venvPython -m ensurepip --upgrade | Out-Null
& $venvPython -m pip install --upgrade pip | Out-Null

Write-Host "Installing mcp2serial package" -ForegroundColor Green
& $venvPython -m pip install -e $repoRoot | Out-Null

$cfgDir = Join-Path $env:USERPROFILE ".mcp2serial"
if (-not (Test-Path $cfgDir)) {
    Write-Host "Creating configuration directory at $cfgDir" -ForegroundColor Green
    New-Item -ItemType Directory -Path $cfgDir | Out-Null
}

$cfgPath = Join-Path $cfgDir "config.yaml"
if (-not (Test-Path $cfgPath)) {
    Write-Host "Writing default config to $cfgPath" -ForegroundColor Green
    @"
serial:
  port: $Port
  baud_rate: $BaudRate
  timeout: 1.0
  read_timeout: 1.0
commands: {}
"@ | Set-Content -Path $cfgPath -Encoding UTF8
} else {
    Write-Host "Config already exists at $cfgPath -- leaving untouched" -ForegroundColor Yellow
}

Write-Host "Installation complete." -ForegroundColor Cyan
Write-Host "To run the server via uv tool:"
Write-Host "  uv tool install $repoRoot" -ForegroundColor DarkCyan
Write-Host "or activate the venv:"
Write-Host "  `$env:PATH = '$venvPath\Scripts;' + `$env:PATH" -ForegroundColor DarkCyan
