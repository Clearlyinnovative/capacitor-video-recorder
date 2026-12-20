import Foundation
import AVFoundation
import AVKit
import Capacitor
import os

private let cameraLog = Logger(subsystem: "VideoRecorder", category: "camera")

/// iPhone Duo's inner and outer display cameras; empty below iOS 27.1.
private var displayCameraTypes: [AVCaptureDevice.DeviceType] {
    if #available(iOS 27.1, *) { return [.builtInInnerUltraWideCamera, .builtInOuterUltraWideCamera] }
    return []
}

/// True on a foldable. Every foldable-only behaviour is gated on this, so other phones keep the old paths.
private func isFoldable() -> Bool {
    let types = displayCameraTypes
    return !types.isEmpty && !AVCaptureDevice.DiscoverySession(
        deviceTypes: types, mediaType: .video, position: .unspecified).devices.isEmpty
}

/// The camera for a position: the wide angle one as before, else a display camera (foldables).
private func defaultCamera(_ position: AVCaptureDevice.Position) -> AVCaptureDevice? {
    return AVCaptureDevice.DiscoverySession(
        deviceTypes: [.builtInWideAngleCamera] + displayCameraTypes, mediaType: .video, position: position).devices.first
}

extension UIColor {
    convenience init(fromHex hex: String) {
        var cString:String = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if (cString.hasPrefix("#")) {
            cString.remove(at: cString.startIndex)
        }
        var rgbValue:UInt64 = 0
        Scanner(string: cString).scanHexInt64(&rgbValue)
        self.init(
            red: CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(rgbValue & 0x0000FF) / 255.0,
            alpha: CGFloat(1.0)
        )
    }
}

public class FrameConfig {
    var id: String
    var stackPosition: String
    var x: CGFloat
    var y: CGFloat
    var width: Any
    var height: Any
    var borderRadius: CGFloat
    var dropShadow: DropShadow
    var mirrorFrontCam: Bool

    init(_ options: [AnyHashable: Any] = [:]) {
        self.id = options["id"] as! String
        self.stackPosition = options["stackPosition"] as? String ?? "back"
        self.x = options["x"] as? CGFloat ?? 0
        self.y = options["y"] as? CGFloat ?? 0
        self.width = options["width"] ?? "fill"
        self.height = options["height"] ?? "fill"
        self.borderRadius = options["borderRadius"] as? CGFloat ?? 0
        self.dropShadow = DropShadow(options["dropShadow"] as? [AnyHashable: Any] ?? [:])
        self.mirrorFrontCam = options["mirrorFrontCam"] as? Bool ?? true
    }

    class DropShadow {
        var opacity: Float
        var radius: CGFloat
        var color: CGColor
        init(_ options: [AnyHashable: Any]) {
            self.opacity = (options["opacity"] as? NSNumber ?? 0).floatValue
            self.radius = options["radius"] as? CGFloat ?? 0
            self.color = UIColor(fromHex: options["color"] as? String ?? "#000000").cgColor
        }
    }
}

class CameraView: UIView {
    var videoPreviewLayer: AVCaptureVideoPreviewLayer?
    var cornerRadius: CGFloat = 0
    /// Set on foldables: the rotation coordinator owns the preview angle, not the interface orientation.
    var usesRotationCoordinator = false
    private var loggedSizes = ""

    func interfaceOrientationToVideoOrientation(_ orientation : UIInterfaceOrientation) -> AVCaptureVideoOrientation {
        switch (orientation) {
        case UIInterfaceOrientation.portrait:
            return AVCaptureVideoOrientation.portrait;
        case UIInterfaceOrientation.portraitUpsideDown:
            return AVCaptureVideoOrientation.portraitUpsideDown;
        case UIInterfaceOrientation.landscapeLeft:
            return AVCaptureVideoOrientation.landscapeLeft;
        case UIInterfaceOrientation.landscapeRight:
            return AVCaptureVideoOrientation.landscapeRight;
        default:
            return AVCaptureVideoOrientation.portraitUpsideDown;
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews();
        if let sublayers = self.layer.sublayers {
            for layer in sublayers {
                layer.frame = self.bounds
            }
        }
        self.layer.shadowPath = UIBezierPath(roundedRect: self.bounds, cornerRadius: cornerRadius).cgPath
        let sizes = "preview \(NSCoder.string(for: bounds.size)) superview \(NSCoder.string(for: superview?.bounds.size ?? .zero))"
        if sizes != loggedSizes {
            loggedSizes = sizes
            cameraLog.log("\(sizes, privacy: .public)")
        }
        if !usesRotationCoordinator,
           let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            self.videoPreviewLayer?.connection?.videoOrientation = interfaceOrientationToVideoOrientation(windowScene.interfaceOrientation)
        }
    }

    func addPreviewLayer(_ previewLayer:AVCaptureVideoPreviewLayer?) {
        previewLayer!.videoGravity = AVLayerVideoGravity.resizeAspectFill
        previewLayer!.frame = self.bounds
        self.layer.addSublayer(previewLayer!)
        self.videoPreviewLayer = previewLayer;
    }

    func removePreviewLayer() {
        self.videoPreviewLayer?.removeFromSuperlayer()
        self.videoPreviewLayer = nil
    }
}

