#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/../core/core.sh"

DEVICE_NAME="Xiaomi Watch 2 Pro"
DEVICE_MODEL="Xiaomi Watch 2 Pro"
ANDROID_VERSION="14"

# Usage profile (answers given): KEEP Google Wallet, Google Maps, Calendar, Contacts, Messages (SMS),
# SIM/eSIM + calls, Xiaomi Health/Sport, Weather, Compass/Barometer/Recorder.
# NOT used: Assistant/TTS, YouTube Music, remote camera/remote controller.
# Order: removal groups from lowest to highest risk, then the kept groups.
# Dependencies: if you restore com.google.android.wearable.assistant, restore com.google.android.tts too.

packages() {
    # ===== 1. Google extras and media  (removed) =====
    remove_pkg "com.google.android.apps.youtube.music"   "YouTube Music for Wear - streaming app (stopped, never opened)"
    # remove_pkg "com.google.android.marvin.talkback"      "TalkBack screen reader - accessibility is off (accessibility_enabled=0)"
    # remove_pkg "com.google.android.clockwork.flashlight" "Flashlight app (white screen) - launcher shortcut only"

    # ===== 2. Xiaomi vendor apps  (removed) =====
    remove_pkg "com.xiaomi.retailplayer"                 "Retail demo player (already disabled by user) - store demo mode"
    remove_pkg "com.xiaomi.wear.camera"                  "Remote shutter for the phone camera - not used"
    remove_pkg "com.xiaomi.wear.remotecontroller"        "Xiaomi remote controller (persistent, BT/Nearby scanning) - not used"

    # ===== 3. Stock Android tools  (removed) =====
    # remove_pkg "com.android.apps.tag"                    "NFC Tag reader app - not needed for payments (Wallet uses Play Services HCE)"
    remove_pkg "com.android.backupconfirm"               "adb backup/restore confirmation dialog"
    remove_pkg "com.android.devicediagnostics"           "Device diagnostics tool - factory/service test app"
    remove_pkg "com.android.managedprovisioning"         "Enterprise/work-profile provisioning (boot receiver) - device is not managed"
    remove_pkg "com.android.carrierdefaultapp"           "Carrier default app - carrier portal/network action prompts"

    # ===== 4. Extra services and weather provider  (removed) =====
    # remove_pkg "android.ext.services"                    "Android Extservices - notification adjustments/smart replies (5 MB RAM, SMS/LOC perms)"
    # remove_pkg "com.google.android.ext.shared"           "Ext Shared library - only used by android.ext.services (remove together)"
    # remove_pkg "com.google.android.wearable.dwf.weather" "Google default weather provider for watch faces - Xiaomi Weather is kept instead"

    # ===== 5. Voice assistant and speech  (removed) =====
    #   Role holder ASSISTANT. Removing it leaves no assistant; long-press on button does nothing.
    #   Removing TTS also disables voice dictation (it is the speech recognition service).
    # remove_pkg "com.google.android.wearable.assistant"   "Google Assistant for Wear (42 MB RAM, 7.7 mAh in window, MIC/LOC/SMS perms)"
    # remove_pkg "com.google.android.tts"                  "Google Text-to-speech + speech recognition service (65 MB RAM) --> breaks settings"

    # ===== 6. Backup and shared-UID extras  (removed) =====
    #   These share a UID with critical packages: removing only the package for user 0 is safe, the UID stays.
    remove_pkg "com.android.localtransport"              "Local backup transport (test transport) - shares UID system"
    remove_pkg "com.android.calllogbackup"               "Call log backup agent - shares UID with contacts provider"
    remove_pkg "com.android.providers.contactkeys"       "E2EE contact keys provider - shares UID with contacts provider"

    # ===== 7. Google Play, Google Services and Google apps  (mixed) =====
    restrict_pkg "com.android.vending"                   "Play Store - KEEP installed but forbid background (116 MB RAM, 7.9 mAh); auto-updates only when opened"
    # remove_pkg "com.google.android.gms"                "Google Play Services (core) - KEEP: everything depends on it, NFC payments (TpHceService)"
    # remove_pkg "com.google.android.gsf"                "Google Services Framework - KEEP: needed by Play Services/Play Store (shares UID with gms)"
    # remove_pkg "com.google.android.apps.messaging"     "Google Messages - KEEP: SMS role holder (user uses SMS)"
    # remove_pkg "com.google.android.apps.walletnfcrel"  "Google Wallet - KEEP: NFC payments (user uses it)"
    # remove_pkg "com.google.android.apps.maps"          "Google Maps for Wear - KEEP: user uses it"
    # remove_pkg "com.google.android.calendar"           "Google Calendar - KEEP: user uses it (provider com.android.providers.calendar depends on it)"
    # remove_pkg "com.google.android.contacts"           "Google Contacts - KEEP: user uses it"
    # remove_pkg "com.google.android.gsmediator"         "UNKNOWN: WearGoogleServicesMediator (system/app, no process, no RAM) - kept as precaution"
    # remove_pkg "com.google.android.wearable.frameworkpackagestubs" "UNKNOWN: Clockwork framework package stubs (no process) - kept as precaution, Play Services may query it"

    # ===== 8. Core system, UI and framework  (kept) =====
    # remove_pkg "android"                                "Android framework (framework-res) - KEEP: essential"
    # remove_pkg "com.xiaomi.wearos.sysui"                "Xiaomi Wear SysUI / HOME role - KEEP: launcher and system UI"
    # remove_pkg "com.google.android.apps.wearable.settings" "Wear Settings - KEEP: essential (persistent)"
    # remove_pkg "com.google.android.apps.wearable.systemui" "Clockwork SystemUI - KEEP: essential (persistent)"
    # remove_pkg "com.google.wear.services"               "Wear Services - KEEP: core Wear OS services (home package, notification collector)"
    # remove_pkg "com.google.android.inputmethod.latin"   "Gboard for Wear - KEEP: only keyboard (IME)"
    # remove_pkg "com.android.inputdevices"               "Input devices - KEEP: essential (shares UID system)"
    # remove_pkg "com.android.keychain"                   "KeyChain - KEEP: credential storage (shares UID system)"
    # remove_pkg "com.android.location.fused"             "Fused location provider - KEEP: location for Maps/Wallet (shares UID system)"
    # remove_pkg "com.android.providers.settings"         "Settings provider - KEEP: essential (shares UID system)"
    # remove_pkg "com.android.shell"                      "Shell - KEEP: ADB access"
    # remove_pkg "com.android.certinstaller"              "Certificate installer - KEEP: core"
    # remove_pkg "com.android.intentresolver"             "Intent resolver/chooser - KEEP: core"
    # remove_pkg "com.google.android.packageinstaller"    "Package installer - KEEP: core"
    # remove_pkg "com.android.providers.contacts"         "Contacts provider - KEEP: core (contacts/dialer/SMS)"
    # remove_pkg "com.android.providers.calendar"         "Calendar provider - KEEP: user uses Calendar"
    # remove_pkg "com.android.providers.downloads"        "Download provider - KEEP: core (shares UID with media provider)"
    # remove_pkg "com.android.providers.media"            "Media provider (legacy) - KEEP: core (shares UID android.media)"
    # remove_pkg "com.android.providers.blockednumber"    "Blocked numbers provider - KEEP: used by Telecom/Dialer (calls kept)"
    # remove_pkg "com.android.providers.userdictionary"   "User dictionary provider - KEEP: used by the keyboard"
    # remove_pkg "com.android.soundpicker"                "Ringtone/sound picker - KEEP: used by Settings for call ringtone (shares UID android.media)"
    # remove_pkg "com.google.android.clockwork.modes"     "Wear Modes (DND, theater, bedtime) - KEEP: quick settings depend on it (shares UID system)"
    # remove_pkg "com.android.wearable.resources"         "Wear OS shared resources package - KEEP: Wear system apps use it"
    # remove_pkg "com.google.android.clockwork.font.sandbox.impl" "Watch face font sandbox - KEEP: watch face rendering"
    # remove_pkg "com.google.wear.watchface.runtime"      "Declarative watch face runtime - KEEP: renders Play watch faces, no RAM cost"
    # remove_pkg "com.google.android.wearable.protolayout.renderer" "Tiles renderer (ProtoLayout) - KEEP: SysUI tiles depend on it"
    # remove_pkg "com.google.android.wearable.media.sessions" "Media sessions/controls - KEEP: home package, media controls"
    # remove_pkg "com.google.android.wearable.app"        "Wear OS app (BROWSER role, companion/connectivity) - KEEP: phone pairing and proxy"
    # remove_pkg "com.google.android.wearable.setupwizard" "Setup wizard - KEEP: home package, needed for pairing/reset"
    # remove_pkg "com.android.modulemetadata"             "Mainline module metadata - KEEP: Play system updates"

    # ===== 9. Telephony, SIM, eSIM, NFC and emergency  (kept) =====
    # remove_pkg "com.android.phone"                      "Telephony (radio UID) - KEEP: SIM/calls (user uses them)"
    # remove_pkg "com.android.stk"                        "SIM Toolkit - KEEP: SIM function (shares UID radio)"
    # remove_pkg "com.android.mms.service"                "MMS service - KEEP: SMS/MMS (shares UID radio)"
    # remove_pkg "com.android.ons"                        "Opportunistic network service - KEEP: telephony (shares UID radio)"
    # remove_pkg "com.android.providers.telephony"        "Telephony provider - KEEP: SMS/calls (shares UID radio)"
    # remove_pkg "com.android.carrierconfig"              "Carrier configuration - KEEP: needed by telephony/SIM"
    # remove_pkg "com.android.cellbroadcastreceiver"      "Cell broadcast (legacy) - KEEP: emergency alerts"
    # remove_pkg "com.android.server.telecom"             "Telecom - KEEP: call framework (shares UID system)"
    # remove_pkg "com.google.android.dialer"              "Wear Dialer - KEEP: DIALER role holder (calls used)"
    # remove_pkg "com.google.android.euicc.wear"          "eSIM manager - KEEP: user uses SIM/eSIM"
    # remove_pkg "com.android.nfc"                        "NFC service - KEEP: Wallet payments"
    # remove_pkg "com.android.se"                         "Secure Element - KEEP: NFC payments (secure_element UID)"
    # remove_pkg "com.google.android.clockwork.nfc"       "NFC placement hint UI - KEEP: shown when tapping to pay (Wallet kept)"

    # ===== 10. Network, pairing and ADB access  (kept) =====
    # remove_pkg "com.android.networkstack"               "Network stack - KEEP: Wi-Fi/connectivity (network_stack UID)"
    # remove_pkg "com.android.companiondevicemanager"     "Companion device manager - KEEP: phone pairing over Bluetooth"
    # remove_pkg "com.xiaomi.wirelessadb"                 "Xiaomi wireless ADB - KEEP: this script runs over ADB Wi-Fi (adb_wifi_enabled=1, tcp 5555)"

    # ===== 11. Xiaomi watch apps, health and clocks  (kept) =====
    # remove_pkg "com.xiaomi.wearable"                    "Xiaomi companion relay (ro.oem.companion_package) - KEEP: phone sync, Mi Fitness link (UID system)"
    # remove_pkg "com.xiaomi.wear.fitness"                "Xiaomi Fitness (health/sport) - KEEP: user uses Health/Sport (UID system)"
    # remove_pkg "com.xiaomi.wear.fitness.whs_service"    "Xiaomi Health service - KEEP: health data backend for Fitness (UID system)"
    # remove_pkg "com.google.android.wearable.healthservices" "Wear Health Services - KEEP: sensor/health API used by Fitness"
    # remove_pkg "com.xiaomi.wearable.watchface"          "Xiaomi watch face app - KEEP: default watch faces (UID system)"
    # remove_pkg "com.xiaomi.wearweather"                 "Xiaomi Weather - KEEP: user uses Weather (UID system)"
    # remove_pkg "com.xiaomi.barometric"                  "Barometer/altimeter app - KEEP: user uses it"
    # remove_pkg "com.xiaomi.wearcompass"                 "Compass app - KEEP: user uses it"
    # remove_pkg "com.xiaomi.recorder"                    "Voice recorder - KEEP: user uses it"
    # remove_pkg "com.xiaomi.account"                     "Xiaomi account service - KEEP: account used by Fitness/companion sync"
    # remove_pkg "com.google.android.deskclock"           "Google Clock (alarms, timer, stopwatch) - KEEP: alarms are a core watch function; not asked, uncomment to remove"
    remove_pkg "com.xiaomi.worldclock"                  "Xiaomi World Clock + alarm/bedtime broadcasts - KEEP: not asked, uncomment to remove (UID system)"
    # remove_pkg "com.xiaomi.miservice"                   "UNKNOWN: Xiaomi MiService (persistent, UID system, boot receiver) - kept as precaution"
    # remove_pkg "com.xiaomi.wearos.firebase"             "UNKNOWN: Xiaomi Wear OS push/Firebase receiver (persistent, 0.28 mAh) - kept as precaution, may carry Fitness notifications"

    # ===== 12. Qualcomm / QTI / CodeAurora chipset  (kept) =====
    # remove_pkg "com.qualcomm.timeservice"               "Qualcomm time service - KEEP: chipset"
    # remove_pkg "com.qualcomm.qti.aonutility"            "Always-on utility (sensor hub) - KEEP: chipset"
    # remove_pkg "com.qualcomm.qti.powerstatemanagerservice" "Power state manager - KEEP: chipset"
    # remove_pkg "com.qualcomm.qti.cne"                   "Connectivity Engine - KEEP: chipset (shares UID qtidataservices)"
    # remove_pkg "com.qualcomm.qti.ims"                   "IMS settings - KEEP: chipset/VoLTE"
    # remove_pkg "com.qualcomm.qti.poweroffalarm"         "Power-off alarm - KEEP: chipset"
    # remove_pkg "com.qualcomm.qti.telephonyservice"      "QTI telephony service - KEEP: chipset (shares UID qtiphone)"
    # remove_pkg "com.qualcomm.qcrilmsgtunnel"            "QCRIL message tunnel - KEEP: chipset (shares UID qtiphone)"
    # remove_pkg "com.qualcomm.uimremoteclient"           "UIM remote client - KEEP: chipset (SIM)"
    # remove_pkg "com.qualcomm.uimremoteserver"           "UIM remote server - KEEP: chipset (SIM)"
    # remove_pkg "com.qti.confuridialer"                  "Conference URI dialer - KEEP: chipset"
    # remove_pkg "com.qti.qualcomm.datastatusnotification" "Data status notification - KEEP: chipset (shares UID radio)"
    # remove_pkg "com.qti.service.colorservice"           "Display color service - KEEP: chipset"
    # remove_pkg "com.qti.snapdragon.qdcm_ff"             "Qualcomm display color manager - KEEP: chipset (shares UID system)"
    # remove_pkg "org.codeaurora.ims"                     "IMS service (VoLTE/VoWiFi) - KEEP: chipset, calls kept"
    # remove_pkg "vendor.qti.hardware.cacert.server"      "CA cert server - KEEP: chipset (shares UID qtidataservices)"
    # remove_pkg "vendor.qti.iwlan"                       "IWLAN service (Wi-Fi calling) - KEEP: chipset (shares UID qtidataservices)"

    # ===== 13. Overlays, APEX modules and resources  (kept) =====
    # remove_pkg "android.auto_generated_characteristics_rro" "Framework overlay (RRO) - KEEP: overlay"
    # remove_pkg "com.android.companiondevicemanager.auto_generated_characteristics_rro" "CDM overlay (RRO) - KEEP: overlay"
    # remove_pkg "com.android.phone.auto_generated_characteristics_rro" "Telephony overlay (RRO) - KEEP: overlay"
    # remove_pkg "com.android.providers.telephony.auto_generated_characteristics_rro" "Telephony provider overlay (RRO) - KEEP: overlay"
    # remove_pkg "com.google.android.wearable.app.overlay.sysui.default" "SysUI default overlay (RRO) - KEEP: overlay"
    # remove_pkg "com.android.wifi.resources.overlay.target" "Wi-Fi resources overlay target - KEEP: overlay"
    # remove_pkg "com.android.adservices.api"             "Ad Services API (APEX) - KEEP: updatable module, not removable"
    # remove_pkg "com.android.bluetooth"                  "Bluetooth (APEX) - KEEP: essential"
    # remove_pkg "com.android.cellbroadcastreceiver.module" "Cell broadcast app (APEX) - KEEP: emergency alerts"
    # remove_pkg "com.android.cellbroadcastservice"       "Cell broadcast service (APEX) - KEEP: emergency alerts (shares UID network_stack)"
    # remove_pkg "com.android.connectivity.resources"     "Connectivity resources (APEX) - KEEP: networking"
    # remove_pkg "com.android.cts.ctsshim"                "CTS shim (APEX) - KEEP: module infrastructure"
    # remove_pkg "com.android.cts.priv.ctsshim"           "CTS priv shim (APEX) - KEEP: module infrastructure"
    # remove_pkg "com.android.devicelockcontroller"       "Device lock controller (APEX) - KEEP: module, not removable"
    # remove_pkg "com.android.federatedcompute.services"  "Federated compute (APEX) - KEEP: updatable module, not removable"
    # remove_pkg "com.android.health.connect.backuprestore" "Health Connect backup/restore (APEX) - KEEP: module"
    # remove_pkg "com.android.healthconnect.controller"   "Health Connect controller (APEX) - KEEP: module"
    # remove_pkg "com.android.hotspot2.osulogin"          "Hotspot 2.0 OSU login (APEX) - KEEP: Wi-Fi module"
    # remove_pkg "com.android.networkstack.tethering"     "Tethering (APEX) - KEEP: networking module (shares UID network_stack)"
    # remove_pkg "com.android.ondevicepersonalization.services" "On-device personalization (APEX) - KEEP: updatable module, not removable"
    # remove_pkg "com.android.providers.media.module"     "MediaProvider (APEX) - KEEP: core storage"
    # remove_pkg "com.android.rkpdapp"                    "Remote key provisioning (APEX) - KEEP: attestation keys for Wallet/Play"
    # remove_pkg "com.android.sdksandbox"                 "SDK sandbox (APEX) - KEEP: updatable module, not removable"
    # remove_pkg "com.android.server.deviceconfig.resources" "DeviceConfig resources (APEX) - KEEP: module"
    # remove_pkg "com.android.uwb.resources"              "UWB resources (APEX) - KEEP: module"
    # remove_pkg "com.android.virtualmachine.res"         "Virtual machine resources (APEX) - KEEP: module"
    # remove_pkg "com.android.wifi.dialog"                "Wi-Fi dialog (APEX) - KEEP: Wi-Fi module"
    # remove_pkg "com.android.wifi.resources"             "Wi-Fi resources (APEX) - KEEP: Wi-Fi module"
    # remove_pkg "com.google.android.permissioncontroller" "Permission controller (APEX) - KEEP: essential"
}

tweaks() {
    apply_tweaks
    # Snappier UI on a low-RAM device (default 1.0)
    set_setting global window_animation_scale 0.5
    set_setting global transition_animation_scale 0.5
    set_setting global animator_duration_scale 0.5
}

notes() {
    echo "- Reboot the watch after the run, then check: watch face, notifications, SMS, call, Wallet tap, Health sync."
    echo "- Restore a package: adb shell cmd package install-existing <package>"
    echo "- If voice dictation or the button long-press fails: restore com.google.android.tts and com.google.android.wearable.assistant."
    echo "- Do NOT remove com.xiaomi.wirelessadb: it is what keeps ADB over Wi-Fi available."
    echo "- Alarms: com.google.android.deskclock and com.xiaomi.worldclock were kept on purpose; uncomment them to remove."
}

main "$@"