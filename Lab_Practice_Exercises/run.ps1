<#
  Runs any day of the lab with one command.

    .\run.ps1 list          show what can be run
    .\run.ps1 1             run Day 1
    .\run.ps1 22            start the backend it needs, then the React app
    .\run.ps1 capstone      Kafka, Eureka, the services, gateway and frontend
    .\run.ps1 13 -Fresh     empty that day's databases first (asks before doing it)
    .\run.ps1 stop          stop everything this script started
    .\run.ps1 clean         delete downloaded packages and build output
#>
param(
    [Parameter(Position = 0)][string]$Day = 'list',
    [switch]$Fresh,
    [switch]$Background   # start everything hidden and write logs to the temp folder
)

$root = $PSScriptRoot
$work = Join-Path $env:TEMP 'wipro-lab'
New-Item -ItemType Directory -Force $work | Out-Null
$pidFile = Join-Path $work 'started.txt'
$script:reserved = @()
$dbPort = 3306
if ($env:DB_PORT) { $dbPort = [int]$env:DB_PORT }
# set KAFKA_PORT to start a separate broker instead of using the one on 9092
$kafkaPort = 9092
if ($env:KAFKA_PORT) { $kafkaPort = [int]$env:KAFKA_PORT }

$serviceDbs = 'student_service_db', 'course_service_db', 'marks_service_db'

# ---------------------------------------------------------------- helpers
function Test-Port([int]$port) {
    $listeners = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
    return @($listeners | Where-Object { $_.Port -eq $port }).Count -gt 0
}

# the usual port, or another one when something else on this computer is using it
function Get-Port([int]$preferred) {
    $port = $preferred
    if ((Test-Port $port) -or ($script:reserved -contains $port)) { $port = $preferred + 10000 }
    while ((Test-Port $port) -or ($script:reserved -contains $port)) { $port++ }
    if ($port -ne $preferred) { Write-Host "Port $preferred is in use, using $port" -ForegroundColor Yellow }
    $script:reserved += $port
    return $port
}

function Stop-Lab {
    if (-not (Test-Path $pidFile)) { return }
    foreach ($line in Get-Content $pidFile) {
        $id, $ticks, $name = $line -split ' ', 3
        $process = Get-Process -Id $id -ErrorAction SilentlyContinue
        # the start time check makes sure the id was not reused by another program
        if ($process -and $process.StartTime.Ticks -eq [long]$ticks) {
            taskkill /PID $id /T /F | Out-Null
            Write-Host "Stopped $name"
        }
    }
    Remove-Item $pidFile
    Start-Sleep 2
    Remove-Item -Recurse -Force (Join-Path $work 'kafka-data') -ErrorAction SilentlyContinue
}

function Start-Part($name, $dir, $command) {
    if ($Background) {
        $log = Join-Path $work "$name.log"
        $process = Start-Process powershell -ArgumentList '-NoProfile', '-Command', $command -WorkingDirectory $dir `
            -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru
    } else {
        $process = Start-Process powershell -ArgumentList '-NoExit', '-NoProfile', '-Command',
            "`$host.UI.RawUI.WindowTitle='$name'; $command" -WorkingDirectory $dir -PassThru
    }
    Add-Content $pidFile "$($process.Id) $($process.StartTime.Ticks) $name"
    return $process
}

function Wait-Port([int]$port, $name, $process) {
    Write-Host "Waiting for $name on port $port ..."
    for ($i = 0; $i -lt 180; $i++) {
        if (Test-Port $port) { return }
        if ($process.HasExited) { break }
        Start-Sleep 1
    }
    throw "$name did not start. Look at its window (or $work\$name.log), then run .\run.ps1 stop"
}

# the last part of a day: runs in this window so that Ctrl+C stops it
function Start-Main($name, $dir, $command, [int]$port, $url) {
    if ($Background) {
        $process = Start-Part $name $dir $command
        Wait-Port $port $name $process
        Write-Host "READY $url"
        return
    }
    Write-Host "`nOpen $url once it has started. Ctrl+C stops it.`n" -ForegroundColor Green
    Push-Location $dir
    try { Invoke-Expression $command } finally { Pop-Location }
}

