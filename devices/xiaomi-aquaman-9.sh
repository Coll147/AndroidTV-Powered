#!/usr/bin/env bash
# Xiaomi Mi TV Stick (aquaman) - Android 9
source "$(dirname "${BASH_SOURCE[0]}")/../core/core.sh" || exit 1

DEVICE_NAME="Xiaomi Mi TV Stick (aquaman)"
ANDROID_VERSION="9"

packages() {
    # --- Spyware & telemetry ---
    remove_pkg "tv.alphonso.alphonso_eula"               "Alphonso - audience tracking via mic (SPYWARE)"
    remove_pkg "com.miui.tv.analytics"                   "Xiaomi analytics - usage telemetry"
    remove_pkg "com.google.android.feedback"             "Google feedback - error reporting"
    remove_pkg "com.google.android.tv.bugreportsender"   "TV bug reporter - logs to Google"
    remove_pkg "com.xiaomi.mitv.updateservice"           "Xiaomi OTA updater"

    # --- Xiaomi bloatware ---
    remove_pkg "mitv.service"                                  "Xiaomi TV main service"
    remove_pkg "com.xiaomi.android.tvsetup.partnercustomizer"  "Xiaomi partner customizer"
    remove_pkg "com.xiaomi.mitv.res"                           "Xiaomi additional resources"
    remove_pkg "com.xiaomo.tv.milegal"                         "Xiaomi legal notice (pop-up)"
    remove_pkg "com.mitv.tvhome.atv"                           "Xiaomi ATV launcher (PatchWall)"
    remove_pkg "com.mitv.tvhome.michannel"                     "Xiaomi home screen channels"
    remove_pkg "com.mitv.milinkservice"                        "MiLink - screen mirroring"
    remove_pkg "com.mitv.download.service"                     "Xiaomi downloader"
    remove_pkg "com.mitv.videoplayer"                          "Xiaomi video player"
    remove_pkg "com.xm.webcontent"                             "Xiaomi web content (ads/news)"
    remove_pkg "com.mitv.dream"                                "Xiaomi screensaver"
    remove_pkg "android.autoinstalls.config.xioami.mibox3"     "Auto-installer (typo in name)"
    remove_pkg "android.autoinstalls.config.xiaomi.mibox3"     "Auto-installer Mi Box 3"

    # --- Google TV Launcher & screensavers ---
    remove_pkg "com.google.android.tvlauncher"         "Google TV Launcher (replaced by Projectivy)"
    remove_pkg "com.google.android.tv"                 "Android TV Home (Google launcher base)"
    remove_pkg "com.google.android.tvrecommendations"  "TV recommendations engine (RAM/CPU hog)"
    remove_pkg "com.google.android.backdrop"           "Google Backdrop screensaver"
    remove_pkg "com.android.dreams.basic"              "Basic Daydreams screensaver"

    # --- Google Assistant & voice ---
    remove_pkg "com.google.android.katniss"            "Google Search / Assistant for TV"
    remove_pkg "com.google.android.speech.pumpkin"     "Offline voice recognition"
    remove_pkg "com.google.android.marvin.talkback"    "TalkBack - screen reader"
    remove_pkg "com.google.android.tts"                "Google Text-to-Speech"

    # --- Setup wizards ---
    remove_pkg "com.google.android.onetimeinitializer" "Google one-time init"
    remove_pkg "com.android.onetimeinitializer"        "Android one-time init"
    remove_pkg "com.google.android.partnersetup"       "Google partner setup"
    remove_pkg "com.google.android.tungsten.setupwraith" "Android TV setup assistant"
    remove_pkg "com.android.settings.intelligence"     "Settings intelligence"

    # --- Backup, sync, cloud ---
    remove_pkg "com.google.android.backuptransport"       "Google Backup Transport"
    remove_pkg "com.google.android.syncadapters.contacts" "Google Contacts sync"
    remove_pkg "com.google.android.syncadapters.calendar" "Google Calendar sync"
    remove_pkg "com.android.backupconfirm"                "Backup confirmation UI"
    remove_pkg "com.android.wallpaperbackup"              "Wallpaper backup"
    remove_pkg "com.android.sharedstoragebackup"          "Shared storage backup"

    # --- Chromecast receiver (keep by default) ---
    # remove_pkg "com.google.android.apps.mediashell"   # keep - Chromecast receiver

    # --- Preinstalled streaming & miscellaneous ---
    remove_pkg "com.google.android.videos"              "Play Movies & TV"
    remove_pkg "com.google.android.play.games"          "Google Play Games"
    remove_pkg "com.google.android.youtube.tv"          "YouTube for TV"
    remove_pkg "com.google.android.youtube.tvmusic"     "YouTube Music for TV"
    remove_pkg "com.amazon.amazonvideo.livingroom"      "Amazon Prime Video"
    remove_pkg "com.netflix.ninja"                      "Netflix"
    remove_pkg "com.android.printspooler"               "Print spooler"
    remove_pkg "com.android.htmlviewer"                 "Basic HTML viewer"
    remove_pkg "com.android.providers.calendar"         "Calendar provider"
    remove_pkg "com.android.providers.userdictionary"   "User dictionary"
    remove_pkg "com.android.cts.priv.ctsshim"           "CTS private shim (testing)"
    remove_pkg "com.android.cts.ctsshim"                "CTS shim (testing)"
    remove_pkg "com.google.android.sss.authbridge"      "Google OAuth bridge"
    remove_pkg "com.google.android.tv.frameworkpackagestubs" "Compatibility stubs"
    remove_pkg "com.android.vpndialogs"                 "VPN dialogs"
}

notes() {
    echo "  Settings > Developer options:"
    echo "  1. Logger buffer size:   1 MB"
    echo "  2. Background processes: at most 1"
    echo "  3. HWUI renderer:        skiagl"
    echo "  4. Press Home and confirm Projectivy as launcher"
}

main
