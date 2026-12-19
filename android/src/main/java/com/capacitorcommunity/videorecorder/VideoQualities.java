package com.capacitorcommunity.videorecorder;

/** Pure helpers for getSupportedQualities (no Android imports, unit-testable on the host). STUB: red phase. */
final class VideoQualities {

    private VideoQualities() {}

    static int[] supported(boolean has720, boolean has1080, boolean has2160) {
        return new int[0];
    }

    static boolean hasShortSide(int[][] sizes, int shortSide) {
        return false;
    }
}
