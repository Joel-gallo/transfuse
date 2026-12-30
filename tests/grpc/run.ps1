# Starts the three servers for the gRPC tests, and gives their processes. Needs Go.
$server = "$env:TEMP\transfuse-grpc-server.exe"
Push-Location $PSScriptRoot
go build -o $server .
$built = !$LASTEXITCODE
Pop-Location
if (!$built) { throw 'The gRPC servers were not built' }
Start-Process $server -PassThru -WindowStyle Hidden
foreach ($kind in 'old', 'mute') { Start-Process $server $kind -PassThru -WindowStyle Hidden }
Start-Sleep 2
