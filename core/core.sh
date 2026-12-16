#!/usr/bin/env bash
# Common logic for Android debloat scripts (any device).
# A device script defines DEVICE_NAME, DEVICE_MODEL, ANDROID_VERSION and packages(),
# optionally apps(), tweaks() and notes(), then calls: main "$@"
#
# apps() lists the APKs this device needs, one apk_app line each:
#   apk_app NAME [SOURCE] [ASSET_REGEX]
# SOURCE can be:
#   https://host/path/file.apk   direct download link
#   github:owner/repo            first .apk of the newest GitHub release (betas included)
#                                ASSET_REGEX (optional, ERE) picks the asset by file name;
#                                without it, the first .apk that is not a debug build
#   local (or no SOURCE)         no download: the file must already be in apks/NAME.apk
# Only apps listed in apps() are installed. APKs are cached as apks/NAME.apk
# (a cached file is not downloaded again, but it is installed on every run). Set GITHUB_TOKEN to avoid GitHub API rate limits.

set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="$ROOT_DIR/state"
STATE_FILE=""
DRY_RUN=0; REVERT=0; REFRESH_APKS=0; TEST_MODE=0
LAST_UNDO=""; LAST_KIND=""   # last change made (for 'u' in --test)
APK_DIR="$ROOT_DIR/apks"
APK_LIST=()

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

REMOVED=0; DISABLED=0; RESTRICTED=0; SKIPPED=0; FAILED=0
PACKAGE_LIST=""

PROTECTED=" android com.android.shell com.android.systemui com.android.settings com.android.providers.settings
 com.android.permissioncontroller com.google.android.permissioncontroller com.android.packageinstaller
 com.google.android.packageinstaller com.google.android.gms com.google.android.gsf "

# ---- Output -----------------------------------------------------------------
info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
ok()      { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERR]${NC}   $*"; }
skip()    { echo -e "${CYAN}[SKIP]${NC}  $*"; }
die()     { error "$*"; exit 1; }
section() { echo -e "\n${BOLD}${CYAN}=== $* ===${NC}\n"; }
dry()     { echo -e "${CYAN}[DRY]${NC}   $*"; }

# ---- ADB --------------------------------------------------------------------
# stdin is closed so adb never eats the user's input.
dsh() { adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }

# Quote a value for the device shell.
q() { printf "'%s'" "${1//\'/\'\\\'\'}"; }

refresh_packages() {
    PACKAGE_LIST="$(dsh pm list packages)"
}
is_installed() { grep -qxF "package:$1" <<<"$PACKAGE_LIST"; }

# Save the command that undoes a change that has just been made.
record() { printf '%s\n' "$*" >>"$STATE_FILE"; LAST_UNDO="$*"; LAST_KIND=""; }

# ---- Step-by-step test mode (--test) ----------------------------------------
# Undo the last change made in this run (its undo line is the last one in the log).
undo_last() {
    if [[ -z "$LAST_UNDO" ]]; then warn "Nothing to undo yet."; return; fi
    local out tmp
    info "Undo: $LAST_UNDO"
    if ! out="$(dsh "$LAST_UNDO")" || grep -qiE 'exception|failed|denied|error' <<<"$out"; then
        error "Could not undo: $out"
        return
    fi
    tmp="$(mktemp)"; sed '$d' "$STATE_FILE" >"$tmp" && cat "$tmp" >"$STATE_FILE"; rm -f "$tmp"
    case "$LAST_KIND" in
        removed)    REMOVED=$((REMOVED - 1)) ;;
        disabled)   DISABLED=$((DISABLED - 1)) ;;
        restricted) RESTRICTED=$((RESTRICTED - 1)) ;;
    esac
    ok "Undone"
    LAST_UNDO=""; LAST_KIND=""
}

# Ask before each change when --test is on. Returns 1 if the user skips it.
confirm_step() {   # description
    (( TEST_MODE && ! DRY_RUN )) || return 0
    local ans
    while true; do
        echo -e "${BOLD}[TEST]${NC}  $1"
        read -rp "        Enter=apply  s=skip  u=undo last${LAST_UNDO:+ ($LAST_UNDO)}  q=quit: " ans || ans=q
        case "$ans" in
            "")  return 0 ;;
            s|S) return 1 ;;
            u|U) undo_last ;;
            q|Q) warn "Stopped by user. Changes already made stay (use --revert to undo them)."
                 summary; finish; exit 0 ;;
            *)   echo "        Press Enter, s, u or q." ;;
        esac
    done
}

