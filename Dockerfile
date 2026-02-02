# SQL Server 2022 Express on Windows Server Core LTSC2022
# Base image: Windows Server Core for minimal footprint
FROM mcr.microsoft.com/windows/servercore:ltsc2022

# Labels for image metadata
LABEL maintainer="your-email@example.com"
LABEL description="SQL Server 2022 Express on Windows Server Core LTSC2022"
LABEL version="1.0"

# Build arguments
ARG SA_PASSWORD="YourStrong@Passw0rd"

# Environment variables
ENV ACCEPT_EULA=Y
ENV SA_PASSWORD=${SA_PASSWORD}

# Set PowerShell as default shell
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# Create directories for SQL Server data
RUN New-Item -ItemType Directory -Path 'C:\var\opt\mssql\data' -Force; \
    New-Item -ItemType Directory -Path 'C:\var\opt\mssql\log' -Force; \
    New-Item -ItemType Directory -Path 'C:\var\opt\mssql\backup' -Force; \
    New-Item -ItemType Directory -Path 'C:\temp' -Force

# Download SQL Server 2022 Express
# Using the SQL Server Express download page's direct link
RUN Write-Host 'Downloading SQL Server 2022 Express...'; \
    Invoke-WebRequest -Uri 'https://go.microsoft.com/fwlink/p/?linkid=2216019&clcid=0x409&culture=en-us&country=us' \
        -OutFile 'C:\temp\SQL2022-SSEI-Expr.exe'; \
    Write-Host 'Download complete.'

# Extract SQL Server installation media
RUN Write-Host 'Extracting SQL Server installation media...'; \
    Start-Process -FilePath 'C:\temp\SQL2022-SSEI-Expr.exe' \
        -ArgumentList '/Action=Download', '/MediaPath=C:\temp\sqlmedia', '/MediaType=Core', '/Quiet' \
        -Wait -NoNewWindow; \
    Write-Host 'Extraction complete.'

# Install SQL Server Express with silent installation
RUN Write-Host 'Installing SQL Server 2022 Express...'; \
    $setupPath = Get-ChildItem -Path 'C:\temp\sqlmedia' -Filter 'setup.exe' -Recurse | Select-Object -First 1 -ExpandProperty FullName; \
    if (-not $setupPath) { \
        $setupPath = Get-ChildItem -Path 'C:\temp\sqlmedia' -Filter 'SETUP.EXE' -Recurse | Select-Object -First 1 -ExpandProperty FullName; \
    }; \
    if (-not $setupPath) { \
        Write-Host 'Looking for SQLEXPR_x64_ENU.exe...'; \
        $setupPath = Get-ChildItem -Path 'C:\temp\sqlmedia' -Filter '*.exe' -Recurse | Select-Object -First 1 -ExpandProperty FullName; \
    }; \
    Write-Host "Found setup at: $setupPath"; \
    Start-Process -FilePath $setupPath \
        -ArgumentList '/Q', \
            '/ACTION=Install', \
            '/FEATURES=SQLEngine', \
            '/INSTANCENAME=MSSQLSERVER', \
            '/SQLSVCACCOUNT=NT AUTHORITY\SYSTEM', \
            '/SQLSYSADMINACCOUNTS=BUILTIN\Administrators', \
            '/SECURITYMODE=SQL', \
            "/SAPWD=$env:SA_PASSWORD", \
            '/TCPENABLED=1', \
            '/NPENABLED=0', \
            '/IACCEPTSQLSERVERLICENSETERMS', \
            '/UPDATEENABLED=False', \
            "/SQLUSERDBDIR=C:\var\opt\mssql\data", \
            "/SQLUSERDBLOGDIR=C:\var\opt\mssql\log", \
            "/SQLBACKUPDIR=C:\var\opt\mssql\backup" \
        -Wait -NoNewWindow; \
    Write-Host 'SQL Server installation complete.'

# Configure SQL Server to listen on TCP port 1433
RUN Write-Host 'Configuring SQL Server TCP settings...'; \
    $regPath = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.MSSQLSERVER\MSSQLServer\SuperSocketNetLib\Tcp\IPAll'; \
    Set-ItemProperty -Path $regPath -Name 'TcpPort' -Value '1433'; \
    Set-ItemProperty -Path $regPath -Name 'TcpDynamicPorts' -Value ''; \
    Write-Host 'TCP configuration complete.'

# Enable SQL Server Browser service (optional, disabled by default)
# RUN Set-Service -Name 'SQLBrowser' -StartupType Manual

# Clean up installation files to reduce image size
RUN Write-Host 'Cleaning up installation files...'; \
    Remove-Item -Path 'C:\temp' -Recurse -Force; \
    Write-Host 'Cleanup complete.'

# Copy startup script
COPY start.ps1 C:\start.ps1

# Expose SQL Server port
EXPOSE 1433

# Health check - verify SQL Server is responding
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD ["powershell", "-Command", "try { $conn = New-Object System.Data.SqlClient.SqlConnection('Server=localhost;Database=master;Integrated Security=True;'); $conn.Open(); $conn.Close(); exit 0 } catch { exit 1 }"]

# Set the startup script as entrypoint
ENTRYPOINT ["powershell", "-File", "C:\\start.ps1"]
