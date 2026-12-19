<p align="center"><br><img src="https://user-images.githubusercontent.com/236501/85893648-1c92e880-b7a8-11ea-926d-95355b8175c7.png" width="128" height="128" /></p>
<h3 align="center">VIDEO RECORDER</h3>
<p align="center"><strong><code>@capacitor-community/video-recorder</code></strong></p>
<br>
<p align="center" style="font-size:50px;color:red"><strong>CAPACITOR 7</strong></p><br>
<br>

## Fork notes

This is a maintained fork of [`capacitor-community/video-recorder`](https://github.com/capacitor-community/video-recorder) 7.5.0 (npm name and API unchanged), kept so apps can use it with **Capacitor 7, 8 and 9** while upstream has no release for 8/9 ([upstream issue #40](https://github.com/capacitor-community/video-recorder/issues/40)).

Changes vs upstream 7.5.0:

- iOS: `Package.swift` accepts `capacitor-swift-pm` 7.0.0..<10.0.0.
- iOS: `destroy()` no longer crashes in scene-based apps (no app delegate window).
- Android: removed `savedLastCall` references (gone in newer Capacitor).
- Android: no hard-pinned AGP classpath inside an app; `proguard-android-optimize.txt`.
- iOS: `destroy()` restores the web view background/opacity (and window colour) that `initialize()` found instead of hard-coding `UIColor.white`, which flashed white behind the page when leaving a camera screen.
- `getAudioLevel()` (new, both platforms): `{ level: 0..1, input: string }`, usable before and during recording; see [docs/AUDIO_LEVEL.md](docs/AUDIO_LEVEL.md).
- `dist/` is committed so the package installs straight from git (no build step).

Install:

```bash
npm install github:Clearlyinnovative/capacitor-video-recorder#capacitor-8-9
npx cap sync
```

**Android app requirement:** the camera dependency (`com.github.triniwiz:fancycamera`) is only published on JitPack, so the app's root `android/build.gradle` must have `maven { url 'https://jitpack.io' }` in `allprojects { repositories { ... } }` (or in `dependencyResolutionManagement` repositories if you use that).

After changing `src/`, rebuild `dist/` with `npx tsc && npx rollup -c rollup.config.mjs` and commit it.

capacitor plugin to record video

## Install

Capacitor v7

```bash
npm install @capacitor-community/video-recorder
npx cap sync
```

Capacitor v6

```bash
npm install @capacitor-community/video-recorder@6
npx cap sync
```

Capacitor v5

```bash
npm install @capacitor-community/video-recorder@5
npx cap sync
```

To ensure the Android lib is downloadable when building the app, you can add the following to the repositories section of your project's build.gradle file:

```gradle
repositories {
  google()
  mavenCentral()
  maven {
    url "https://jitpack.io"
  }
}
```

#### Platform Support

- iOS
- Android

> On a web browser, we will fake the behavior to allow for easier development.

## Example Usage

### Initializing Camera

In order to initialize the camera feed (**note**: you are not recording at this point), you must first specify a config to the video recorder.

> Note: To overlay your web UI on-top of the camera output, you must use stackPosition: back and make all layers of your app transparent so that the camera can be seen under the webview.

There are 2 changes needed to make the webview transparent on Android and iOS:

```scss
// in the scss file of your page
ion-content {
  --background: transparent;
}
```

```ts
// in the capacitor.config.ts
{
  'backgroundColor: '#ff000000', // this is needed mainly on iOS
}
```

Next in your app:

```typescript
import { VideoRecorderCamera, VideoRecorderPreviewFrame } from '@capacitor-community/video-recorder';

const { VideoRecorder } = Plugins;

const config: VideoRecorderPreviewFrame = {
    id: 'video-record',
    stackPosition: 'back', // 'front' overlays your app', 'back' places behind your app.
    width: 'fill',
    height: 'fill',
    x: 0,
    y: 0,
    borderRadius: 0
};
await VideoRecorder.initialize({
    camera: VideoRecorderCamera.FRONT, // Can use BACK
    previewFrames: [config]
});
```

### Recording

Starts recording against the capture device.

```typescript
VideoRecorder.startRecording();
```

### Stop Recording / Getting Result

Stops the capture device and returns the path of the local video file.

``` typescript
const res = await VideoRecorder.stopRecording();
// The video url is the local file path location of the video output.
return res.videoUrl;
```

### Destroying Camera

Used to disconnect from the capture device and remove any native UI layers that exist.

```typescript
VideoRecorder.destroy();
```

### Demo App

The demo app can be found in the Example folder of this repo

## API

<docgen-index>

* [`initialize(...)`](#initialize)
* [`destroy()`](#destroy)
* [`flipCamera()`](#flipcamera)
* [`toggleFlash()`](#toggleflash)
* [`enableFlash()`](#enableflash)
* [`disableFlash()`](#disableflash)
* [`isFlashAvailable()`](#isflashavailable)
* [`isFlashEnabled()`](#isflashenabled)
* [`addPreviewFrameConfig(...)`](#addpreviewframeconfig)
* [`editPreviewFrameConfig(...)`](#editpreviewframeconfig)
* [`switchToPreviewFrame(...)`](#switchtopreviewframe)
* [`showPreviewFrame(...)`](#showpreviewframe)
* [`hidePreviewFrame()`](#hidepreviewframe)
* [`startRecording()`](#startrecording)
* [`stopRecording()`](#stoprecording)
* [`pauseRecording()`](#pauserecording)
* [`resumeRecording()`](#resumerecording)
* [`getRecordingState()`](#getrecordingstate)
* [`getDuration()`](#getduration)
* [`getSupportedQualities(...)`](#getsupportedqualities)
* [`getAudioLevel()`](#getaudiolevel)
* [`addListener('onVolumeInput', ...)`](#addlisteneronvolumeinput-)
* [Interfaces](#interfaces)
* [Type Aliases](#type-aliases)
* [Enums](#enums)

</docgen-index>

<docgen-api>
<!--Update the source file JSDoc comments and rerun docgen to update the docs below-->

### initialize(...)

```typescript
initialize(options?: VideoRecorderOptions | undefined) => Promise<void>
```

| Param         | Type                                                                  |
| ------------- | --------------------------------------------------------------------- |
| **`options`** | <code><a href="#videorecorderoptions">VideoRecorderOptions</a></code> |

--------------------


### destroy()

```typescript
destroy() => Promise<void>
```

--------------------


### flipCamera()

```typescript
flipCamera() => Promise<void>
```

--------------------


### toggleFlash()

```typescript
toggleFlash() => Promise<void>
```

--------------------


### enableFlash()

```typescript
enableFlash() => Promise<void>
```

--------------------


### disableFlash()

```typescript
disableFlash() => Promise<void>
```

--------------------


### isFlashAvailable()

```typescript
isFlashAvailable() => Promise<{ isAvailable: boolean; }>
```

**Returns:** <code>Promise&lt;{ isAvailable: boolean; }&gt;</code>

--------------------


### isFlashEnabled()

```typescript
isFlashEnabled() => Promise<{ isEnabled: boolean; }>
```

**Returns:** <code>Promise&lt;{ isEnabled: boolean; }&gt;</code>

--------------------


### addPreviewFrameConfig(...)

```typescript
addPreviewFrameConfig(config: VideoRecorderPreviewFrame) => Promise<void>
```

| Param        | Type                                                                            |
| ------------ | ------------------------------------------------------------------------------- |
| **`config`** | <code><a href="#videorecorderpreviewframe">VideoRecorderPreviewFrame</a></code> |

--------------------


### editPreviewFrameConfig(...)

```typescript
editPreviewFrameConfig(config: VideoRecorderPreviewFrame) => Promise<void>
```

| Param        | Type                                                                            |
| ------------ | ------------------------------------------------------------------------------- |
| **`config`** | <code><a href="#videorecorderpreviewframe">VideoRecorderPreviewFrame</a></code> |

--------------------


### switchToPreviewFrame(...)

```typescript
switchToPreviewFrame(options: { id: string; }) => Promise<void>
```

| Param         | Type                         |
| ------------- | ---------------------------- |
| **`options`** | <code>{ id: string; }</code> |

--------------------


### showPreviewFrame(...)

```typescript
showPreviewFrame(config: { position: number; quality: number; }) => Promise<void>
```

| Param        | Type                                                |
| ------------ | --------------------------------------------------- |
| **`config`** | <code>{ position: number; quality: number; }</code> |

--------------------


### hidePreviewFrame()

```typescript
hidePreviewFrame() => Promise<void>
```

--------------------


### startRecording()

```typescript
startRecording() => Promise<void>
```

--------------------


### stopRecording()

```typescript
stopRecording() => Promise<{ videoUrl: string; }>
```

**Returns:** <code>Promise&lt;{ videoUrl: string; }&gt;</code>

--------------------


### pauseRecording()

```typescript
pauseRecording() => Promise<void>
```

Pause the current recording. The preview keeps running; the file keeps growing only after
`resumeRecording()`. The final file is one continuous video without the paused time.
Rejects with code `NOT_RECORDING` (nothing is recording) or `ALREADY_PAUSED`.
Android: API 24+ (MediaRecorder.pause). iOS: native on iOS 18+, segment join on older iOS.

--------------------


### resumeRecording()

```typescript
resumeRecording() => Promise<void>
```

Resume a paused recording. Rejects with code `NOT_RECORDING` or `NOT_PAUSED`.

--------------------


### getRecordingState()

```typescript
getRecordingState() => Promise<{ state: VideoRecorderState; }>
```

Current recording state. `stopRecording()` and `destroy()` work in any non-idle state.

**Returns:** <code>Promise&lt;{ state: <a href="#videorecorderstate">VideoRecorderState</a>; }&gt;</code>

--------------------


### getDuration()

```typescript
getDuration() => Promise<{ value: number; }>
```

**Returns:** <code>Promise&lt;{ value: number; }&gt;</code>

--------------------


### getSupportedQualities(...)

```typescript
getSupportedQualities(options?: { camera?: number | "front" | "back" | undefined; } | undefined) => Promise<{ qualities: VideoRecorderQuality[]; max: VideoRecorderQuality; }>
```

The qualities a camera can really record (`MAX_720P`, `MAX_1080P`, `MAX_2160P`), ascending, and the highest
of them. `camera` defaults to the front camera. Callable before `initialize()`, without camera permission.
Never rejects: when nothing can be detected (and on web) it answers 720p and 1080p.

| Param         | Type                                                   |
| ------------- | ------------------------------------------------------ |
| **`options`** | <code>{ camera?: number \| 'front' \| 'back'; }</code> |

**Returns:** <code>Promise&lt;{ qualities: VideoRecorderQuality[]; max: <a href="#videorecorderquality">VideoRecorderQuality</a>; }&gt;</code>

--------------------


### getAudioLevel()

```typescript
getAudioLevel() => Promise<{ level: number; input: string; }>
```

Current microphone level and input route. Works as soon as `initialize()` resolved (camera preview up,
not recording) and during a recording. Poll it, about 10 times a second is plenty; each call is cheap.

`level` is 0..1: decibels (relative to full scale) mapped linearly from -60 dB (or quieter) = 0 to
0 dB = 1, so normal speech sits around 0.4 to 0.8. It is the average power on iOS and the peak since
the previous call on Android, so smooth it (e.g. an exponential moving average) if you draw a meter.
`level` is 0 (it never rejects) when microphone permission is missing, before `initialize()`, after
`destroy()`, while the app is in the background, while a recording is paused on Android, or when the
microphone cannot be opened.

`input` is the name of the current microphone route, e.g. `'iPhone Microphone'`, `'AirPods Pro'`,
`'Microphone'` (Android built-in), `'USB Microphone'`; `'Microphone'` when unknown.

Android keeps one microphone client at a time: before recording it opens an `AudioRecord` probe on
the first call and closes it again 1.5 s after the last call; `startRecording()` closes it before the
recorder starts and during recording the level comes from the recorder itself. `destroy()` releases
everything. iOS reads the metering recorder that `initialize()` starts; `destroy()` stops it.

**Returns:** <code>Promise&lt;{ level: number; input: string; }&gt;</code>

--------------------


### addListener('onVolumeInput', ...)

```typescript
addListener(eventName: 'onVolumeInput', listenerFunc: (event: { value: number; }) => void) => Promise<PluginListenerHandle>
```

| Param              | Type                                                |
| ------------------ | --------------------------------------------------- |
| **`eventName`**    | <code>'onVolumeInput'</code>                        |
| **`listenerFunc`** | <code>(event: { value: number; }) =&gt; void</code> |

**Returns:** <code>Promise&lt;<a href="#pluginlistenerhandle">PluginListenerHandle</a>&gt;</code>

--------------------


### Interfaces


#### VideoRecorderOptions

| Prop                | Type                                                                  | Description                                                                                        | Default                 |
| ------------------- | --------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- | ----------------------- |
| **`camera`**        | <code><a href="#videorecordercamera">VideoRecorderCamera</a></code>   |                                                                                                    |                         |
| **`quality`**       | <code><a href="#videorecorderquality">VideoRecorderQuality</a></code> |                                                                                                    |                         |
| **`autoShow`**      | <code>boolean</code>                                                  |                                                                                                    |                         |
| **`previewFrames`** | <code>VideoRecorderPreviewFrame[]</code>                              |                                                                                                    |                         |
| **`videoBitrate`**  | <code>number</code>                                                   | Android default scales with recording size: 3 Mbps 480p, 8 Mbps 720p, 12 Mbps 1080p, 40 Mbps 2160p | <code>by quality</code> |


#### VideoRecorderPreviewFrame

| Prop                 | Type                                                                | Description                                                                            | Default           |
| -------------------- | ------------------------------------------------------------------- | -------------------------------------------------------------------------------------- | ----------------- |
| **`id`**             | <code>string</code>                                                 |                                                                                        |                   |
| **`stackPosition`**  | <code>'front' \| 'back'</code>                                      |                                                                                        |                   |
| **`x`**              | <code>number</code>                                                 |                                                                                        |                   |
| **`y`**              | <code>number</code>                                                 |                                                                                        |                   |
| **`width`**          | <code>number \| 'fill'</code>                                       |                                                                                        |                   |
| **`height`**         | <code>number \| 'fill'</code>                                       |                                                                                        |                   |
| **`borderRadius`**   | <code>number</code>                                                 |                                                                                        |                   |
| **`dropShadow`**     | <code>{ opacity?: number; radius?: number; color?: string; }</code> |                                                                                        |                   |
| **`mirrorFrontCam`** | <code>boolean</code>                                                | Whether to mirror the front camera preview horizontally. Only applies to front camera. | <code>true</code> |


#### PluginListenerHandle

| Prop         | Type                                      |
| ------------ | ----------------------------------------- |
| **`remove`** | <code>() =&gt; Promise&lt;void&gt;</code> |


### Type Aliases


#### VideoRecorderState

<code>'idle' | 'recording' | 'paused'</code>


### Enums


#### VideoRecorderCamera

| Members     | Value          |
| ----------- | -------------- |
| **`FRONT`** | <code>0</code> |
| **`BACK`**  | <code>1</code> |


#### VideoRecorderQuality

| Members         | Value          |
| --------------- | -------------- |
| **`MAX_480P`**  | <code>0</code> |
| **`MAX_720P`**  | <code>1</code> |
| **`MAX_1080P`** | <code>2</code> |
| **`MAX_2160P`** | <code>3</code> |
| **`HIGHEST`**   | <code>4</code> |
| **`LOWEST`**    | <code>5</code> |
| **`QVGA`**      | <code>6</code> |

</docgen-api>

## Dependencies

The Android code is using `triniwiz/FancyCamera` v1.2.4 (<https://github.com/triniwiz/fancycamera>)

The iOS code is implemented using AVFoundation

## Contributors ✨

Thanks goes to these wonderful people ([emoji key](https://allcontributors.org/docs/en/emoji-key)):

<!-- ALL-CONTRIBUTORS-LIST:START - Do not remove or modify this section -->
<!-- prettier-ignore-start -->
<!-- markdownlint-disable -->
<p align="center">
  <a href="https://github.com/sbannigan" title="sbannigan"><img src="https://github.com/sbannigan.png?size=100" width="50" height="50" /></a>
  <a href="https://github.com/triniwiz" title="triniwiz"><img src="https://github.com/triniwiz.png?size=100" width="50" height="50" /></a>
  <a href="https://github.com/sean-perkins" title="sean-perkins"><img src="https://github.com/sean-perkins.png?size=100" width="50" height="50" /></a>
  <a href="https://github.com/shiv19" title="shiv19"><img src="https://github.com/shiv19.png?size=100" width="50" height="50" /></a>
</p>

<!-- markdownlint-enable -->
<!-- prettier-ignore-end -->

<!-- ALL-CONTRIBUTORS-LIST:END -->

This project follows the [all-contributors](https://github.com/all-contributors/all-contributors) specification. Contributions of any kind welcome!