# Run a device command; warn and return 1 if it fails.
try() {
    local out
    if ! out="$(dsh "$@")" || grep -qiE 'exception|failed|denied|error' <<<"$out"; then
        warn "Not applied: $*"
        return 1
    fi
}

# ---- Settings and props (reversible) ----------------------------------------
set_setting() {   # namespace key value
    local ns="$1" key="$2" value="$3" old
    old="$(dsh settings get "$ns" "$key")"
    [[ "$old" == "$value" ]] && return 0
    if (( DRY_RUN )); then dry "settings $ns/$key: $old -> $value"; return 0; fi
    confirm_step "settings $ns/$key: $old -> $value" || return 0
    try settings put "$ns" "$key" "$(q "$value")" || return 1
    if [[ "$old" == "null" ]]; then record "settings delete $ns $key"
    else record "settings put $ns $key $(q "$old")"; fi
}

set_prop() {      # key value
    local key="$1" value="$2" old
    old="$(dsh getprop "$key")"
    [[ "$old" == "$value" ]] && return 0
    if (( DRY_RUN )); then dry "setprop $key: '$old' -> '$value'"; return 0; fi
    confirm_step "setprop $key: '$old' -> '$value'" || return 0
    try setprop "$key" "$(q "$value")" || return 1
    record "setprop $key $(q "$old")"
}

# ---- Packages ---------------------------------------------------------------
# Common checks. Returns 1 if the package must not be touched.
# Third argument (action) is only used by --test to ask before the change.
check_pkg() {
    if [[ " $(echo $PROTECTED) " == *" $1 "* ]]; then
        warn "$1 is protected, not touching it"
    elif ! is_installed "$1"; then
        skip "$1 (not installed)"
    else
        info "$1 - $2"
        confirm_step "${3:-change} $1" && return 0
        skip "$1 (skipped by user)"
    fi
    SKIPPED=$((SKIPPED + 1))
    return 1
}

_disable() {
    if dsh pm disable-user --user 0 "$1" | grep -q 'new state: disabled'; then
        record "pm enable $1"; LAST_KIND=disabled
        ok "Disabled"
        DISABLED=$((DISABLED + 1))
    else
        error "Could not disable $1"
        FAILED=$((FAILED + 1))
    fi
}

# Try to uninstall for user 0; if that is not possible, disable the package.
remove_pkg() {
    check_pkg "$1" "${2:-}" uninstall || return 0
    if (( DRY_RUN )); then dry "uninstall $1"; return 0; fi
    if dsh pm uninstall --user 0 "$1" | grep -q Success; then
        record "cmd package install-existing $1"; LAST_KIND=removed
        ok "Uninstalled"
        REMOVED=$((REMOVED + 1))
    else
        _disable "$1"
    fi
}

# Keep the app but forbid background execution.
restrict_pkg() {
    check_pkg "$1" "${2:-}" restrict || return 0
    if (( DRY_RUN )); then dry "restrict $1"; return 0; fi
    if try cmd appops set "$1" RUN_ANY_IN_BACKGROUND ignore; then
        record "cmd appops set $1 RUN_ANY_IN_BACKGROUND default"; LAST_KIND=restricted
        ok "Restricted"
        RESTRICTED=$((RESTRICTED + 1))
    else
        FAILED=$((FAILED + 1))
    fi
}

