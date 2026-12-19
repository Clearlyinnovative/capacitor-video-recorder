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
