# SQL Server Container Startup Script
# This script starts SQL Server and keeps the container running

$ErrorActionPreference = 'Stop'

Write-Host "=========================================="
Write-Host "SQL Server 2025 Express Container Startup"
Write-Host "=========================================="

# Get SA password from environment variable
$saPassword = $env:SA_PASSWORD
if (-not $saPassword) {
    Write-Host "WARNING: SA_PASSWORD environment variable not set. Using default password."
    $saPassword = "YourStrong@Passw0rd"
}

# Validate password complexity
if ($saPassword.Length -lt 8) {
    Write-Host "ERROR: SA password must be at least 8 characters long."
    exit 1
}

# Start SQL Server service
Write-Host "Starting SQL Server service..."
$serviceName = "MSSQLSERVER"

try {
    $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
    if ($service) {
        if ($service.Status -ne 'Running') {
            Start-Service -Name $serviceName
            Write-Host "SQL Server service starting..."
        } else {
            Write-Host "SQL Server service is already running."
        }
    } else {
        Write-Host "ERROR: SQL Server service '$serviceName' not found."
        exit 1
    }
} catch {
    Write-Host "ERROR: Failed to start SQL Server service: $_"
    exit 1
}

# Wait for SQL Server to be ready
Write-Host "Waiting for SQL Server to be ready..."
$maxAttempts = 60
$attempt = 0
$ready = $false

while (-not $ready -and $attempt -lt $maxAttempts) {
    $attempt++
    try {
        $conn = New-Object System.Data.SqlClient.SqlConnection
        $conn.ConnectionString = "Server=localhost;Database=master;User Id=sa;Password=$saPassword;TrustServerCertificate=True;"
        $conn.Open()
        $conn.Close()
        $ready = $true
        Write-Host "SQL Server is ready! (attempt $attempt)"
    } catch {
        Write-Host "Waiting for SQL Server... (attempt $attempt/$maxAttempts)"
        Start-Sleep -Seconds 2
    }
}

if (-not $ready) {
    Write-Host "ERROR: SQL Server did not become ready in time."
    Write-Host "Checking service status..."
    Get-Service -Name $serviceName | Format-List *
    exit 1
}

# Update SA password if it was changed via environment variable
Write-Host "Verifying SA password configuration..."
try {
    $conn = New-Object System.Data.SqlClient.SqlConnection
    $conn.ConnectionString = "Server=localhost;Database=master;User Id=sa;Password=$saPassword;TrustServerCertificate=True;"
    $conn.Open()
    
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = "ALTER LOGIN [sa] WITH PASSWORD = N'$saPassword'"
    $cmd.ExecuteNonQuery() | Out-Null
    
    $conn.Close()
    Write-Host "SA password configured successfully."
} catch {
    Write-Host "Note: Could not update SA password (may already be set correctly): $_"
}

# Display connection information
Write-Host ""
Write-Host "=========================================="
Write-Host "SQL Server is running and ready!"
Write-Host "=========================================="
Write-Host "Connection Info:"
Write-Host "  Server: localhost,1433"
Write-Host "  Authentication: SQL Server Authentication"
Write-Host "  Username: sa"
Write-Host "  Password: (as configured in SA_PASSWORD)"
Write-Host ""
Write-Host "Connection String:"
Write-Host "  Server=localhost,1433;Database=master;User Id=sa;Password=<SA_PASSWORD>;TrustServerCertificate=True;"
Write-Host ""
Write-Host "SQL Server Express Limitations:"
Write-Host "  - Max database size: 10 GB"
Write-Host "  - Max memory: 1410 MB"
Write-Host "  - Max CPU cores: 4"
Write-Host "=========================================="
Write-Host ""

# Get the SQL Server error log path (dynamically find the instance folder)
$sqlLogBase = "C:\Program Files\Microsoft SQL Server"
$instanceFolder = Get-ChildItem -Path $sqlLogBase -Directory | Where-Object { $_.Name -match '^MSSQL\d+\.MSSQLSERVER$' } | Select-Object -First 1
if ($instanceFolder) {
    $errorLogPath = Join-Path $instanceFolder.FullName "MSSQL\Log\ERRORLOG"
} else {
    $errorLogPath = "C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\Log\ERRORLOG"
}

# Keep container running by monitoring the error log
Write-Host "Monitoring SQL Server error log..."
Write-Host "Press Ctrl+C to stop the container."
Write-Host ""

# Tail the error log to keep container alive and show SQL Server activity
if (Test-Path $errorLogPath) {
    Get-Content -Path $errorLogPath -Wait -Tail 50
} else {
    Write-Host "Error log not found at expected path. Keeping container alive..."
    # Fallback: Keep container running with a simple loop
    while ($true) {
        $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if ($service.Status -ne 'Running') {
            Write-Host "WARNING: SQL Server service stopped unexpectedly!"
            Write-Host "Attempting to restart..."
            Start-Service -Name $serviceName
        }
        Start-Sleep -Seconds 30
    }
}
