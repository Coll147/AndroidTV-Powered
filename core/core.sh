#!/usr/bin/env bash
# Shared logic for the Android TV debloat scripts.
# Each device script defines DEVICE_NAME, ANDROID_VERSION and packages(),
# optionally extra_steps() and notes(), then calls: main

set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APK_DIR="$ROOT_DIR/apks"
PROJECTIVY_APK="$APK_DIR/proyectivity.apk"
PROJECTIVY_PKG="com.spocky.projengmenu"
TVQA_PKG="dev.vodik7.tvquickactions.free"
TVQA_SVC="$TVQA_PKG/dev.vodik7.tvquickactions.KeyAccessibilityService"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

REMOVED=0; DISABLED=0; SKIPPED=0; FAILED=0
INSTALLED_APKS=0; FAILED_APKS=0
PACKAGE_LIST=""

# ---- Output -----------------------------------------------------------------
info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
ok()      { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERR]${NC}   $*"; }
skip()    { echo -e "${CYAN}[SKIP]${NC}  $*"; }
die()     { error "$*"; exit 1; }
section() { echo -e "\n${BOLD}${CYAN}=== $* ===${NC}\n"; }

# ---- ADB --------------------------------------------------------------------
# stdin is closed so adb never eats the user's input.
dsh() { adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }

refresh_packages() { PACKAGE_LIST="$(dsh pm list packages)"; }

is_installed() { grep -qxF "package:$1" <<<"$PACKAGE_LIST"; }

# Run a device command; warn (instead of pretending success) if it fails.
try() {
    local out
    if ! out="$(dsh "$@")" || grep -qiE 'exception|failed|denied' <<<"$out"; then
        warn "Not applied: $*"
    fi
}

# ---- Checks -----------------------------------------------------------------
pre_checks() {
    command -v adb >/dev/null || die "adb not found in PATH."
    if ! adb get-state >/dev/null 2>&1; then
        echo "  1. TV: Settings > About > Build (press 7 times)"
        echo "  2. Developer options: enable USB / network debugging"
        echo "  3. PC: adb connect <TV_IP>:5555"
        die "No single authorized device (with several, export ANDROID_SERIAL)."
    fi

    local model android answer
    model="$(dsh getprop ro.product.model)"
    android="$(dsh getprop ro.build.version.release)"
    ok "Device: $model (Android $android)"
    info "This script is for: $DEVICE_NAME (Android $ANDROID_VERSION)"
    [[ "$android" == "$ANDROID_VERSION" ]] || warn "Android version does not match!"

    read -rp "Continue? [y/N] " answer
    [[ "$answer" =~ ^[yY]$ ]] || die "Cancelled."
}

# ---- Projectivy download ----------------------------------------------------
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

# ---- APKs -------------------------------------------------------------------
install_apks() {
    local apk
    for apk in "$APK_DIR"/*.apk; do
        [[ -e "$apk" ]] || continue
        info "Installing $(basename "$apk")..."
        if adb install -r "$apk" </dev/null 2>&1 | grep -q Success; then
            ok "Installed"
            INSTALLED_APKS=$((INSTALLED_APKS + 1))
        else
            error "Install failed"
            FAILED_APKS=$((FAILED_APKS + 1))
        fi
    done
}

# ---- Permissions ------------------------------------------------------------
# Append a component to a ':' separated secure setting without erasing others.
add_to_secure_list() {
    local key="$1" value="$2" current
    current="$(dsh settings get secure "$key")"
    if [[ -z "$current" || "$current" == "null" ]]; then
        try settings put secure "$key" "$value"
    elif [[ ":$current:" != *":$value:"* ]]; then
        try settings put secure "$key" "$current:$value"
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
    try settings put secure accessibility_enabled 1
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
    if dsh cmd package set-home-activity "$PROJECTIVY_PKG/.ui.home.MainActivity" | grep -q Success; then
        ok "Projectivy set as default launcher"
    else
        warn "Could not set the launcher; select it on the TV after reboot."
    fi
}

# ---- Debloat ----------------------------------------------------------------
# Uninstall for user 0; if that fails, disable. Both are reversible.
remove_pkg() {
    local pkg="$1" desc="${2:-}"
    if ! is_installed "$pkg"; then
        skip "$pkg (not installed)"
        SKIPPED=$((SKIPPED + 1))
        return
    fi

    info "$pkg - $desc"
    if dsh pm uninstall --user 0 "$pkg" | grep -q Success; then
        ok "Uninstalled"
        REMOVED=$((REMOVED + 1))
    elif dsh pm disable-user --user 0 "$pkg" | grep -q 'new state: disabled'; then
        warn "Disabled (uninstall not possible)"
        DISABLED=$((DISABLED + 1))
    else
        error "Could not remove or disable $pkg"
        FAILED=$((FAILED + 1))
    fi
}

# ---- Performance ------------------------------------------------------------
apply_tweaks() {
    local key

    info "Animation scales 1x"
    for key in animator_duration_scale window_animation_scale transition_animation_scale; do
        try settings put global "$key" 1
    done

    info "SkiaGL renderer"
    try setprop persist.debug.hwui.renderer skiagl
    try setprop persist.sys.ui.hw 1
    try setprop persist.debug.hwui.profile false

    info "Background process limits"
    try settings put global background_process_limit 4
    try settings put global activity_manager_constants \
        "max_cached_processes=6,background_settle_time=30000,fgservice_min_shown_time=2000,fgservice_timeout=20000"

    info "Disabling Play Protect checks"
    try settings put global package_verifier_enable 0
    try settings put global verifier_verify_adb_installs 0

    info "Reducing telemetry and logging"
    try settings put global captive_portal_detection_enabled 0
    try settings put global send_action_app_error 0
    try settings put global dropbox:data_app_crash 0
    try settings put global dropbox:data_app_anr 0
    try settings put global device_config_sync_disabled_for_tests persistent
    try settings put global enable_dump_heap_traces 0
    try setprop persist.logd.size 64K
    try setprop persist.sys.strictmode.disable 1
    try setprop persist.sys.dumpheap false
}

summary() {
    section "SUMMARY"
    echo "  Uninstalled:    $REMOVED"
    echo "  Disabled:       $DISABLED"
    echo "  Skipped:        $SKIPPED"
    echo "  Failed:         $FAILED"
    echo "  APKs installed: $INSTALLED_APKS"
    echo "  APKs failed:    $FAILED_APKS"
}

# ---- Main flow --------------------------------------------------------------
main() {
    section "CHECKS"; pre_checks
    section "APKS";   mkdir -p "$APK_DIR"; download_projectivy; install_apks

    # Never remove the stock launcher unless the new one is really there.
    refresh_packages
    is_installed "$PROJECTIVY_PKG" || die "Projectivy is not installed. Nothing was removed."

    section "LAUNCHER";    configure_projectivy; configure_tvquickactions; set_launcher
    section "PACKAGES";    packages
    if declare -F extra_steps >/dev/null; then extra_steps; fi
    section "PERFORMANCE"; apply_tweaks
    summary
    if declare -F notes >/dev/null; then section "MANUAL STEPS"; notes; fi

    section "REBOOT"
    sleep 3
    adb reboot
    ok "Done."
}