function Quote($text) { return "'" + ($text -replace "'", "''") + "'" }

function Build-Jar($dir) {
    Write-Host "Building $(Split-Path $dir -Leaf) ..."
    Push-Location $dir
    try {
        mvn -q -B -DskipTests package | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Maven build failed in $dir" }
    } finally { Pop-Location }
}

function Get-JarCommand($dir, [string[]]$options) {
    $jar = (Get-ChildItem (Join-Path $dir 'target\*.jar') | Select-Object -First 1).FullName
    $arguments = ($options | ForEach-Object { Quote $_ }) -join ' '
    return "& java -Xmx200m -XX:+UseSerialGC -XX:TieredStopAtLevel=1 -jar $(Quote $jar) $arguments"
}

# ---------------------------------------------------------------- MySQL
function Get-MySqlClient {
    $found = Get-Command mysql.exe -ErrorAction SilentlyContinue
    if ($found) { return $found.Source }
    $usual = Get-ChildItem 'C:\Program Files\MySQL\MySQL Server*\bin\mysql.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($usual) { return $usual.FullName }
    return $null
}

function Invoke-Sql($sql) {
    $user = 'root'
    if ($env:DB_USERNAME) { $user = $env:DB_USERNAME }
    $env:MYSQL_PWD = $env:DB_PASSWORD
    & (Get-MySqlClient) --host=127.0.0.1 --port=$dbPort --user=$user -e $sql | Out-Null
    $code = $LASTEXITCODE
    Remove-Item Env:\MYSQL_PWD
    return $code
}

function Assert-MySql([string[]]$databases) {
    if (-not (Test-Port $dbPort)) { throw "MySQL is not running on port $dbPort. Start the MySQL80 service first." }
    if (-not $env:DB_PASSWORD) {
        # asked once per terminal, kept only in memory
        $secure = Read-Host 'MySQL password' -AsSecureString
        $env:DB_PASSWORD = (New-Object System.Net.NetworkCredential('', $secure)).Password
    }
    if (Get-MySqlClient) {
        if ((Invoke-Sql 'SELECT 1') -ne 0) {
            Remove-Item Env:\DB_PASSWORD
            throw 'MySQL did not accept the user name or password.'
        }
        if ($Fresh) {
            Write-Host "This permanently deletes these databases: $($databases -join ', ')" -ForegroundColor Yellow
            if ((Read-Host 'Type yes to continue') -ne 'yes') { throw 'Nothing was deleted.' }
            foreach ($name in $databases) { Invoke-Sql "DROP DATABASE IF EXISTS $name" | Out-Null }
        }
    }
}

