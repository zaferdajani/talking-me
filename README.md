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

## v6: speech-practice modes (all on the phone)

- **I WANT (treat shelf):** he taps a toy or snack, the words "I want ball" light up as they are spoken, he says it, and the treat bounces, zooms or floats. Then "more ball?". Practises asking for things.
- **QUESTIONS:** now with YES / NO cards and tap answers. After a right tap the answer is shown and spoken, then he says it in his own voice.
- **BUNNY SAYS:** a bunny asks him to clap, wave, put his hands up, touch his nose or head, fly like a plane or jump. The front camera sees the move (MediaPipe Pose in the browser; video never leaves the phone). Then "I clap!". A grown-up ✓ button works without a camera.
- **ME & YOU:** a toy goes to his photo or to the bear; he taps who has it, then reads and says "I have the ball" / "You have the ball" (or "My ball!" / "Your ball!"), always from his side.
- **STAR SHOW:** his best tries, kept with "⭐ He said it!" / "⭐ Keep", played back as a short show with his face and the words lighting up (self-modelling). Grown-ups can listen to or delete each one. Saved tries are also used to model the phrase in his own voice next time.
- No word checking is needed: any talking counts, and a grown-up button covers the rest. A gentle break reminder appears after 10 minutes.

## v6.6 — TV mode
- 📺 TV mode button on the start screen and in the grown-ups menu (remembered on the phone).
- When the phone is turned sideways, the game offers TV mode.
- Sideways layout for AirPlay mirroring: his face big on the left, words and pictures big on the right.
- Grown-ups menu: Bunny camera front (default) or back (wide).

## v7.0: natural voice, auto-listen, answer checking
- 🗣️ The bear and bunny now talk with pre-made child-like voice clips (`voice/`, about 3 MB, 441 lines in English and Arabic). The phone voice is only used if a clip is missing. You can switch this in the grown-ups menu ("Child voice").
- 🎤 After a question, a big "I'm listening…" badge shows. It turns into "🔴 I hear you!" while he talks and stops by itself when he goes quiet. No taps needed.
- ✅ The game checks his answer on the phone with a small Whisper speech model (transformers.js). It downloads once, with a progress bar, then stays cached. The audio never leaves the phone. Right answer: praise, then his own voice plays back. Not right: the bear gently says the answer and he can try again. "⭐ He said it!" lets a grown-up override.
- English uses whisper-tiny.en (about 41 MB). Arabic uses whisper-base (about 78 MB).

## v7.1: one answer at a time, and the mic stays on
- After the bear asks, he can either *say* the answer or *tap* a picture. The first one counts. A right tap gets praise and the next question — the game no longer reads the choice and then waits for him to say it again.
- Pictures cannot be tapped while the bear is still asking.
- About 6 seconds of quiet: the bear gently asks again. It never sits there stuck.
- If the word-checker is not ready, any clear voice is a "good try" and his recording plays back.
- After every voice clip (Questions, Repeat, I Want, and the other games), the mic is woken up again. On iPhone, a clip could pause the sound engine or mute the mic, so the ear meter sat empty and nothing was recorded.
- Mic test now shows whether the checker loaded, the last result, and whether the mic is still running after a clip.

## v7.2
- Removed the iPhone "play-and-record" audio session (in v4 it made the mic about 12 times quieter). The session stays on "auto" unless a grown-up picks Call mode in Mic test.
- The other mic fixes stay: the sound engine is resumed after each clip, and the recorder is reconnected if the ear meter goes still. Clips already play through the same sound engine, not a separate audio tag.
