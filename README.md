# Sonoff NSPanel Pro 120 + Fully Kiosk + Home Assistant (sin F-Droid)

Guía para convertir el **Sonoff NSPanel Pro 120** en un panel de pared rápido y estable para **Home Assistant**, usando **Fully Kiosk Browser** en lugar de la app Companion. **No usa F-Droid:** Fully se instala directamente por ADB, y F-Droid y la app Companion se desactivan (ver la [sección 5](#5-desactivar-apps-innecesarias-y-liberar-espacio)).

Problema de partida: con la app Companion de Home Assistant el panel iba lento y la memoria se llenaba en cerca de un mes.

Resultado:
- El dashboard de HA a pantalla completa arranca solo al encender el panel.
- Entra a HA sin pedir usuario ni contraseña.
- La pantalla se apaga tras 1 minuto sin uso y se enciende al tocarla (de día también con el sensor de proximidad).
- El brillo es del 50 % de día y del 10 % de noche, automático desde HA.
- HA muestra los sensores del panel y tiene botones para reiniciarlo.
- Se liberó almacenamiento: `/data` bajó del 42 % al 30 % de uso.

> Probado en un **NSPanel Pro 120 (NSPanel120PB)** con Android 8.1 (Rockchip PX30), firmware 4.10.0, Fully Kiosk Browser 1.61.4 y Home Assistant (noviembre de 2026). Otros modelos o firmwares pueden variar.

> **Aviso:** esto modifica la configuración del panel con ADB y permisos root. Hazlo bajo tu propia responsabilidad. No se reemplaza el sistema operativo y todo es reversible (puedes desinstalar Fully y volver a activar las apps).

---

## Índice
1. [Requisitos](#1-requisitos)
2. [Activar ADB en el panel](#2-activar-adb-en-el-panel)
3. [Instalar Fully Kiosk Browser](#3-instalar-fully-kiosk-browser)
4. [Configurar Fully](#4-configurar-fully)
5. [Desactivar apps innecesarias y liberar espacio](#5-desactivar-apps-innecesarias-y-liberar-espacio)
6. [Integración con Home Assistant](#6-integración-con-home-assistant)
7. [Entrar sin usuario ni contraseña (trusted_networks)](#7-entrar-sin-usuario-ni-contraseña-trusted_networks)
8. [Reposo de la pantalla](#8-reposo-de-la-pantalla)
9. [Brillo día/noche](#9-brillo-díanoche)
10. [Problemas encontrados y soluciones](#10-problemas-encontrados-y-soluciones)
11. [Scripts incluidos](#11-scripts-incluidos)
12. [Seguridad](#12-seguridad)

---

## 1. Requisitos
- Un PC con **ADB** ([Android Platform Tools](https://developer.android.com/tools/releases/platform-tools)). Los scripts son para Windows PowerShell.
- El panel y Home Assistant en la misma red.
- Una **IP fija para el panel**, reservada en el DHCP del router. Es imprescindible para ADB y para `trusted_networks`.
- Un **usuario de HA para el panel**, sin permisos de administrador.
- Opcional, pero recomendada: la licencia **Fully Plus**. Las funciones avanzadas (salvapantallas, movimiento, integración) muestran una marca de agua sin ella.

## 2. Activar ADB en el panel
1. En la app eWeLink, abre el panel → **Ajustes → Acerca de** y toca varias veces el **ID del dispositivo** hasta que se active el **modo desarrollador**.
2. En los ajustes de desarrollador, activa la **depuración ADB**.
3. Desde el PC:
   ```powershell
   adb connect 192.168.1.50:5555
   adb -s 192.168.1.50:5555 shell su 0 id
   ```
   La segunda orden debe devolver `uid=0(root)`. En este panel, ADB por red **no pide autorización** y ya tiene **root** (`su 0`).

> Si el panel cambia de IP, ADB deja de conectar. Por eso conviene la reserva DHCP.

## 3. Instalar Fully Kiosk Browser
1. Descarga el APK desde la web oficial: <https://www.fully-kiosk.com/#get>.
2. Instálalo:
   ```powershell
   adb -s 192.168.1.50:5555 install -r .\Fully-Kiosk-Browser.apk
   ```
3. Ábrelo una vez:
   ```powershell
   adb -s 192.168.1.50:5555 shell monkey -p de.ozerov.fully -c android.intent.category.LAUNCHER 1
   ```

**Escribir en el panel:** a veces el teclado virtual no aparece. Puedes escribir desde el PC con `adb shell input text "texto"`. Para la contraseña de HA, escríbela tú mismo, y mejor aún usa `trusted_networks` (sección 7) para no necesitarla.

## 4. Configurar Fully
Los ajustes de Fully están en `/data/data/de.ozerov.fully/shared_prefs/de.ozerov.fully_preferences.xml`. Se pueden cambiar desde la propia app, desde **Remote Admin** (`http://IP_DEL_PANEL:2323`) o con el script [`scripts/fully_set.ps1`](scripts/fully_set.ps1). El script detiene Fully, hace una copia de seguridad, aplica los cambios y lo vuelve a abrir.

Estos son los ajustes que funcionaron:

| Ajuste | Valor | Para qué |
|---|---|---|
| `startURL` | `http://IP_HA:8123/lovelace/tu-dashboard` | Dashboard que se abre |
| `launchOnBoot` | `true` | Arranca Fully al encender |
| `keepScreenOn` | `true` | Fully controla cuándo se apaga la pantalla |
| `restartOnCrash` | `true` | Reabre Fully si falla |
| `reloadEachSeconds` | `86400` | Recarga el dashboard una vez al día |
| `deleteCacheOnReload` | `true` | Limpia la caché al recargar (evita que se llene la memoria) |
| `reloadPageFailure` | `0` | **Importante**, ver la sección 10 |
| `timeToRestartUnresponsiveWebview` | `0` | **Importante**, ver la sección 10 |
| `reloadOnInternet` | `false` | Evita recargas al recuperar la conexión |
| `remoteAdmin` | `true` | Administración web en el puerto 2323 |
| `rootEnable` | `true` | Fully puede usar root (reinicio, pantalla) |
| `webviewDebugging` | `false` | Solo se activa para depurar |

Ejemplo:
```powershell
.\scripts\fully_set.ps1 -Panel 192.168.1.50 -Settings @{
    startURL = 'http://192.168.1.10:8123/lovelace/panel'
    launchOnBoot = $true
    reloadPageFailure = '0'
    timeToRestartUnresponsiveWebview = '0'
    reloadOnInternet = $false
}
```

Para la **contraseña de Remote Admin**, usa [`scripts/set_fully_password.ps1`](scripts/set_fully_password.ps1). La pide de forma oculta y no la deja en el historial:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\set_fully_password.ps1 -Panel 192.168.1.50
```

## 5. Desactivar apps innecesarias y liberar espacio
Con Fully ya no hacen falta la app **Companion de Home Assistant** ni **F-Droid**:
```powershell
adb -s 192.168.1.50:5555 shell su 0 pm clear io.homeassistant.companion.android
adb -s 192.168.1.50:5555 shell su 0 pm disable-user --user 0 io.homeassistant.companion.android
adb -s 192.168.1.50:5555 shell su 0 pm clear org.fdroid.fdroid
adb -s 192.168.1.50:5555 shell su 0 pm disable-user --user 0 org.fdroid.fdroid
```
(Para revertir: `pm enable <paquete>`.)

- En `/sdcard` había una copia del instalador de la app de Sonoff (`app-release.apk`) que se podía borrar.
- **No desactives** el launcher de Sonoff (`com.eWeLinkControlPanel`): incluye funciones del panel, como el puente Matter, y desactivarlo apenas libera memoria (~130 MB).
- `/data/logs` guarda los registros de los últimos arranques y se limpia solo.

## 6. Integración con Home Assistant
En HA ve a **Ajustes → Dispositivos y servicios → Añadir integración → Fully Kiosk Browser** y usa la IP del panel y la contraseña de Remote Admin.

Con esto obtienes:
- **Sensores:** batería, memoria, almacenamiento y estado de la pantalla, entre otros.
- **Controles:** brillo, pantalla y salvapantallas.
- **Botones:** *Reiniciar dispositivo*, *Reiniciar navegador*, *Cargar URL de inicio*.

## 7. Entrar sin usuario ni contraseña (trusted_networks)
Añade a `configuration.yaml` el fragmento [`home-assistant/configuration_trusted_networks.yaml`](home-assistant/configuration_trusted_networks.yaml) y **reinicia HA por completo**.

Ten en cuenta:
- `trusted_users` necesita el **ID** del usuario. Si falta, HA arranca en **modo seguro** con el error `Invalid Version4 UUID`.
- Pon `trusted_networks` **antes** que `homeassistant` en la lista.
- Limítalo a la IP del panel (`/32`), nunca a toda la red.

## 8. Reposo de la pantalla
La pantalla se "apaga" con el salvapantallas de Fully: fondo negro y brillo 0. No se apaga de verdad, así que el panel sigue conectado y despierta al instante.

```powershell
.\scripts\fully_set.ps1 -Panel 192.168.1.50 -Settings @{
    timeToScreensaverV2 = '60'                       # segundos sin uso
    screensaverBrightness = '0'
    screensaverWallpaperURL = 'fully://color#000000'
    stopScreensaverOnMotion = $true
    screenOnOnMotion = $true
    motionDetectionProximity = $true                 # despertar con el sensor de proximidad
}
```
El sensor de proximidad es de **corto alcance**: detecta una mano o que te acercas al panel, no el movimiento en toda la habitación.

## 9. Brillo día/noche
La automatización [`home-assistant/automatizacion_brillo_dia_noche.yaml`](home-assistant/automatizacion_brillo_dia_noche.yaml) hace lo siguiente:

| | De día | De noche |
|---|---|---|
| Brillo | 50 % (128) | 10 % (26) |
| Se enciende con | Proximidad o toque | Solo toque |

- **Cuándo se ejecuta:** al amanecer, al anochecer, al iniciar HA y al guardar la automatización.
- **Antes de guardarla:** sustituye la entidad de brillo y elige el panel como dispositivo en la acción *Fully Kiosk Browser: Set configuration*.

> **Tema claro/oscuro:** el tema lo decide el **perfil del usuario de HA**, no Fully. Si quieres cambiarlo automáticamente, puedes usar [Browser Mod](https://github.com/thomasloven/hass-browser_mod) (`browser_mod.set_theme`). Al final se descartó por simplicidad.

## 10. Problemas encontrados y soluciones

| Síntoma | Causa | Solución |
|---|---|---|
| El dashboard se recarga cada ~30 s | Fully cree que la página falló o que el WebView no responde (el websocket de HA lo confunde) | `reloadPageFailure = 0`, `timeToRestartUnresponsiveWebview = 0`, `reloadOnInternet = false` |
| Pide usuario y contraseña tras cada reinicio | La sesión no persiste | `trusted_networks` (sección 7) |
| HA arranca en modo seguro tras añadir `trusted_networks` | Falta el ID del usuario en `trusted_users` | Poner el ID real y reiniciar HA |
| Pantalla negra con marca de agua | El salvapantallas de Fully sin licencia | Licencia Fully Plus, o reiniciar Fully |
| Tras reiniciar Fully, se ve el launcher de Sonoff en lugar del dashboard | El launcher se pone delante | Volver a abrir Fully (`monkey ...` o el botón *Cargar URL de inicio*) |
| "NSPanelPro se ha detenido" al arrancar | Fallo del launcher de Sonoff al arrancar (MediaPlayer) | Cerrar el aviso; no afecta a Fully |
| No aparece el teclado virtual | Fully o el WebView no lo muestran | `adb shell input text` o `trusted_networks` |
| La automatización día/noche no hace nada | Quedó un marcador sin reemplazar, o se guardó después del atardecer | Revisar **Trazas** en HA; el disparador `automation_reloaded` la ejecuta al guardar |

Notas para depurar:
- El registro de Fully muestra `Load Start URL` cada vez que recarga.
- El WebView se puede inspeccionar con Chrome DevTools: activa `webviewDebugging` y ejecuta `adb forward tcp:9222 localabstract:webview_devtools_remote_<pid>`. Desactívalo al terminar.
- La zona horaria del panel viene como Asia/Shanghai, y el reloj va atrasado hasta que sincroniza por NTP. Tenlo en cuenta al leer los logs.

## 11. Scripts incluidos

| Script | Qué hace |
|---|---|
| [`scripts/fully_set.ps1`](scripts/fully_set.ps1) | Cambia uno o varios ajustes de Fully (con copia de seguridad en `/data/local/tmp`) |
| [`scripts/set_fully_password.ps1`](scripts/set_fully_password.ps1) | Pone la contraseña de Remote Admin sin dejarla en el historial |
| [`scripts/fully_estado.ps1`](scripts/fully_estado.ps1) | Muestra la app en primer plano, el brillo, el almacenamiento y los ajustes clave |
| [`home-assistant/automatizacion_brillo_dia_noche.yaml`](home-assistant/automatizacion_brillo_dia_noche.yaml) | Brillo y sensor de proximidad según día/noche |
| [`home-assistant/configuration_trusted_networks.yaml`](home-assistant/configuration_trusted_networks.yaml) | Acceso sin contraseña para el panel |

Para restaurar una copia de seguridad de Fully:
```powershell
adb -s 192.168.1.50:5555 shell "su 0 sh -c 'am force-stop de.ozerov.fully; ls -t /data/local/tmp/fully_prefs_backup_*.xml'"
# luego copia la que quieras sobre el archivo de preferencias, restaura dueño y permisos (chown/chmod 660) y abre Fully
```

## 12. Seguridad
- **ADB por red sin autorización y con root:** cualquiera en tu red puede controlar el panel. Mantén el panel en una red de confianza (o en una VLAN de IoT). También puedes desactivar la depuración ADB cuando no la uses.
- Cambia la **contraseña de Remote Admin** de Fully y no expongas el puerto 2323 fuera de tu red.
- **Usuario de HA del panel:** que no sea administrador, y `trusted_networks` limitado a la IP del panel.
- No subas a ningún repositorio tus contraseñas, tokens ni la licencia de Fully.

---

Licencia: MIT. Ver [LICENSE](LICENSE).
