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
Click 335 116                    # Body
$word = -join [char[]](0x65E5, 0x672C, 0x8A9E, 0x20, 0xE9)
Set-Clipboard "{`"pasted`": `"$word`", `"n`": 1}"
Click 400 300; Keys '^v'; Keys ' '
Keys '^{ENTER}'; Start-Sleep 3
Shot post
$got = Reply
if ($got -notmatch '"method": "POST"') { Fail 'picking POST' }
if (!$got.Contains($word)) { Fail 'pasting a body' }

Click 190 28; Start-Sleep 8      # Import
Shot dialog
Keys "$PSScriptRoot\collection.json"; Keys '{ENTER}'; Start-Sleep 4
Shot import
Get-ChildItem $box | ForEach-Object Name
if (!(Test-Path "$box\Users - Add.http") -or !(Test-Path "$box\Teapot.http")) { Fail 'importing' }

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 190 28; Start-Sleep 5
Keys "$PSScriptRoot\bruno\opencollection.yml"; Keys '{ENTER}'; Start-Sleep 4
Shot bruno
[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 604 218; Start-Sleep 1     # The Local environment
Shot bruno-done
if (!(Test-Path "$box\Ping.http")) { Fail 'importing from Bruno' }
$ping = Get-Content -Raw "$box\Ping.http"; $ping
if (!$ping.Contains('GET http://localhost:8765/ping') -or !$ping.Contains('Bearer abc')) { Fail 'filling in the environment' }

Click 190 28; Start-Sleep 5
Keys "$PSScriptRoot\bru\bruno.json"; Keys '{ENTER}'; Start-Sleep 4
Shot bru
if (!(Test-Path "$box\Old ping.http")) { Fail 'importing .bru files' }

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 190 28; Start-Sleep 5
Keys "$PSScriptRoot\postman-backup.zip"; Keys '{ENTER}'; Start-Sleep 4
Shot backup
[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 604 218; Start-Sleep 1     # The Local environment
Shot backup-done
if (!(Test-Path "$box\Billing - Pay.http") -or !(Select-String -Quiet 'GET http://localhost:8765/users' "$box\Shop - Users - List.http")) { Fail 'importing a Postman backup' }

[void][Win]::SetForegroundWindow($p.MainWindowHandle)
Click 600 66; Keys '{END}'; Keys '?changed=1'
Keys '%{F4}'; Start-Sleep 3
if (!$p.HasExited) { Fail 'closing' }
if (!(Select-String -Quiet 'changed=1' "$box\*.http")) { Fail 'saving on close' }
'RESULT everything worked'
