# Axiom on iPhone and iPad

## Install from LiveContainer

For a public repository, open **Sources → +** in LiveContainer and paste the following address. Choose **Axiom** and tap **Install**.

```text
https://github.com/darknessest/axiom/releases/latest/download/source.json
```

With GitHub Pages enabled, the [installation page](https://darknessest.github.io/axiom/) has buttons to install the current build directly or subscribe to the [Pages feed](https://darknessest.github.io/axiom/source.json). Use Safari to open the page. If you have no Sources tab, use the direct install button or the Files method below. Only subscribe to one feed.

The [LiveContainer source workflow](https://github.com/darknessest/axiom/actions/workflows/livecontainer.yml) verifies the latest release archive, checksum, bundle ID, version, minimum iOS version and size. It packages the page and feed with the matching IPA and icon. The page refreshes after each successful main-branch iOS release. To enable it, choose **GitHub Actions** in [Settings → Pages](https://github.com/darknessest/axiom/settings/pages), then run **LiveContainer source** once on main. The workflow skips deployment when Pages is off.

## Import from Files

1. If this repository is private, sign in to GitHub in Safari with an account that can read it.
2. Open [the latest release](https://github.com/darknessest/axiom/releases/latest) and download [Axiom.ipa](https://github.com/darknessest/axiom/releases/latest/download/Axiom.ipa) to Files. A private GitHub download requires your GitHub session, so use Safari if a downloader shows a 404.
3. In your existing LiveContainer installation, open the apps list, tap **+**, choose the file import option and select **Axiom.ipa**. Launch the imported game in landscape.

This is an unsigned device build for arm64, targeting iOS 15 or newer. LiveContainer has its own device, signing and OS requirements. The package cannot be installed by tapping it in Files. On-device behavior needs testing with your particular LiveContainer configuration.

## Build from GitHub

Push game changes to `main` or run **Actions → Build iOS → Run workflow**. The build uses a GitHub-hosted macOS 26 runner and consumes Actions minutes. No Apple account, signing keys or repository secrets are required. Godot needs a nonempty team field to generate the Xcode project. The ten zeros in the export preset are a placeholder, and Xcode gets an empty team and signing disabled.

The workflow checks the official Godot 4.7.2 downloads against pinned SHA-256 digests, builds the Release scheme for physical iOS devices and verifies the app's executable, packaged game data and ZIP. A successful build has a seven-day **Axiom-iOS** Actions artifact. Unzip that download once to find the IPA and checksum.

A separate job on the repository's `main` branch adds the IPA, SHA-256 checksum, icon and source feed to a versioned GitHub release. Only the release job receives write access. If repository settings block release creation, the Actions artifact remains available.

## Optional app source

The AltStore Classic source URL is `https://github.com/darknessest/axiom/releases/latest/download/source.json`. Each feed points to the exact release that produced it and includes the app icon, IPA size, SHA-256 checksum and minimum OS version from the packaged app. The latest link tracks each new release.

GitHub protects these URLs whenever the repository is private. Feed readers without a GitHub session cannot fetch private release files, so use the signed-in Safari download above. Never embed a GitHub token in a feed URL. The workflow preserves repository visibility. On a public repository the same URLs work anonymously.

## Build on a Mac

With the same Godot version, its iOS template and Xcode installed, run the following from the repository root.

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot scripts/build-ios.sh
cd build/ios
shasum -a 256 -c Axiom.ipa.sha256
```

The build produces `build/ios/Axiom.ipa`. Keep the bundle ID stable when updating to avoid splitting saved progress across different app containers.
