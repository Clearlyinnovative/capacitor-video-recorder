// Plain assertion harness (no XCTest, no Capacitor): the pure mapping must stay testable offline.
// Run: ios/Tests/AudioLevelTests/run.sh
import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String) {
    if ok { print("ok   - \(what)") } else { print("FAIL - \(what)"); failures += 1 }
}
func near(_ a: Float, _ b: Float, _ eps: Float = 0.001) -> Bool { return abs(a - b) <= eps }

check(near(AudioLevel.level(fromDecibels: -60), 0), "-60 dB -> 0")
check(near(AudioLevel.level(fromDecibels: -30), 0.5), "-30 dB -> 0.5")
check(near(AudioLevel.level(fromDecibels: 0), 1), "0 dB -> 1")
check(near(AudioLevel.level(fromDecibels: -15), 0.75), "-15 dB -> 0.75")
check(near(AudioLevel.level(fromDecibels: -160), 0), "-160 dB (AVAudioRecorder silence) -> 0")
check(near(AudioLevel.level(fromDecibels: -Float.infinity), 0), "-inf -> 0")
check(near(AudioLevel.level(fromDecibels: 6), 1), "+6 dB clamps to 1")
check(near(AudioLevel.level(fromDecibels: Float.nan), 0), "NaN -> 0")

check(AudioLevel.inputName(portName: "iPhone Microphone") == "iPhone Microphone", "route name passes through")
check(AudioLevel.inputName(portName: "  AirPods Pro  ") == "AirPods Pro", "route name is trimmed")
check(AudioLevel.inputName(portName: nil) == "Microphone", "no route -> Microphone")
check(AudioLevel.inputName(portName: "   ") == "Microphone", "blank route -> Microphone")

if failures > 0 { print("\(failures) FAILED"); exit(1) }
print("ALL PASSED")
