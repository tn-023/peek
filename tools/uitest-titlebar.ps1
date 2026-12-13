# Prueft die Titelleiste am echten Fenster: Treffer (WM_NCHITTEST), die drei Fensterknoepfe mit echten Mausklicks
# (normal und maximiert), Doppelklick, Verschieben, Systemmenue; dazu Bildschirmfotos. -Native: mit der Titelleiste
# von Windows (Vergleich). Ergebnis: Protokoll und Bilder in -Out; Fehler werden gezaehlt und am Ende gemeldet.
param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Root,
    [Parameter(Mandatory = $true)][string]$Out,
    [switch]$Native
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class W {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "FindWindowW")] public static extern IntPtr FindDialog(string cls, IntPtr title);
    [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr dlg, int id);
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint f, UIntPtr e);
    [DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out RECT r, int s);
    public static int Hit(IntPtr h, int x, int y) {
        return (int)SendMessageW(h, 0x0084, IntPtr.Zero, (IntPtr)(((y & 0xFFFF) << 16) | (x & 0xFFFF)));
    }
}
"@
[W]::SetProcessDPIAware() | Out-Null
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$tag = if ($Native) { 'native' } else { 'eigen' }
$script:fail = 0
function Log([string]$s) { Write-Host $s; Add-Content -Path (Join-Path $Out "$tag.log") -Value $s }
function Check([string]$what, [bool]$ok) {
    if ($ok) { Log "  OK    $what" } else { Log "  FEHLER $what"; $script:fail++ }
}
function Frame($h) {   # sichtbare Fensterflaeche (ohne Schatten)
    $r = New-Object W+RECT
    if ([W]::DwmGetWindowAttribute($h, 9, [ref]$r, 16) -ne 0) { [W]::GetWindowRect($h, [ref]$r) | Out-Null }
    return $r
}
function Shot($h, [string]$name, [int]$extra = 0) {
    $r = Frame $h
    $x = [Math]::Max(0, $r.Left - $extra); $y = [Math]::Max(0, $r.Top - $extra)
    $w = $r.Right - $r.Left + 2 * $extra; $hh = $r.Bottom - $r.Top + 2 * $extra
    $bmp = New-Object System.Drawing.Bitmap($w, $hh)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $hh)))
    $g.Dispose()
    $bmp.Save((Join-Path $Out "$tag-$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}
function MouseTo([int]$x, [int]$y) {   # wie eine echte Maus: in kleinen Schritten ans Ziel
    foreach ($d in 24, 16, 9, 4, 1, 0) { [W]::SetCursorPos($x - $d, $y + [int]($d / 4)) | Out-Null; [W]::mouse_event(1, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 35 }
    Start-Sleep -Milliseconds 200
}
function Click([int]$x, [int]$y, [switch]$Right, [switch]$Double) {
    MouseTo $x $y
    $down = if ($Right) { 8 } else { 2 }; $up = if ($Right) { 16 } else { 4 }
    [W]::mouse_event($down, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 70
    [W]::mouse_event($up, 0, 0, 0, [UIntPtr]::Zero)
    if ($Double) {
        Start-Sleep -Milliseconds 90
        [W]::mouse_event($down, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 70
        [W]::mouse_event($up, 0, 0, 0, [UIntPtr]::Zero)
    }
    Start-Sleep -Milliseconds 900
}
function Key([byte]$vk) { [W]::keybd_event($vk, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [W]::keybd_event($vk, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 700 }
$names = @{ 0 = '.'; 1 = 'c'; 2 = 'T'; 3 = 'S'; 8 = 'm'; 9 = 'X'; 12 = '^'; 13 = '<'; 14 = '>'; 20 = 'Q'; 10 = '['; 11 = ']'; 15 = '_' }
function Probe($h, [string]$label) {
    # Zeichen: T Titel, S Systemmenue, m Minimieren, X Maximieren, Q Schliessen, ^ oberer Rand, < > Ecken, c Client
    $r = Frame $h
    $wr = New-Object W+RECT; [W]::GetWindowRect($h, [ref]$wr) | Out-Null
    $cr = New-Object W+RECT; [W]::GetClientRect($h, [ref]$cr) | Out-Null
    $o = New-Object W+POINT; [W]::ClientToScreen($h, [ref]$o) | Out-Null
    $b = New-Object W+RECT; $hr = [W]::DwmGetWindowAttribute($h, 5, [ref]$b, 16)
    Log "$label : sichtbar $($r.Left),$($r.Top)-$($r.Right),$($r.Bottom)  Fenster $($wr.Left),$($wr.Top)-$($wr.Right),$($wr.Bottom)  Client ab $($o.X),$($o.Y) Groesse $($cr.Right)x$($cr.Bottom)  maximiert=$([W]::IsZoomed($h))"
    Log "  Knopfbereich laut DWM (hr=$hr, fensterbezogen): $($b.Left),$($b.Top)-$($b.Right),$($b.Bottom)"
    foreach ($dy in 0, 2, 5, 9, 14, 19, 24, 28, 31, 35, 44) {
        $y = [Math]::Max($r.Top, 0) + $dy
        $left = ''; foreach ($dx in 2, 10, 18, 24, 30, 40, 80, 200) { $c = [W]::Hit($h, $r.Left + $dx, $y); $left += $(if ($names.ContainsKey($c)) { $names[$c] } else { "($c)" }) }
        $right = ''; for ($dx = 168; $dx -ge 2; $dx -= 6) { $c = [W]::Hit($h, $r.Right - $dx, $y); $right += $(if ($names.ContainsKey($c)) { $names[$c] } else { "($c)" }) }
        Log ("  y+{0,2}: links {1}   rechts {2}" -f $dy, $left, $right)
    }
}
function Start-Peek([string[]]$arguments, [string]$theme = 'dark') {
    Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $env:LOCALAPPDATA 'peek\einstellungen.dat')
    $all = $arguments + '--lang=de' + "--theme=$theme"
    if ($Native) { $all += '--native-frame' }
    $p = Start-Process -FilePath $Exe -ArgumentList $all -PassThru
    $deadline = (Get-Date).AddSeconds(25)
    while ($p.MainWindowHandle -eq [IntPtr]::Zero -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300; $p.Refresh() }
    if ($p.MainWindowHandle -eq [IntPtr]::Zero) { throw 'kein Fenster' }
    [W]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
    Start-Sleep -Seconds 5
    return $p
}
# Mitte der drei Knoepfe (46 breit) ab der rechten sichtbaren Kante, 15 Pixel unter der sichtbaren Oberkante
function Btn($h, [int]$i) { $r = Frame $h; return @(($r.Right - 23 - 46 * (2 - $i)), ([Math]::Max($r.Top, 0) + 15)) }

try { Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop } catch { Write-Host "Aufloesung nicht aenderbar: $_" }
$screen = [System.Windows.Forms.Screen]::PrimaryScreen
Log "== $tag == Bildschirm $($screen.Bounds.Width)x$($screen.Bounds.Height), Arbeitsbereich $($screen.WorkingArea.Width)x$($screen.WorkingArea.Height)"

function ShotTop($h, [string]$name) {   # nur die oberen 60 Pixel rechts (600 breit)
    $r = Frame $h
    $bmp = New-Object System.Drawing.Bitmap(600, 60)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.Right - 600, [Math]::Max($r.Top, 0), 0, 0, (New-Object System.Drawing.Size(600, 60)))
    $g.Dispose()
    $bmp.Save((Join-Path $Out "$tag-$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}
# aktiv und im Hintergrund (inaktiv, Titel blasser), dunkel und hell
function ShotLeft($h, [string]$name) {
    $r = Frame $h
    $bmp = New-Object System.Drawing.Bitmap(400, 40); $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.Left, $r.Top, 0, 0, (New-Object System.Drawing.Size(400, 40))); $g.Dispose()
    $bmp.Save((Join-Path $Out "$tag-$name.png"), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}
foreach ($theme in 'dark', 'light') {
    $p = Start-Peek @("`"$Root`"", '--view=grid', '--size=1000x680') $theme
    $h = $p.MainWindowHandle
    ShotLeft $h "aktiv-$theme-links"; ShotTop $h "aktiv-$theme-rechts"
    $c = Btn $h 1; MouseTo $c[0] $c[1]; Start-Sleep -Milliseconds 900; ShotTop $h "ueber-max-$theme"
    $r = Frame $h; MouseTo ($r.Left + 300) ($r.Top + 300)
    $np = Start-Process -FilePath notepad.exe -PassThru
    Start-Sleep -Seconds 3
    ShotLeft $h "inaktiv-$theme-links"
    Stop-Process $np -Force -ErrorAction SilentlyContinue
    Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Stop-Process $p -Force
    Start-Sleep -Seconds 1
}

# ---- 1. Ordneransicht, nicht maximiert
$p = Start-Peek @("`"$Root`"", '--view=grid', '--size=1000x680')
$h = $p.MainWindowHandle
Shot $h 'normal' 12
Probe $h 'normal'
$r = Frame $h
$c = Btn $h 1; MouseTo $c[0] $c[1]; Start-Sleep -Milliseconds 1200; Shot $h 'normal-ueber-max' 12
$c = Btn $h 2; MouseTo $c[0] $c[1]; Start-Sleep -Milliseconds 600; Shot $h 'normal-ueber-schliessen' 12
$c = Btn $h 0; MouseTo $c[0] $c[1]; Start-Sleep -Milliseconds 600; Shot $h 'normal-ueber-min' 12
MouseTo ($r.Left + 400) ($r.Top + 300)

Log 'Titelleiste, nicht maximiert:'
$c = Btn $h 1; Click $c[0] $c[1]
Check 'Klick auf Maximieren maximiert' ([W]::IsZoomed($h))
Shot $h 'maximiert'
Probe $h 'maximiert'
$c = Btn $h 1; MouseTo $c[0] $c[1]; Start-Sleep -Milliseconds 1200; Shot $h 'maximiert-ueber-max'
$c = Btn $h 2; MouseTo $c[0] $c[1]; Start-Sleep -Milliseconds 600; Shot $h 'maximiert-ueber-schliessen'
$c = Btn $h 1; Click $c[0] $c[1]
Check 'Klick auf Wiederherstellen (maximiert) stellt wieder her' (-not [W]::IsZoomed($h))
if ([W]::IsZoomed($h)) { [W]::ShowWindow($h, 9) | Out-Null; Start-Sleep -Seconds 1 }
$r = Frame $h
Click ($r.Left + 500) ($r.Top + 15) -Double
Check 'Doppelklick auf die Titelleiste maximiert' ([W]::IsZoomed($h))
$r = Frame $h
Click ($r.Left + 500) ([Math]::Max($r.Top, 0) + 12) -Double
Check 'Doppelklick auf die Titelleiste (maximiert) stellt wieder her' (-not [W]::IsZoomed($h))
if ([W]::IsZoomed($h)) { [W]::ShowWindow($h, 9) | Out-Null; Start-Sleep -Seconds 1 }
$c = Btn $h 0; Click $c[0] $c[1]
Check 'Klick auf Minimieren minimiert' ([W]::IsIconic($h))
[W]::ShowWindow($h, 9) | Out-Null; Start-Sleep -Seconds 1; [W]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Seconds 1
# verschieben
$r = Frame $h
MouseTo ($r.Left + 500) ($r.Top + 15)
[W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 120
for ($i = 1; $i -le 10; $i++) { [W]::SetCursorPos($r.Left + 500 + 8 * $i, $r.Top + 15 + 5 * $i) | Out-Null; [W]::mouse_event(1, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 }
[W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 800
$r2 = Frame $h
Check "Ziehen an der Titelleiste verschiebt das Fenster (um $($r2.Left - $r.Left),$($r2.Top - $r.Top))" (($r2.Left - $r.Left) -ge 60 -and ($r2.Top - $r.Top) -ge 30)
# Systemmenue: Klick auf das Symbol, Rechtsklick auf die Titelleiste
$r = Frame $h
Click ($r.Left + 14) ($r.Top + 15); Shot $h 'systemmenue-symbol' 12; Key 0x1B
# Alt+Leertaste
[W]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [W]::keybd_event(0x20, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
[W]::keybd_event(0x20, 0, 2, [UIntPtr]::Zero); [W]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 900
Shot $h 'systemmenue-alt-leer' 12; Key 0x1B
# Doppelklick auf das Symbol schliesst (danach neu starten)
Click ($r.Left + 14) ($r.Top + 15) -Double; Start-Sleep -Seconds 2; $p.Refresh()
Check 'Doppelklick auf das Symbol schliesst das Fenster' ($p.HasExited)
if (-not $p.HasExited) { Key 0x1B; Stop-Process $p -Force }
$p = Start-Peek @("`"$Root`"", '--view=grid', '--size=1000x680')
$h = $p.MainWindowHandle
$r = Frame $h
Click ($r.Left + 500) ($r.Top + 15) -Right; Shot $h 'systemmenue-rechtsklick' 12; Key 0x1B
# Klick in den Inhalt direkt unter der Titelleiste darf das Fenster nicht verschieben oder schliessen
Click ($r.Left + 600) ($r.Top + 200)
Check 'Fenster nach Klick in den Inhalt noch da' ([W]::IsWindow($h) -and -not $p.HasExited)
Shot $h 'normal-nachher' 12

Log 'Titelleiste, maximiert:'
$c = Btn $h 1; Click $c[0] $c[1]
Check 'maximiert' ([W]::IsZoomed($h))
# Vollbild (F11) aus dem maximierten Fenster und zurueck: der Inhalt bleibt an derselben Stelle
$o1 = New-Object W+POINT; [W]::ClientToScreen($h, [ref]$o1) | Out-Null
Shot $h 'maximiert-vor-vollbild'
Key 0x7A; Start-Sleep -Seconds 1
Probe $h 'Vollbild (F11) aus dem maximierten Fenster'
$o2 = New-Object W+POINT; [W]::ClientToScreen($h, [ref]$o2) | Out-Null
$bmp = New-Object System.Drawing.Bitmap($screen.Bounds.Width, $screen.Bounds.Height); $g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen(0, 0, 0, 0, $bmp.Size); $g.Dispose(); $bmp.Save((Join-Path $Out "$tag-vollbild.png"), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
Key 0x7A; Start-Sleep -Seconds 1
Probe $h 'zurueck aus dem Vollbild'
$o3 = New-Object W+POINT; [W]::ClientToScreen($h, [ref]$o3) | Out-Null
Shot $h 'maximiert-nach-vollbild'
Log "  Client-Ursprung: maximiert $($o1.X),$($o1.Y)  Vollbild $($o2.X),$($o2.Y)  danach $($o3.X),$($o3.Y)"
Check 'nach dem Vollbild wieder maximiert' ([W]::IsZoomed($h))
if (-not $Native) { Check 'Client-Ursprung im Vollbild wie maximiert (kein Verrutschen)' ($o1.X -eq $o2.X -and $o1.Y -eq $o2.Y -and $o1.X -eq $o3.X -and $o1.Y -eq $o3.Y) }
$c = Btn $h 0; Click $c[0] $c[1]
Check 'Klick auf Minimieren (maximiert) minimiert' ([W]::IsIconic($h))
[W]::ShowWindow($h, 9) | Out-Null; Start-Sleep -Seconds 1; [W]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Seconds 1
Check 'nach dem Wiederherstellen wieder maximiert' ([W]::IsZoomed($h))
# ganz oben rechts in der Ecke (Bildschirmrand): Schliessen muss auch dort treffen
$r = Frame $h
Click ($screen.Bounds.Right - 2) 1
$p.Refresh(); Start-Sleep -Seconds 2; $p.Refresh()
Check 'Klick in die Bildschirmecke oben rechts (maximiert) schliesst' ($p.HasExited)
if (-not $p.HasExited) { $c = Btn $h 2; Click $c[0] $c[1]; Start-Sleep -Seconds 2; $p.Refresh(); Check 'Klick auf Schliessen (maximiert) schliesst' ($p.HasExited) }
if (-not $p.HasExited) { Stop-Process $p -Force }

# ---- 2. Schliessen im nicht maximierten Fenster
$p = Start-Peek @("`"$Root`"", '--view=list', '--size=1000x680')
$h = $p.MainWindowHandle
Shot $h 'liste' 12
$c = Btn $h 2; Click $c[0] $c[1]; Start-Sleep -Seconds 2; $p.Refresh()
Check 'Klick auf Schliessen schliesst' ($p.HasExited)
if (-not $p.HasExited) { Stop-Process $p -Force }

# ---- weitere Ansichten (nur Bilder): Wolke, Zeitleiste, maximierte Liste
foreach ($v in 'cloud', 'timeline') {
    $p = Start-Peek @("`"$Root`"", "--view=$v", '--size=1000x680')
    Start-Sleep -Seconds 3
    Shot $p.MainWindowHandle "ansicht-$v" 12
    Stop-Process $p -Force
}

# ---- 3. Einstellungen und Bildbetrachter: Titelleiste bzw. Bild bis oben, danach wieder Titelleiste
$p = Start-Peek @("`"$Root`"", '--settings', '--size=1000x680')
Shot $p.MainWindowHandle 'einstellungen' 12
Probe $p.MainWindowHandle 'einstellungen'
Stop-Process $p -Force
$img = Get-ChildItem -Path $Root -File | Where-Object { $_.Extension -in '.jpg', '.png' } | Select-Object -First 1
if ($img) {
    $p = Start-Peek @("`"--viewer=$($img.FullName)`"", '--size=1000x680')
    $h = $p.MainWindowHandle
    $before = Frame $h
    Shot $h 'betrachter' 12
    Probe $h 'betrachter'
    Key 0x1B
    Start-Sleep -Seconds 2
    $after = Frame $h
    Shot $h 'betrachter-geschlossen' 12
    Probe $h 'nach dem Betrachter'
    Check 'Fensterlage beim Schliessen des Betrachters unveraendert' ($before.Left -eq $after.Left -and $before.Top -eq $after.Top -and $before.Right -eq $after.Right -and $before.Bottom -eq $after.Bottom)
    # dasselbe maximiert: Bild oeffnen (Eingabetaste), Client-Flaeche darf sich nicht aendern
    [W]::ShowWindow($h, 3) | Out-Null; Start-Sleep -Seconds 2
    $c1 = New-Object W+RECT; [W]::GetClientRect($h, [ref]$c1) | Out-Null; $q1 = New-Object W+POINT; [W]::ClientToScreen($h, [ref]$q1) | Out-Null
    Shot $h 'maximiert-ordner'
    Key 0x0D; Start-Sleep -Seconds 2
    $c2 = New-Object W+RECT; [W]::GetClientRect($h, [ref]$c2) | Out-Null; $q2 = New-Object W+POINT; [W]::ClientToScreen($h, [ref]$q2) | Out-Null
    Shot $h 'maximiert-betrachter'
    Probe $h 'Betrachter maximiert'
    Key 0x1B; Start-Sleep -Seconds 2
    Shot $h 'maximiert-ordner-danach'
    Log "  Client maximiert: Ordner ab $($q1.X),$($q1.Y) $($c1.Right)x$($c1.Bottom)  Betrachter ab $($q2.X),$($q2.Y) $($c2.Right)x$($c2.Bottom)"
    if (-not $Native) { Check 'Client-Flaeche beim Oeffnen des Betrachters (maximiert) unveraendert' ($q1.X -eq $q2.X -and $q1.Y -eq $q2.Y -and $c1.Right -eq $c2.Right -and $c1.Bottom -eq $c2.Bottom) }
    $c = Btn $h 2; Click $c[0] $c[1]; Start-Sleep -Seconds 2; $p.Refresh()
    Check 'Klick auf Schliessen nach dem Betrachter schliesst' ($p.HasExited)
    if (-not $p.HasExited) { Stop-Process $p -Force }
}
# Suchfeld wie ein Eingabefeld: markieren, kopieren, ausschneiden, einfuegen (nur eigener Rahmen, einmal)
if (-not $Native) {
    Add-Type -AssemblyName System.Windows.Forms
    $p = Start-Peek @("`"$Root`"", '--view=grid', '--size=1100x800')
    $h = $p.MainWindowHandle
    [System.Windows.Forms.SendKeys]::SendWait('^f'); Start-Sleep -Milliseconds 400
    [System.Windows.Forms.SendKeys]::SendWait('hund katze maus'); Start-Sleep -Milliseconds 400
    [System.Windows.Forms.SendKeys]::SendWait('+^{LEFT}'); Start-Sleep -Milliseconds 300
    Shot $h 'suche-markiert' 0
    [System.Windows.Forms.SendKeys]::SendWait('^x'); Start-Sleep -Milliseconds 300
    Check "Strg+Umschalt+Links und Strg+X schneiden das letzte Wort aus ($([System.Windows.Forms.Clipboard]::GetText()))" ([System.Windows.Forms.Clipboard]::GetText() -eq 'maus')
    [System.Windows.Forms.SendKeys]::SendWait('{HOME}^v'); Start-Sleep -Milliseconds 300
    [System.Windows.Forms.SendKeys]::SendWait('^a^c'); Start-Sleep -Milliseconds 300
    Check "Einfuegen am Anfang, Strg+A und Strg+C ($([System.Windows.Forms.Clipboard]::GetText()))" ([System.Windows.Forms.Clipboard]::GetText() -eq 'maushund katze ')
    [System.Windows.Forms.SendKeys]::SendWait('^z'); Start-Sleep -Milliseconds 300
    [System.Windows.Forms.SendKeys]::SendWait('^a^c'); Start-Sleep -Milliseconds 300
    Check "Strg+Z nimmt das Einfuegen zurueck ($([System.Windows.Forms.Clipboard]::GetText()))" ([System.Windows.Forms.Clipboard]::GetText() -eq 'hund katze ')
    [System.Windows.Forms.SendKeys]::SendWait('{END}+{LEFT}+{LEFT}+{LEFT}'); Start-Sleep -Milliseconds 300
    Shot $h 'suche-umschalt' 0
    # Rechtsklick: Bearbeiten-Menue
    $r = Frame $h
    $sx = $r.Right - 200; $sy = [Math]::Max($r.Top, 0) + 52
    Click $sx $sy -Right
    Shot $h 'suche-menue' 0
    Key 0x1B
    Stop-Process $p -Force
    # Einstellungen gerollt: die Titelleiste bleibt frei
    $p = Start-Peek @("`"$Root`"", '--settings', '--size=1000x600')
    $h = $p.MainWindowHandle
    $r = Frame $h
    MouseTo ($r.Left + 500) ($r.Top + 300)
    Start-Sleep -Milliseconds 800
    # Kopfzeile (Zurueck und Ueberschrift) muss beim Rollen stehen bleiben, der Inhalt darunter sich bewegen
    function Px([int]$x, [int]$y, [int]$w, [int]$hh) {
        $bmp = New-Object System.Drawing.Bitmap($w, $hh); $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $hh))); $g.Dispose()
        $sb = New-Object System.Text.StringBuilder
        for ($yy = 0; $yy -lt $hh; $yy += 2) { for ($xx = 0; $xx -lt $w; $xx += 2) { [void]$sb.Append($bmp.GetPixel($xx, $yy).ToArgb()) } }
        $bmp.Dispose(); return $sb.ToString()
    }
    $head0 = Px ($r.Left + 10) ($r.Top + 40) 300 50
    $body0 = Px ($r.Left + 60) ($r.Top + 200) 400 200
    for ($i = 0; $i -lt 6; $i++) { [W]::mouse_event(0x0800, 0, 0, [uint32]4294967176, [UIntPtr]::Zero); Start-Sleep -Milliseconds 120 }
    Start-Sleep -Seconds 1
    $head1 = Px ($r.Left + 10) ($r.Top + 40) 300 50
    $body1 = Px ($r.Left + 60) ($r.Top + 200) 400 200
    Check 'Einstellungen: Inhalt rollt' ($body0 -ne $body1)
    Check 'Einstellungen: Zurueck und Ueberschrift bleiben stehen' ($head0 -eq $head1)
    Shot $h 'einstellungen-gerollt' 0
    Stop-Process $p -Force
}

# Kontaktabzug: Seitenleiste mit Auswahl und Ordnerbaum (nur einmal)
if (-not $Native) {
    $sub = Join-Path $Root 'kontakt-ordner'
    New-Item -ItemType Directory -Force -Path $sub | Out-Null
    foreach ($n in 'eins', 'zwei', 'drei', 'vier') { Copy-Item (Join-Path $Root 'foto.jpg') (Join-Path $sub "$n.jpg") }
    Copy-Item (Join-Path $Root 'grafik.png') (Join-Path $sub 'fuenf.png')
    $p = Start-Peek @("`"$Root`"", '--sheet', '--size=1300x860')
    $h = $p.MainWindowHandle
    Start-Sleep -Seconds 2
    Shot $h 'kontakt-auswahl' 0
    Stop-Process $p -Force
    $p = Start-Peek @("`"$Root`"", "`"--sheet-folder=$sub`"", '--size=1300x860')
    $h = $p.MainWindowHandle
    Start-Sleep -Seconds 2
    Shot $h 'kontakt-ordner' 0
    $r = Frame $h
    # erstes Bild im Streifen anhaken (Kaestchen oben links), zweites auf die Seite ziehen
    $sy = $r.Bottom - 136 + 16
    Click ($r.Left + 236 + 16 + 13) ($sy + 13)
    Start-Sleep -Milliseconds 500
    $dx = $r.Left + 236 + 16 + 98 + 44; $dy = $sy + 44
    MouseTo $dx $dy
    [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    $tx = $r.Left + 236 + (($r.Right - $r.Left) - 236) / 2; $ty = $r.Top + 330
    for ($i = 1; $i -le 12; $i++) { MouseTo ([int]($dx + ($tx - $dx) * $i / 12)) ([int]($dy + ($ty - $dy) * $i / 12)); Start-Sleep -Milliseconds 40 }
    Start-Sleep -Milliseconds 300
    Shot $h 'kontakt-ziehen' 0
    [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 500
    Shot $h 'kontakt-ordner-gewaehlt' 0
    # zurueck zur Auswahl
    Click ($r.Left + 100) ($r.Top + 112)
    Start-Sleep -Milliseconds 600
    Shot $h 'kontakt-auswahl-danach' 0
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500

    # Ordnerbaum: Mausrad, Bildlaufleiste, waagerecht rollen, Breite der Seitenleiste ziehen
    function Sig([int]$x, [int]$y, [int]$w, [int]$hh) {
        $bmp = New-Object System.Drawing.Bitmap($w, $hh); $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $hh))); $g.Dispose()
        $sb = New-Object System.Text.StringBuilder
        for ($yy = 0; $yy -lt $hh; $yy += 3) { for ($xx = 0; $xx -lt $w; $xx += 3) { [void]$sb.Append($bmp.GetPixel($xx, $yy).ToArgb()) } }
        $bmp.Dispose(); return $sb.ToString()
    }
    function Wheel([int]$n) {
        $d = if ($n -lt 0) { [uint32]4294967176 } else { [uint32]120 }
        for ($i = 0; $i -lt [Math]::Abs($n); $i++) { [W]::mouse_event(0x0800, 0, 0, $d, [UIntPtr]::Zero); Start-Sleep -Milliseconds 120 }
    }
    $p = Start-Peek @("`"$Root`"", "`"--sheet-folder=$sub`"", '--size=1300x860')
    $h = $p.MainWindowHandle
    Start-Sleep -Seconds 2
    $r = Frame $h
    $tx = $r.Left + 10; $ty = $r.Top + 200; $tw = 200; $th = $r.Bottom - 170 - $ty
    MouseTo ($r.Left + 120) ($r.Top + 420); Start-Sleep -Milliseconds 900
    $s0 = Sig $tx $ty $tw $th
    Wheel 3; Start-Sleep -Milliseconds 700
    $s1 = Sig $tx $ty $tw $th
    Check 'Mausrad nach oben rollt den Ordnerbaum' ($s0 -ne $s1)
    Wheel -2; Start-Sleep -Milliseconds 700
    $s1b = Sig $tx $ty $tw $th
    Check 'Mausrad nach unten rollt den Ordnerbaum' ($s1b -ne $s1)
    $s1 = $s1b
    Shot $h 'baum-rad' 0
    # Bildlaufleiste: Klick oben in die Leiste, dann den Griff nach unten ziehen
    $bx = $r.Left + 1 + 236 - 7
    Click $bx ($r.Top + 175); Start-Sleep -Milliseconds 600
    $s2 = Sig $tx $ty $tw $th
    Check 'Klick in die Bildlaufleiste rollt den Baum' ($s2 -ne $s1)
    MouseTo $bx ($r.Top + 178); [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    for ($i = 1; $i -le 10; $i++) { MouseTo $bx ($r.Top + 178 + 25 * $i) }
    [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 600
    $s3 = Sig $tx $ty $tw $th
    Check 'Griff der Bildlaufleiste laesst sich ziehen' ($s3 -ne $s2)
    # waagerecht: Umschalt + Mausrad
    MouseTo ($r.Left + 120) ($r.Top + 420); Start-Sleep -Milliseconds 900
    $s3 = Sig $tx $ty $tw $th
    [W]::keybd_event(0x10, 0, 0, [UIntPtr]::Zero); Wheel -3; [W]::keybd_event(0x10, 0, 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 700
    $s4 = Sig $tx $ty $tw $th
    Check 'Umschalt+Mausrad rollt den Baum waagerecht' ($s4 -ne $s3)
    Shot $h 'baum-waagerecht' 0
    # Breite: rechten Rand der Seitenleiste nach rechts ziehen
    $ex = $r.Left + 1 + 236
    MouseTo $ex ($r.Top + 600); Start-Sleep -Milliseconds 500
    $s5 = Sig ($r.Left + 250) ($r.Top + 300) 120 200
    [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    for ($i = 1; $i -le 10; $i++) { MouseTo ($ex + 15 * $i) ($r.Top + 600) }
    [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 600
    $s6 = Sig ($r.Left + 250) ($r.Top + 300) 120 200
    Check 'Seitenleiste laesst sich breiter ziehen' ($s6 -ne $s5)
    Shot $h 'baum-breiter' 0
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500

    # Anzahl der Elemente auf dem Ordner-Reiter: Kacheln in mehreren Groessen und die Wolke
    $many = Join-Path $Root 'viele-dateien'
    New-Item -ItemType Directory -Force -Path $many | Out-Null
    for ($i = 0; $i -lt 1234; $i++) { [System.IO.File]::WriteAllBytes((Join-Path $many "datei$i.txt"), [byte[]]@()) }
    foreach ($t in 96, 160, 256) {
        $p = Start-Peek @("`"$Root`"", '--view=grid', "--tile=$t", '--size=1100x760')
        Start-Sleep -Seconds 3
        Shot $p.MainWindowHandle "ordner-anzahl-$t" 0
        Stop-Process $p -Force
    }
    foreach ($theme in 'light') {
        $p = Start-Peek @("`"$Root`"", '--view=grid', '--tile=192', '--size=1100x760') $theme
        Start-Sleep -Seconds 3
        Shot $p.MainWindowHandle "ordner-anzahl-hell" 0
        Stop-Process $p -Force
    }
    foreach ($sel in @(@($many, 'viele'), @($sub, 'kontakt'))) {
        $p = Start-Peek @("`"$Root`"", '--view=cloud', "`"--cloud-select=$($sel[0])`"", '--size=1100x760')
        Start-Sleep -Seconds 7
        Shot $p.MainWindowHandle "ordner-anzahl-wolke-$($sel[1])" 0
        Stop-Process $p -Force
    }

    # Sprungliste: Sammlung anlegen, dann muss sie in der Sprungliste der Taskleiste stehen
    $p = Start-Peek @("`"$Root`"", "`"--test-collection=$sub`"", '--size=1000x680')
    Start-Sleep -Seconds 3
    $dir = Join-Path $env:APPDATA 'Microsoft\Windows\Recent\CustomDestinations'
    $needle = [System.Text.Encoding]::Unicode.GetBytes($sub)
    $found = $false
    foreach ($f in (Get-ChildItem $dir -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date).AddMinutes(-2) })) {
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        $hex = [System.BitConverter]::ToString($bytes)
        if ($hex.Contains([System.BitConverter]::ToString($needle))) { $found = $true; Log "  Sprungliste: $($f.Name)" }
    }
    Check 'Sammlung steht in der Sprungliste der Taskleiste' $found
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $sub, $many
}

# CD/DVD: ISO-Datei als DVD-Laufwerk einhaengen; erscheint in der Seitenleiste und laesst sich oeffnen (nur einmal)
if (-not $Native) {
    $isoDir = Join-Path $env:TEMP 'peek-cd'
    New-Item -ItemType Directory -Force -Path $isoDir | Out-Null
    Copy-Item (Join-Path $Root 'foto.jpg') $isoDir
    Copy-Item (Join-Path $Root 'grafik.png') $isoDir
    $iso = Join-Path $env:TEMP 'peek-test.iso'
    $L = $null
    try {
        if (-not ('IsoWriter' -as [type])) {
            Add-Type -TypeDefinition @"
using System; using System.IO; using System.Runtime.InteropServices.ComTypes;
public static class IsoWriter {
    public static void Write(object stream, string path, int blockSize, int blocks) {
        IStream s = (IStream)stream; byte[] buf = new byte[blockSize];
        using (FileStream f = File.Create(path)) { for (int b = 0; b < blocks; b++) { s.Read(buf, blockSize, IntPtr.Zero); f.Write(buf, 0, blockSize); } }
    }
}
"@
        }
        $fsi = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
        $fsi.FileSystemsToCreate = 3
        $fsi.VolumeName = 'PEEK_TEST'
        $fsi.Root.AddTree($isoDir, $false)
        $res = $fsi.CreateResultImage()
        [IsoWriter]::Write($res.ImageStream, $iso, $res.BlockSize, $res.TotalBlocks)
        # peek laeuft schon, dann wird die Scheibe "eingelegt": die Seitenleiste muss sich von selbst aktualisieren
        $p = Start-Peek @("`"$Root`"", '--size=1000x700')
        Start-Sleep -Seconds 2
        $img = Mount-DiskImage -ImagePath $iso -PassThru
        Start-Sleep -Seconds 3
        $L = ($img | Get-Volume).DriveLetter
        Log "  ISO eingehaengt als $($L):"
        Shot $p.MainWindowHandle 'cd-eingelegt' 0
        Stop-Process $p -Force
        $type = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($L):'").DriveType
        Check 'ISO ist ein CD/DVD-Laufwerk (Typ 5)' ($type -eq 5)
        # Inhalt der Scheibe in peek oeffnen
        $p = Start-Peek @("$($L):\", '--size=1000x700')
        Start-Sleep -Seconds 3
        Shot $p.MainWindowHandle 'cd-inhalt' 0
        Stop-Process $p -Force
    } catch {
        Log "  CD/DVD-Pruefung nicht moeglich: $($_.Exception.Message)"
    } finally {
        Dismount-DiskImage -ImagePath $iso -ErrorAction SilentlyContinue | Out-Null
        Start-Sleep -Milliseconds 500
        Remove-Item -Force -ErrorAction SilentlyContinue $iso
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $isoDir
    }
}

# Kleines Fenster: Seitenleiste und Infopanel rollen (Mausrad, Rollbalken) (nur einmal)
if (-not $Native) {
    function Sig2([int]$x, [int]$y, [int]$w, [int]$hh) {
        $bmp = New-Object System.Drawing.Bitmap($w, $hh); $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $hh))); $g.Dispose()
        $sb = New-Object System.Text.StringBuilder
        for ($yy = 0; $yy -lt $hh; $yy += 3) { for ($xx = 0; $xx -lt $w; $xx += 3) { [void]$sb.Append($bmp.GetPixel($xx, $yy).ToArgb()) } }
        $bmp.Dispose(); return $sb.ToString()
    }
    function Wheel2([int]$n) {
        $d = if ($n -lt 0) { [uint32]4294967176 } else { [uint32]120 }
        for ($i = 0; $i -lt [Math]::Abs($n); $i++) { [W]::mouse_event(0x0800, 0, 0, $d, [UIntPtr]::Zero); Start-Sleep -Milliseconds 120 }
    }
    $p = Start-Peek @("`"$Root`"", '--info', '--size=1000x460')
    $h = $p.MainWindowHandle
    Start-Sleep -Seconds 2
    $r = Frame $h
    # Seitenleiste: Mausrad
    $sx = $r.Left + 6; $sy = $r.Top + 90; $sw = 200; $sh = $r.Bottom - 110 - $sy
    MouseTo ($r.Left + 110) ($r.Top + 200); Start-Sleep -Milliseconds 900
    $a0 = Sig2 $sx $sy $sw $sh
    Wheel2 -3; Start-Sleep -Milliseconds 700
    $a1 = Sig2 $sx $sy $sw $sh
    Check 'Seitenleiste rollt mit dem Mausrad' ($a0 -ne $a1)
    Shot $h 'seitenleiste-gerollt' 0
    # Seitenleiste: Klick oben in den Rollbalken (springt nach oben), dann Griff nach unten ziehen
    $bx = $r.Left + 1 + 225
    Click $bx ($r.Top + 90); Start-Sleep -Milliseconds 600
    $a2 = Sig2 $sx $sy $sw $sh
    Check 'Klick in den Rollbalken der Seitenleiste' ($a2 -ne $a1)
    MouseTo $bx ($r.Top + 96); [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    for ($i = 1; $i -le 8; $i++) { MouseTo $bx ($r.Top + 96 + 20 * $i) }
    [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 600
    $a3 = Sig2 $sx $sy $sw $sh
    Check 'Griff der Seitenleiste laesst sich ziehen' ($a3 -ne $a2)
    # Infopanel: erstes Element waehlen, dann rollen
    Click ($r.Left + 1 + 232 + 90) ($r.Top + 32 + 52 + 44 + 70); Start-Sleep -Milliseconds 900
    $ix = $r.Right - 290; $iy = $r.Top + 100; $iw = 260; $ih = $r.Bottom - 60 - $iy
    MouseTo ($r.Right - 150) ($r.Top + 250); Start-Sleep -Milliseconds 900
    $b0 = Sig2 $ix $iy $iw $ih
    Wheel2 -3; Start-Sleep -Milliseconds 700
    $b1 = Sig2 $ix $iy $iw $ih
    Check 'Infopanel rollt mit dem Mausrad' ($b0 -ne $b1)
    Shot $h 'infopanel-gerollt' 0
    $ibx = $r.Right - 8
    Click $ibx ($r.Top + 90); Start-Sleep -Milliseconds 600
    $b2 = Sig2 $ix $iy $iw $ih
    Check 'Klick in den Rollbalken des Infopanels' ($b2 -ne $b1)
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500
}

# Standard-App: Dateitypen per Popup bei Windows anmelden, verschobene EXE, wieder abmelden (nur einmal)
if (-not $Native) {
    $exeFull = (Resolve-Path $Exe).Path
    $cls = 'HKCU:\Software\Classes'
    function RegVal([string]$key, [string]$name) {
        $it = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if ($null -eq $it) { return $null }
        if ($name -eq '') { return $it.'(default)' }
        return $it.$name
    }
    # anmelden: JPEG und PNG anhaken (Pfeil runter, Leertaste), Eingabe
    $p = Start-Peek @("`"$Root`"", '--test-filetypes', '--size=1100x800')
    Start-Sleep -Seconds 2
    Shot $p.MainWindowHandle 'dateitypen' 0
    foreach ($k in '{DOWN}', ' ', '{DOWN}', ' ', '{ENTER}') { [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds 300 }
    Start-Sleep -Seconds 1
    Shot $p.MainWindowHandle 'dateitypen-angemeldet' 0
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500
    $cmd = RegVal "$cls\peek.jpg\shell\open\command" ''
    Log "  Befehl peek.jpg: $cmd"
    Check 'JPEG angemeldet (Befehl zeigt auf diese peek.exe)' ($null -ne $cmd -and $cmd.Contains($exeFull))
    Check 'alle JPEG-Endungen angemeldet' ((Test-Path "$cls\peek.jpeg") -and (Test-Path "$cls\peek.jpe") -and (Test-Path "$cls\peek.jfif"))
    Check 'PNG angemeldet' (Test-Path "$cls\peek.png\shell\open\command")
    Check 'GIF nicht angemeldet' (-not (Test-Path "$cls\peek.gif"))
    Check 'Dateisymbol peek.exe,1 fuer JPEG' ((RegVal "$cls\peek.jpg\DefaultIcon" '') -like '*",1')
    Check 'Typname JPEG-Bild' ((RegVal "$cls\peek.jpg" 'FriendlyTypeName') -eq 'JPEG-Bild')
    Check 'peek in "Oeffnen mit" fuer .jpg' ($null -ne (RegVal "$cls\.jpg\OpenWithProgids" 'peek.jpg'))
    Check 'peek unter Standard-Apps angemeldet' ((RegVal 'HKCU:\Software\RegisteredApplications' 'peek') -eq 'Software\peek\Capabilities')
    Check 'Faehigkeiten nennen .png' ((RegVal 'HKCU:\Software\peek\Capabilities\FileAssociations' '.png') -eq 'peek.png')
    Check 'Dateisymbol bei Applications\peek.exe' (Test-Path "$cls\Applications\peek.exe\DefaultIcon")
    # verschobene EXE: anderer Pfad in der Anmeldung -> beim Start fragen, Ja aktualisiert
    Set-ItemProperty -Path 'HKCU:\Software\peek' -Name 'ExePath' -Value 'C:\Alt\peek.exe'
    $p = Start-Peek @("`"$Root`"", '--size=1100x800')
    Start-Sleep -Seconds 3
    Shot $p.MainWindowHandle 'dateitypen-verschoben' 0
    # Rueckfrage (Windows-Dialog) suchen und direkt mit "Ja" beantworten (IDYES = 6)
    $dlg = [IntPtr]::Zero
    for ($i = 0; $i -lt 25 -and $dlg -eq [IntPtr]::Zero; $i++) { $dlg = [W]::FindDialog('#32770', [IntPtr]::Zero); if ($dlg -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 200 } }
    Log "  Rueckfrage gefunden: $($dlg -ne [IntPtr]::Zero)"
    if ($dlg -ne [IntPtr]::Zero) {
        # WM_COMMAND mit IDYES (BN_CLICKED) wirkt auch, wenn der Dialog nicht aktiv ist (BM_CLICK nicht)
        $yes = [W]::GetDlgItem($dlg, 6)
        [W]::SendMessage($dlg, 0x0111, [IntPtr]6, $yes) | Out-Null
    }
    Start-Sleep -Seconds 1
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500
    $ep = RegVal 'HKCU:\Software\peek' 'ExePath'
    Log "  ExePath nach Rueckfrage: $ep"
    Check 'Anmeldung nach Rueckfrage auf diesen Speicherort aktualisiert' ($ep -eq $exeFull)
    # abmelden: beide Haken entfernen, Eingabe
    $p = Start-Peek @("`"$Root`"", '--test-filetypes', '--size=1100x800')
    Start-Sleep -Seconds 2
    foreach ($k in '{DOWN}', ' ', '{DOWN}', ' ', '{ENTER}') { [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds 300 }
    Start-Sleep -Seconds 1
    Stop-Process $p -Force
    Start-Sleep -Milliseconds 500
    Check 'abgemeldet: Dateitypen entfernt' (-not (Test-Path "$cls\peek.jpg") -and -not (Test-Path "$cls\peek.png"))
    Check 'abgemeldet: nicht mehr in "Oeffnen mit"' ($null -eq (RegVal "$cls\.jpg\OpenWithProgids" 'peek.jpg'))
    Check 'abgemeldet: nicht mehr unter Standard-Apps' ($null -eq (RegVal 'HKCU:\Software\RegisteredApplications' 'peek'))
    Check 'abgemeldet: Software\peek entfernt' (-not (Test-Path 'HKCU:\Software\peek'))
}

# Akzentfarbe: Auswahl und eigene Farbe (Bildschirmfotos, nur einmal)
if (-not $Native) {
    foreach ($m in @(@('--test-accent', 'akzent-auswahl'), @('--test-accent=picker', 'akzent-eigene'))) {
        $p = Start-Peek @("`"$Root`"", $m[0], '--size=1100x800')
        $h = $p.MainWindowHandle
        Start-Sleep -Seconds 2
        $r = Frame $h
        $bmp = New-Object System.Drawing.Bitmap(($r.Right - $r.Left + 300), ($r.Bottom - $r.Top + 200)); $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($r.Left, $r.Top, 0, 0, $bmp.Size); $g.Dispose()
        $bmp.Save((Join-Path $Out "$tag-$($m[1]).png"), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
        if ($m[1] -eq 'akzent-eigene') {   # Hex-Wert eingeben: Feld anklicken, tippen, Fertig
            Add-Type -AssemblyName System.Windows.Forms
            [System.Windows.Forms.SendKeys]::SendWait('{TAB}')
            Start-Sleep -Milliseconds 300
            [System.Windows.Forms.SendKeys]::SendWait('E81123')
            Start-Sleep -Milliseconds 800
            $bmp = New-Object System.Drawing.Bitmap(($r.Right - $r.Left + 300), ($r.Bottom - $r.Top + 200)); $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.CopyFromScreen($r.Left, $r.Top, 0, 0, $bmp.Size); $g.Dispose()
            $bmp.Save((Join-Path $Out "$tag-akzent-eingabe.png"), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
            [System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep -Milliseconds 300
            [System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep -Seconds 1
            Shot $h 'akzent-danach' 0
        } else {
            Key 0x1B
        }
        Stop-Process $p -Force
    }
}
Log "== $tag == Fehler: $script:fail"
if ($script:fail -gt 0) { exit 1 }
