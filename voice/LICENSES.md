# Voice clips

Made on the build computer ahead of time. The phone only plays these files. Nothing is sent anywhere.

- English: Kokoro-82M (voice `af_heart`), raised 3.5 semitones so it sounds like a child. Model license: Apache-2.0 (https://huggingface.co/hexgrad/Kokoro-82M).
- Arabic: Piper voice `ar_JO-kareem-medium`, raised 5 semitones. Piper itself is open source. The voice's training data (https://github.com/AliMokhammad/arabicttstrain) gives no license, so check it before any commercial use.
- To remake the clips: `/workspace/tts/synth.py` builds them from the game's own lines, and `test/make_manifest.py` builds `manifest.json`.
- If a clip is missing, the game uses the phone's own voice for that line.
