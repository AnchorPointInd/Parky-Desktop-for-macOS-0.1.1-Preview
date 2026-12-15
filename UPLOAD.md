# Upload the Parky macOS preview to GitHub

1. Add the contents of `repository/` to the root of the GitHub repository. Include the hidden `.gitignore` file. If this is going into Parky’s existing repository, put the files in a macOS subdirectory and link its README from the main README.
2. In GitHub Releases, create a draft release tagged `v0.1.1-macos-preview`. Use the title **Parky Desktop for macOS 0.1.1 Preview** and mark it as a pre-release.
3. Attach the three files from `release-assets/` to the release. Use `RELEASE-NOTES.md` as the release description. The preview binaries bundle Parky’s web frontend and logo, so keep the draft for maintainer review until they approve distributing those assets and provide signed, notarized builds for a public release.

Suggested message to the Parky team

> I put together a macOS preview using Parky’s Windows frontend and a Swift/WebKit host. The handoff includes the source, a universal installer, and a standalone app ZIP. I tested episode playback and fullscreen on Apple Silicon. Would you be interested in reviewing it for an official Mac release? I’d especially appreciate help verifying that pairing carries watch progress both ways between the Mac and a TV.
