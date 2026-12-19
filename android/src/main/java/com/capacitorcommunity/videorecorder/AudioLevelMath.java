package com.capacitorcommunity.videorecorder;

/**
 * Pure helpers for getAudioLevel (no Android imports, so they run in host unit tests).
 *
 * Level scale, identical on iOS and Android: decibels relative to full scale mapped linearly from
 * {@link #FLOOR_DB} (-60 dB, and anything quieter) = 0.0 up to 0 dB (full scale) = 1.0. Loudness is
 * roughly logarithmic, so a linear dB scale reads as a perceptual one: normal speech at -30 dB is 0.5.
 */
final class AudioLevelMath {

    static final double FLOOR_DB = -60.0;
    static final double FULL_SCALE = 32767.0;

    // Mirrors of android.media.AudioDeviceInfo.TYPE_* (those are compile-time constants; copied so
    // this class stays free of Android imports).
    static final int TYPE_WIRED_HEADSET = 3;
    static final int TYPE_WIRED_HEADPHONES = 4;
    static final int TYPE_BLUETOOTH_SCO = 7;
    static final int TYPE_USB_DEVICE = 11;
    static final int TYPE_BUILTIN_MIC = 15;
    static final int TYPE_USB_HEADSET = 22;
    static final int TYPE_BLE_HEADSET = 26;

    private AudioLevelMath() {}

    /** -60..0 dB to 0..1; anything quieter is 0, anything louder is 1, NaN is 0. */
    static float levelFromDecibels(double db) {
        if (Double.isNaN(db)) return 0f;
        double level = (db - FLOOR_DB) / -FLOOR_DB;
        if (level < 0) return 0f;
        if (level > 1) return 1f;
        return (float) level;
    }

    /** Peak sample magnitude (0..32768) to the 0..1 level. */
    static float levelFromAmplitude(int peak) {
        if (peak <= 0) return 0f;
        return levelFromDecibels(20.0 * Math.log10(Math.min(peak, FULL_SCALE) / FULL_SCALE));
    }

    /** Largest absolute sample among the first {@code count} samples (Short.MIN_VALUE gives 32768). */
    static int peakAmplitude(short[] samples, int count) {
        int n = Math.min(count, samples.length);
        int peak = 0;
        for (int i = 0; i < n; i++) {
            int v = Math.abs((int) samples[i]);
            if (v > peak) peak = v;
        }
        return peak;
    }

    /** Which input the system will most likely record from: an attached headset or USB mic beats the built-in mic. */
    static int inputPriority(int deviceType) {
        switch (deviceType) {
            case TYPE_BLUETOOTH_SCO:
            case TYPE_BLE_HEADSET:
                return 4;
            case TYPE_USB_HEADSET:
            case TYPE_USB_DEVICE:
                return 3;
            case TYPE_WIRED_HEADSET:
                return 2;
            case TYPE_BUILTIN_MIC:
                return 1;
            default:
                return 0;
        }
    }

    /** Display name for an input device. The built-in mic's product name is the phone model, so it is just "Microphone". */
    static String inputLabel(int deviceType, CharSequence productName) {
        String name = productName == null ? "" : productName.toString().trim();
        switch (deviceType) {
            case TYPE_BUILTIN_MIC:
                return "Microphone";
            case TYPE_BLUETOOTH_SCO:
            case TYPE_BLE_HEADSET:
                return name.isEmpty() ? "Bluetooth Headset" : name;
            case TYPE_USB_HEADSET:
            case TYPE_USB_DEVICE:
                return name.isEmpty() ? "USB Microphone" : name;
            case TYPE_WIRED_HEADSET:
                return name.isEmpty() ? "Headset Microphone" : name;
            default:
                return "Microphone";
        }
    }
}
