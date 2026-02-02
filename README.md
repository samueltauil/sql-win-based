# SQL Server 2022 Express - Windows Container

A Windows-based Docker container running SQL Server 2022 Express on Windows Server Core LTSC2022.

## Prerequisites

- **Docker Desktop** for Windows with **Windows Containers** mode enabled
  - Right-click Docker Desktop tray icon → "Switch to Windows containers..."
- **Windows 10/11 Pro/Enterprise** or **Windows Server 2019/2022**
- For Hyper-V isolation: Hyper-V feature must be enabled
- At least **8 GB RAM** recommended (2 GB minimum for container)

## Quick Start

### 1. Configure Environment

Copy the example environment file and set your SA password:

```powershell
Copy-Item .env.example .env
# Edit .env and set a strong SA_PASSWORD
```

### 2. Build the Image

```powershell
docker-compose build
```

> **Note:** The initial build may take 15-30 minutes as it downloads SQL Server and installs it.

### 3. Start the Container

```powershell
docker-compose up -d
```

### 4. Check Container Status

```powershell
docker-compose logs -f sqlserver
```

Wait until you see "SQL Server is running and ready!" in the logs.

### 5. Connect to SQL Server

Using **sqlcmd**:

```powershell
sqlcmd -S localhost,1433 -U sa -P "YourStrong@Passw0rd" -Q "SELECT @@VERSION"
```

Using **Azure Data Studio** or **SQL Server Management Studio (SSMS)**:

- Server: `localhost,1433`
- Authentication: SQL Server Authentication
- Login: `sa`
- Password: (your SA_PASSWORD)

## Connection Strings

### ADO.NET / C#

```csharp
Server=localhost,1433;Database=YourDatabase;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;
```

### Entity Framework Core

```csharp
"ConnectionStrings": {
    "DefaultConnection": "Server=localhost,1433;Database=YourDatabase;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;"
}
```

### Node.js (mssql package)

```javascript
const config = {
    server: 'localhost',
    port: 1433,
    user: 'sa',
    password: 'YourStrong@Passw0rd',
    database: 'YourDatabase',
    options: {
        trustServerCertificate: true
    }
};
```

## Data Persistence

Database files are stored in Docker named volumes:

| Volume | Container Path | Purpose |
|--------|----------------|---------|
| `sqldata` | `C:\var\opt\mssql\data` | Database files (.mdf, .ndf) |
| `sqllog` | `C:\var\opt\mssql\log` | Transaction logs (.ldf) |
| `sqlbackup` | `C:\var\opt\mssql\backup` | Backup files (.bak) |

To backup your data:

```powershell
# Create a backup inside the container
docker exec sql-server-express sqlcmd -U sa -P "YourStrong@Passw0rd" -Q "BACKUP DATABASE [YourDB] TO DISK = 'C:\var\opt\mssql\backup\YourDB.bak'"

# Copy backup to host
docker cp sql-server-express:C:\var\opt\mssql\backup\YourDB.bak ./YourDB.bak
```

## SQL Server Express Limitations

| Resource | Limit |
|----------|-------|
| Database size | 10 GB per database |
| Memory (buffer pool) | 1 GB |
| CPU | 4 cores (1 socket) |
| Features | No SQL Agent, limited replication |

For development/testing with full features, consider using **SQL Server Developer Edition** (change `MSSQL_PID` to `Developer` in Dockerfile).

## Container Management

### Stop the Container

```powershell
docker-compose down
```

### Stop and Remove Volumes (⚠️ Deletes Data)

```powershell
docker-compose down -v
```

### Restart the Container

```powershell
docker-compose restart sqlserver
```

### View Logs

```powershell
docker-compose logs -f sqlserver
```

### Execute Commands Inside Container

```powershell
docker exec -it sql-server-express powershell
```

## Troubleshooting

### Container Won't Start

1. Ensure Docker is in Windows Containers mode
2. Check if port 1433 is already in use: `netstat -an | findstr 1433`
3. Verify Hyper-V is enabled (for hyperv isolation)

### Connection Refused

1. Wait for SQL Server to fully initialize (check logs)
2. Ensure firewall allows port 1433
3. Try connecting with `localhost,1433` (include port explicitly)

### Slow Build

The first build downloads SQL Server (~1.5 GB). Subsequent builds use cached layers.

### Windows Version Mismatch

If you see isolation errors, change `isolation: process` to `isolation: hyperv` in docker-compose.yml.

## File Structure

```
sql-win-based/
├── Dockerfile           # Container image definition
├── docker-compose.yml   # Container orchestration
├── start.ps1            # Container startup script
├── .env.example         # Environment variable template
├── .env                  # Your environment variables (git-ignored)
├── .gitignore           # Git ignore rules
└── README.md            # This file
```

## Security Notes

- Never commit `.env` file containing passwords to version control
- Change the default SA password before production use
- Consider using Windows Authentication for internal applications
- SQL Server Express with SQL Authentication is suitable for development; evaluate security requirements for production

## License

SQL Server Express is free to use, including for production. See [Microsoft SQL Server Express License Terms](https://www.microsoft.com/en-us/sql-server/sql-server-downloads).
