# Pause / resume recording — design note

## API (all platforms)
```ts
pauseRecording(): Promise<void>
resumeRecording(): Promise<void>
getRecordingState(): Promise<{ state: 'idle' | 'recording' | 'paused' }>
```
- Invalid transitions reject with `error.code`: `NOT_RECORDING` (pause/resume with no recording), `ALREADY_PAUSED`, `NOT_PAUSED`.
  Platform failures: `PAUSE_FAILED`, `RESUME_FAILED`, `UNSUPPORTED` (Android Camera1 fallback only).
- `stopRecording()` while paused works and returns ONE file containing only the recorded (non-paused) time.
- `destroy()` while recording or paused releases the camera and drops the take (the file is deleted on iOS; on Android the partial file is left as for a recording in progress).
- `getDuration()` does not count paused time (Android: the 1 s counter is frozen; iOS: recordedDuration + finished segments).
- The preview keeps running while paused.
- Web: no recording mock exists (existing stubs only); pause/resume reject `NOT_RECORDING`, state is `idle`.

## Android
`MediaRecorder.pause()/resume()` (API 24, minSdk is 24). Implemented in vendored `Camera2`: `isPaused` flag beside `isRecording`; the
capture session stays configured with the recorder surface, so the preview is live while the recorder discards frames and audio.
`stopRecord()` clears the flag; MediaRecorder.stop() is valid while paused. Camera flip while paused ends the take (same as while recording).

## iOS (`AVCaptureMovieFileOutput`)
- iOS 18+: native `AVCaptureFileOutput.pauseRecording()/resumeRecording()` (same file; verified present in the iPhoneOS SDK headers).
- iOS < 18: segment mode. Pause stops the file output (the capture session and preview keep running) and keeps the segment URL;
  resume starts a new segment file; stop joins the segments with `AVMutableComposition` + `AVAssetExportSession`
  (`AVAssetExportPresetPassthrough`, no re-encode), keeping the first video track's `preferredTransform`. Audio and video of each
  segment are inserted together so they stay in sync. A single segment (no pause) is returned as-is. Pause latency in segment mode is
  the time to finalize the segment file (typically < 0.3 s); resume rejects `RESUME_FAILED` if called before the pause completed.
- Chosen over AVAssetWriter because it keeps the existing recording pipeline untouched.
