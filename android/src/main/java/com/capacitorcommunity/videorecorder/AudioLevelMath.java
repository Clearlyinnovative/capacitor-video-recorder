package com.capacitorcommunity.videorecorder;

/** Pure helpers for getAudioLevel (no Android imports, unit-testable on the host). STUB: red phase. */
final class AudioLevelMath {

    private AudioLevelMath() {}

    static float levelFromDecibels(double db) {
        return 0f;
    }

    static float levelFromAmplitude(int peak) {
        return 0f;
    }

    static int peakAmplitude(short[] samples, int count) {
        return 0;
    }

    static int inputPriority(int deviceType) {
        return 0;
    }

    static String inputLabel(int deviceType, CharSequence productName) {
        return "";
    }
}