public func checkAuthorizationStatus(_ call: CAPPluginCall) -> Bool {
    let videoStatus = AVCaptureDevice.authorizationStatus(for: AVMediaType.video)
    if (videoStatus == AVAuthorizationStatus.restricted) {
        call.reject("Camera access restricted")
        return false
    } else if videoStatus == AVAuthorizationStatus.denied {
        call.reject("Camera access denied")
        return false
    }
    let audioStatus = AVCaptureDevice.authorizationStatus(for: AVMediaType.audio)
    if (audioStatus == AVAuthorizationStatus.restricted) {
        call.reject("Microphone access restricted")
        return false
    } else if audioStatus == AVAuthorizationStatus.denied {
        call.reject("Microphone access denied")
        return false
    }
    return true
}

enum CaptureError: Error {
    case backCameraUnavailable
    case frontCameraUnavailable
    case couldNotCaptureInput(error: NSError)
}

/**
	* Create capture input
	*/
extension VideoPreset {
    var sessionPreset: AVCaptureSession.Preset {
        switch self {
        case .uhd4K: return .hd4K3840x2160
        case .hd1080: return .hd1920x1080
        case .hd720: return .hd1280x720
        case .high: return .high
        case .low: return .low
        case .cif: return .cif352x288
        case .vga: return .vga640x480
        }
    }
}

public func createCaptureDeviceInput(currentCamera: Int, frontCamera: AVCaptureDevice?, backCamera: AVCaptureDevice?) throws -> AVCaptureDeviceInput {
	var captureDevice: AVCaptureDevice
	if (currentCamera == 0) {
		if (frontCamera != nil){
			captureDevice = frontCamera!
		} else {
			throw CaptureError.frontCameraUnavailable
		}
	} else {
		if (backCamera != nil){
			captureDevice = backCamera!
		} else {
			throw CaptureError.backCameraUnavailable
		}
	}
	let captureDeviceInput: AVCaptureDeviceInput
	do {
		captureDeviceInput = try AVCaptureDeviceInput(device: captureDevice)
	} catch let error as NSError {
		throw CaptureError.couldNotCaptureInput(error: error)
	}
	return captureDeviceInput
}

public func joinPath(left: String, right: String) -> String {
    let nsString: NSString = NSString.init(string:left);
    return nsString.appendingPathComponent(right);
}

public func randomFileName() -> String {
    return UUID().uuidString
}

