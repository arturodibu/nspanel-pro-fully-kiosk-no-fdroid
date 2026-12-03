# Pone la contraseña de Remote Admin de Fully Kiosk en el NSPanel Pro y vuelve a abrir Fully.
# La contraseña se pide oculta y no queda en el historial ni en el panel (viaja en un archivo temporal que se borra).
#
# Uso: powershell -ExecutionPolicy Bypass -File .\set_fully_password.ps1 -Panel 192.168.1.50
param([Parameter(Mandatory = $true)][string]$Panel)
if ($Panel -notmatch ':') { $Panel = "$Panel`:5555" }

$sec = Read-Host 'Nueva contraseña para Fully Remote Admin' -AsSecureString
$pw  = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
if ($pw -notmatch '^[A-Za-z0-9_.-]{6,64}$') {
    Write-Host 'Usa entre 6 y 64 caracteres: letras, números, punto, guion o guion bajo.' -ForegroundColor Red
    exit 1
}

# Script que se ejecuta en el panel
$device = @'
F=/data/data/de.ozerov.fully/shared_prefs/de.ozerov.fully_preferences.xml
P=$(cat /data/local/tmp/fpw.txt)
rm -f /data/local/tmp/fpw.txt
am force-stop de.ozerov.fully
O=$(stat -c %u:%g $F)
sed -i "s|<string name=\"remoteAdminPassword\">[^<]*</string>|<string name=\"remoteAdminPassword\">$P</string>|" $F
chown $O $F
chmod 660 $F
if grep -q "name=\"remoteAdminPassword\">$P<" $F; then echo OK; else echo FALLO; fi
monkey -p de.ozerov.fully -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
rm -f /data/local/tmp/fsetpw.sh
'@

$tmp = Join-Path $env:TEMP ('fully_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
$enc = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText("$tmp\fpw.txt", $pw, $enc)
[IO.File]::WriteAllText("$tmp\fsetpw.sh", ($device -replace "`r`n", "`n"), $enc)
$pw = $null

adb connect $Panel | Out-Null
adb -s $Panel push "$tmp\fpw.txt" /data/local/tmp/fpw.txt | Out-Null
adb -s $Panel push "$tmp\fsetpw.sh" /data/local/tmp/fsetpw.sh | Out-Null
Remove-Item -Recurse -Force $tmp
$r = adb -s $Panel shell su 0 sh /data/local/tmp/fsetpw.sh

if ($r -match 'OK') { Write-Host 'Contraseña guardada y Fully reiniciado.' -ForegroundColor Green }
else { Write-Host "No se pudo guardar la contraseña ($r)." -ForegroundColor Yellow }
