# Parky Desktop for macOS

A macOS preview that runs Parky’s Windows web frontend in a native window. A Swift host uses WKWebView for the interface and playback, and AppKit for fullscreen and the Dock icon.

## Download and install

The preview downloads are available below. Both downloads require **macOS 14 or later** and contain one universal app for **Apple Silicon and Intel**. Installing or running the app requires neither Xcode nor an Android emulator.

- [Download the macOS installer (.pkg)](https://raw.githubusercontent.com/AnchorPointInd/Parky-Desktop-for-macOS-0.1.1-Preview/main/release-assets/Parky-Desktop-Installer.pkg) installs Parky Desktop in **Applications**.
- [Download the standalone app (.zip)](https://raw.githubusercontent.com/AnchorPointInd/Parky-Desktop-for-macOS-0.1.1-Preview/main/release-assets/Parky-Desktop-macOS.zip) contains the compiled app. Unzip it and drag **Parky Desktop.app** to **Applications**.

The preview lacks Developer ID signing and Apple notarization, so Gatekeeper may block a downloaded copy. A public release should be signed and notarized by the maintainers.

[SHA-256 checksums](./release-assets/SHA256SUMS.txt) · [Preview release notes](./RELEASE-NOTES.md)

## Build and package

Source builds require a Mac with Xcode or the Xcode Command Line Tools. Supply a square Parky icon PNG and the Parky Windows web directory. The prototype was developed against web bundle **1.0.12.0**. The web directory needs `index.html`, `index.bundle.js`, `bundle.json`, and `fonts/ParkyIcons.ttf`.

```sh
cd repository
bash build.sh /path/to/parky/web /path/to/parky-icon.png
bash package.sh
```

The app, installer, app ZIP, and SHA-256 checksums go in `repository/dist/`. The build applies an ad hoc signature. For a public release, use the maintainers’ Developer ID Application and Developer ID Installer identities and Apple’s notarization workflow.

## What has been verified

- An episode played on an Apple Silicon Mac. A public HLS stream continued playing through fullscreen and back to the window. Press **Esc** to leave fullscreen.
- The installer payload targets **Applications** and contains the same universal app as the ZIP. Runtime testing was on Apple Silicon. Intel playback has not been tested.
- **Settings → Profiles & sync** comes from Parky’s frontend. TV pairing and watch-progress sync still need end-to-end verification.
- Playback depends on WebKit and the source. Windows-specific provisioning, auto-updates, and offline downloads are outside this preview.

The source tree contains the macOS host and bridge. Parky’s original web assets and icon are supplied separately at build time. The ready-to-run preview bundles those assets for maintainer review.
