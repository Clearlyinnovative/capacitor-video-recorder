import Foundation

/// The session presets the recorder can ask for (mapped to AVCaptureSession.Preset in Plugin.swift).
enum VideoPreset: String { case uhd4K, hd1080, hd720, high, low, cif, vga }

/// Pure helpers for getSupportedQualities and record start (Foundation only).
enum VideoQualitySupport {
    /// VideoRecorderQuality values (1 = 720p, 2 = 1080p, 3 = 2160p), ascending; [1, 2] when nothing was detected.
    static func qualities(has720: Bool, has1080: Bool, has2160: Bool) -> [Int] {
        let found = [(has720, 1), (has1080, 2), (has2160, 3)].filter { $0.0 }.map { $0.1 }
        return found.isEmpty ? [1, 2] : found
    }

    /// Presets to try, in order, for a requested VideoRecorderQuality: the requested one, then 1080p, 720p, .high.
    static func presetChain(for quality: Int) -> [VideoPreset] {
        let wanted: VideoPreset
        switch quality {
        case 1: wanted = .hd720
        case 2: wanted = .hd1080
        case 3: wanted = .uhd4K
        case 4: wanted = .high
        case 5: wanted = .low
        case 6: wanted = .cif
        default: wanted = .vga
        }
        return [wanted] + [.hd1080, .hd720, .high].filter { $0 != wanted }
    }
}
