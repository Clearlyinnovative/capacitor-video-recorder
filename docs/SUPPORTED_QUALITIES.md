# getSupportedQualities (fork addition)

```ts
getSupportedQualities(options?: { camera?: 'front' | 'back' | number }): Promise<{ qualities: number[]; max: number }>
```

`qualities` are the `VideoRecorderQuality` values the camera can really record, ascending: `1` (720p), `2` (1080p),
`3` (2160p). `max` is the last one. `camera` is `'back'` or `VideoRecorderCamera.BACK` (1) for the back camera;
anything else, or nothing, means the front camera. No preview, session or camera permission is needed.
Never rejects: when nothing can be detected (and on web) the answer is `{ qualities: [1, 2], max: 2 }`.
480p, `HIGHEST`, `LOWEST` and `QVGA` are not reported.

## Detection

| | how |
|---|---|
| iOS | `supportsSessionPreset(.hd1280x720 / .hd1920x1080 / .hd4K3840x2160)` on the built-in wide-angle camera facing that way (the one `initialize()` uses) |
| Android | first camera facing that way (the one `Camera2.openCamera()` picks): a `MediaRecorder` output size whose **short side** is exactly 720 / 1080 / 2160; 4K also needs `CamcorderProfile.hasProfile(id, QUALITY_2160P)` |
| Web | always 720p and 1080p |

A size being listed does not promise a steady 30 fps: that can only be seen by recording on the device.

## Asking for a quality the camera does not have

- iOS: the session preset is the first of *requested -> 1080p -> 720p -> .high* that `canSetSessionPreset`
  accepts (before, an unsupported preset raised an uncatchable `NSInvalidArgumentException`). `flipCamera()`
  widens the preset to `.high` before adding the other camera and then applies the same chain.
- Android: unchanged, already safe. `Camera2.chooseVideoSize` takes the largest size at or below the requested
  short side, and `getCamcorderProfile` steps down to the next profile that exists.

## Tests

- `android/src/test/run-video-quality-tests.sh` (set `JUNIT` and `HAMCREST` to the jars)
- `ios/Tests/VideoQualityTests/run.sh`
