# Android TV Debloat & Optimization

ADB scripts that remove bloatware, install Projectivy Launcher and apply performance tweaks.

## Usage
    adb connect <TV_IP>:5555
    ./devices/tcl-smarttv-11.sh        # or one of the Xiaomi scripts

Needs bash, adb and curl. Extra APKs placed in `apks/` are installed too.

## Layout
- `core/core.sh`: all the logic
- `devices/`: one file per TV with its package list
- `apks/`: APKs to install
- `tools/android_dump.sh`: read-only device report

## Add a device
Copy a file in `devices/`, change `DEVICE_NAME`, `ANDROID_VERSION` and `packages()`.

## Restore a package
    adb shell cmd package install-existing <package>   # uninstalled
    adb shell pm enable <package>                      # disabled

## Warnings
- The tweaks disable Play Protect checks.
- Review the package list first: removing OTA, VPN dialogs or vendor services has side effects.
