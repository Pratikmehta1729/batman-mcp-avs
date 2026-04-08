<#
.SYNOPSIS
    Batman MCP Installer - One-command setup for the Batman AVS MCP server.

.DESCRIPTION
    Downloads and runs the Batman MCP installer from Azure DevOps.
    Handles Azure CLI authentication automatically.

.EXAMPLE
    # One-liner install:
    irm https://raw.githubusercontent.com/pratikmehta/batman-mcp/main/install.ps1 | iex
#>

$ErrorActionPreference = 'Stop'

function Write-Step { param([string]$Message) Write-Host "`n>> $Message" -ForegroundColor Cyan }
function Write-Ok   { param([string]$Message) Write-Host "   $Message" -ForegroundColor Green }
function Write-Err  { param([string]$Message) Write-Host "   $Message" -ForegroundColor Red }

# ── Prerequisites ──────────────────────────────────────────────────────────────

Write-Step "Checking prerequisites..."

# Azure CLI
if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    Write-Err "Azure CLI (az) is not installed."
    Write-Err "Install it from: https://aka.ms/installazurecliwindows"
    exit 1
}
Write-Ok "Azure CLI found."

# Node.js
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Err "Node.js is not installed."
    Write-Err "Install it from: https://nodejs.org/"
    exit 1
}
Write-Ok "Node.js $(node --version) found."

# ── Azure Authentication ───────────────────────────────────────────────────────

Write-Step "Checking Azure authentication..."

az account show >$null 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "   Not logged in. Opening browser for Azure login..." -ForegroundColor Yellow
    az login --only-show-errors
    if ($LASTEXITCODE -ne 0) {
        Write-Err "Azure login failed. Please run 'az login' manually and retry."
        exit 1
    }
}
Write-Ok "Authenticated as: $(az account show --query user.name -o tsv)"

# ── Download & Run Installer ───────────────────────────────────────────────────

Write-Step "Downloading Batman MCP installer from Azure DevOps..."

$adoOrg      = "msazure"
$adoProject  = "One"
$adoRepo     = "Azure-Dedicated-AVS-Tools"
$adoBranch   = "pratikmehta/batman-avs-mcp"
$adoFilePath = "src/batman-mcp/install.ps1"
$adoResource = "499b84ac-1321-427f-aa17-267ca6975798"

$token = az account get-access-token --resource $adoResource --query accessToken -o tsv
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($token)) {
    Write-Err "Failed to get Azure DevOps access token."
    Write-Err "Make sure your account has access to the $adoOrg/$adoProject ADO organization."
    exit 1
}

$apiUrl = "https://dev.azure.com/$adoOrg/$adoProject/_apis/git/repositories/$adoRepo/items" +
          "?path=$adoFilePath" +
          "&versionDescriptor.version=$adoBranch" +
          "&versionDescriptor.versionType=branch" +
          "&api-version=7.1" +
          "&`$format=text"

try {
    $scriptContent = Invoke-RestMethod -Uri $apiUrl -Headers @{ Authorization = "Bearer $token" }
} catch {
    Write-Err "Failed to download installer script."
    Write-Err "Error: $_"
    Write-Err "Ensure you have access to: $adoOrg/$adoProject/$adoRepo"
    exit 1
}

Write-Ok "Installer downloaded successfully."
Write-Step "Running Batman MCP installer..."
Write-Host ""

# Execute the downloaded installer
& ([scriptblock]::Create($scriptContent))
