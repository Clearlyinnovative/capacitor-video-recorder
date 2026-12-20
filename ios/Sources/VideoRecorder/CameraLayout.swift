import CoreGraphics
import Foundation

/// A camera reported as facing the viewer. `isDisplayCamera`: a foldable's inner or outer display camera.
struct CameraCandidate {
    let id: String
    let isFront: Bool
    let isDisplayCamera: Bool
}

/// Pure layout and camera-choice rules, kept free of UIKit and AVFoundation so they run in host tests.
enum CameraLayout {
    /// The preview's frame; a nil width or height means "fill" the container (the preview's superview).
    static func previewFrame(x: CGFloat, y: CGFloat, width: CGFloat?, height: CGFloat?, container: CGSize) -> CGRect {
        CGRect(x: x, y: y, width: width ?? container.width, height: height ?? container.height)
    }

    /// The front camera facing the viewer, preferring a display camera; nil if no front camera faces them.
    static func frontCameraID(forwardFacing: [CameraCandidate]) -> String? {
        let front = forwardFacing.filter { $0.isFront }
        return (front.first { $0.isDisplayCamera } ?? front.first)?.id
    }

    /// Whether to replace the camera in use. Never mid-take: the file would change camera or break.
    static func shouldSwitch(current: String?, preferred: String?, frontSelected: Bool, recording: Bool) -> Bool {
        guard frontSelected, !recording, let preferred = preferred else { return false }
        return preferred != current
    }
}
