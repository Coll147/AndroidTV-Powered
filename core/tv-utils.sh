#!/usr/bin/env bash
# Android TV helpers: permissions for Projectivy Launcher and tvQuickActions, default launcher.
# The APKs themselves are declared in apps() of each device script (see core.sh).
# Source it after core.sh. It defines setup(), which main() runs before packages().

PROJECTIVY_PKG="com.spocky.projengmenu"
TVQA_PKG="dev.vodik7.tvquickactions.free"
TVQA_SVC="$TVQA_PKG/dev.vodik7.tvquickactions.KeyAccessibilityService"

configure_projectivy() {
    local p="$PROJECTIVY_PKG"
    local listener="$p/$p.services.notification.NotificationListener"
    local perm

    for perm in WRITE_EXTERNAL_STORAGE READ_EXTERNAL_STORAGE READ_PHONE_STATE \
                READ_TV_LISTINGS PACKAGE_USAGE_STATS; do
        dsh pm grant "$p" "android.permission.$perm" >/dev/null
    done

    dsh cmd notification allow_listener "$listener" >/dev/null
    record "cmd notification disallow_listener $listener"

    # Replaces the whole list; revert restores the previous value.
    set_setting secure enabled_accessibility_services "$p/$p.services.ProjectivyAccessibilityService"
    set_setting secure accessibility_enabled 1

    dsh appops set "$p" AUTO_START allow >/dev/null
    dsh appops set "$p" SYSTEM_ALERT_WINDOW allow >/dev/null
    dsh dumpsys deviceidle whitelist "+$p" >/dev/null
    ok "Projectivy permissions applied"
}

configure_tvquickactions() {
    local p="$TVQA_PKG" current
    is_installed "$p" || return 0

    # Add the service to the list Projectivy just set (only if it is not there already).
    current="$(dsh settings get secure enabled_accessibility_services)"
    [[ "$current" == *"$TVQA_SVC"* ]] ||
        set_setting secure enabled_accessibility_services "$current:$TVQA_SVC"

    dsh appops set "$p" AUTO_START allow >/dev/null
    dsh appops set "$p" SYSTEM_ALERT_WINDOW allow >/dev/null
    dsh dumpsys deviceidle whitelist "+$p" >/dev/null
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
