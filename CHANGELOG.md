# Changelog

## 0.1.0

Initial experimental release.

- Mirrors Dock badges for Mail, Messages, Outlook, and Signal in the menu bar.
- Shows monitored app icons only while they have a badge.
- Supports custom badge colors and styles, launch at login, and invisible mode.
- Adds a Notifier app icon.

The release is built for Apple silicon, is ad-hoc signed, and is not notarized.
It has been tried on macOS 27.2.1, but broader macOS and multiple-monitor
compatibility are unverified. Badge access requires the user's Accessibility
permission and depends on the Dock exposing each app's badge.
