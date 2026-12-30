# Starts the three servers for the gRPC tests, and gives their processes. Needs Go.
$server = "$env:TEMP\transfuse-grpc-server.exe"
Push-Location $PSScriptRoot
go build -o $server .
$built = !$LASTEXITCODE
Pop-Location
if (!$built) { throw 'The gRPC servers were not built' }
# They read the .proto files from the folder they start in.
$how = @{ PassThru = $true; WindowStyle = 'Hidden'; WorkingDirectory = $PSScriptRoot }
Start-Process $server @how
foreach ($kind in 'old', 'mute') { Start-Process $server $kind @how }
foreach ($port in 8771..8774) {
    $up = $false
    foreach ($try in 1..50) { try { (New-Object Net.Sockets.TcpClient '127.0.0.1', $port).Close(); $up = $true; break } catch { Start-Sleep -Milliseconds 200 } }
    if (!$up) { throw "No gRPC server on port $port" }
}
