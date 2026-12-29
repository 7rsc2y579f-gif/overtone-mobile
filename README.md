# Overtone for iPhone

A native music player (SwiftUI, iOS 26) for your own server. No accounts, no tracking: you type the server's address in the app and it stays on the iPhone.

- Lossless and Dolby Atmos straight from the original files, lighter AAC on mobile data, downloads for offline.
- Covers at the screen's full resolution, still or moving, also on the lock screen. When your file only has a small one, the same cover is looked up at Apple and Deezer by artist and title.
- Ask in one sentence: "3 by Queen, 5 indie and some of my most played". It is read on the iPhone, without any AI service.
- A radio dial made of your own genres, and discoveries with a preview.
- No signal: the queue goes on with the songs already on the iPhone, and the others come back later.
- Optional ListenBrainz: only if you connect your account.
- Turn the iPhone sideways for the cover and big lyrics.
- Lyrics, queue, stations and mixes made from your own library.
- See and control what is playing on the PC, and move the music between devices: pull the cover up and it goes on playing there.

## Build

GitHub Actions builds an unsigned `Overtone.ipa` on every push (Actions tab, *Artifacts*). Sign and install it with SideStore, AltStore or your own Apple account.

On a Mac: `brew install xcodegen && xcodegen generate && open Overtone.xcodeproj`. Run with `-demo` to see the app with an invented library, without a server.