# ---------------------------------------------------------------- Kafka
function Start-Kafka {
    if ($kafkaPort -ne 9092) { $env:SPRING_KAFKA_BOOTSTRAP_SERVERS = "localhost:$kafkaPort" }
    if (Test-Port $kafkaPort) {
        Write-Host "Using the Kafka that is already running on port $kafkaPort"
        return
    }
    $lib = Join-Path $work 'kafka-lib'
    if (-not (Test-Path (Join-Path $lib 'kafka_2.13-3.8.1.jar'))) {
        Write-Host 'Downloading Apache Kafka (first time only) ...'
        mvn -q -B -f "$root\tools\kafka\pom.xml" dependency:copy-dependencies "-DoutputDirectory=$lib" | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Could not download Kafka' }
    }
    # start with empty data every time, a stopped broker on Windows often cannot reuse it
    $data = Join-Path $work 'kafka-data'
    if (Test-Path $data) { Remove-Item -Recurse -Force $data }
    $config = Join-Path $work 'kafka.properties'
    (Get-Content "$root\tools\kafka\server.properties") -replace 'LOG_DIR', ($data -replace '\\', '/') `
        -replace '9092', $kafkaPort -replace '9093', ($kafkaPort + 1) |
        Set-Content $config -Encoding ascii
    $log4j = ([System.Uri](Join-Path $root 'tools\kafka\log4j.properties')).AbsoluteUri
    $id = java "-Dlog4j.configuration=$log4j" -cp "$lib\*" kafka.tools.StorageTool random-uuid | Select-Object -Last 1
    java "-Dlog4j.configuration=$log4j" -cp "$lib\*" kafka.tools.StorageTool format -t $id -c $config | Out-Null
    $process = Start-Part 'kafka' $work "& java -Xmx384m $(Quote "-Dlog4j.configuration=$log4j") -cp $(Quote "$lib\*") kafka.Kafka $(Quote $config)"
    Wait-Port $kafkaPort 'kafka' $process
}

# ---------------------------------------------------------------- Spring Boot
function Start-SpringApp($folder, $path) {
    $dir = Join-Path $root $folder
    Build-Jar $dir
    $port = Get-Port 8080
    Start-Main 'spring-app' $dir (Get-JarCommand $dir @("--server.port=$port")) $port "http://localhost:$port$path"
}

# several services: each gets its own window
function Start-Stack($folder, [switch]$NoEureka) {
    $base = Join-Path $root $folder
    $names = @()
    if (-not $NoEureka) { $names += 'eureka-server' }
    $names += 'course-service', 'marks-service', 'student-service'
    if (Test-Path (Join-Path $base 'api-gateway')) { $names += 'api-gateway' }
    foreach ($name in $names) { Build-Jar (Join-Path $base $name) }

    $usual = @{ 'eureka-server' = 8761; 'student-service' = 8081; 'course-service' = 8082; 'marks-service' = 8083; 'api-gateway' = 8080 }
    $urls = [ordered]@{}
    $eureka = $null
    foreach ($name in $names) {
        $port = Get-Port $usual[$name]
        $options = @("--server.port=$port")
        if ($name -eq 'eureka-server') { $eureka = $port }
        elseif ($eureka) { $options += "--eureka.client.service-url.defaultZone=http://localhost:$eureka/eureka" }
        $dir = Join-Path $base $name
        $process = Start-Part $name $dir (Get-JarCommand $dir $options)
        Wait-Port $port $name $process
        $urls[$name] = "http://localhost:$port"
    }
    if (-not $NoEureka) {
        Write-Host 'Giving the services a few seconds to find each other ...'
        Start-Sleep 20
    }
    Write-Host ''
    $urls.GetEnumerator() | ForEach-Object { Write-Host ('  {0,-16} {1}' -f $_.Key, $_.Value) }
    if ($urls.Contains('api-gateway')) { $script:gatewayUrl = $urls['api-gateway'] }
}

# ---------------------------------------------------------------- React, Angular, TypeScript
function Install-Packages($dir) {
    if (Test-Path (Join-Path $dir 'node_modules')) { return }
    Write-Host "Installing packages in $(Split-Path $dir -Leaf) (first time only) ..."
    Push-Location $dir
    try {
        npm.cmd install --no-audit --no-fund | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "npm install failed in $dir" }
    } finally { Pop-Location }
}

function Start-React($folder, $apiUrl) {
    $dir = Join-Path $root $folder
    Install-Packages $dir
    $port = Get-Port 5173
    if ($apiUrl) { $env:API_TARGET = $apiUrl }
    Start-Main 'react' $dir "& node node_modules\vite\bin\vite.js --port $port --strictPort" $port "http://localhost:$port"
}

function Start-Angular($folder, $apiUrl) {
    $dir = Join-Path $root $folder
    Install-Packages $dir
    $port = Get-Port 4200
    $command = "& node node_modules\@angular\cli\bin\ng.js serve --port $port"
    if ($apiUrl) {
        $proxy = Join-Path $work 'proxy.conf.json'
        (Get-Content (Join-Path $dir 'proxy.conf.json')) -replace 'http://localhost:8080', $apiUrl |
            Set-Content $proxy -Encoding ascii
        $command += " --proxy-config $(Quote $proxy)"
    }
    Start-Main 'angular' $dir $command $port "http://localhost:$port"
}

# the Spring Boot API used by the React and Angular days
function Start-Backend {
    Assert-MySql 'studentdb_api'
    $dir = Join-Path $root 'Day-06-OpenAPI'
    Build-Jar $dir
    $port = Get-Port 8080
    $process = Start-Part 'backend' $dir (Get-JarCommand $dir @("--server.port=$port"))
    Wait-Port $port 'backend' $process
    return "http://localhost:$port"
}

# ---------------------------------------------------------------- what to run
function Get-DayFolder([int]$number) {
    $found = Get-ChildItem $root -Directory -Filter ('Day-{0:d2}-*' -f $number) | Select-Object -First 1
    if (-not $found) { throw "There is no Day $number. Try .\run.ps1 list" }
    return $found.Name
}

if ($Day -eq 'list') {
    Get-ChildItem $root -Directory -Filter 'Day-*' | ForEach-Object { Write-Host "  .\run.ps1 $([int]$_.Name.Substring(4, 2))`t$($_.Name)" }
    Write-Host "  .\run.ps1 capstone`tCapstone-Project`n  .\run.ps1 stop`t`tstop everything"
    return
}

