#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/../core/core.sh"
source "$ROOT_DIR/core/tv-utils.sh"   # Android TV: Projectivy Launcher + tvQuickActions

DEVICE_NAME="TCL Smart TV (C06)"
DEVICE_MODEL="Smart TV"
ANDROID_VERSION="11"

# APKs to install on this TV (only the ones listed here): apk_app NAME [SOURCE] [ASSET_REGEX]
#   SOURCE: https://.../file.apk | github:owner/repo | local (default: file already in apks/NAME.apk)
apps() {
    apk_app projectivy github:spocky/miproja1
    apk_app shizuku github:rushiranpise/Shizuku-Next '^shizuku-next\.apk$'
    apk_app tvQuickActionsPro3.7.0Mod
    apk_app art-compiler github:knives69/art-auto-optimizer
    apk_app bluetooth-controler github:saihgupr/AndroidTVBluetooth
    apk_app smarttube github:yuliskov/SmartTube '^[Ss]mart[Tt]ube.*armeabi.*\.apk$'
}

packages() {
    # ===== 1. Streaming / media / juegos preinstalados (removed) =====
    remove_pkg "com.amazon.amazonvideo.livingroom"   "Prime Video preinstalado"
    remove_pkg "com.netflix.ninja"                   "Netflix preinstalado (receptor de arranque)"
    remove_pkg "tv.wuaki.apptv"                      "Rakuten TV preinstalado"
    remove_pkg "com.google.android.youtube.tv"       "YouTube TV preinstalado"
    remove_pkg "com.google.android.youtube.tvmusic"  "YouTube Music TV"
    remove_pkg "com.google.android.videos"           "Google TV / Play Peliculas"
    remove_pkg "com.google.android.play.games"       "Google Play Juegos"
    remove_pkg "au.com.stan.and"                     "Stan (streaming Australia), ya deshabilitado"

    # ===== 2. Telemetria, anuncios, recomendaciones y feedback (removed) =====
    remove_pkg "com.google.android.tvrecommendations" "Recomendaciones del home (19 MB RAM) + notification listener"
    remove_pkg "com.tcl.waterfall.overseas"          "TCL Waterfall: contenido/publicidad en el home"
    remove_pkg "com.tcl.messagebox"                  "TCL MessageBox: avisos y promociones"
    remove_pkg "com.tcl.dashboard"                   "TCL Dashboard: panel de contenido/promociones"
    remove_pkg "com.google.android.backdrop"         "Salvapantallas Ambient de Google (usa Backdrop)"
    remove_pkg "com.google.android.feedback"         "Cliente de feedback/informes de errores de Google"
    remove_pkg "com.google.android.onetimeinitializer" "Inicializador de un solo uso de Google"
    remove_pkg "com.google.android.partnersetup"     "Partner setup: instalaciones de apps de socios"
    remove_pkg "android.autoinstalls.config.tcl.device" "Autoinstalacion de apps de socio TCL (config)"
    remove_pkg "com.google.android.apps.nbu.smartconnect.tv" "Smart Connect TV: emparejado/promos con el movil"

    # ===== 3. Bloat TCL (removed) =====
    disable_pkg "com.tcl.partnercustomizer"          "Personalizador de socios/operador (9 MB RAM)"
    disable_pkg "com.tcl.copydatatotv"               "Copiar datos del movil a la TV"
    disable_pkg "com.tcl.esticker"                   "E-sticker (etiqueta digital del producto)"
    remove_pkg  "com.tcl.hearaid"                    "Ayuda auditiva TCL"
    disable_pkg "com.tcl.keyhelp"                    "Ayuda de teclas del mando"
    remove_pkg  "com.tcl.smartalexa"                 "Alexa de TCL"
    remove_pkg  "com.tcl.useragreement"              "Acuerdo de usuario/privacidad TCL"
    remove_pkg  "com.tcl.usercenter"                 "Cuenta TCL / centro de usuario"
    disable_pkg "com.tcl.factory.view"               "Menu de fabrica (test)"
    disable_pkg "com.tcl.audioplayer"                "Reproductor de audio TCL (USB)"
    disable_pkg "com.tcl.imageplayer"                "Visor de imagenes TCL (USB)"
    disable_pkg "com.tcl.videoplayer"                "Reproductor de video TCL (USB)"
    disable_pkg "com.tcl.ui_mediaCenter"             "Media Center TCL (USB)"
    disable_pkg "com.tcl.initsetup"                  "Asistente de configuracion inicial TCL"
    disable_pkg "com.google.android.tungsten.setupwraith" "Asistente de configuracion Google TV (setup ya completado). Si haces reset de fabrica, restaurarlo"

    # ===== 4. AOSP / Google sobrante (removed) =====
    disable_pkg "com.google.android.tts"             "Sintesis de voz Google (solo TalkBack/lecturas)"
    disable_pkg "com.google.android.marvin.talkback" "TalkBack, accesibilidad no usada"
    remove_pkg  "com.android.backupconfirm"          "Confirmacion de backup"
    disable_pkg "com.android.localtransport"         "Transporte de backup local"
    remove_pkg  "com.android.sharedstoragebackup"    "Backup de almacenamiento compartido"
    disable_pkg "com.android.wallpaperbackup"        "Backup de fondos de pantalla"
    remove_pkg  "com.android.dreams.basic"           "Salvapantallas basico"
    disable_pkg "com.android.dynsystem"              "Dynamic System Updates (instalador GSI)"
    remove_pkg  "com.android.htmlviewer"             "Visor HTML"
    remove_pkg  "com.android.printspooler"           "Servicio de impresion"
    disable_pkg "com.android.providers.calendar"     "Proveedor de calendario"
    disable_pkg "com.google.android.syncadapters.calendar" "Sincronizacion de calendario Google"
    remove_pkg  "com.android.settings.intelligence"  "Sugerencias/busqueda de Ajustes"
    remove_pkg  "com.android.statementservice"       "Verificacion de enlaces de apps"
    disable_pkg "com.google.android.tv.frameworkpackagestubs" "Stubs de paquetes del framework"

    # ===== 5. Launcher de Google (removed, ULTIMO: requiere Projectivy instalado por tv-utils) =====
    # RIESGO: hint=core. Si Projectivy no queda instalado/predeterminado la TV se queda sin home.
    # Si falla: pm enable com.google.android.tvlauncher
    disable_pkg "com.google.android.tvlauncher"      "Launcher de Google TV (132 MB RAM), sustituido por Projectivy"

    # ===== 6. Voz, cast y mando (kept) =====
    # remove_pkg "com.google.android.katniss"        "Asistente/voz - KEEP: control por voz pedido; es voice_interaction_service y reconocimiento"
    # remove_pkg "com.google.android.tv.assistant"   "Integracion Asistente TV - KEEP: dependencia del control por voz (UID system)"
    # remove_pkg "com.google.android.apps.mediashell" "Chromecast integrado - KEEP: enviar contenido desde el movil"
    # remove_pkg "com.google.android.tv.remote.service" "Servicio de mando Google TV - KEEP: app movil como mando"
    # remove_pkg "com.tcl.tcl_bt_rcu_service"        "Servicio BT del mando - KEEP: mando por Bluetooth"
    # remove_pkg "com.tcl.autopair"                  "Autoemparejado del mando - KEEP: emparejado del mando BT"
    # remove_pkg "com.tcl.micmanager"                "UNKNOWN: gestor de micro (probable micro del mando) - KEEP: voz"
    # remove_pkg "com.google.android.inputmethod.latin" "Gboard - KEEP: teclado"
    # remove_pkg "com.android.inputdevices"          "Dispositivos de entrada - KEEP: teclado/mando"

    # ===== 7. TV / HDMI / entradas / sistema TCL (kept) =====
    # remove_pkg "com.tcl.tv"                        "App principal de TV - KEEP: sintonizador, entradas, HDMI"
    # remove_pkg "com.tcl.tvinput"                   "TV input service - KEEP: cambio de entradas HDMI/tuner"
    # remove_pkg "com.android.providers.tv"          "Proveedor de TV (canales) - KEEP: TV Input Framework"
    # remove_pkg "com.tcl.system.server"             "Servidor de sistema TCL - KEEP: persistente, UID system"
    # remove_pkg "com.tcl.settings"                  "Ajustes TCL (imagen/sonido) - KEEP"
    # remove_pkg "com.tcl.providers.config"          "Proveedor de configuracion TCL - KEEP"
    remove_pkg "com.tcl.suspension"                "UNKNOWN: gestion de suspension/standby - KEEP PD: Quick Panel APP"
    # remove_pkg "com.android.tv.settings"           "Ajustes de Android TV - KEEP"
    # remove_pkg "com.tcl.ttvs"                      "UNKNOWN: TCL TV Services (instalador de apps TCL, 16 MB, UID system) - KEEP hasta probar"
    remove_pkg "com.tcl.guard"                     "UNKNOWN: TCL Guard (UID system, servicio en primer plano) - KEEP hasta probar"

    # ===== 8. Red / Bluetooth / ubicacion (kept) =====
    # remove_pkg "com.android.bluetooth"             "Bluetooth - KEEP"
    # remove_pkg "com.android.captiveportallogin"    "Portal cautivo Wi-Fi - KEEP: login de redes"
    # remove_pkg "com.android.networkstack.inprocess" "Network stack - KEEP"
    # remove_pkg "com.android.networkstack.permissionconfig" "Permisos network stack - KEEP"
    # remove_pkg "com.android.networkstack.tethering.inprocess" "Tethering (APEX) - KEEP"
    # remove_pkg "com.android.pacprocessor"          "Proxy PAC - KEEP: red/proxy"
    # remove_pkg "com.android.proxyhandler"          "Proxy handler - KEEP: red/proxy"
    # remove_pkg "com.android.vpndialogs"            "Dialogos VPN - KEEP: apps VPN"
    # remove_pkg "com.android.hotspot2.osulogin"     "Hotspot 2.0 (APEX) - KEEP"
    # remove_pkg "com.android.wifi.resources"        "Recursos Wi-Fi (APEX) - KEEP"
    # remove_pkg "com.android.location.fused"       "Ubicacion fused - KEEP"
    # remove_pkg "com.android.companiondevicemanager" "Gestor de dispositivos asociados - KEEP: emparejado BT"

    # ===== 9. Google core (kept) =====
    # remove_pkg "com.google.android.gms"            "Google Play Services - KEEP"
    # remove_pkg "com.google.android.gsf"            "Google Services Framework - KEEP"
    # remove_pkg "com.android.vending"               "Play Store - KEEP"
    # remove_pkg "com.google.android.sss.authbridge" "Auth bridge - KEEP: UID compartido con GMS"
    # remove_pkg "com.google.android.webview"        "WebView - KEEP"
    # remove_pkg "com.google.android.trichromelibrary_443009130" "Trichrome - KEEP: libreria de WebView"
    # remove_pkg "com.tcl.android.webview"           "WebView TCL - KEEP: proveedor de respaldo del sistema"
    # remove_pkg "com.google.android.ext.services"   "Ext services (APEX) - KEEP"
    # remove_pkg "com.google.android.ext.shared"     "Ext shared - KEEP: dependencia de ext.services"
    # remove_pkg "com.google.android.modulemetadata" "Metadatos de modulos Mainline - KEEP"
    # remove_pkg "com.google.android.packageinstaller" "Instalador de paquetes - KEEP"
    # remove_pkg "com.google.android.permissioncontroller" "Controlador de permisos (APEX) - KEEP"

    # ===== 10. Sistema base (kept) =====
    # remove_pkg "android"                           "Framework - KEEP"
    # remove_pkg "com.android.systemui"              "System UI - KEEP"
    # remove_pkg "com.android.se"                    "Secure Element - KEEP: core"
    # remove_pkg "com.android.certinstaller"         "Instalador de certificados - KEEP"
    # remove_pkg "com.android.keychain"              "Keychain - KEEP"
    # remove_pkg "com.android.externalstorage"       "Almacenamiento externo - KEEP: USB/SAF"
    # remove_pkg "com.android.cts.ctsshim"           "CTS shim - KEEP: shim del framework"
    # remove_pkg "com.android.cts.priv.ctsshim"      "CTS priv shim - KEEP: shim del framework"
    # remove_pkg "com.android.providers.contacts"    "Proveedor de contactos - KEEP: core"
    # remove_pkg "com.android.providers.downloads"   "Descargas - KEEP: core"
    # remove_pkg "com.android.providers.media"       "Proveedor de medios - KEEP: core"
    # remove_pkg "com.android.providers.media.module" "Media provider (APEX) - KEEP"
    # remove_pkg "com.android.providers.settings"    "Proveedor de ajustes - KEEP: core"
    # remove_pkg "com.android.providers.userdictionary" "Diccionario de usuario - KEEP: UID compartido con contactos, lo usa Gboard"
    # remove_pkg "com.android.soundpicker"           "Selector de sonidos - KEEP: UID compartido con media"
    # remove_pkg "com.android.shell"                 "Shell (ADB) - KEEP"

    # ===== 11. Overlays (kept) =====
    # remove_pkg "android.auto_generated_rro_product__" "Overlay producto - KEEP"
    # remove_pkg "android.auto_generated_rro_vendor__" "Overlay vendor - KEEP"
    # remove_pkg "com.android.bluetooth.auto_generated_rro_product__" "Overlay Bluetooth producto - KEEP"
    # remove_pkg "com.android.bluetooth.auto_generated_rro_vendor__" "Overlay Bluetooth vendor - KEEP"
    # remove_pkg "com.android.networkstack.tethering.inprocess.rro" "Overlay tethering - KEEP"
    # remove_pkg "com.android.networkstack.tethering.rro" "Overlay tethering - KEEP"
    # remove_pkg "com.android.providers.contacts.auto_generated_rro_product__" "Overlay contactos - KEEP"
    # remove_pkg "com.android.providers.settings.auto_generated_rro_product__" "Overlay ajustes producto - KEEP"
    # remove_pkg "com.android.providers.settings.auto_generated_rro_vendor__" "Overlay ajustes vendor - KEEP"
    # remove_pkg "com.android.tethering.overlay"     "Overlay tethering - KEEP"
    # remove_pkg "com.android.tethering.overlay.gsi" "Overlay tethering GSI - KEEP"
    # remove_pkg "com.android.tv.settings.gms.resoverlay" "Overlay Ajustes TV - KEEP"
    # remove_pkg "com.android.wifi.resources.rro"    "Overlay Wi-Fi - KEEP"
    # remove_pkg "com.google.android.overlay.modules.ext.services" "Overlay ext services - KEEP"
    # remove_pkg "com.google.android.overlay.modules.modulemetadata.forframework" "Overlay modulemetadata - KEEP"
    # remove_pkg "com.google.android.overlay.modules.permissioncontroller" "Overlay permission controller - KEEP"
    # remove_pkg "com.google.android.overlay.modules.permissioncontroller.forframework" "Overlay permission controller - KEEP"
    # remove_pkg "com.tcl.wifi.resources.overlay"    "Overlay Wi-Fi TCL - KEEP"
}

tweaks() { apply_tweaks; }   # Aviso: apply_tweaks desactiva las comprobaciones de Play Protect

notes() {
    echo "1) Comprueba que Projectivy Launcher es el launcher por defecto ANTES de reiniciar."
    echo "2) Tras reiniciar prueba: HDMI/entradas, mando (IR y BT), voz, enviar contenido desde el movil, Wi-Fi."
    echo "3) El salvapantallas Ambient queda sin componente; cambialo en Ajustes si hace falta."
    echo "4) Si algo falla: pm enable <paquete> o usa --revert."
}

main "$@"
