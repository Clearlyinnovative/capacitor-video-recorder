import type { PluginListenerHandle } from '@capacitor/core';
export interface VideoRecorderPlugin {
    initialize(options?: VideoRecorderOptions): Promise<void>;
    destroy(): Promise<void>;
    flipCamera(): Promise<void>;
    toggleFlash(): Promise<void>;
    enableFlash(): Promise<void>;
    disableFlash(): Promise<void>;
    isFlashAvailable(): Promise<{
        isAvailable: boolean;
    }>;
    isFlashEnabled(): Promise<{
        isEnabled: boolean;
    }>;
    addPreviewFrameConfig(config: VideoRecorderPreviewFrame): Promise<void>;
    editPreviewFrameConfig(config: VideoRecorderPreviewFrame): Promise<void>;
    switchToPreviewFrame(options: {
        id: string;
    }): Promise<void>;
    showPreviewFrame(config: {
        position: number;
        quality: number;
    }): Promise<void>;
    hidePreviewFrame(): Promise<void>;
    startRecording(): Promise<void>;
    stopRecording(): Promise<{
        videoUrl: string;
    }>;
    /**
     * Pause the current recording. The preview keeps running; the file keeps growing only after
     * `resumeRecording()`. The final file is one continuous video without the paused time.
     * Rejects with code `NOT_RECORDING` (nothing is recording) or `ALREADY_PAUSED`.
     * Android: API 24+ (MediaRecorder.pause). iOS: native on iOS 18+, segment join on older iOS.
     */
    pauseRecording(): Promise<void>;
    /**
     * Resume a paused recording. Rejects with code `NOT_RECORDING` or `NOT_PAUSED`.
     */
    resumeRecording(): Promise<void>;
    /**
     * Current recording state. `stopRecording()` and `destroy()` work in any non-idle state.
     */
    getRecordingState(): Promise<{
        state: VideoRecorderState;
    }>;
    getDuration(): Promise<{
        value: number;
    }>;
    /**
     * The qualities a camera can really record (`MAX_720P`, `MAX_1080P`, `MAX_2160P`), ascending, and the highest
     * of them. `camera` defaults to the front camera. Callable before `initialize()`, without camera permission.
     * Never rejects: when nothing can be detected (and on web) it answers 720p and 1080p.
     */
    getSupportedQualities(options?: {
        camera?: 'front' | 'back' | number;
    }): Promise<{
        qualities: VideoRecorderQuality[];
        max: VideoRecorderQuality;
    }>;
    /**
     * Current microphone level and input route. Works as soon as `initialize()` resolved (camera preview up,
     * not recording) and during a recording. Poll it, about 10 times a second is plenty; each call is cheap.
     *
     * `level` is 0..1: decibels (relative to full scale) mapped linearly from -60 dB (or quieter) = 0 to
     * 0 dB = 1, so normal speech sits around 0.4 to 0.8. It is the average power on iOS and the peak since
     * the previous call on Android, so smooth it (e.g. an exponential moving average) if you draw a meter.
     * `level` is 0 (it never rejects) when microphone permission is missing, before `initialize()`, after
     * `destroy()`, while the app is in the background, while a recording is paused on Android, or when the
     * microphone cannot be opened.
     *
     * `input` is the name of the current microphone route, e.g. `'iPhone Microphone'`, `'AirPods Pro'`,
     * `'Microphone'` (Android built-in), `'USB Microphone'`; `'Microphone'` when unknown.
     *
     * Android keeps one microphone client at a time: before recording it opens an `AudioRecord` probe on
     * the first call and closes it again 1.5 s after the last call; `startRecording()` closes it before the
     * recorder starts and during recording the level comes from the recorder itself. `destroy()` releases
     * everything. iOS reads the metering recorder that `initialize()` starts; `destroy()` stops it.
     */
    getAudioLevel(): Promise<{
        level: number;
        input: string;
    }>;
    addListener(eventName: 'onVolumeInput', listenerFunc: (event: {
        value: number;
    }) => void): Promise<PluginListenerHandle>;
}
export declare type VideoRecorderState = 'idle' | 'recording' | 'paused';
/** Error codes (`error.code`) used by pauseRecording / resumeRecording. */
export declare type VideoRecorderPauseErrorCode = 'NOT_RECORDING' | 'ALREADY_PAUSED' | 'NOT_PAUSED' | 'PAUSE_FAILED' | 'RESUME_FAILED' | 'UNSUPPORTED';
export interface VideoRecorderPreviewFrame {
    id: string;
    stackPosition?: 'front' | 'back';
    x?: number;
    y?: number;
    width?: number | 'fill';
    height?: number | 'fill';
    borderRadius?: number;
    dropShadow?: {
        opacity?: number;
        radius?: number;
        color?: string;
    };
    /**
     * Whether to mirror the front camera preview horizontally. Only applies to front camera.
     * @default true
     */
    mirrorFrontCam?: boolean;
}
export interface VideoRecorderErrors {
    CAMERA_RESTRICTED: string;
    CAMERA_DENIED: string;
    MICROPHONE_RESTRICTED: string;
    MICROPHONE_DENIED: string;
}
export interface VideoRecorderOptions {
    camera?: VideoRecorderCamera;
    quality?: VideoRecorderQuality;
    autoShow?: boolean;
    previewFrames?: VideoRecorderPreviewFrame[];
    /**
     * Android default scales with recording size: 3 Mbps 480p, 8 Mbps 720p, 12 Mbps 1080p, 40 Mbps 2160p
     * @default by quality
     * @type {number}
     * @memberof VideoRecorderOptions
     */
    videoBitrate?: number;
}
export declare enum VideoRecorderCamera {
    FRONT = 0,
    BACK = 1
}
export declare enum VideoRecorderQuality {
    MAX_480P = 0,
    MAX_720P = 1,
    MAX_1080P = 2,
    MAX_2160P = 3,
    HIGHEST = 4,
    LOWEST = 5,
    QVGA = 6
}
