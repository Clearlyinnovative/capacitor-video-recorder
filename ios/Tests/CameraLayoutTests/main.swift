import Foundation

var failures = 0
func check<T: Equatable>(_ got: T, _ want: T, _ name: String) {
    if got != want { failures += 1; print("FAIL \(name): got \(got), want \(want)") }
}

// Preview frame: "fill" (nil) comes from the container the preview lives in, never from the screen.
let inner = CGSize(width: 951, height: 669)
check(CameraLayout.previewFrame(x: 0, y: 0, width: nil, height: nil, container: inner),
      CGRect(x: 0, y: 0, width: 951, height: 669), "fill takes the container size")
check(CameraLayout.previewFrame(x: 10, y: 20, width: 100, height: 200, container: inner),
      CGRect(x: 10, y: 20, width: 100, height: 200), "fixed size is kept")
check(CameraLayout.previewFrame(x: 5, y: 6, width: nil, height: 200, container: inner),
      CGRect(x: 5, y: 6, width: 951, height: 200), "fill and fixed can mix")

// Front camera: the one facing the viewer in the current posture.
let wide = CameraCandidate(id: "wide", isFront: true, isDisplayCamera: false)
let innerCam = CameraCandidate(id: "inner", isFront: true, isDisplayCamera: true)
let rear = CameraCandidate(id: "rear", isFront: false, isDisplayCamera: false)
check(CameraLayout.frontCameraID(forwardFacing: [rear, wide, innerCam]), "inner", "display camera preferred")
check(CameraLayout.frontCameraID(forwardFacing: [rear, wide]), "wide", "any forward front camera")
check(CameraLayout.frontCameraID(forwardFacing: [rear]), nil, "never a rear camera for FRONT")
check(CameraLayout.frontCameraID(forwardFacing: []), nil, "empty map")

// Switching: only when FRONT is selected, idle, and the camera really differs.
check(CameraLayout.shouldSwitch(current: "wide", preferred: "inner", frontSelected: true, recording: false), true, "idle front")
check(CameraLayout.shouldSwitch(current: "wide", preferred: "inner", frontSelected: true, recording: true), false, "not while recording")
check(CameraLayout.shouldSwitch(current: "rear", preferred: "inner", frontSelected: false, recording: false), false, "back selected")
check(CameraLayout.shouldSwitch(current: "inner", preferred: "inner", frontSelected: true, recording: false), false, "already in use")
check(CameraLayout.shouldSwitch(current: "inner", preferred: nil, frontSelected: true, recording: false), false, "nothing preferred")

if failures > 0 { print("\(failures) failure(s)"); exit(1) }
print("CameraLayout tests passed")
