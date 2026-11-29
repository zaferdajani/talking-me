"""Patch LÖVE 11.5's iOS source so the microphone can record.

Stock LÖVE 11.5 sets the iOS audio session to SoloAmbient (or Ambient), and iOS gives
no microphone input in those categories. Talking Me records and plays back, so the
session must be PlayAndRecord. DefaultToSpeaker keeps playback on the loudspeaker
(not the earpiece); MixWithOthers keeps LÖVE's own mix-with-system switch meaningful.

Usage: python3 ios_patch.py <path to love-11.5-ios-source>
"""
import pathlib
import sys

src = pathlib.Path(sys.argv[1]) / "src" / "common" / "ios.mm"
text = src.read_text(encoding="utf-8")

old = """		NSString *category = AVAudioSessionCategorySoloAmbient;
		NSError *err;

		if (mixEnabled)
			category = AVAudioSessionCategoryAmbient;

		bool success = [[AVAudioSession sharedInstance] setCategory:category error:&err];"""

new = """		// Talking Me: record + play. Speaker, not earpiece.
		NSError *err;
		AVAudioSessionCategoryOptions opts = AVAudioSessionCategoryOptionDefaultToSpeaker
			| AVAudioSessionCategoryOptionAllowBluetoothA2DP;
		if (mixEnabled)
			opts |= AVAudioSessionCategoryOptionMixWithOthers;

		bool success = [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayAndRecord
			mode:AVAudioSessionModeDefault options:opts error:&err];
		if (success)
			[[AVAudioSession sharedInstance] setActive:YES error:nil];"""

if old not in text:
    sys.exit("ios.mm did not contain the expected audio-session code; LÖVE source changed")
src.write_text(text.replace(old, new), encoding="utf-8")
print("patched", src)
