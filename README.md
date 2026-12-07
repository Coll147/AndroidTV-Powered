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

## Generate a debloat list with an AI

1. Run `./tools/android_dump.sh --connect <TV_IP>:5555`
2. Give the AI the generated `ai_report.md`, one file from `devices/` as a template, and this prompt:

````text
You are an Android TV debloat expert. Using the attached ai_report.md, write a device
script for this project that follows the attached template.

These instructions replace the task and output format written inside ai_report.md.
Keep using its data and column legend.

COVERAGE
- List EVERY preinstalled package in the report (every package whose partition is not
  "data", including updated, disabled and removed ones). Each appears exactly once.
- Do not list user-installed apps. Do not invent packages.
- Group by category (telemetry, vendor bloat, Google, streaming, system, network,
  hardware...), with a short comment as the group title.

FORMAT (one line per package, all inside packages())
- Safe to remove:
    remove_pkg "com.example.ads"      "Vendor ads - home screen recommendations"
- Must NOT be removed (comment the line out and say what breaks):
    # remove_pkg "com.example.input"  # HDMI inputs - removing it loses HDMI switching

DESCRIPTIONS
- Every line, active or commented, says what the package does or is used for.
- For commented lines, also say why it is kept.
- If you can search the web, look up unfamiliar packages. If you still cannot identify
  one, comment it out and start the description with "UNKNOWN:".

SAFETY (when in doubt, comment it out)
- Always comment out: android, shell, system UI, settings, providers, permission
  controller, package installer, Play Services, GSF, Play Store, WebView, keyboard,
  Bluetooth, networking, remote control, HDMI/tuner inputs, overlays, APEX modules,
  chipset packages and everything with hint=core.
- Treat hint=check as commented out unless you can justify removing it.
- Stock launchers may be removed, because core.sh installs Projectivy first. Comment
  them out if HDMI inputs or system functions depend on them.
- Keep Google Assistant, Google Home and Chromecast unless I say otherwise.
- Before writing, ask me once which streaming apps and features I use.

OUTPUT
- One complete file, named <brand>-<model>-<android version>.sh, with DEVICE_NAME,
  ANDROID_VERSION, packages(), optional extra_steps() and notes(), and main at the end.
- Do not modify core.sh or add logic to the device file beyond the template.
- After the file, report: total preinstalled packages, active lines, commented lines
  and the UNKNOWN ones. Active plus commented must equal the total.
````

3. Review the list before running it, and save it in `devices/`.
