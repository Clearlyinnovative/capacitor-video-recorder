# getAudioLevel (fork addition)

```ts
getAudioLevel(): Promise<{ level: number; input: string }>
```

Never rejects. Usable once `initialize()` has resolved (preview up, not recording) and during a recording.
Poll it about 10 times a second.

## level

0..1. Decibels relative to full scale mapped linearly: -60 dB (and quieter) = 0, 0 dB = 1, so
`level = clamp((dB + 60) / 60)`. Speech at -30 dB reads 0.5. The same mapping on both platforms, implemented
by the pure, unit-tested `AudioLevelMath` (Java) and `AudioLevel` (Swift).

| | source | meaning |
|---|---|---|
| iOS | `AVAudioRecorder.averagePower` of the metering recorder `initialize()` starts (writes to /dev/null) | average power since the last meter update |
| Android, not recording | `AudioRecord` probe, 44.1 kHz mono PCM16, peak of all samples since the previous poll | peak |
| Android, recording | `MediaRecorder.getMaxAmplitude()` of the recording itself | peak since the previous call |

Smooth the value in the UI (iOS is an average, Android a peak). `level` is 0 when: microphone permission is
missing, before `initialize()`, after `destroy()`, the app is in the background, the mic cannot be opened, or
(Android) the recording is paused or still starting.

## input

The current microphone route name: iOS `AVAudioSession.currentRoute.inputs.first?.portName` (for example
`iPhone Microphone`, `AirPods Pro`); Android the routed or best available `AudioDeviceInfo` (built-in is
`Microphone`, external devices use their product name, else `USB Microphone` / `Bluetooth Headset` /
`Headset Microphone`). `Microphone` when unknown.

## Android microphone hand-off (one client at a time)

1. Before recording: the first `getAudioLevel()` opens an `AudioRecord` probe (`AudioLevelProbe`). It drains
   the PCM that piled up since the last poll. It closes itself 1.5 s after the last poll, so the mic is only on
   while someone is polling.
2. `startRecording()` stamps a "recording requested" time and **releases the probe before** `MediaRecorder` starts.
   While a recording is requested but the camera does not yet report recording (up to 4 s), `getAudioLevel()`
   returns 0 and does NOT reopen the probe.
3. While recording: the level is `MediaRecorder.getMaxAmplitude()` (via `FancyCamera.getRecordingAmplitude()`),
   0 while paused. The probe stays closed.
4. After `stopRecording()` the probe reopens on the next poll.
5. `destroy()`, the activity pausing/destroying all release the probe; backgrounded apps get 0.

iOS: the metering recorder predates this method and runs from `initialize()` to `destroy()`; the capture session,
movie output and pause/resume segments are untouched. `initialize()` without `destroy()` no longer leaks the
previous meter, and `destroy()` always stops it.

## Tests

- `android/src/test/run-audio-level-tests.sh` (JUnit through plain `javac`; set `JUNIT` and `HAMCREST` to the jars)
- `ios/Tests/AudioLevelTests/run.sh` (assertion harness through `swiftc`)

`getAudioLevel()` only opens the Android probe between `initialize()` and `destroy()`: polling after `destroy()`
returns 0 and leaves the microphone closed.
