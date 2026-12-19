package com.capacitorcommunity.videorecorder;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.media.AudioDeviceInfo;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

/**
 * Microphone level meter for getAudioLevel() while NO recording is running.
 *
 * Only one client should hold the microphone at a time, so this probe and the recording's MediaRecorder
 * never overlap: the plugin calls {@link #release()} before it starts a recording and does not probe until the
 * recording is over (during a recording the level comes from MediaRecorder.getMaxAmplitude()).
 *
 * The AudioRecord is opened lazily by the first poll and closed again by itself {@link #IDLE_RELEASE_MS}
 * after the last poll, so the mic (and the system's mic indicator) is only on while the app is looking at the
 * level. Every method is safe to call from any thread.
 */
final class AudioLevelProbe {

    private static final int SAMPLE_RATE = 44100;
    private static final long IDLE_RELEASE_MS = 1500;
    private static final int MAX_READS_PER_POLL = 16;

    private final Context context;
    private final Object lock = new Object();
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final short[] buffer = new short[SAMPLE_RATE / 10]; // 100 ms
    private AudioRecord record;
    private final Runnable idleRelease = this::release;

    AudioLevelProbe(Context context) {
        this.context = context.getApplicationContext();
    }

    boolean hasPermission() {
        return context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED;
    }

    /** Level 0..1 of everything heard since the previous poll; 0 when the mic cannot be used. */
    float poll() {
        synchronized (lock) {
            if (!hasPermission()) return 0f;
            if (record == null && !open()) return 0f;
            int peak = 0;
            try {
                // Drain what has piled up since the last poll so the value is current, not 100 ms old.
                for (int i = 0; i < MAX_READS_PER_POLL; i++) {
                    int n = record.read(buffer, 0, buffer.length, AudioRecord.READ_NON_BLOCKING);
                    if (n <= 0) break;
                    peak = Math.max(peak, AudioLevelMath.peakAmplitude(buffer, n));
                }
            } catch (RuntimeException e) {
                closeLocked();
                return 0f;
            }
            handler.removeCallbacks(idleRelease);
            handler.postDelayed(idleRelease, IDLE_RELEASE_MS);
            return AudioLevelMath.levelFromAmplitude(peak);
        }
    }

    /** Stops and frees the microphone. Idempotent; called before recording starts, on pause, and on destroy. */
    void release() {
        synchronized (lock) {
            closeLocked();
        }
    }

    /** Current microphone route, e.g. "Microphone", "USB Microphone" or a Bluetooth headset's name. */
    String inputName() {
        try {
            synchronized (lock) {
                if (record != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    AudioDeviceInfo routed = record.getRoutedDevice();
                    if (routed != null) {
                        return AudioLevelMath.inputLabel(routed.getType(), routed.getProductName());
                    }
                }
            }
            AudioManager audio = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
            if (audio == null) return "Microphone";
            AudioDeviceInfo best = null;
            for (AudioDeviceInfo d : audio.getDevices(AudioManager.GET_DEVICES_INPUTS)) {
                if (best == null || AudioLevelMath.inputPriority(d.getType()) > AudioLevelMath.inputPriority(best.getType())) {
                    best = d;
                }
            }
            return best == null ? "Microphone" : AudioLevelMath.inputLabel(best.getType(), best.getProductName());
        } catch (RuntimeException e) {
            return "Microphone";
        }
    }

    private boolean open() {
        try {
            int min = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
            if (min <= 0) return false;
            AudioRecord r = new AudioRecord(
                MediaRecorder.AudioSource.MIC,
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                Math.max(min, buffer.length * 2 * 2)
            );
            if (r.getState() != AudioRecord.STATE_INITIALIZED) {
                r.release();
                return false;
            }
            r.startRecording();
            if (r.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
                r.release();
                return false;
            }
            record = r;
            return true;
        } catch (RuntimeException e) { // SecurityException, IllegalStateException, IllegalArgumentException
            return false;
        }
    }

    private void closeLocked() {
        handler.removeCallbacks(idleRelease);
        AudioRecord r = record;
        record = null;
        if (r == null) return;
        try {
            r.stop();
        } catch (RuntimeException ignored) {
            // not started: nothing to stop
        }
        r.release();
    }
}
