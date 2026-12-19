package com.capacitorcommunity.videorecorder;

import static org.junit.Assert.assertArrayEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import org.junit.Test;

public class VideoQualitiesTest {

    @Test
    public void listsOnlySupportedQualitiesAscending() {
        assertArrayEquals(new int[] {1, 2, 3}, VideoQualities.supported(true, true, true));
        assertArrayEquals(new int[] {1, 2}, VideoQualities.supported(true, true, false));
        assertArrayEquals(new int[] {1}, VideoQualities.supported(true, false, false));
        assertArrayEquals(new int[] {2, 3}, VideoQualities.supported(false, true, true));
    }

    @Test
    public void nothingDetectedGivesTheSafeDefault() {
        assertArrayEquals(new int[] {1, 2}, VideoQualities.supported(false, false, false));
    }

    @Test
    public void matchesTheShortSideExactlyInEitherOrientation() {
        int[][] sizes = {{1920, 1080}, {720, 1280}, {2560, 1440}};
        assertTrue(VideoQualities.hasShortSide(sizes, 1080));
        assertTrue(VideoQualities.hasShortSide(sizes, 720));
        assertFalse(VideoQualities.hasShortSide(sizes, 2160)); // 1440p is not 4K
        assertTrue(VideoQualities.hasShortSide(new int[][] {{3840, 2160}}, 2160));
        assertFalse(VideoQualities.hasShortSide(new int[0][], 720));
        assertFalse(VideoQualities.hasShortSide(null, 720));
    }
}