# ---- APK download and install -----------------------------------------------
# Declare an app from apps() in the device script.
apk_app() {   # name [source] [asset-regex]
    [[ $# -ge 1 ]] || die "apk_app needs: NAME [SOURCE] [ASSET_REGEX]"
    [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]] || die "apk_app: invalid name '$1'"
    APK_LIST+=("$1|${2:-local}|${3:-}")
}

# Print the download URL for a source. Returns 1 if it cannot be resolved.
resolve_apk_url() {   # source [asset-regex]
    local src="$1" pattern="${2:-.}" repo json url
    local auth=()
    case "$src" in
        http://*|https://*)
            printf '%s\n' "$src" ;;
        github:*)
            repo="${src#github:}"
            [[ "$repo" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || { error "Bad GitHub repo: $repo" >&2; return 1; }
            [[ -n "${GITHUB_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
            json="$(curl -fsSL ${auth[@]+"${auth[@]}"} \
                "https://api.github.com/repos/$repo/releases?per_page=30")" ||
                { error "GitHub API failed for $repo (rate limit or no network)" >&2; return 1; }
            # Releases come newest first; take the first .apk asset whose name matches.
            while IFS= read -r url; do
                # Without an explicit regex, skip debug builds.
                [[ -z "${2:-}" && "${url##*/}" =~ [Dd]ebug ]] && continue
                [[ "${url##*/}" =~ $pattern ]] && { printf '%s\n' "$url"; return 0; }
            done < <(grep -o '"browser_download_url": *"[^"]*\.apk"' <<<"$json" | cut -d'"' -f4)
            error "No .apk matching '$pattern' in the releases of $repo" >&2
            return 1 ;;
        *)
            error "Unknown source '$src' (use https://..., github:owner/repo or local)" >&2
            return 1 ;;
    esac
}

# Make sure apks/NAME.apk exists, downloading it if needed.
fetch_apk() {   # name source [asset-regex]
    local name="$1" src="$2" pattern="${3:-}" file="$APK_DIR/$1.apk" url
    if [[ -s "$file" ]] && (( ! REFRESH_APKS )); then
        ok "$name.apk already in apks/, not downloading."
        return 0
    fi
    if [[ "$src" == local ]]; then
        [[ -s "$file" ]] || { error "Put the APK at $file"; return 1; }
        return 0
    fi
    command -v curl >/dev/null || { error "curl is required (or copy the APK to $file)."; return 1; }
    url="$(resolve_apk_url "$src" "$pattern")" || return 1
    info "Downloading $url"
    # Download to .part so a broken download is never reused.
    if ! curl -fL --retry 2 -o "$file.part" "$url"; then
        rm -f "$file.part"
        error "Download failed. Download it manually and save it as $file"
        return 1
    fi
    mv "$file.part" "$file"
}

# Download (if needed) and install every app declared in apps().
install_apps() {
    declare -F apps >/dev/null || return 0
    APK_LIST=()
    apps
    local entry name src pattern file
    mkdir -p "$APK_DIR"
    for entry in ${APK_LIST[@]+"${APK_LIST[@]}"}; do
        IFS='|' read -r name src pattern <<<"$entry"
        if (( DRY_RUN )); then dry "install $name from $src"; continue; fi
        confirm_step "install $name from $src" || continue
        info "$name <- $src"
        file="$APK_DIR/$name.apk"
        if ! fetch_apk "$name" "$src" "$pattern"; then
            FAILED=$((FAILED + 1)); continue
        fi
        if adb install -r "$file" </dev/null 2>&1 | grep -q Success; then
            ok "Installed $name"
        else
            error "Install failed: $name"
            FAILED=$((FAILED + 1))
        fi
    done
    (( DRY_RUN )) || refresh_packages
}

# ---- Optional tweaks (call from tweaks() in the device script) --------------
apply_tweaks() {
    local key

    info "Animation scales 1x"
    for key in animator_duration_scale window_animation_scale transition_animation_scale; do
        set_setting global "$key" 1
    done

    info "SkiaGL renderer"
    set_prop persist.debug.hwui.renderer skiagl
    set_prop persist.sys.ui.hw 1
    set_prop persist.debug.hwui.profile false

    info "Background process limits"
    set_setting global background_process_limit 4
    set_setting global activity_manager_constants \
        "max_cached_processes=6,background_settle_time=30000,fgservice_min_shown_time=2000,fgservice_timeout=20000"

    info "Disabling Play Protect checks"
    set_setting global package_verifier_enable 0
    set_setting global verifier_verify_adb_installs 0

    info "Reducing telemetry and logging"
    set_setting global captive_portal_detection_enabled 0
    set_setting global send_action_app_error 0
    set_setting global dropbox:data_app_crash 0
    set_setting global dropbox:data_app_anr 0
    set_setting global device_config_sync_disabled_for_tests persistent
    set_setting global enable_dump_heap_traces 0
    set_prop persist.logd.size 64K
    set_prop persist.sys.strictmode.disable 1
    set_prop persist.sys.dumpheap false
}

# ---- Revert -----------------------------------------------------------------
# Replays the undo log, newest change first.
revert_from_log() {
    local cmd out failed=""
    while IFS= read -r cmd; do
        info "$cmd"
        (( DRY_RUN )) && continue
        if ! out="$(dsh "$cmd")" || grep -qiE 'exception|failed|denied|error' <<<"$out"; then
            error "Failed: $out"
            failed="$cmd"$'\n'"$failed"
        fi
    done < <(awk '{l[NR]=$0} END{for(i=NR;i>0;i--) print l[i]}' "$STATE_FILE")
    (( DRY_RUN )) && return
    mv "$STATE_FILE" "$STATE_FILE.$(date +%Y%m%d_%H%M%S).done"
    if [[ -n "$failed" ]]; then
        printf '%s' "$failed" >"$STATE_FILE"
        warn "Failed commands kept in $STATE_FILE"
    fi
}

# Without a log (another PC, deleted file): restore every listed package.
restore_pkg() {
    if (( DRY_RUN )); then dry "restore $1"; return 0; fi
    info "Restoring $1"
    dsh cmd package install-existing "$1" >/dev/null
    dsh pm enable "$1" >/dev/null
    dsh cmd appops set "$1" RUN_ANY_IN_BACKGROUND default >/dev/null
}

revert() {
    section "REVERT"
    if [[ -s "$STATE_FILE" ]]; then
        revert_from_log
    else
        warn "No undo log: restoring all packages in the list (settings are not restored)."
        remove_pkg()   { restore_pkg "$1"; }
        restrict_pkg() { restore_pkg "$1"; }
        packages
    fi
}

# ---- Main flow --------------------------------------------------------------
usage() {
    echo "Usage: $0 [-s SERIAL] [--dry-run] [--test] [--revert] [--refresh-apks]"
    echo "  -s SERIAL   target device"
    echo "  --test      step by step: confirm each change (Enter=apply, s=skip, u=undo last, q=quit)"
    echo "  --dry-run   show what would change, change nothing"
    echo "  --revert    undo previous runs"
    echo "  --refresh-apks  download the APKs again even if cached"
}

parse_args() {
    while (( $# )); do
        case "$1" in
            -s) [[ $# -ge 2 ]] || die "-s needs a serial"; export ANDROID_SERIAL="$2"; shift ;;
            --dry-run) DRY_RUN=1 ;;
            --test) TEST_MODE=1 ;;
            --revert) REVERT=1 ;;
            --refresh-apks) REFRESH_APKS=1 ;;
            -h|--help) usage; exit 0 ;;
            *) usage; die "Unknown option: $1" ;;
        esac
        shift
    done
}

