import Foundation

/// Pure helpers for getAudioLevel (Foundation only, so they compile and test with plain swiftc).
///
/// Level scale, identical on iOS and Android: decibels mapped linearly from `floorDecibels` (-60 dB and
/// anything quieter) = 0.0 up to 0 dB (full scale) = 1.0. Loudness is roughly logarithmic, so a linear dB
/// scale reads as a perceptual one: normal speech at -30 dB is 0.5. AVAudioRecorder reports -160 dB for silence.
enum AudioLevel {
    static let floorDecibels: Float = -60

    static func level(fromDecibels db: Float) -> Float {
        if db.isNaN { return 0 }
        let level = (db - floorDecibels) / -floorDecibels
        return min(max(level, 0), 1)
    }

    /// Route name for the UI; falls back to "Microphone" when there is no route or the name is blank.
    static func inputName(portName: String?) -> String {
        let trimmed = portName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Microphone" : trimmed
    }
}
