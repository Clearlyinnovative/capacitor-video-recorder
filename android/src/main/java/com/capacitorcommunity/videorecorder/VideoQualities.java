package com.capacitorcommunity.videorecorder;

/** Pure helpers for getSupportedQualities (no Android imports, unit-testable on the host). */
final class VideoQualities {

    private VideoQualities() {}

    /** VideoRecorderQuality values (1 = 720p, 2 = 1080p, 3 = 2160p), ascending; [1, 2] when nothing was detected. */
    static int[] supported(boolean has720, boolean has1080, boolean has2160) {
        boolean[] flags = {has720, has1080, has2160};
        int count = 0;
        for (boolean flag : flags) if (flag) count++;
        if (count == 0) return new int[] {1, 2};
        int[] result = new int[count];
        int next = 0;
        for (int i = 0; i < flags.length; i++) if (flags[i]) result[next++] = i + 1;
        return result;
    }

    /** Is there a {width, height} with exactly this short side? (Camera2.chooseVideoSize compares short sides.) */
    static boolean hasShortSide(int[][] sizes, int shortSide) {
        if (sizes == null) return false;
        for (int[] size : sizes) {
            if (Math.min(size[0], size[1]) == shortSide) return true;
        }
        return false;
    }
}
