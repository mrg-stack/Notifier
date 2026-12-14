# Notifier

An experimental, local-only macOS menu-bar app for mirroring Dock badges from Mail, Messages, Outlook, and Signal. It requires macOS 13 or later. The initial release is built for Apple silicon and has been tried on macOS 27.2.1; broader compatibility has not been verified.

## Build and run

Install Apple's command-line developer tools, then run:

```sh
bash build.sh
open build/Notifier.app
```

In the settings window, grant Accessibility access when prompted. On newer macOS versions, the name or location of the permission may differ. The app reads the Dock's accessibility information; this is a powerful permission, so grant it only to software you trust. Rebuilding an ad-hoc-signed app may require granting access again.

Release builds are ad-hoc signed, not notarized by Apple, and may be blocked by macOS security checks. They have not been tested on Intel Macs.

Each selected app appears separately in the menu bar only when it has a Dock badge. Click its icon to open it. Notifier itself appears in the Dock by default; click its Dock icon to open settings. Settings can instead show Notifier in both the Dock and menu bar, only in the menu bar, or in neither ("Invisible"). Invisible mode does not hide monitored app badges. To reopen settings or quit while invisible, open Notifier again in Finder. A warning on the menu-bar settings icon indicates that at least one badge could not be read, not that there are no unread items. Badge errors are also shown in settings. The app needs the corresponding item to be visible to the Dock accessibility interface, and can only show a badge that the monitored app publishes. Menu-bar placement across displays is controlled by macOS.

The app does not read message contents or send data over the network. Its preferences are stored locally. Launch at login uses macOS Login Items and may require approval in System Settings.

This is a prototype: Dock accessibility behavior, badges, permissions, login, and multiple-monitor behavior must be tested on the target macOS release.

## Credits and license

Inspired by [Doll](https://github.com/xiaogdgenuine/Doll), created by xiaogdgenuine. Notifier is an independent implementation.

Notifier is available under the [MIT License](LICENSE), including permission to download, review, modify, and compile it.