Stop-Lab
if ($Day -eq 'stop') { return }

if ($Day -eq 'clean') {
    Get-ChildItem $root -Recurse -Directory -Force -Include node_modules, target, dist, .angular -ErrorAction SilentlyContinue |
        Where-Object { Test-Path $_.FullName } |
        ForEach-Object { Write-Host "Removing $($_.FullName)"; Remove-Item -Recurse -Force $_.FullName }
    Remove-Item -Recurse -Force (Join-Path $work 'kafka-lib') -ErrorAction SilentlyContinue
    return
}

if ($Day -eq 'capstone') {
    Assert-MySql $serviceDbs
    Start-Kafka
    Start-Stack 'Capstone-Project'
    Write-Host "`nLogins are listed in Capstone-Project\README.md. Postman baseUrl: $script:gatewayUrl"
    Start-React 'Capstone-Project\frontend' $script:gatewayUrl
    return
}

$number = 0
if (-not [int]::TryParse($Day, [ref]$number)) { throw "Unknown choice '$Day'. Try .\run.ps1 list" }
$folder = Get-DayFolder $number

switch ($number) {
    1 { Start-SpringApp $folder '/students' }
    2 { Assert-MySql 'studentdb'; Start-SpringApp $folder '/students' }
    3 { Assert-MySql 'studentdb_advanced'; Start-SpringApp $folder '/students' }
    4 { Assert-MySql 'studentdb_api'; Start-SpringApp $folder '/students' }
    5 { Push-Location (Join-Path $root $folder); try { mvn -B test } finally { Pop-Location } }
    6 { Assert-MySql 'studentdb_api'; Start-SpringApp $folder '/swagger-ui.html' }
    7 { Assert-MySql 'monolithdb'; Start-SpringApp $folder '/students' }
    8 { Assert-MySql $serviceDbs; Start-Stack $folder -NoEureka }
    { $_ -in 9, 10, 11 } { Assert-MySql $serviceDbs; Start-Stack $folder }
    12 { Assert-MySql $serviceDbs; Start-Kafka; Start-Stack $folder }
    13 { Assert-MySql $serviceDbs; Start-Kafka; Start-Stack "$folder\mini-project" }
    { $_ -in 14..20 } { Start-React $folder }
    21 {
        $node = Join-Path $root "$folder\node-server"
        $basic = Get-Port 3000
        $students = Get-Port 3001
        $first = Start-Part 'node-basic' $node "`$env:PORT=$basic; & node basic-server.js"
        $second = Start-Part 'node-students' $node "`$env:PORT=$students; & node student-server.js"
        Wait-Port $basic 'node-basic' $first
        Wait-Port $students 'node-students' $second
        Write-Host "Node servers: http://localhost:$basic and http://localhost:$students/students"
        Push-Location $node; try { npm.cmd run -s examples } finally { Pop-Location }
        Start-React "$folder\react-app"
    }
    { $_ -in 22, 23 } { $api = Start-Backend; Start-React $folder $api }
    24 {
        $dir = Join-Path $root $folder
        Install-Packages $dir
        Push-Location $dir; try { npm.cmd start --silent } finally { Pop-Location }
    }
    { $_ -in 25..30 } { Start-Angular $folder }
    { $_ -in 31..33 } { $api = Start-Backend; Start-Angular $folder $api }
}