pre_checks() {
    command -v adb >/dev/null || die "adb not found in PATH."
    adb get-state >/dev/null 2>&1 </dev/null ||
        die "No single authorized device (use adb connect <IP>:5555, or -s SERIAL)."

    local model android serial answer
    model="$(dsh getprop ro.product.model)"
    android="$(dsh getprop ro.build.version.release)"
    serial="$(dsh getprop ro.serialno)"
    ok "Device: $model (Android $android)"
    info "This script is for: $DEVICE_NAME (Android $ANDROID_VERSION)"
    [[ -z "${DEVICE_MODEL:-}" || "$model" == "$DEVICE_MODEL" ]] || warn "Model does not match ($DEVICE_MODEL)!"
    [[ "$android" == "$ANDROID_VERSION" ]] || warn "Android version does not match!"

    mkdir -p "$STATE_DIR"
    STATE_FILE="$STATE_DIR/$(printf '%s_%s' "$model" "${serial:-unknown}" | tr -c 'A-Za-z0-9_-' '_').undo"

    (( DRY_RUN )) && return
    read -rp "Continue? [y/N] " answer
    [[ "$answer" =~ ^[yY]$ ]] || die "Cancelled."
}

summary() {
    section "SUMMARY"
    echo "  Uninstalled: $REMOVED"
    echo "  Disabled:    $DISABLED"
    echo "  Restricted:  $RESTRICTED"
    echo "  Skipped:     $SKIPPED"
    echo "  Failed:      $FAILED"
}

finish() {
    (( DRY_RUN )) && { ok "Dry run: nothing was changed."; return; }
    local answer
    read -rp "Reboot now? [y/N] " answer
    [[ "$answer" =~ ^[yY]$ ]] && adb reboot </dev/null
    ok "Done."
}

main() {
    parse_args "$@"
    section "CHECKS"; pre_checks
    refresh_packages

    if (( REVERT )); then
        revert
        finish
        return
    fi

    # Optional hook provided by helper libraries (see tv-utils.sh).
    if declare -F setup >/dev/null; then setup; fi
    section "PACKAGES"; packages
    if declare -F tweaks >/dev/null; then section "TWEAKS"; tweaks; fi
    summary
    if declare -F notes >/dev/null; then section "MANUAL STEPS"; notes; fi
    finish
}