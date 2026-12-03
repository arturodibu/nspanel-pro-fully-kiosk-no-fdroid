# Cambia ajustes de Fully Kiosk Browser en el NSPanel Pro por ADB (root) y vuelve a abrir Fully.
# Hace una copia de seguridad de la configuración antes de tocarla.
#
# Uso:
#   .\fully_set.ps1 -Panel 192.168.1.50 -Settings @{ timeToScreensaverV2 = '60'; motionDetectionProximity = $true }
#
# - Valores booleanos ($true / $false) → <boolean name=...>
# - Cualquier otro valor → <string name=...>  (Fully guarda casi todo como texto, también los números)
# - Solo modifica ajustes que ya existen en el archivo; si alguno no existe, avisa y no lo crea.
param(
    [Parameter(Mandatory = $true)][string]$Panel,
    [Parameter(Mandatory = $true)][hashtable]$Settings
)
if ($Panel -notmatch ':') { $Panel = "$Panel`:5555" }

$sedArgs = @()
$checks = @()
foreach ($k in $Settings.Keys) {
    if ($k -notmatch '^[A-Za-z0-9_]+$') { Write-Host "Nombre de ajuste no válido: $k" -ForegroundColor Red; exit 1 }
    $v = $Settings[$k]
    if ($v -is [bool]) {
        $b = $v.ToString().ToLower()
        $sedArgs += " -e 's|<boolean name=`"$k`" value=`"[a-z]*`" />|<boolean name=`"$k`" value=`"$b`" />|'"
    } else {
        $s = [string]$v
        if ($s -match "[|<>&\\'`"]") { Write-Host "Valor no admitido para $k (sin | < > & \ ni comillas)" -ForegroundColor Red; exit 1 }
        $sedArgs += " -e 's|<string name=`"$k`">[^<]*</string>|<string name=`"$k`">$s</string>|'"
    }
    $checks += "grep -q 'name=`"$k`"' `$F || echo `"AVISO: el ajuste $k no existe en la configuracion de Fully`""
}

$device = @"
F=/data/data/de.ozerov.fully/shared_prefs/de.ozerov.fully_preferences.xml
$($checks -join "`n")
am force-stop de.ozerov.fully
cp -p `$F /data/local/tmp/fully_prefs_backup_`$(date +%Y%m%d_%H%M%S).xml
O=`$(stat -c %u:%g `$F)
sed -i$($sedArgs -join '') `$F
chown `$O `$F
chmod 660 `$F
grep -E '$(($Settings.Keys | ForEach-Object { 'name="' + $_ + '"' }) -join '|')' `$F
monkey -p de.ozerov.fully -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
rm -f /data/local/tmp/fully_set.sh
"@

$tmp = Join-Path $env:TEMP ('fully_set_' + [guid]::NewGuid().ToString('N') + '.sh')
[IO.File]::WriteAllText($tmp, ($device -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
adb connect $Panel | Out-Null
adb -s $Panel push $tmp /data/local/tmp/fully_set.sh | Out-Null
Remove-Item -Force $tmp
adb -s $Panel shell su 0 sh /data/local/tmp/fully_set.sh
