# Keystone Lite (native iPhone app)

A very small Objective-C / UIKit music player. No Flutter, no themes, no player styles.
Search online (JioSaavn and YouTube Music), play with a mini player and a full player, queue, Play next (the + button),
background and lock-screen controls, and a Settings page for audio quality (Low 96, Normal 160, High 320 kbps).
Runs on iOS 12.0 and up, the newest iOS an iPhone 5s can run (12.5.x).

Not included on purpose: downloads, Automix, lyrics, visualiser, themes.

Build: run the workflow `.github/workflows/build-lite-ios-native.yml`; it makes `KeystoneLite.ipa` (unsigned; sign it with your sideloading tool).
JioSaavn songs only play when the repository secret `JIOSAAVN_DES_KEY` is set (8 characters, same as the main app). YouTube Music needs no key.
The search status line under the list shows how many results each source returned, or why one failed.
