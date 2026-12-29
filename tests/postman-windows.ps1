# Measures Postman on this machine: its size, and its memory on the first screen.
param([string]$Out)
$ErrorActionPreference = 'Stop'
Get-Process Transfuse -ErrorAction Ignore | Stop-Process
$setup = "$env:RUNNER_TEMP\postman.exe"
curl.exe -fsSL https://dl.pstmn.io/download/latest/win64 -o $setup
Start-Process $setup '-s'
$home_ = "$env:LOCALAPPDATA\Postman"
$start = "$home_\Postman.exe"
for ($i = 0; $i -lt 60 -and !(Test-Path $start); $i++) { Start-Sleep 3 }
Start-Sleep 20
if (!(Get-Process Postman -ErrorAction Ignore)) { Start-Process $start }
Start-Sleep 45
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [Windows.Forms.Screen]::PrimaryScreen.Bounds
$i = New-Object Drawing.Bitmap $b.Width, $b.Height
[Drawing.Graphics]::FromImage($i).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
$i.Save("$Out-postman.png")
$all = @(Get-CimInstance Win32_PerfRawData_PerfProc_Process | Where-Object Name -like 'Postman*')
$app = Get-ChildItem $home_ -Directory -Filter 'app-*' | Select-Object -First 1
$size = (Get-ChildItem $app.FullName -Recurse -File | Measure-Object Length -Sum).Sum
"RESULT Postman version: $($app.Name), download: $((Get-Item $setup).Length) bytes, installed: $([int]($size / 1KB)) KB"
"RESULT Postman memory idle: $(($all | Measure-Object WorkingSetPrivate -Sum).Sum / 1KB) KB in $($all.Count) processes"
Get-Process Postman* | Stop-Process -Force
