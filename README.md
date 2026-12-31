# Install screen captures

Takes screenshots of adding https://carimakanhalal.com to a phone's home screen, in Malay and English, on Apple's iPhone Simulator and the
Android emulator. Each job saves its pictures, a list of what was on screen, and its log to a branch named `shots-<phone>-<language>`.

The live site sends its web manifest in the page's body, where phones ignore it. Until its next version is live, the test phones get the page with those
tags moved to the head: `ios/head.py` (a local proxy) and `fix_head` in `android/run.py`. The site itself is not changed.
