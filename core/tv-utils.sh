#!/usr/bin/env bash
# Android TV helpers: Projectivy Launcher and tvQuickActions (key mapper) configuration.
# The APKs themselves are declared in apps() of each device script (see core.sh).
# Source it after core.sh. It defines setup(), which main() runs before packages().

PROJECTIVY_PKG="com.spocky.projengmenu"
TVQA_PKG="dev.vodik7.tvquickactions.free"
TVQA_SVC="$TVQA_PKG/dev.vodik7.tvquickactions.KeyAccessibilityService"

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
    install_apps
    if (( DRY_RUN )); then
        dry "configure Projectivy and set it as launcher"
        return
    fi
    # Never remove the stock launcher unless the new one is really there.
    is_installed "$PROJECTIVY_PKG" || die "Projectivy is not installed (add it to apps()). Nothing was removed."
    configure_projectivy
    configure_tvquickactions
    set_launcher
}
