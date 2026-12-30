# NIVO voice: implementation plan

**Target voice:** female by default (male optional), Indian English, calm and confident, natural and friendly.
**Unchanged:** AI providers and speech recognition.

## Why two voices played
1. A new reply stopped the neural audio. The old reply read that as a failure and
   spoke again with the phone's voice, on top of the new one.
2. Several services played the neural voice directly, without stopping the phone voice.
3. Translation used its own separate speech engine.

## Phase 1: one voice pipeline (done in this change)
- `lib/services/nivo_voice.dart` is the only speech output.
- Female (default): `en-IN-NeerjaExpressiveNeural`, Tamil `ta-IN-PallaviNeural`.
- Male: `en-IN-PrabhatNeural`, Tamil `ta-IN-ValluvarNeural`.
- Female/Male switch and voice test in NIVO Settings; the choice is saved.
- No backup voice once neural playback has started.
- A newer line replaces the older one; a replaced line never falls back.
- Removed the male voice profiles and `edge_tts_service.dart`.

## Phase 2: verify on a phone
- [ ] Ask two questions quickly: only the second is spoken.
- [ ] Trigger charging or security alerts during a reply: one voice only.
- [ ] English, Tamil, Tanglish and translation replies.
- [ ] Airplane mode: backup voice works (it depends on the phone's installed voices).
- [ ] Wake word still works after NIVO finishes speaking.

## Phase 3: reliable service
The current neural voice uses an unofficial Microsoft Edge endpoint that can stop
working. Before publishing, move to an official speech service (for example Azure
AI Speech) with the key kept on your own server.

## Phase 4: a truly unique voice
Neerja is a stock voice that other apps also use. A unique NIVO voice needs a
custom neural voice: a consenting voice artist, a signed consent statement,
studio recordings and the provider's approval. Then only the voice name and
connection in `nivo_voice.dart` need to change.

## Later
Personality prompts still describe a British male style. Rewrite them to match.
