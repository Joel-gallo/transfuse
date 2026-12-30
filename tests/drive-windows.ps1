# Uses the app like a person would, beside tests/server.py.
param([string]$App, [string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Win {
    public struct P { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr w, ref P p);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr w);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
[void][Win]::SetProcessDPIAware()
$version = [regex]::Match((Get-Content -Raw src/mcp.blood), '"version":"(.+?)"').Groups[1].Value
$shown = (Get-Item $App).VersionInfo.ProductVersion
if ($shown -ne $version) { throw "FAILED: Windows shows version $shown, not $version" }
[Drawing.Icon]::ExtractAssociatedIcon($App).ToBitmap().Save("$Out-icon.png")
$box = "$HOME\Transfuse"
$p = Start-Process $App -PassThru
Start-Sleep 6
$p.Refresh()

function Shot($name) {
    $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    $i = New-Object Drawing.Bitmap $b.Width, $b.Height
    [Drawing.Graphics]::FromImage($i).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
    $i.Save("$Out-$name.png")
}
function Fail($what) { Shot failed; throw "FAILED: $what" }
function Click($x, $y) {
    $at = New-Object Win+P; $at.X = $x; $at.Y = $y
    [void][Win]::ClientToScreen($p.MainWindowHandle, [ref]$at)
    [void][Win]::SetCursorPos($at.X, $at.Y); Start-Sleep -Milliseconds 200
    [Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
    [Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 500
}
function Keys($k) { [Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds 500 }
function Reply { Click 800 400; Keys '^a'; Keys '^c'; Get-Clipboard -Raw }
function Memory {
    (Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess=$($p.Id)").WorkingSetPrivate / 1KB
}

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
"RESULT memory idle: $(Memory) KB"
Click 600 66; Keys 'localhost:8765/users'; Keys '{ENTER}'; Start-Sleep 3
Shot reply
"RESULT memory with a reply: $(Memory) KB"
if ((Reply) -notmatch 'Ada Lovelace') { Fail 'copying a reply' }

Click 80 28                      # New request
Click 600 66; Keys 'localhost:8765/x'
Click 300 66; Click 300 134      # POST, from the menu
Click 396 116                    # Body
$word = -join [char[]](0x65E5, 0x672C, 0x8A9E, 0x20, 0xE9)
Set-Clipboard "{`"pasted`": `"$word`", `"n`": 1}"
Click 400 300; Keys '^v'; Keys ' '
Keys '^{ENTER}'; Start-Sleep 3
Shot post
$got = Reply
if ($got -notmatch '"method": "POST"') { Fail 'picking POST' }
if (!$got.Contains($word)) { Fail 'pasting a body' }

Click 80 28                      # A request that signs in through the browser
Click 600 66; Keys 'localhost:8765/mine'
Click 331 116                    # Headers
Set-Clipboard 'Authorization: OAuth2 grant=authorization_code token_url=http://localhost:8765/oauth/token auth_url=http://localhost:8765/oauth/authorize client_id=me'
Click 400 300; Keys '^v'
Click 456 116; Shot auth         # Auth
Click 600 66; Keys '{ENTER}'
foreach ($i in 1..30) { if (Test-Path "$box\.tokens") { break }; Start-Sleep 1 }
Start-Sleep 2
Shot browser
Get-Process msedge, chrome, firefox -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep 1
[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Shot signed-in
if (!(Reply).Contains('Bearer authorization_code-1')) { Fail 'signing in through the browser' }

Click 80 28                      # A form with a file
Click 600 66; Keys 'localhost:8765/upload'
Click 300 66; Click 300 134      # POST
Click 396 116; Click 400 156; Click 400 252   # Body, Form with files
Set-Content -NoNewline -Encoding utf8 "$HOME\my file.txt" 'inside the file'
Click 510 196; Start-Sleep 8
Shot upload-dialog
Keys "$HOME\my file.txt"; Keys '{ENTER}'; Start-Sleep 3
[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 600 66; Keys '{ENTER}'; Start-Sleep 3
Shot uploaded
$got = Reply
if (!$got.Contains('inside the file') -or !$got.Contains('my file.txt')) { Fail 'uploading a file' }
Click 267 116; Click 300 156; Keys 'q'; Click 430 156; Keys 'a b'; Start-Sleep 3   # Query
Shot query
if (!(Get-ChildItem $box -Recurse -Filter *.http | Select-String -Quiet -SimpleMatch '/upload?q=a%20b')) { Fail 'changing the query' }

Click 80 28; Click 600 66        # A pasted curl command
Set-Clipboard "curl 'localhost:8765/pasted' \`n  -H 'X-A: yes' \`n  -d '{`"a`":`n 1}'"
Keys '^v'; Keys '^{ENTER}'; Start-Sleep 3
Shot curl
$got = Reply
if (!$got.Contains('"X-A": "yes"') -or !$got.Contains('{\"a\":\n 1}')) { Fail 'pasting a curl command' }

Click 190 28; Start-Sleep 8      # Import
Shot dialog
Keys "$PSScriptRoot\collection.json"; Keys '{ENTER}'; Start-Sleep 4
Shot import
Get-ChildItem $box | ForEach-Object Name
if (!(Test-Path "$box\Shop\Users\Add.http") -or !(Test-Path "$box\Shop\Teapot.http")) { Fail 'importing' }

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 178 106; Shot run-ask; Click 916 159; Start-Sleep 4   # Runs the Shop folder
Shot run
if (!(curl.exe -s localhost:8765/seen).Contains('"GET /teapot", "POST /users", "GET /users", "GET /seen"')) { Fail 'running a folder' }
Click 800 220; Click 600 66; Keys '{ENTER}'; Start-Sleep 2

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 190 28; Start-Sleep 5
Keys "$PSScriptRoot\bruno\opencollection.yml"; Keys '{ENTER}'; Start-Sleep 4
Shot bruno
if (!(Test-Path "$box\Ward\Ping.http")) { Fail 'importing from Bruno' }
if (!(Get-Content -Raw "$box\Ward\Ping.http").Contains('GET {{host}}/ping') -or !(Get-Content -Raw "$box\Local.env").Contains('token=abc')) { Fail 'keeping the environment' }
[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 100 222; Click 600 66; Keys '{ENTER}'; Start-Sleep 3   # Ping, in the Ward folder
Shot bruno-sent
$got = Reply
if (!$got.Contains('/ping') -or !$got.Contains('Bearer abc')) { Fail 'filling in the environment' }
Click 930 26; Shot envs; Click 930 121   # The Prod environment
if ((Get-Content "$box\.environment") -ne 'Prod') { Fail 'switching the environment' }
Click 516 116; Shot variables
Click 930 26; Click 930 91               # and Local again

Click 190 28; Start-Sleep 5
Keys "$PSScriptRoot\bru\bruno.json"; Keys '{ENTER}'; Start-Sleep 4
Shot bru
if (!(Test-Path "$box\Old\Old ping.http")) { Fail 'importing .bru files' }

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 190 28; Start-Sleep 5
Keys "$PSScriptRoot\postman-backup.zip"; Keys '{ENTER}'; Start-Sleep 4
Shot backup
if (!(Test-Path "$box\Billing\Pay.http") -or !(Select-String -Quiet -SimpleMatch 'GET {{host}}/users' "$box\Shop 2\Users\List.http")) { Fail 'importing a Postman backup' }

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 600 66; Keys '{END}'; Keys '?changed=1'
Keys '%{F4}'; Start-Sleep 3
if (!$p.HasExited) { Fail 'closing' }
if (!(Get-ChildItem $box -Recurse -Filter *.http | Select-String -Quiet 'changed=1')) { Fail 'saving on close' }
'RESULT everything worked'
