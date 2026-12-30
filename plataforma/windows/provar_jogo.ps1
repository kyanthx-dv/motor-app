# Prova no Windows (CI): com a app de verdade aberta e a animar-se, o jogo aberto dentro dela nao pode piscar.
# Uso: provar_jogo.ps1 PASTA_DA_APP JOGO.motor
param([string]$app, [string]$jogo)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class U {
  [StructLayout(LayoutKind.Sequential)] public struct R { public int e, t, d, b; }
  [StructLayout(LayoutKind.Sequential)] public struct P { public int x, y; }
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowW(string c, IntPtr t);
  [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr j, uint q);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr j);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr j, out R r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr j, ref P p);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr j, IntPtr d, int x, int y, int l, int a, uint f);
}
'@
[U]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null
$a = Start-Process -PassThru "$app\veyra.exe"
$j = [IntPtr]::Zero
for ($i = 0; $i -lt 60 -and $j -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $j = [U]::FindWindowW('FLUTTER_RUNNER_WIN32_WINDOW', [IntPtr]::Zero) }
if ($j -eq [IntPtr]::Zero) { throw 'a app nao abriu' }
[U]::SetWindowPos($j, [IntPtr](-1), 20, 20, 960, 640, 0x40) | Out-Null
Start-Sleep 10
function Foto {
  $r = New-Object U+R; [U]::GetClientRect($j, [ref]$r) | Out-Null
  $p = New-Object U+P; [U]::ClientToScreen($j, [ref]$p) | Out-Null
  $b = New-Object System.Drawing.Bitmap $r.d, $r.b
  $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($p.x, $p.y, 0, 0, $b.Size); $g.Dispose()
  $b
}
function Guardar($b, $n) { $b.Save("$PWD\$n.png"); "IMG $n " + [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\$n.png")) }
# Nos lados de um jogo em pe ha so preto: qualquer outra cor ali e a app a aparecer por cima.
function Preto($b) { foreach ($x in 0.04, 0.12, 0.88, 0.96) { foreach ($y in 0.2, 0.5, 0.8) { $c = $b.GetPixel([int]($b.Width * $x), [int]($b.Height * $y)); if ($c.R + $c.G + $c.B -gt 12) { return $false } } }; $true }
$antes = Foto; Guardar $antes 'win_app'
if (Preto $antes) { throw 'a app nao se desenhou: a prova nao vale' }
$p = Start-Process -PassThru -NoNewWindow "$app\motor\player.exe" -ArgumentList @('--jogo', $jogo, '--app', 'Prova', '--id-jogo', 'prova', '--pasta-save', "$PWD\saves", '--dentro', "$j", '--auto-sair', '25')
$null = $p.Handle
Start-Sleep 5
if ($p.HasExited) { throw "o jogo fechou ($($p.ExitCode))" }
$mas = 0; $total = 150; $ultima = $null
for ($i = 0; $i -lt $total; $i++) { $f = Foto; if (-not (Preto $f)) { $mas++; if ($mas -eq 1) { Guardar $f 'win_piscou' } }; if ($ultima) { $ultima.Dispose() }; $ultima = $f; Start-Sleep -Milliseconds 12 }
Guardar $ultima 'win_jogo'
"piscou em $mas de $total fotos"
if ($mas -gt 0) { $p.Kill(); $a.Kill(); throw 'a app aparece por cima do jogo' }
# Ao sair, a tela da app volta e desenha-se.
if (-not $p.WaitForExit(40000)) { throw 'o jogo nao fechou' }
Start-Sleep 2
$depois = Foto; Guardar $depois 'win_volta'
if (Preto $depois) { throw 'a app nao voltou depois do jogo' }
$a.Kill()
