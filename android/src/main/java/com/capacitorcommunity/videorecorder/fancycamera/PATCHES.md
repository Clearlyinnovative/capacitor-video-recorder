# Vendored FancyCamera 1.2.4

Source: https://github.com/triniwiz/fancycamera (tag 1.2.4), MIT, Copyright (c) 2018 Osei Fortune
(see `LICENSE-fancycamera`). Package renamed from `co.fitcom.fancycamera` to
`com.capacitorcommunity.videorecorder.fancycamera`. The JitPack dependency was dropped.

Why vendored: the public API cannot set the audio sample rate, the AE target fps range, the size
selection or the CamcorderProfile camera id.

## Patches (all in `Camera2.java` unless noted)

- `FancyCamera.java`: removed the XML attribute (`R.styleable`) path; the plugin only uses `new FancyCamera(context)`.
- Audio: AAC, 44.1 kHz, 128 kbps, mono (was 8 kHz stereo; sample rate was never set).
- Size selection compares the short side with the requested quality, whatever the orientation of the sensor
  size, and prefers 16:9 (the old check needed height == 1080 and width <= display width, which never matched
  on a portrait phone, so it fell back to 720/480). The preview stream has the same aspect ratio as the video.
- `CamcorderProfile` is looked up with the id of the camera in use (was the default/back camera).
- Frame rate: video frame rate 30 (was the profile's, often 24) and `CONTROL_AE_TARGET_FPS_RANGE` set to a
  fixed 30..30 range (or the closest fixed range) on the preview/record requests; recording uses `TEMPLATE_RECORD`.
- Start: `MediaRecorder.start()` runs in the session's `onConfigured` on the camera thread, before the
  repeating request begins (was posted to the main looper after the repeating request had started).

- Default video bitrate scales with recording size (3/8/12/20/40 Mbps); the plugin no longer forces 3 Mbps. An explicit videoBitrate is used as given.

- Pause/resume (see `docs/PAUSE_RESUME.md`): `Camera2.pauseRecording()/resumeRecording()` call `MediaRecorder.pause()/resume()` (API 24+); the capture session and preview keep running. The duration counter stops while paused. Camera1 returns `UNSUPPORTED`.

- `FancyCamera.getRecordingAmplitude()`: peak amplitude of the recording MediaRecorder since the previous call (0 when idle or paused), used by the plugin's `getAudioLevel()` while recording. The idle-time probe lives in the plugin package (`AudioLevelProbe`), not here.
