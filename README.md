# Talking Me

A "Talking Tom"-style game for young children: the face in your own photo repeats what the child says, in a funny high voice.

- A grown-up picks a photo (camera or gallery). The photo is saved only on this device (IndexedDB) and is never uploaded.
- The microphone listens; when the child talks, the face says it back pitched up, with the mouth moving, blinking and stars.
- Two modes on the start screen: REPEAT (free talk, word cards, sentences) and QUESTIONS (a cartoon bear asks, the child answers).
- The repeat is always the child's own recorded voice (pitch-shifted or normal), never a phone voice.
- “Say it!” cards: a picture and a word (then short sentences) to repeat; when he says it, his own face says it back.
- Questions: a cartoon bear asks simple questions (with or without picture choices); he answers by voice or by tapping.
- Tap the face to make it giggle. No game over, no ads, no reading needed. English/Arabic.
- Face animation is a WebGL warp in the browser (jaw drop, soft mouth, eyelid blinks, brows, cheeks), with a simple fallback.
- Optional face finding (MediaPipe, loaded from a CDN) runs in the browser; otherwise place the eye/mouth dots by hand.
- Grown-ups menu: press and hold the ⚙️ button.

One self-contained `index.html`. Needs https for the microphone. Grown-ups menu (hold ⚙️) has a Mic test for troubleshooting.
