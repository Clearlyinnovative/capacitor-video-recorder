// Plain assertion harness (no XCTest, no Capacitor). Run: ios/Tests/VideoQualityTests/run.sh
import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String) {
    if ok { print("ok   - \(what)") } else { print("FAIL - \(what)"); failures += 1 }
}
typealias S = VideoQualitySupport

check(S.qualities(has720: true, has1080: true, has2160: true) == [1, 2, 3], "all -> [1,2,3]")
check(S.qualities(has720: true, has1080: true, has2160: false) == [1, 2], "no 4K -> [1,2]")
check(S.qualities(has720: true, has1080: false, has2160: false) == [1], "720p only -> [1]")
check(S.qualities(has720: false, has1080: false, has2160: false) == [1, 2], "nothing detected -> safe default")

check(S.presetChain(for: 3) == [.uhd4K, .hd1080, .hd720, .high], "4K falls back 1080, 720, high")
check(S.presetChain(for: 2) == [.hd1080, .hd720, .high], "1080 chain has no duplicate")
check(S.presetChain(for: 1) == [.hd720, .hd1080, .high], "720 chain: requested first")
check(S.presetChain(for: 4) == [.high, .hd1080, .hd720], "highest")
check(S.presetChain(for: 5).first == .low, "lowest asks low")
check(S.presetChain(for: 6).first == .cif, "QVGA asks cif")
check(S.presetChain(for: 0).first == .vga, "480p asks vga")
check(S.presetChain(for: 99).first == .vga, "unknown value asks vga, as before")

if failures > 0 { print("\(failures) FAILED"); exit(1) }
print("ALL PASSED")
