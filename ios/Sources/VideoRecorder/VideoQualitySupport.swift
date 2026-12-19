import Foundation

/// The session presets the recorder can ask for (mapped to AVCaptureSession.Preset in Plugin.swift).
enum VideoPreset: String { case uhd4K, hd1080, hd720, high, low, cif, vga }

/// Pure helpers for getSupportedQualities and record start (Foundation only). STUB: red phase.
enum VideoQualitySupport {
    static func qualities(has720: Bool, has1080: Bool, has2160: Bool) -> [Int] { return [] }
    static func presetChain(for quality: Int) -> [VideoPreset] { return [] }
}
