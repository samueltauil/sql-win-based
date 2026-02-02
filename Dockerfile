# SQL Server 2025 Express on Windows Server Core LTSC2022
FROM mcr.microsoft.com/windows/servercore:ltsc2022

LABEL maintainer="samueltauil"
LABEL description="SQL Server 2025 Express on Windows Server Core LTSC2022"
LABEL version="1.0"

ARG SA_PASSWORD="YourStrong@Passw0rd"

ENV ACCEPT_EULA=Y
ENV SA_PASSWORD=${SA_PASSWORD}

COPY start.ps1 C:/start.ps1

SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

RUN New-Item -ItemType Directory -Path 'C:\var\opt\mssql\data' -Force; \
    New-Item -ItemType Directory -Path 'C:\var\opt\mssql\log' -Force; \
    New-Item -ItemType Directory -Path 'C:\var\opt\mssql\backup' -Force; \
    New-Item -ItemType Directory -Path 'C:\temp' -Force

RUN Write-Host 'Downloading SQL Server 2025 Express...'; \
    Invoke-WebRequest -Uri 'https://go.microsoft.com/fwlink/p/?linkid=2216019&clcid=0x409&culture=en-us&country=us' \
        -OutFile 'C:\temp\SQL2025-SSEI-Expr.exe'

RUN Write-Host 'Extracting SQL Server installation media...'; \
    Start-Process -FilePath 'C:\temp\SQL2025-SSEI-Expr.exe' \
        -ArgumentList '/Action=Download', '/MediaPath=C:\temp\sqlmedia', '/MediaType=Core', '/Quiet' \
        -Wait -NoNewWindow

RUN Write-Host 'Installing SQL Server 2025 Express...'; \
    $exePath = Get-ChildItem -Path 'C:\temp\sqlmedia' -Filter 'SQLEXPR*.exe' -Recurse | Select-Object -First 1 -ExpandProperty FullName; \
    Write-Host ('Found installer: ' + $exePath); \
    $args = @('/Q', '/ACTION=Install', '/FEATURES=SQLEngine', '/INSTANCENAME=MSSQLSERVER', '/SQLSVCACCOUNT=""""NT AUTHORITY\SYSTEM""""', '/SQLSYSADMINACCOUNTS=""""BUILTIN\Administrators""""', '/SECURITYMODE=SQL', '/SAPWD=YourStrong@Passw0rd', '/TCPENABLED=1', '/NPENABLED=0', '/IACCEPTSQLSERVERLICENSETERMS', '/UPDATEENABLED=False'); \
    $proc = Start-Process -FilePath $exePath -ArgumentList $args -Wait -PassThru; \
    Write-Host ('Installer exit code: ' + $proc.ExitCode); \
    $svc = Get-Service -Name 'MSSQLSERVER' -ErrorAction SilentlyContinue; \
    if (-not $svc) { \
        $logs = Get-ChildItem 'C:\Program Files\Microsoft SQL Server\*\Setup Bootstrap\Log' -Recurse -Filter 'Summary.txt' -ErrorAction SilentlyContinue; \
        if ($logs) { Get-Content $logs[0].FullName -ErrorAction SilentlyContinue }; \
        Write-Error 'SQL Server service not found!'; exit 1 \
    }

RUN $sqlRoot = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server'; \
    $instancePath = Get-ChildItem $sqlRoot | Where-Object { $_.Name -match 'MSSQL\d+\.MSSQLSERVER' } | Select-Object -First 1; \
    if ($instancePath) { \
        $regPath = Join-Path $instancePath.PSPath 'MSSQLServer\SuperSocketNetLib\Tcp\IPAll'; \
        Set-ItemProperty -Path $regPath -Name 'TcpPort' -Value '1433'; \
        Set-ItemProperty -Path $regPath -Name 'TcpDynamicPorts' -Value ''; \
    }

RUN Remove-Item -Path 'C:\temp' -Recurse -Force; \
    Remove-Item -Path 'C:\SQLEXPR*' -Recurse -Force -ErrorAction SilentlyContinue

EXPOSE 1433

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD ["powershell", "-Command", "try { $conn = New-Object System.Data.SqlClient.SqlConnection('Server=localhost;Database=master;Integrated Security=True;'); $conn.Open(); $conn.Close(); exit 0 } catch { exit 1 }"]

ENTRYPOINT ["powershell", "-File", "C:\\start.ps1"]