@objc(VideoRecorder)
public class VideoRecorder: CAPPlugin, AVCaptureFileOutputRecordingDelegate, CAPBridgedPlugin {
    public let identifier = "VideoRecorder"
    public let jsName = "VideoRecorder"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "initialize", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "destroy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "flipCamera", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "toggleFlash", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "enableFlash", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "disableFlash", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "isFlashAvailable", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "isFlashEnabled", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "addPreviewFrameConfig", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "editPreviewFrameConfig", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "switchToPreviewFrame", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "showPreviewFrame", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "hidePreviewFrame", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "startRecording", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stopRecording", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "pauseRecording", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "resumeRecording", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getRecordingState", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getDuration", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getAudioLevel", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getSupportedQualities", returnType: CAPPluginReturnPromise),
    ]

    var capWebView: WKWebView!
    // Web view / window appearance as found before initialize() made it see-through; destroy() puts it back.
    private var savedWebViewBackground: UIColor?
    private var savedWebViewOpaque: Bool?
    private var savedScrollViewBackground: UIColor?
    private var savedWindowBackground: UIColor?

    var cameraView: CameraView!
    var captureSession: AVCaptureSession?
    var captureVideoPreviewLayer: AVCaptureVideoPreviewLayer?
    var videoOutput: AVCaptureMovieFileOutput?
    var durationTimer: Timer?

    var audioLevelTimer: Timer?
    var audioRecorder: AVAudioRecorder?

    var cameraInput: AVCaptureDeviceInput?

    var currentCamera: Int = 0
    var frontCamera: AVCaptureDevice?
    var backCamera: AVCaptureDevice?
    // Foldables only. Typed Any because stored properties cannot be marked with a newer availability.
    private var rotationCoordinator: Any?
    private var rotationObservation: NSKeyValueObservation?
    private var directionCoordinator: Any?
    var quality: Int = 0
    var videoBitrate: Int = 3000000
    var _isFlashEnabled: Bool = false

    var stopRecordingCall: CAPPluginCall?

    // Pause/resume state. iOS 18+: AVCaptureFileOutput.pauseRecording()/resumeRecording() on one file.
    // iOS < 18: each pause closes a segment file (session and preview keep running), resume starts a
    // new segment, and stop joins the segments (see mergeSegments).
    enum RecState { case idle, recording, paused }
    var recState: RecState = .idle
    var usingSegments = false          // true when the current recording uses the pre-iOS 18 segment approach
    var segments: [URL] = []           // finished segment files (segment mode only)
    var pendingPauseCall: CAPPluginCall?
    var discardOnFinish = false        // destroy() while recording: delete the output instead of returning it

    var previewFrameConfigs: [FrameConfig] = []
    var currentFrameConfig: FrameConfig = FrameConfig(["id": "default"])

    /**
     * Capacitor Plugin load
     */
    override public func load() {
        self.capWebView = self.bridge?.webView
    }

    /**
     * AVCaptureFileOutputRecordingDelegate
     */
    public func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        self.durationTimer?.invalidate()
        DispatchQueue.main.async {
            self.handleFinished(outputFileURL, error: error)
        }
    }

    private func finishedOK(_ error: Error?) -> Bool {
        guard let error = error else { return true }
        // AVFoundation reports e.g. "max duration reached" as an error with this flag set
        return ((error as NSError).userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool) == true
    }

    private func handleFinished(_ url: URL, error: Error?) {
        let ok = finishedOK(error)
        if discardOnFinish {
            try? FileManager.default.removeItem(at: url)
            self.cleanupSegments()
            self.discardOnFinish = false
            self.recState = .idle
            return
        }
        if usingSegments && recState == .paused {
            // segment closed because of pause()
            let call = pendingPauseCall
            pendingPauseCall = nil
            if ok {
                segments.append(url)
                call?.resolve()
            } else {
                // could not close the segment: the take is broken, end it
                self.recState = .idle
                self.cleanupSegments()
                call?.reject("Failed to pause the recording: \(error?.localizedDescription ?? "unknown")", "PAUSE_FAILED")
            }
            return
        }
        // final stop
        let call = self.stopRecordingCall
        self.stopRecordingCall = nil
        self.recState = .idle
        self.pendingPauseCall?.resolve()
        self.pendingPauseCall = nil
        self.adoptFrontCamera() // a posture change during the take was held back until now
        if usingSegments {
            if ok { segments.append(url) }
            let all = segments
            segments = []
            if all.isEmpty {
                call?.reject("Recording failed: \(error?.localizedDescription ?? "no data")", "RECORDING_FAILED")
            } else if all.count == 1 {
                call?.resolve(["videoUrl": self.bridge?.portablePath(fromLocalURL: all[0])?.absoluteString as Any])
            } else {
                mergeSegments(all) { result in
                    DispatchQueue.main.async {
                        switch result {
                        case .success(let merged):
                            call?.resolve(["videoUrl": self.bridge?.portablePath(fromLocalURL: merged)?.absoluteString as Any])
                        case .failure(let err):
                            call?.reject("Failed to join recording segments: \(err.localizedDescription)", "MERGE_FAILED")
                        }
                    }
                }
            }
            return
        }
        if ok {
            call?.resolve(["videoUrl": self.bridge?.portablePath(fromLocalURL: url)?.absoluteString as Any])
        } else {
            call?.reject("Recording failed: \(error?.localizedDescription ?? "unknown")", "RECORDING_FAILED")
        }
    }

    private func cleanupSegments() {
        for u in segments { try? FileManager.default.removeItem(at: u) }
        segments = []
    }

    /// Joins the segment files into one mp4 without re-encoding (passthrough). The first video track's
    /// preferredTransform (rotation) is kept; audio and video of each segment are inserted together so
    /// they stay in sync. Segment files are deleted on success.
    func mergeSegments(_ urls: [URL], completion: @escaping (Result<URL, Error>) -> Void) {
        let composition = AVMutableComposition()
        var cursor = CMTime.zero
        var transform: CGAffineTransform?
        for url in urls {
            let asset = AVURLAsset(url: url)
            if transform == nil, let vt = asset.tracks(withMediaType: .video).first {
                transform = vt.preferredTransform
            }
            do {
                try composition.insertTimeRange(CMTimeRange(start: .zero, duration: asset.duration), of: asset, at: cursor)
            } catch {
                completion(.failure(error))
                return
            }
            cursor = CMTimeAdd(cursor, asset.duration)
        }
        if let t = transform, let vt = composition.tracks(withMediaType: .video).first {
            vt.preferredTransform = t
        }
        let outUrl = NSURL.fileURL(withPath: joinPath(left: NSTemporaryDirectory(), right: randomFileName() + ".mp4"))
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            completion(.failure(NSError(domain: "VideoRecorder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cannot create export session"])))
            return
        }
        export.outputURL = outUrl
        export.outputFileType = .mp4
        export.shouldOptimizeForNetworkUse = false
        export.exportAsynchronously {
            if export.status == .completed {
                for u in urls { try? FileManager.default.removeItem(at: u) }
                completion(.success(outUrl))
            } else {
                completion(.failure(export.error ?? NSError(domain: "VideoRecorder", code: 2, userInfo: [NSLocalizedDescriptionKey: "Export failed"])))
            }
        }
    }

    @objc func levelTimerCallback(_ timer: Timer?) {
        guard let recorder = self.audioRecorder else { return }
        recorder.updateMeters()
        // let peakDecebels: Float = recorder.peakPower(forChannel: 1)
        let averagePower: Float = recorder.averagePower(forChannel: 1)
        self.notifyListeners("onVolumeInput", data: ["value":averagePower])
    }

    /// Stops the metering recorder (the level meter's own microphone client) and its timer. Idempotent.
    private func stopAudioMetering() {
        self.audioLevelTimer?.invalidate()
        self.audioLevelTimer = nil
        if let recorder = self.audioRecorder {
            if recorder.isRecording { recorder.stop() }
            recorder.isMeteringEnabled = false
        }
        self.audioRecorder = nil
    }

    /// Sets the first preset of the requested quality's fallback chain that the session (with its inputs) accepts.
    /// If none is accepted the session keeps its current preset.
    private func applySessionPreset() {
        guard let session = self.captureSession else { return }
        for preset in VideoQualitySupport.presetChain(for: self.quality) where session.canSetSessionPreset(preset.sessionPreset) {
            session.sessionPreset = preset.sessionPreset
            return
        }
    }

    /**
     * The qualities the camera can really record, as { qualities: number[], max: number }; never rejects.
     * Asks the capture device only: no session, no permission prompt. See docs/SUPPORTED_QUALITIES.md.
     */
    @objc func getSupportedQualities(_ call: CAPPluginCall) {
        // 'back' or VideoRecorderCamera.BACK (1); anything else (also missing) = front
        let back = call.getString("camera") == "back" || call.getInt("camera") == 1
        let position: AVCaptureDevice.Position = back ? .back : .front
        let device = defaultCamera(position)
        let qualities = VideoQualitySupport.qualities(
            has720: device?.supportsSessionPreset(.hd1280x720) ?? false,
            has1080: device?.supportsSessionPreset(.hd1920x1080) ?? false,
            has2160: device?.supportsSessionPreset(.hd4K3840x2160) ?? false)
        call.resolve(["qualities": qualities, "max": qualities.last ?? 2])
    }

    /**
     * Microphone level 0..1 and the input route name; never rejects.
     * Works from initialize() on, before and during recording (also while paused), because it reads the
     * metering AVAudioRecorder that initialize() starts next to the capture session; it does not touch
     * the capture session, the movie output or the pause/resume segments. Level is
     * AudioLevel.level(fromDecibels: averagePower): -60..0 dB mapped to 0..1. Without microphone
     * permission, before initialize(), after destroy(), or when the recorder is not running, level is 0.
     */
    @objc func getAudioLevel(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            var level: Float = 0
            if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
               let recorder = self.audioRecorder, recorder.isRecording {
                recorder.updateMeters()
                level = AudioLevel.level(fromDecibels: recorder.averagePower(forChannel: 0))
            }
            let portName = AVAudioSession.sharedInstance().currentRoute.inputs.first?.portName
            call.resolve([
                "level": Double(level),
                "input": AudioLevel.inputName(portName: portName)
            ])
        }
    }


	/**
	* Initializes the camera.
	* { camera: Int, quality: Int }
	*/
    @objc func initialize(_ call: CAPPluginCall) {
        // log to console for initializing
        print("Initializing camera")

        if (self.captureSession?.isRunning != true) {
            self.currentCamera = call.getInt("camera", 0)
            self.quality = call.getInt("quality", 0)
            self.videoBitrate = call.getInt("videoBitrate", 3000000)
            let autoShow = call.getBool("autoShow", true)

            for frameConfig in call.getArray("previewFrames", [ ["id": "default"] ]) {
                self.previewFrameConfigs.append(FrameConfig(frameConfig as! [AnyHashable : Any]))
            }
            self.currentFrameConfig = self.previewFrameConfigs.first!

            if checkAuthorizationStatus(call) {
                DispatchQueue.main.async {
                    do {
                        // Set webview to transparent and set the app window background to white
                        // (remember what it was, but only the first time: a second initialize() must not save the see-through state)
                        if self.savedWebViewOpaque == nil, let web = self.capWebView {
                            self.savedWebViewOpaque = web.isOpaque
                            self.savedWebViewBackground = web.backgroundColor
                            self.savedScrollViewBackground = web.scrollView.backgroundColor
                            self.savedWindowBackground = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.windows.first?.backgroundColor
                        }
                        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                            windowScene.windows.first?.backgroundColor = UIColor.white
                        }
                        self.capWebView?.isOpaque = false
                        self.capWebView?.backgroundColor = UIColor.clear

                        self.backCamera = defaultCamera(.back)
                        self.frontCamera = defaultCamera(.front)

                        if (self.backCamera == nil) {
                            self.currentCamera = 1
                        }

                        // Create capture session
                        self.captureSession = AVCaptureSession()
                        // Begin configuration
                        self.captureSession?.beginConfiguration()

                        self.captureSession?.automaticallyConfiguresApplicationAudioSession = false

                        /**
                         * Video file recording capture session
                         */
                        self.captureSession?.usesApplicationAudioSession = true
                        // Add Camera Input
                        self.cameraInput = try createCaptureDeviceInput(currentCamera: self.currentCamera, frontCamera: self.frontCamera, backCamera: self.backCamera)
                        self.captureSession!.addInput(self.cameraInput!)
                        // Add Microphone Input
                        let microphone = AVCaptureDevice.default(for: .audio)
                        if let audioInput = try? AVCaptureDeviceInput(device: microphone!), (self.captureSession?.canAddInput(audioInput))! {
                            self.captureSession!.addInput(audioInput)
                        }
                        // Add Video File Output
                        self.videoOutput = AVCaptureMovieFileOutput()
                        self.videoOutput?.movieFragmentInterval = CMTime.invalid
                        self.captureSession!.addOutput(self.videoOutput!)

                        // Set Video quality (never a preset the camera cannot take: that raises an uncatchable exception)
                        self.applySessionPreset()

                        let connection: AVCaptureConnection? = self.videoOutput?.connection(with: .video)
                        self.videoOutput?.setOutputSettings([AVVideoCodecKey : AVVideoCodecType.h264], for: connection!)

                        // Commit configurations
                        self.captureSession?.commitConfiguration()


                        do {
                            try AVAudioSession.sharedInstance().setCategory(AVAudioSession.Category.playAndRecord, mode: AVAudioSession.Mode.default, options: [
                                .mixWithOthers,
                                .defaultToSpeaker,
                                .allowBluetoothA2DP,
                                .allowAirPlay
                            ])
                        } catch {
                            print("Failed to set audio session category.")
                        }
                        try? AVAudioSession.sharedInstance().setActive(true)
                        let settings = [
                            AVSampleRateKey : 44100.0,
                            AVFormatIDKey : kAudioFormatAppleLossless,
                            AVNumberOfChannelsKey : 2,
                            AVEncoderAudioQualityKey : AVAudioQuality.max.rawValue
                            ] as [String : Any]
                        self.stopAudioMetering() // initialize() without destroy(): do not leak the previous meter and timer
                        self.audioRecorder = try AVAudioRecorder(url: URL(fileURLWithPath: "/dev/null"), settings: settings)
                        self.audioRecorder?.isMeteringEnabled = true
                        self.audioRecorder?.prepareToRecord()
                        self.audioRecorder?.record()
                        self.audioLevelTimer = Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(self.levelTimerCallback(_:)), userInfo: nil, repeats: true)
                        self.audioRecorder?.updateMeters()

                        // Start running sessions
                        self.captureSession!.startRunning()

                        // Initialize camera view
                        self.initializeCameraView()

                        if autoShow {
                            self.cameraView.isHidden = false
                        }

                    } catch CaptureError.backCameraUnavailable {
                        call.reject("Back camera unavailable")
                    } catch CaptureError.frontCameraUnavailable {
                        call.reject("Front camera unavailable")
                    } catch CaptureError.couldNotCaptureInput( _){
                        call.reject("Camera unavailable")
                    } catch {
                        call.reject("Unexpected error")
                    }
                    call.resolve()
                }
            }
        }
    }

	/**
	* Destroys the camera.
	*/
    @objc func destroy(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            // Scene-based apps (Capacitor 8+ template) have no app delegate window; use the scene like initialize()
            // Restore what initialize() found (the Capacitor-configured background, e.g. ios.backgroundColor),
            // not a hard-coded white: white flashed through the page while the next screen painted.
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                windowScene.windows.first?.backgroundColor = self.savedWindowBackground ?? UIColor.black
            }
            self.capWebView?.isOpaque = self.savedWebViewOpaque ?? true
            self.capWebView?.backgroundColor = self.savedWebViewBackground ?? UIColor.black
            if let scrollBackground = self.savedScrollViewBackground {
                self.capWebView?.scrollView.backgroundColor = scrollBackground
            }
            self.savedWebViewOpaque = nil
            self.savedWebViewBackground = nil
            self.savedScrollViewBackground = nil
            self.savedWindowBackground = nil
            self.stopAudioMetering() // the microphone is never left open after destroy()
            if (self.captureSession != nil) {
				// Need to destroy all preview layers
                self.previewFrameConfigs = []
                self.currentFrameConfig = FrameConfig(["id": "default"])
                if (self.captureSession!.isRunning) {
                    self.captureSession!.stopRunning()
                }
                // destroy while recording or paused: drop the take and its segments
                if let out = self.videoOutput, out.isRecording {
                    self.discardOnFinish = true
                    out.stopRecording()
                } else {
                    self.cleanupSegments()
                }
                self.recState = .idle
                self.pendingPauseCall?.reject("Camera destroyed", "NOT_RECORDING")
                self.pendingPauseCall = nil
                self.cameraView?.removePreviewLayer()
                self.captureVideoPreviewLayer = nil
                self.rotationObservation = nil
                self.rotationCoordinator = nil
                self.directionCoordinator = nil
                self.cameraView?.removeFromSuperview()
                self.videoOutput = nil
                self.cameraView = nil
                self.captureSession = nil
                self.currentCamera = 0
                self.frontCamera = nil
                self.backCamera = nil
                self.notifyListeners("onVolumeInput", data: ["value":0])
            }
            call.resolve()
        }
    }

	/**
	* Toggle between the front facing and rear facing camera.
	*/
    @objc func flipCamera(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            var input: AVCaptureDeviceInput? = nil
            do {
                self.currentCamera = self.currentCamera == 0 ? 1 : 0
                input = try createCaptureDeviceInput(currentCamera: self.currentCamera, frontCamera: self.frontCamera, backCamera: self.backCamera)
            } catch CaptureError.backCameraUnavailable {
                self.currentCamera = self.currentCamera == 0 ? 1 : 0
                call.reject("Back camera unavailable")
            } catch CaptureError.frontCameraUnavailable {
                self.currentCamera = self.currentCamera == 0 ? 1 : 0
                call.reject("Front camera unavailable")
            } catch CaptureError.couldNotCaptureInput( _) {
                self.currentCamera = self.currentCamera == 0 ? 1 : 0
                call.reject("Camera unavailable")
            } catch {
                self.currentCamera = self.currentCamera == 0 ? 1 : 0
                call.reject("Unexpected error")
            }

            if (input != nil) {
                let currentInput = self.cameraInput
                self.captureSession?.beginConfiguration()
                self.captureSession?.removeInput(currentInput!)
                // The other camera may not take the current preset (4K): adding it would then raise. Widen first.
                self.captureSession?.sessionPreset = .high
                self.captureSession!.addInput(input!)
                self.cameraInput = input
                self.applySessionPreset()
                self.captureSession?.commitConfiguration()

                // Update camera view to apply correct mirroring for the new camera
                DispatchQueue.main.async {
                    self.followCameraRotation()
                    self.updateCameraView(self.currentFrameConfig)
                }

                call.resolve();
            }
        }
    }

	/**
	* Add a camera preview frame config.
	*/
    @objc func addPreviewFrameConfig(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            guard let layerId = call.getString("id") else {
                call.reject("Must provide layer id")
                return
            }
			let newFrame = FrameConfig(call.options)

            // Check to make sure config doesn't already exist, if it does, edit it instead
            if (self.previewFrameConfigs.firstIndex(where: {$0.id == layerId }) == nil) {
                self.previewFrameConfigs.append(newFrame)
            }
            else {
                self.editPreviewFrameConfig(call)
                return
            }
			call.resolve()
        }
    }

	/**
	* Edit an existing camera frame config.
	*/
    @objc func editPreviewFrameConfig(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            guard let layerId = call.getString("id") else {
                call.reject("Must provide layer id")
                return
            }

            let updatedConfig = FrameConfig(call.options)

            // Get existing frame config
            let existingConfig = self.previewFrameConfigs.filter( {$0.id == layerId }).first
            if (existingConfig != nil) {
                let index = self.previewFrameConfigs.firstIndex(where: {$0.id == layerId })
                self.previewFrameConfigs[index!] = updatedConfig
            }
            else {
                self.addPreviewFrameConfig(call)
                return
            }

            if (self.currentFrameConfig.id == layerId) {
                // Is set to the current frame, need to update
                DispatchQueue.main.async {
                    self.currentFrameConfig = updatedConfig
                    self.updateCameraView(self.currentFrameConfig)
                }
            }
            call.resolve()
        }
    }

    /**
     * Switch frame configs.
     */
    @objc func switchToPreviewFrame(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            guard let layerId = call.getString("id") else {
                call.reject("Must provide layer id")
                return
            }
            DispatchQueue.main.async {
                let existingConfig = self.previewFrameConfigs.filter( {$0.id == layerId }).first
                if (existingConfig != nil) {
                    if (existingConfig!.id != self.currentFrameConfig.id) {
                        self.currentFrameConfig = existingConfig!
                        self.updateCameraView(self.currentFrameConfig)
                    }
                }
                else {
                    call.reject("Frame config does not exist")
                    return
                }
                call.resolve()
            }
        }
    }

	/**
	* Show the camera preview frame.
	*/
    @objc func showPreviewFrame(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            DispatchQueue.main.async {
                self.cameraView.isHidden = true
                call.resolve()
            }
        }
    }

	/**
	* Hide the camera preview frame.
	*/
    @objc func hidePreviewFrame(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            DispatchQueue.main.async {
                self.cameraView.isHidden = false
                call.resolve()
            }
        }
    }

    func initializeCameraView() {
        self.cameraView = CameraView(frame: CGRect(x: 0, y: 0, width: 0, height: 0))
        self.cameraView.isHidden = true
        self.cameraView.autoresizingMask = [.flexibleWidth, .flexibleHeight];
        self.captureVideoPreviewLayer = AVCaptureVideoPreviewLayer(session: self.captureSession!)
        self.captureVideoPreviewLayer?.frame = self.cameraView.bounds
        self.cameraView.addPreviewLayer(self.captureVideoPreviewLayer)

        self.cameraView.backgroundColor = UIColor.black
        self.cameraView.videoPreviewLayer?.masksToBounds = true
        self.cameraView.clipsToBounds = false
        self.cameraView.layer.backgroundColor = UIColor.clear.cgColor

        self.capWebView!.superview!.insertSubview(self.cameraView, belowSubview: self.capWebView!)

        self.updateCameraView(self.currentFrameConfig)

        // Both need the view in the window.
        if isFoldable() {
            self.cameraView.usesRotationCoordinator = true
            self.followCameraRotation()
            self.followFrontCameraDirection()
        }
    }

    /// Foldables: keeps the preview level with a rotation coordinator for the camera in use. The inner
    /// camera is mounted differently, so the interface orientation does not give its angle.
    private func followCameraRotation() {
        guard #available(iOS 17.0, *), let view = self.cameraView, view.usesRotationCoordinator,
              let device = self.cameraInput?.device else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: view.videoPreviewLayer)
        self.rotationCoordinator = coordinator
        self.rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak view] c, _ in
            let angle = c.videoRotationAngleForHorizonLevelPreview
            cameraLog.log("camera \(device.deviceType.rawValue, privacy: .public) preview angle \(Double(angle))")
            guard let connection = view?.videoPreviewLayer?.connection,
                  connection.isVideoRotationAngleSupported(angle) else { return }
            connection.videoRotationAngle = angle
        }
    }

    /// Foldables: tracks which front camera faces the viewer (it changes with fold/unfold).
    private func followFrontCameraDirection() {
        guard #available(iOS 27.1, *), let view = self.cameraView else { return }
        let types = displayCameraTypes + [.builtInWideAngleCamera]
        self.directionCoordinator = AVCaptureDeviceDirectionCoordinator(view: view, deviceTypes: types) { [weak self] map in
            let candidates = map.forwardFacingDeviceDescriptors.map {
                CameraCandidate(id: $0.uniqueID, isFront: $0.position == .front,
                                isDisplayCamera: displayCameraTypes.contains($0.deviceType))
            }
            guard let self = self, let id = CameraLayout.frontCameraID(forwardFacing: candidates),
                  let device = AVCaptureDevice(uniqueID: id) else { return }
            self.frontCamera = device
            self.adoptFrontCamera()
        }
    }

    /// Moves the session to the preferred front camera. Main thread; does nothing during a take.
    private func adoptFrontCamera() {
        guard let session = self.captureSession, let current = self.cameraInput, let front = self.frontCamera,
              CameraLayout.shouldSwitch(
                current: current.device.uniqueID, preferred: front.uniqueID, frontSelected: self.currentCamera == 0,
                recording: self.recState != .idle || self.videoOutput?.isRecording == true),
              let input = try? AVCaptureDeviceInput(device: front) else { return }
        session.beginConfiguration()
        session.removeInput(current)
        session.sessionPreset = .high // the new camera may not take the current preset
        if session.canAddInput(input) {
            session.addInput(input)
            self.cameraInput = input
        } else {
            session.addInput(current)
        }
        self.applySessionPreset()
        session.commitConfiguration()
        cameraLog.log("front camera now \(self.cameraInput?.device.deviceType.rawValue ?? "none", privacy: .public)")
        self.followCameraRotation()
        self.updateCameraView(self.currentFrameConfig)
    }

    func updateCameraView(_ config: FrameConfig) {
        // Set position and dimensions
        // "fill" is the superview's size, so the autoresizing mask keeps it filled when the window changes
        // (rotation, unfolding). The screen's size can differ from the window's.
        self.cameraView.frame = CameraLayout.previewFrame(
            x: config.x, y: config.y,
            width: config.width as? String == "fill" ? nil : (config.width as! CGFloat),
            height: config.height as? String == "fill" ? nil : (config.height as! CGFloat),
            container: self.cameraView.superview?.bounds.size ?? UIScreen.main.bounds.size)

        // Set stackPosition
        if config.stackPosition == "front" {
            self.capWebView!.superview!.bringSubviewToFront(self.cameraView)
        }
        else if config.stackPosition == "back" {
            self.capWebView!.superview!.sendSubviewToBack(self.cameraView)
        }

        // Set decorations
        self.cameraView.videoPreviewLayer?.cornerRadius = config.borderRadius
        self.cameraView.cornerRadius = config.borderRadius
        self.cameraView.layer.shadowOffset = CGSize.zero
        self.cameraView.layer.shadowColor = config.dropShadow.color
        self.cameraView.layer.shadowOpacity = config.dropShadow.opacity
        self.cameraView.layer.shadowRadius = config.dropShadow.radius
        self.cameraView.layer.shadowPath = UIBezierPath(roundedRect: self.cameraView.bounds, cornerRadius: config.borderRadius).cgPath

        // Set mirroring based on config.mirrorFrontCam property (only for front camera, mirrored by default)
        if let connection = self.cameraView.videoPreviewLayer?.connection {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = self.currentCamera == 0 ? config.mirrorFrontCam : false
        }
    }

	/**
	* Start recording.
	*/
    @objc func startRecording(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            if (!(videoOutput?.isRecording)!) {
                let tempDir = NSURL.fileURL(withPath:NSTemporaryDirectory(), isDirectory: true)
                var fileName = randomFileName()
                fileName.append(".mp4")
                let fileUrl = NSURL.fileURL(withPath: joinPath(left: tempDir.path, right: fileName))

                // Configure video output settings
                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: self.videoBitrate
                    ]
                ]

                if let connection = self.videoOutput?.connection(with: .video) {
                    self.videoOutput?.setOutputSettings(videoSettings, for: connection)
                }

                DispatchQueue.main.async {
                    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                        self.videoOutput?.connection(with: .video)?.videoOrientation = self.cameraView.interfaceOrientationToVideoOrientation(windowScene.interfaceOrientation)
                    }

                    // Apply mirroring setting to video output connection (saved video should never be mirrored to match Android behavior)
                    if let connection = self.videoOutput?.connection(with: .video) {
                        connection.automaticallyAdjustsVideoMirroring = false
                        connection.isVideoMirrored = false
                    }
                    // Foldables: level the file with the coordinator's capture angle instead (fixed for the take).
                    if #available(iOS 17.0, *), let coordinator = self.rotationCoordinator as? AVCaptureDevice.RotationCoordinator,
                       let connection = self.videoOutput?.connection(with: .video) {
                        let angle = coordinator.videoRotationAngleForHorizonLevelCapture
                        cameraLog.log("record camera \(self.cameraInput?.device.deviceType.rawValue ?? "none", privacy: .public) angle \(Double(angle))")
                        if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
                    }
                    // turn on flash if flash is enabled and camera is back camera
                    if (self.currentCamera == 1 && self._isFlashEnabled) {
                        let device = AVCaptureDevice.default(for: .video)
                        if let device = device {
                            do {
                                try device.lockForConfiguration()
                                try device.setTorchModeOn(level: 1.0)
                                device.unlockForConfiguration()
                            } catch {
                                // ignore error
                            }
                        }
                    }
                    self.usingSegments = false
                    if #unavailable(iOS 18.0) { self.usingSegments = true }
                    self.cleanupSegments()
                    self.recState = .recording
                    self.videoOutput?.startRecording(to: fileUrl, recordingDelegate: self)
                    call.resolve()
                }
            }
        }
    }

	/**
	* Stop recording.
	*/
    @objc func stopRecording(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            if self.usingSegments && self.recState == .paused && !(videoOutput?.isRecording ?? false) {
                // stop while paused (segment mode): nothing is recording, just join the segments
                DispatchQueue.main.async {
                    self.stopRecordingCall = call
                    if let last = self.segments.popLast() {
                        self.recState = .idle
                        self.handleFinished(last, error: nil)
                    } else {
                        self.recState = .idle
                        self.stopRecordingCall = nil
                        call.reject("Recording failed: no data", "RECORDING_FAILED")
                    }
                }
                return
            }
            if (videoOutput?.isRecording)! {
                self.stopRecordingCall = call
                if self.recState == .paused { self.recState = .idle } // native pause: file is finalised by stopRecording()
                self.videoOutput!.stopRecording()

                // turn off flash if flash is enabled and camera is back camera
                if (self.currentCamera == 1 && self._isFlashEnabled) {
                    let device = AVCaptureDevice.default(for: .video)
                    if let device = device {
                        do {
                            try device.lockForConfiguration()
                            device.torchMode = .off
                            device.unlockForConfiguration()
                        } catch {
                            // ignore error
                        }
                    }
                }
            }
        }
    }

	/**
	* Get current recording duration.
	*/
    @objc func getDuration(_ call: CAPPluginCall) {
        var total = 0.0
        if usingSegments {
            for u in segments { total += CMTimeGetSeconds(AVURLAsset(url: u).duration) }
        }
        if let out = self.videoOutput, out.isRecording {
            total += CMTimeGetSeconds(out.recordedDuration)
        }
        call.resolve(["value": round(total)])
    }

    @objc func getRecordingState(_ call: CAPPluginCall) {
        let s: String
        switch recState {
        case .idle: s = "idle"
        case .recording: s = "recording"
        case .paused: s = "paused"
        }
        call.resolve(["state": s])
    }

    /**
     * Pause the current recording. iOS 18+: AVCaptureFileOutput.pauseRecording(). Earlier: closes the
     * current segment file; the take is joined on stopRecording().
     */
    @objc func pauseRecording(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            guard self.captureSession != nil, self.recState != .idle else {
                call.reject("Cannot pause: no recording in progress", "NOT_RECORDING"); return
            }
            guard self.recState == .recording, let out = self.videoOutput, out.isRecording else {
                call.reject("Cannot pause: recording is already paused", "ALREADY_PAUSED"); return
            }
            if self.usingSegments {
                self.recState = .paused
                self.pendingPauseCall = call
                out.stopRecording() // delegate resolves `call` once the segment is closed
            } else if #available(iOS 18.0, *) {
                out.pauseRecording()
                self.recState = .paused
                call.resolve()
            }
        }
    }

    @objc func resumeRecording(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            guard self.captureSession != nil, self.recState != .idle else {
                call.reject("Cannot resume: no recording in progress", "NOT_RECORDING"); return
            }
            guard self.recState == .paused, let out = self.videoOutput else {
                call.reject("Cannot resume: recording is not paused", "NOT_PAUSED"); return
            }
            if self.usingSegments {
                if out.isRecording {
                    // previous segment is still closing; ask the caller to retry
                    call.reject("Pause is still in progress, retry", "RESUME_FAILED"); return
                }
                let fileUrl = NSURL.fileURL(withPath: joinPath(left: NSTemporaryDirectory(), right: randomFileName() + ".mp4"))
                self.recState = .recording
                out.startRecording(to: fileUrl, recordingDelegate: self)
                call.resolve()
            } else if #available(iOS 18.0, *) {
                out.resumeRecording()
                self.recState = .recording
                call.resolve()
            }
        }
    }

    @objc func isFlashAvailable(_ call: CAPPluginCall) {
        if (self.captureSession != nil) {
            let device = AVCaptureDevice.default(for: .video)
            if let device = device {
                call.resolve(["isAvailable": device.hasTorch])
            } else {
                call.resolve(["isAvailable": false])
            }
        }
    }

    @objc func isFlashEnabled(_ call: CAPPluginCall) {
        call.resolve(["isEnabled": self._isFlashEnabled])
    }

    @objc func enableFlash(_ call: CAPPluginCall) {
        self._isFlashEnabled = true
        call.resolve()
    }

    @objc func disableFlash(_ call: CAPPluginCall) {
        self._isFlashEnabled = false
        call.resolve()
    }

    @objc func toggleFlash(_ call: CAPPluginCall) {
        self._isFlashEnabled = !self._isFlashEnabled
        call.resolve()
    }
}
