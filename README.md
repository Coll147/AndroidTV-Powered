# Android Debloat & Optimization

ADB scripts (no root) to debloat and optimize Android devices, with revert support.

## Layout
- `core/core.sh`: common logic for any device (remove, disable, restrict, tweaks, revert)
- `core/tv-utils.sh`: Android TV extras (APKs, Projectivy Launcher, tvQuickActions)
- `devices/`: one script per device with its package list
- `apks/`: APKs installed by `tv-utils.sh`
- `tools/android_dump.sh`: read-only device report
- `state/`: undo logs, created on first run

## Usage
    adb connect <IP>:5555                  # or USB
    ./devices/<device>.sh --dry-run        # preview
    ./devices/<device>.sh                  # apply
    ./devices/<device>.sh --revert         # undo

Use `-s SERIAL` with several devices. Needs bash and adb (plus curl for TVs).

## New device
1. Run `./tools/android_dump.sh` (add `--connect <IP>:5555` over network).
2. Give the generated `ai_report.md` to an AI. It contains the instructions and the data.
3. Review the script, save it in `devices/` and try `--dry-run` first.

## Revert
`--revert` replays the undo log in `state/`: packages, settings, props and previous launcher.
Without a log it only restores the listed packages (including any that were already
disabled before). Data of uninstalled apps, installed APKs and permissions granted
to TV apps are not reverted.

## Warnings
- `apply_tweaks` disables Play Protect checks.
- Review the package list first: removing OTA, VPN dialogs or vendor services has side effects.
