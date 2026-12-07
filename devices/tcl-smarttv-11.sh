#!/usr/bin/env bash
# TCL Smart TV - Android 11
source "$(dirname "${BASH_SOURCE[0]}")/../core/core.sh" || exit 1

DEVICE_NAME="TCL Smart TV"
ANDROID_VERSION="11"

packages() {
    # --- Spyware / telemetry ---
    remove_pkg "com.google.android.feedback"           "Google feedback - error reporting"
    remove_pkg "com.tcl.guard"                         "TCL Safety Guard - permission/app/cache manager [replaced by appops]"
    remove_pkg "com.tcl.waterfall.overseas"            "TCL Waterfall - content recommendations & ads"
    remove_pkg "com.tcl.usercenter"                    "TCL User Center - account & telemetry"

    # --- TCL bloatware ---
    remove_pkg "com.tcl.esticker"                      "TCL eSticker - decorative stickers/widgets"
    remove_pkg "com.tcl.keyhelp"                       "TCL Key Help - on-screen button help"
    remove_pkg "com.tcl.factory.view"                  "TCL Factory View - factory testing"
    remove_pkg "com.tcl.partnercustomizer"             "TCL Partner Customizer - OEM/carrier customisation"
    remove_pkg "com.tcl.dashboard"                     "TCL Dashboard - proprietary widget panel"
    remove_pkg "com.tcl.messagebox"                    "TCL MessageBox - promotional notifications"
    remove_pkg "com.tcl.ttvs"                          "TCL TTVS - undocumented service [check remote after reboot]"
    # remove_pkg "com.tcl.settings"                    # keep - TCL settings submenu
    remove_pkg "com.tcl.suspension"                    "TCL Suspension - standby/quick-start management"
    remove_pkg "android.autoinstalls.config.tcl.device" "TCL auto-installer - default app config"

    # --- Google TV Launcher & screensavers ---
    remove_pkg "com.google.android.tvlauncher"         "Google TV Launcher (replaced by Projectivy)"
    remove_pkg "com.google.android.backdrop"           "Google Backdrop screensaver"
    remove_pkg "com.android.dreams.basic"              "Basic Daydreams screensaver"
    remove_pkg "com.google.android.tvrecommendations"  "TV recommendations engine (RAM/CPU hog)"

    # --- Voice & accessibility ---
    # remove_pkg "com.google.android.katniss"          # keep - Assistant voice search engine
    # remove_pkg "com.google.android.tv.assistant"     # keep - Google Assistant service
    # remove_pkg "com.google.android.tts"              # keep - Assistant text-to-speech
    # remove_pkg "com.tcl.micmanager"                  # keep - physical mic for Assistant
    remove_pkg "com.tcl.smartalexa"                    "TCL Alexa integration (not Google)"
    remove_pkg "com.google.android.marvin.talkback"    "TalkBack - screen reader"
    remove_pkg "com.tcl.hearaid"                       "TCL HearAid - hearing assistance"

    # --- Initial setup wizards ---
    remove_pkg "com.tcl.initsetup"                     "TCL Initial Setup Wizard"
    remove_pkg "com.tcl.useragreement"                 "TCL User Agreement (legal notice)"
    remove_pkg "com.tcl.copydatatotv"                  "TCL Copy Data to TV (mobile transfer)"
    remove_pkg "com.tcl.autopair"                      "TCL Autopair - remote pairing [can re-pair manually]"
    remove_pkg "com.google.android.onetimeinitializer" "Google one-time init (first boot)"
    remove_pkg "com.google.android.tungsten.setupwraith" "Android TV setup assistant"
    remove_pkg "com.google.android.partnersetup"       "Google partner setup (OEM config)"
    # remove_pkg "com.google.android.apps.nbu.smartconnect.tv" # keep - quick setup via Google Home
    remove_pkg "com.android.settings.intelligence"     "Settings intelligence (suggestions)"

    # --- Backup, sync, cloud ---
    remove_pkg "com.android.backupconfirm"             "Backup confirmation UI"
    remove_pkg "com.android.wallpaperbackup"           "Wallpaper backup"
    remove_pkg "com.android.sharedstoragebackup"       "Shared storage backup"
    remove_pkg "com.google.android.syncadapters.calendar" "Google Calendar sync"

    # --- Chromecast receiver ---
    # remove_pkg "com.google.android.apps.mediashell"  # keep - Chromecast receiver

    # --- Preinstalled streaming apps ---
    remove_pkg "com.amazon.amazonvideo.livingroom"     "Amazon Prime Video"
    remove_pkg "com.netflix.ninja"                     "Netflix"
    remove_pkg "au.com.stan.and"                       "Stan (Australian streaming)"
    remove_pkg "tv.wuaki.apptv"                        "Wuaki TV / Rakuten TV"
    remove_pkg "com.google.android.videos"             "Google Play Movies & TV"
    remove_pkg "com.google.android.youtube.tv"         "YouTube for TV"
    remove_pkg "com.google.android.youtube.tvmusic"    "YouTube Music for TV"
    remove_pkg "com.google.android.play.games"         "Google Play Games"
    remove_pkg "com.tcl.videoplayer"                   "TCL Video Player"
    remove_pkg "com.tcl.audioplayer"                   "TCL Audio Player"
    remove_pkg "com.tcl.imageplayer"                   "TCL Image Player"
    remove_pkg "com.tcl.ui_mediaCenter"                "TCL Media Center"

    # --- Miscellaneous system leftovers ---
    remove_pkg "com.android.cts.priv.ctsshim"          "CTS private shim (testing only)"
    remove_pkg "com.android.cts.ctsshim"               "CTS shim (testing only)"
    remove_pkg "com.android.htmlviewer"                "Basic HTML viewer"
    remove_pkg "com.android.providers.calendar"        "Calendar provider"
    remove_pkg "com.android.providers.userdictionary"  "User dictionary"
    remove_pkg "com.android.printspooler"              "Print spooler (useless on TV)"
    remove_pkg "com.android.vpndialogs"                "VPN dialogs (rarely needed)"
    remove_pkg "com.google.android.sss.authbridge"     "Google OAuth bridge (obsolete)"
    remove_pkg "com.google.android.tv.frameworkpackagestubs" "Compatibility stubs"

    # --- Android core ---
    # remove_pkg "android"                                             # system base
    # remove_pkg "com.android.systemui"                                # system UI
    # remove_pkg "com.android.shell"                                   # shell (used by adb)
    # remove_pkg "com.google.android.gms"                              # Google Play Services
    # remove_pkg "com.google.android.gsf"                              # Google Services Framework
    # remove_pkg "com.android.vending"                                 # Play Store
    # remove_pkg "com.google.android.packageinstaller"                 # APK installer
    # remove_pkg "com.google.android.webview"                          # WebView
    # remove_pkg "com.google.android.permissioncontroller"             # permission manager
    # remove_pkg "com.google.android.overlay.modules.permissioncontroller"
    # remove_pkg "com.google.android.overlay.modules.permissioncontroller.forframework"
    # remove_pkg "com.google.android.overlay.modules.ext.services"
    # remove_pkg "com.google.android.overlay.modules.modulemetadata.forframework"
    # remove_pkg "com.google.android.ext.services"
    # remove_pkg "com.google.android.ext.shared"
    # remove_pkg "com.google.android.modulemetadata"
    # remove_pkg "com.android.keychain"
    # remove_pkg "com.android.certinstaller"
    # remove_pkg "com.android.statementservice"
    # remove_pkg "com.android.providers.settings"
    # remove_pkg "com.android.providers.settings.auto_generated_rro_product__"
    # remove_pkg "com.android.providers.settings.auto_generated_rro_vendor__"
    # remove_pkg "com.android.providers.media"
    # remove_pkg "com.android.providers.media.module"
    # remove_pkg "com.android.providers.downloads"
    # remove_pkg "com.android.providers.contacts"
    # remove_pkg "com.android.providers.contacts.auto_generated_rro_product__"
    # remove_pkg "com.android.providers.tv"                            # EPG / live channels
    # remove_pkg "com.android.externalstorage"                         # USB/external storage
    # remove_pkg "com.android.companiondevicemanager"
    # remove_pkg "com.android.localtransport"
    # remove_pkg "com.android.proxyhandler"
    # remove_pkg "com.android.pacprocessor"
    # remove_pkg "com.android.se"                                      # Secure Element
    # remove_pkg "com.android.inputdevices"                            # input management
    # remove_pkg "com.android.location.fused"
    # remove_pkg "com.android.soundpicker"
    # remove_pkg "com.android.hotspot2.osulogin"
    # remove_pkg "com.android.captiveportallogin"
    # remove_pkg "com.android.dynsystem"
    # remove_pkg "com.google.android.inputmethod.latin"                # keyboard

    # --- Network & connectivity (DO NOT REMOVE) ---
    # remove_pkg "com.android.bluetooth"
    # remove_pkg "com.android.bluetooth.auto_generated_rro_product__"
    # remove_pkg "com.android.bluetooth.auto_generated_rro_vendor__"
    # remove_pkg "com.android.networkstack.inprocess"
    # remove_pkg "com.android.networkstack.tethering.inprocess"
    # remove_pkg "com.android.networkstack.tethering.inprocess.rro"
    # remove_pkg "com.android.networkstack.tethering.rro"
    # remove_pkg "com.android.networkstack.permissionconfig"
    # remove_pkg "com.android.tethering.overlay"
    # remove_pkg "com.android.tethering.overlay.gsi"
    # remove_pkg "com.android.wifi.resources"
    # remove_pkg "com.android.wifi.resources.rro"
    # remove_pkg "com.tcl.wifi.resources.overlay"
    # remove_pkg "android.auto_generated_rro_product__"
    # remove_pkg "android.auto_generated_rro_vendor__"

    # --- TCL hardware/firmware (DO NOT REMOVE) ---
    # remove_pkg "com.tcl.system.server"                               # TCL system process
    # remove_pkg "com.tcl.tcl_bt_rcu_service"   # keep - Bluetooth remote
    # remove_pkg "com.tcl.tvinput"                                     # HDMI / tuner inputs
    # remove_pkg "com.tcl.providers.config"                            # shared config
    # remove_pkg "com.tcl.tv"                                          # Live TV App
    # remove_pkg "com.tcl.android.webview"                             # TCL WebView variant
    # remove_pkg "com.android.tv.settings"                             # native TV settings
    # remove_pkg "com.android.tv.settings.gms.resoverlay"              # settings overlay
    # remove_pkg "com.google.android.tv.remote.service"                # remote service

    # --- Google Assistant / Home / Play Store ---
    # remove_pkg "com.google.android.katniss"                          # keep - voice search
    # remove_pkg "com.google.android.tv.assistant"                     # keep - Assistant
    # remove_pkg "com.google.android.tts"                              # keep - TTS
    # remove_pkg "com.google.android.apps.nbu.smartconnect.tv"         # keep - Google Home setup
    # remove_pkg "com.tcl.micmanager"                                  # keep - mic
    # remove_pkg "com.android.vending"                                 # keep - Play Store
}

extra_steps() {
    # TCL Guard is removed above, so allow auto-start through appops.
    if is_installed "$TVQA_PKG"; then
        try appops set "$TVQA_PKG" APP_AUTO_START allow
    fi
}

notes() {
    echo "  Settings > Developer options:"
    echo "  1. Logger buffer size:   1 MB"
    echo "  2. Background processes: at most 1"
    echo "  3. HWUI renderer:        skiagl"
    echo "  4. Press Home and confirm Projectivy as launcher"
}

main
