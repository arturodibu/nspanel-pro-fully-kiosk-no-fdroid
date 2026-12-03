# Muestra el estado del NSPanel Pro: app en primer plano, brillo, almacenamiento y ajustes clave de Fully.
# Uso: .\fully_estado.ps1 -Panel 192.168.1.50
param([Parameter(Mandatory = $true)][string]$Panel)
if ($Panel -notmatch ':') { $Panel = "$Panel`:5555" }

$device = @'
F=/data/data/de.ozerov.fully/shared_prefs/de.ozerov.fully_preferences.xml
echo "--- App en primer plano:"
dumpsys activity activities | grep mResumedActivity
echo "--- Brillo del sistema (0-255):"
settings get system screen_brightness
echo "--- Almacenamiento /data:"
df -h /data | tail -1
echo "--- Ajustes de Fully:"
grep -E 'name="(startURL|launchOnBoot|keepScreenOn|timeToScreensaverV2|screensaverBrightness|screensaverWallpaperURL|motionDetectionProximity|screenOnOnMotion|stopScreensaverOnMotion|reloadEachSeconds|reloadPageFailure|reloadOnInternet|timeToRestartUnresponsiveWebview|deleteCacheOnReload|restartOnCrash|remoteAdmin|screenBrightness)"' $F
rm -f /data/local/tmp/fully_estado.sh
'@

$tmp = Join-Path $env:TEMP ('fully_estado_' + [guid]::NewGuid().ToString('N') + '.sh')
[IO.File]::WriteAllText($tmp, ($device -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
adb connect $Panel | Out-Null
adb -s $Panel push $tmp /data/local/tmp/fully_estado.sh | Out-Null
Remove-Item -Force $tmp
adb -s $Panel shell su 0 sh /data/local/tmp/fully_estado.sh
