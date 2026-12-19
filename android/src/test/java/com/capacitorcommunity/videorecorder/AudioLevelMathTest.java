package com.capacitorcommunity.videorecorder;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import org.junit.Test;

public class AudioLevelMathTest {

    private static final float EPS = 0.001f;

    @Test
    public void decibelsMapLinearlyFromMinus60To0() {
        assertEquals(0f, AudioLevelMath.levelFromDecibels(-60), EPS);
        assertEquals(0.5f, AudioLevelMath.levelFromDecibels(-30), EPS);
        assertEquals(1f, AudioLevelMath.levelFromDecibels(0), EPS);
        assertEquals(0.75f, AudioLevelMath.levelFromDecibels(-15), EPS);
    }

    @Test
    public void decibelsAreClampedAndNeverNaN() {
        assertEquals(0f, AudioLevelMath.levelFromDecibels(-160), EPS);
        assertEquals(0f, AudioLevelMath.levelFromDecibels(Double.NEGATIVE_INFINITY), EPS);
        assertEquals(1f, AudioLevelMath.levelFromDecibels(6), EPS);
        assertEquals(0f, AudioLevelMath.levelFromDecibels(Double.NaN), EPS);
    }

    @Test
    public void amplitudeMapsThroughDecibels() {
        assertEquals(0f, AudioLevelMath.levelFromAmplitude(0), EPS);
        assertEquals(1f, AudioLevelMath.levelFromAmplitude(32767), EPS);
        assertEquals(1f, AudioLevelMath.levelFromAmplitude(40000), EPS);
        assertEquals(0f, AudioLevelMath.levelFromAmplitude(-5), EPS);
        // half amplitude is -6.02 dB -> 0.8997
        assertEquals(0.8997f, AudioLevelMath.levelFromAmplitude(16384), 0.002f);
        // amplitude 33 is about -60 dB -> 0
        assertEquals(0f, AudioLevelMath.levelFromAmplitude(32), 0.01f);
    }

    @Test
    public void peakIsTheLargestMagnitudeAndHandlesMinShort() {
        assertEquals(0, AudioLevelMath.peakAmplitude(new short[] {}, 0));
        assertEquals(300, AudioLevelMath.peakAmplitude(new short[] {10, -300, 200}, 3));
        assertEquals(32768, AudioLevelMath.peakAmplitude(new short[] {Short.MIN_VALUE}, 1));
    }

    @Test
    public void peakOnlyLooksAtCountSamples() {
        assertEquals(10, AudioLevelMath.peakAmplitude(new short[] {10, -300, 200}, 1));
        assertEquals(0, AudioLevelMath.peakAmplitude(new short[] {10}, -4));
    }

    @Test
    public void builtInMicIsLabelledMicrophoneNotTheDeviceModel() {
        assertEquals("Microphone", AudioLevelMath.inputLabel(15, "sdk_gphone64_arm64"));
        assertEquals("Microphone", AudioLevelMath.inputLabel(15, null));
        assertEquals("Microphone", AudioLevelMath.inputLabel(-1, ""));
    }

    @Test
    public void externalInputsUseTheirProductNameOrAGenericLabel() {
        assertEquals("Rode NT-USB", AudioLevelMath.inputLabel(11, "Rode NT-USB"));
        assertEquals("Pixel Buds", AudioLevelMath.inputLabel(7, "Pixel Buds"));
        assertEquals("Bluetooth Headset", AudioLevelMath.inputLabel(7, ""));
        assertEquals("Headset Microphone", AudioLevelMath.inputLabel(3, null));
        assertEquals("USB Microphone", AudioLevelMath.inputLabel(22, "  "));
    }

    @Test
    public void externalInputsOutrankTheBuiltInMic() {
        assertTrue(AudioLevelMath.inputPriority(3) > AudioLevelMath.inputPriority(15));
        assertTrue(AudioLevelMath.inputPriority(11) > AudioLevelMath.inputPriority(15));
        assertTrue(AudioLevelMath.inputPriority(7) > AudioLevelMath.inputPriority(15));
        assertTrue(AudioLevelMath.inputPriority(15) > AudioLevelMath.inputPriority(-1));
    }
}
