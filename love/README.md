# Talking Me — LÖVE (Lua) port, Step 0 prototype

This follows the build brief *Talking Me: Technical Handover* (29 Nov 2026): **prototype the
camera/mic path on his iPhone before any gameplay**, then decide LÖVE or Unity.

## What this prototype does
- The Repeat → Words screen in the live web game's look: sky, clouds, the bear, big colour pictures,
  three picture choices (right = chime + star, wrong = soft boop), "Your turn!", "I'm listening…".
  Test numbers and the voice pitch are behind the grown-ups ⚙ (press and hold 1 s).
- Listens with the microphone and detects when he talks (the tested `vad.lua`, 42.7 ms blocks).
- Plays his words back in the cute voice (+6 semitones by default; normal / +4 / +6 / +8 buttons)
  through the talking face: the handover's face-warp shader with jaw drop, mouth cavity, blinks and
  brows. A drawn demo face is used, so no real photo is in the repository.
- Shows the acceptance numbers on screen: how long after he stopped talking the playback started
  (goal under 1000 ms), processing time, mic blocks per second and mic restarts.
- Shows Arabic joined and right-to-left (LÖVE cannot do this by itself; `lib/arabic.lua` does it).
- Tap the face: giggle, and the word changes. Nothing is saved or sent anywhere.

Not in it yet: Whisper word checking, body tracking (Bunny Says), photo picking, the game modes.

## Step 0 acceptance (on his iPhone)
| Check | How |
|---|---|
| (a) "apple" recorded and played back at +6 within 1 s, normal loudness | Say "apple". Read the "Playback started … ms" line. Listen for loudness on the speaker. |
| (b) Whisper tells "cat" from "dog" | Not in this build. |
| (c) 33 body points ≥ 30 fps | Not possible in stock LÖVE (no camera). See the handover §2.2. |
| (d) Face points on a photo | Shader runs on the demo face; photo picking needs native code in LÖVE. |

## Run and test
```
love .                    # desktop
love . --selftest         # headless: fake mic (the pack's own "apple" clip) -> VAD -> +6 -> face
cd test && for t in test_*.lua; do LUA_PATH="../lib/?.lua;;" luajit $t; done
```
`.github/workflows/love-prototype.yml` runs these, then builds the iPhone `.ipa` (cloud Mac, unsigned,
install with Sideloadly) and the Android `.apk`, and publishes both to the `love-prototype-latest` release.

## One iOS change to stock LÖVE
LÖVE 11.5 sets the iOS audio session to *SoloAmbient*, which gives no microphone input.
`build/ios_patch.py` switches it to *PlayAndRecord* with sound on the loudspeaker, before building.

## Licences
Lua modules `vad, fft, wsola, match, wav` and `face/facewarp.glsl`: from the handover pack (own code).
Pictures: Twemoji (`assets/emoji/`), © Twitter/X and contributors, CC-BY 4.0 — https://github.com/jdecked/twemoji.
Fonts: Fredoka, Nunito and Noto Sans Arabic, SIL Open Font License (`assets/fonts/OFL-*.txt`).
`assets/test/apple.mp3`: one clip from this repository's voice pack (Kokoro-82M, Apache-2.0).
