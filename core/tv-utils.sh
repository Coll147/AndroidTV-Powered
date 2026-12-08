#!/usr/bin/env bash
# Android TV helpers: APK install, Projectivy Launcher and tvQuickActions (key mapper).
# Source it after core.sh. It defines setup(), which main() runs before packages().

APK_DIR="$ROOT_DIR/apks"
PROJECTIVY_APK="$APK_DIR/proyectivity.apk"
PROJECTIVY_PKG="com.spocky.projengmenu"
TVQA_PKG="dev.vodik7.tvquickactions.free"
TVQA_SVC="$TVQA_PKG/dev.vodik7.tvquickactions.KeyAccessibilityService"

download_projectivy() {
    if [[ -s "$PROJECTIVY_APK" ]]; then
        ok "Projectivy APK already in apks/, not downloading."
        return
    fi
    command -v curl >/dev/null || die "curl is required (or copy the APK to $PROJECTIVY_APK)."

    local api="https://api.github.com/repos/spocky/miproja1/releases"
    local manual="Download it manually and save it as $PROJECTIVY_APK"
    local json url

    json="$(curl -fsSL "$api")" || die "GitHub API failed (rate limit or no network). $manual"
    # First APK of the newest release (betas included).
    url="$(grep -o '"browser_download_url": *"[^"]*\.apk"' <<<"$json" | head -n 1 | cut -d'"' -f4)"
    [[ -n "$url" ]] || die "No APK found in the releases. $manual"

    info "Downloading $url"
    # Download to .part so a broken download is never reused.
    curl -fL -o "$PROJECTIVY_APK.part" "$url" || die "Download failed. $manual"
    mv "$PROJECTIVY_APK.part" "$PROJECTIVY_APK"
}

install_apks() {
    local apk
    for apk in "$APK_DIR"/*.apk; do
        [[ -e "$apk" ]] || continue
        info "Installing $(basename "$apk")..."
        if adb install -r "$apk" </dev/null 2>&1 | grep -q Success; then
            ok "Installed"
        else
            error "Install failed"
        fi
    done
}

# Append a component to a ':' separated secure setting without erasing others.
add_to_secure_list() {
    local key="$1" value="$2" current
    current="$(dsh settings get secure "$key")"
    if [[ -z "$current" || "$current" == "null" ]]; then
        set_setting secure "$key" "$value"
    elif [[ ":$current:" != *":$value:"* ]]; then
        set_setting secure "$key" "$current:$value"
    fi
}

# Optional permissions: not every device supports all of them.
allow_background() {
    dsh appops set "$1" AUTO_START allow >/dev/null
    dsh appops set "$1" SYSTEM_ALERT_WINDOW allow >/dev/null
    dsh dumpsys deviceidle whitelist "+$1" >/dev/null
}

configure_projectivy() {
    local perm services="$PROJECTIVY_PKG/$PROJECTIVY_PKG.services"
    for perm in WRITE_EXTERNAL_STORAGE READ_EXTERNAL_STORAGE READ_PHONE_STATE \
                READ_TV_LISTINGS PACKAGE_USAGE_STATS; do
        dsh pm grant "$PROJECTIVY_PKG" "android.permission.$perm" >/dev/null
    done
    add_to_secure_list enabled_notification_listeners "$services.notification.NotificationListener"
    add_to_secure_list enabled_accessibility_services "$services.ProjectivyAccessibilityService"
    set_setting secure accessibility_enabled 1
    allow_background "$PROJECTIVY_PKG"
    ok "Projectivy permissions applied"
}

configure_tvquickactions() {
    is_installed "$TVQA_PKG" || return 0
    add_to_secure_list enabled_accessibility_services "$TVQA_SVC"
    allow_background "$TVQA_PKG"
    ok "tvQuickActions permissions applied"
}

set_launcher() {
    local old
    old="$(dsh cmd package resolve-activity --brief -a android.intent.action.MAIN \
        -c android.intent.category.HOME | tail -n 1)"
    if dsh cmd package set-home-activity "$PROJECTIVY_PKG/.ui.home.MainActivity" | grep -q Success; then
        [[ "$old" == */* && "$old" != "$PROJECTIVY_PKG"/* ]] &&
            record "cmd package set-home-activity $(q "$old")"
        ok "Projectivy set as default launcher"
    else
        warn "Could not set the launcher; select it on the TV after reboot."
    fi
}

setup() {
    section "TV SETUP"
    if (( DRY_RUN )); then
        dry "install APKs from apks/, configure Projectivy and set it as launcher"
        return
    fi
    mkdir -p "$APK_DIR"
    download_projectivy
    install_apks
    # Never remove the stock launcher unless the new one is really there.
    refresh_packages
    is_installed "$PROJECTIVY_PKG" || die "Projectivy is not installed. Nothing was removed."
    configure_projectivy
    configure_tvquickactions
    set_launcher
}
