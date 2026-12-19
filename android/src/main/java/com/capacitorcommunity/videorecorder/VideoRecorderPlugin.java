package com.capacitorcommunity.videorecorder;

import android.content.Context;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.hardware.camera2.CameraCharacteristics;
import android.hardware.camera2.CameraManager;
import android.hardware.camera2.params.StreamConfigurationMap;
import android.media.CamcorderProfile;
import android.media.MediaRecorder;
import android.net.Uri;
import android.util.DisplayMetrics;
import android.util.Size;
import android.view.ViewGroup;
import android.view.ViewParent;
import android.widget.FrameLayout;

import com.getcapacitor.JSArray;
import com.getcapacitor.FileUtils;
import com.getcapacitor.JSObject;
import com.getcapacitor.annotation.CapacitorPlugin;

import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;

import org.json.JSONException;
import org.json.JSONObject;

import java.util.HashMap;
import java.util.Timer;
import java.util.TimerTask;

import androidx.coordinatorlayout.widget.CoordinatorLayout;
import com.capacitorcommunity.videorecorder.fancycamera.CameraEventListenerUI;
import com.capacitorcommunity.videorecorder.fancycamera.EventType;
import com.capacitorcommunity.videorecorder.fancycamera.FancyCamera;
import com.capacitorcommunity.videorecorder.fancycamera.PhotoEvent;
import com.capacitorcommunity.videorecorder.fancycamera.VideoEvent;

@CapacitorPlugin(
        name = "VideoRecorder",
        requestCodes = {
            868
        }
)
public class VideoRecorderPlugin extends Plugin {
    private FancyCamera fancyCamera;
    private PluginCall call;
    private HashMap<String, FrameConfig> previewFrameConfigs;
    private FrameConfig currentFrameConfig;
    private FancyCamera.CameraPosition cameraPosition = FancyCamera.CameraPosition.FRONT;
    private int currentCameraPositionInt = 1; // Track camera position ourselves: 0 = back, 1 = front
    private Timer audioFeedbackTimer;
    private boolean timerStarted;
    private Integer videoBitrate = -1; // -1: pick a default from the recording size
    private boolean _isFlashEnabled = false;
    private Integer previousBackgroundColor = null;
    // getAudioLevel: the idle-time microphone probe and the hand-off flags (see getAudioLevel)
    private AudioLevelProbe audioProbe;
    private volatile long recordingRequestedAt = 0; // startRecording() was called and the camera may not report isRecording yet
    private volatile boolean appPaused = false;
    private volatile boolean cameraActive = false; // between initialize() and destroy(): the only time getAudioLevel may open the mic

    PluginCall getCall() {
        return call;
    }

    @Override
    protected void handleRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.handleRequestPermissionsResult(requestCode, permissions, grantResults);

        if (fancyCamera.hasPermission()) {
            if (getCall() != null) {
                getCall().resolve();
            }
            startCamera();
        } else {
            if (getCall() != null) {
                getCall().reject("");
            }
        }
    }

    private void startCamera() {
        if (fancyCamera == null || fancyCamera.cameraStarted()) return;
        fancyCamera.start();
    }

    private void startTimer() {
        if (timerStarted) {
            return;
        }

        if (audioFeedbackTimer != null) {
            audioFeedbackTimer.cancel();
            audioFeedbackTimer = null;
        }

        audioFeedbackTimer = new Timer();
        audioFeedbackTimer.scheduleAtFixedRate(new TimerTask() {
            @Override
            public void run() {
                timerStarted = true;
                getActivity().runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        JSObject object = new JSObject();
                        double db = fancyCamera != null ? fancyCamera.getDB() : 0;
                        object.put("value", db);
                        //notifyListeners("onVolumeInput", object);
                    }
                });
            }
        }, 0, 100);
    }

    private void stopTimer() {
        if (audioFeedbackTimer != null) {
            audioFeedbackTimer.cancel();
            audioFeedbackTimer = null;
        }
        timerStarted = false;
    }

    @Override
    public void load() {
        super.load();
    }

    @Override
    protected void handleOnPause() {
        appPaused = true;
        if (audioProbe != null) audioProbe.release();
        super.handleOnPause();
    }

    @Override
    protected void handleOnResume() {
        appPaused = false;
        super.handleOnResume();
    }

    @Override
    protected void handleOnDestroy() {
        if (audioProbe != null) audioProbe.release();
        super.handleOnDestroy();
    }

    private AudioLevelProbe probe() {
        if (audioProbe == null) audioProbe = new AudioLevelProbe(getContext());
        return audioProbe;
    }

    /**
     * Microphone level 0..1 and the input route name; never rejects.
     *
     * Mic hand-off (one client at a time): before a recording the level comes from an AudioRecord probe
     * (AudioLevelProbe); startRecording() releases that probe first, and from then until the recording is over
     * the level comes from the recording MediaRecorder's getMaxAmplitude(). While a recording is being set up
     * (requested, camera not yet recording) the answer is 0 and the probe is NOT reopened. Backgrounded,
     * paused or without permission the answer is 0.
     */
    @PluginMethod()
    public void getAudioLevel(PluginCall call) {
        float level = 0f;
        String input = "Microphone";
        try {
            AudioLevelProbe p = probe();
            if (fancyCamera != null && cameraActive && !appPaused) {
                boolean recording = fancyCamera.cameraRecording();
                long requestedAt = recordingRequestedAt;
                if (!recording && requestedAt != 0 && System.currentTimeMillis() - requestedAt > 4000) {
                    recordingRequestedAt = 0; // the recording never started
                    requestedAt = 0;
                }
                if (recording) {
                    recordingRequestedAt = 0;
                    p.release();
                    level = AudioLevelMath.levelFromAmplitude(fancyCamera.getRecordingAmplitude());
                } else if (requestedAt == 0) {
                    level = p.poll();
                } else {
                    p.release();
                }
            }
            input = p.inputName();
        } catch (RuntimeException e) {
            level = 0f;
        }
        JSObject result = new JSObject();
        result.put("level", (double) level);
        result.put("input", input);
        call.resolve(result);
    }

    /**
     * The qualities the camera can really record, as { qualities: number[], max: number }; never rejects.
     * Works before initialize() and without the camera permission (characteristics only). See
     * docs/SUPPORTED_QUALITIES.md.
     */
    @PluginMethod()
    public void getSupportedQualities(PluginCall call) {
        int[] qualities;
        try {
            // 'back' or VideoRecorderCamera.BACK (1); anything else (also missing) = front
            boolean back = "back".equals(call.getString("camera")) || Integer.valueOf(1).equals(call.getInt("camera"));
            qualities = detectQualities(back);
        } catch (Exception e) {
            qualities = VideoQualities.supported(false, false, false);
        }
        JSArray list = new JSArray();
        for (int quality : qualities) list.put(quality);
        JSObject result = new JSObject();
        result.put("qualities", list);
        result.put("max", qualities[qualities.length - 1]);
        call.resolve(result);
    }

    /** Looks at the first camera facing that way, which is the one Camera2.openCamera() picks. */
    private int[] detectQualities(boolean back) throws Exception {
        CameraManager manager = (CameraManager) getContext().getSystemService(Context.CAMERA_SERVICE);
        int facing = back ? CameraCharacteristics.LENS_FACING_BACK : CameraCharacteristics.LENS_FACING_FRONT;
        for (String id : manager.getCameraIdList()) {
            CameraCharacteristics characteristics = manager.getCameraCharacteristics(id);
            Integer lens = characteristics.get(CameraCharacteristics.LENS_FACING);
            if (lens == null || lens != facing) continue;
            StreamConfigurationMap map = characteristics.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP);
            Size[] outputs = map == null ? null : map.getOutputSizes(MediaRecorder.class);
            if (outputs == null) break;
            int[][] sizes = new int[outputs.length][];
            for (int i = 0; i < outputs.length; i++) sizes[i] = new int[] {outputs[i].getWidth(), outputs[i].getHeight()};
            // 4K also needs the encoder profile for this camera: a stream size alone does not promise it can be recorded
            return VideoQualities.supported(
                    VideoQualities.hasShortSide(sizes, 720),
                    VideoQualities.hasShortSide(sizes, 1080),
                    VideoQualities.hasShortSide(sizes, 2160) && CamcorderProfile.hasProfile(Integer.parseInt(id), CamcorderProfile.QUALITY_2160P));
        }
        return VideoQualities.supported(false, false, false);
    }

    @PluginMethod()
    public void initialize(final PluginCall call) {
        JSObject defaultFrame = new JSObject();
        defaultFrame.put("id", "default");
        currentFrameConfig = new FrameConfig(defaultFrame);
        previewFrameConfigs = new HashMap<>();

        this.videoBitrate = call.getInt("videoBitrate", -1);

        // flash is turned off by default when initializing camera
        this._isFlashEnabled = false;

        fancyCamera = new FancyCamera(this.getContext());
        cameraActive = true;
        fancyCamera.setMaxVideoBitrate(this.videoBitrate);
        fancyCamera.setDisableHEVC(true);
        fancyCamera.setListener(new CameraEventListenerUI() {
            public void onCameraOpenUI() {
                if (getCall() != null) {
                    getCall().resolve();
                }
                startTimer();
                updateCameraView(currentFrameConfig);
                for (FrameConfig f : previewFrameConfigs.values()) {
                    updateCameraView(f);
                }
            }

            public void onCameraCloseUI() {
                if (getCall() != null) {
                    getCall().resolve();
                }
                stopTimer();
            }

            @Override
            public void onPhotoEventUI(PhotoEvent event) {

            }

            @Override
            public void onVideoEventUI(VideoEvent event) {
                if (event.getType() == EventType.INFO &&
                        event
                                .getMessage().contains(VideoEvent.EventInfo.RECORDING_FINISHED.toString())) {
                    if (getCall() != null) {
                        JSObject object = new JSObject();
                        String path = FileUtils.getPortablePath(getContext(), bridge.getLocalUrl(), Uri.fromFile(event.getFile()));
                        object.put("videoUrl", path);
                        getCall().resolve(object);
                    } else {
                        if (event.getType() == com.capacitorcommunity.videorecorder.fancycamera.EventType.ERROR) {
                            getCall().reject(event.getMessage());
                        }
                    }

                } else if (event.getType() == EventType.INFO &&
                        event
                                .getMessage().contains(VideoEvent.EventInfo.RECORDING_STARTED.toString())) {
                    if (getCall() != null) {
                        getCall().resolve();
                    }

                }
            }
        });
        final FrameLayout.LayoutParams cameraPreviewParams = new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT);
        fancyCamera.setLayoutParams(cameraPreviewParams);
        getActivity().runOnUiThread(new Runnable() {
            @Override
            public void run() {
                ((CoordinatorLayout) bridge.getWebView().getParent()).addView(fancyCamera, cameraPreviewParams);
                bridge.getWebView().bringToFront();
                bridge.getWebView().getParent().requestLayout();
                ((CoordinatorLayout) bridge.getWebView().getParent()).invalidate();
            }
        });


        defaultFrame = new JSObject();
        defaultFrame.put("id", "default");
        JSArray defaultArray = new JSArray();
        defaultArray.put(defaultFrame);
        JSArray array = call.getArray("previewFrames", defaultArray);
        int size = array.length();
        for (int i = 0; i < size; i++) {
            try {
                JSONObject obj = (JSONObject) array.get(i);
                FrameConfig config = new FrameConfig(JSObject.fromJSONObject(obj));
                previewFrameConfigs.put(config.id, config);

                // Set the first preview frame as the current frame config
                if (i == 0) {
                    currentFrameConfig = config;
                }
            } catch (JSONException ignored) {

            }
        }

        // Honour the requested quality; without this FancyCamera stays at its low default (480p)
        Integer requestedQuality = call.getInt("quality");
        if (requestedQuality != null) {
            fancyCamera.setQuality(requestedQuality);
        }

        fancyCamera.setCameraPosition(1);
        currentCameraPositionInt = 1; // Set our tracked position to front camera
        if (fancyCamera.hasPermission()) {
            // Swapping these around since it is the other way for iOS and the plugin interface needs to stay consistent
            if (call.getInt("camera") == 1) {
                fancyCamera.setCameraPosition(0);
                currentCameraPositionInt = 0; // Back camera
            } else if (call.getInt("camera") == 0) {
                fancyCamera.setCameraPosition(1);
                currentCameraPositionInt = 1; // Front camera
            } else {
                fancyCamera.setCameraPosition(1);
                currentCameraPositionInt = 1; // Front camera
            }
        }

        if (!fancyCamera.cameraStarted()) {
            startCamera();
        }

        this.call = call;
    }

    @PluginMethod()
    public void destroy(PluginCall call) {
        makeOpaque();

        getActivity().runOnUiThread(() -> {
            ViewParent parent = fancyCamera.getParent();
            if (parent instanceof ViewGroup) {
                ViewGroup parentGroup = (ViewGroup) parent;
                if (previousBackgroundColor != null) {
                    parentGroup.setBackgroundColor(previousBackgroundColor);
                    previousBackgroundColor = null;
                }
                ((ViewGroup) parent).removeView(fancyCamera);
            }
        });

        cameraActive = false;
        recordingRequestedAt = 0;
        if (audioProbe != null) audioProbe.release();
        fancyCamera.release();
        call.resolve();
    }

    private void makeOpaque() {
        this.bridge.getWebView().setBackgroundColor(Color.WHITE);
    }

    @PluginMethod()
    public void showPreviewFrame(PluginCall call) {
        int position = call.getInt("position");
        int quality = call.getInt("quality");
        fancyCamera.setCameraPosition(position);
        currentCameraPositionInt = position; // Update our tracked position
        fancyCamera.setQuality(quality);
        bridge.getWebView().setBackgroundColor(Color.argb(0, 0, 0, 0));
        if (fancyCamera != null && !fancyCamera.cameraStarted()) {
            startCamera();
            this.call = call;
        } else {
            // Update camera view to apply mirroring settings after camera position change
            getActivity().runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    updateCameraView(currentFrameConfig);
                }
            });
            call.resolve();
        }
    }

    @PluginMethod()
    public void hidePreviewFrame(PluginCall call) {
        makeOpaque();
        fancyCamera.stop();
        this.call = call;
    }

    @PluginMethod()
    public void togglePip(PluginCall call) {

    }

    @PluginMethod()
    public void startRecording(PluginCall call) {
        fancyCamera.setAutoFocus(true);

        // turn on flash if flash is enabled and camera is back camera
        if (this._isFlashEnabled && fancyCamera.getCameraPosition() == 0) {
            fancyCamera.enableFlash();
        }

        // One client of the microphone at a time: free the level probe before MediaRecorder opens the mic.
        recordingRequestedAt = System.currentTimeMillis();
        if (audioProbe != null) audioProbe.release();
        fancyCamera.startRecording();
        call.resolve();
    }

    @PluginMethod()
    public void stopRecording(PluginCall call) {
        this.call = call;
        recordingRequestedAt = 0;

        // turn off flash if flash is enabled and camera is back camera
        if (this._isFlashEnabled && fancyCamera.getCameraPosition() == 0) {
            fancyCamera.disableFlash();
        }

        fancyCamera.stopRecording();
    }

    @PluginMethod()
    public void pauseRecording(PluginCall call) {
        if (fancyCamera == null) {
            call.reject("Camera is not initialized", "NOT_RECORDING");
            return;
        }
        rejectOrResolve(call, fancyCamera.pauseRecording(), "pause");
    }

    @PluginMethod()
    public void resumeRecording(PluginCall call) {
        if (fancyCamera == null) {
            call.reject("Camera is not initialized", "NOT_RECORDING");
            return;
        }
        rejectOrResolve(call, fancyCamera.resumeRecording(), "resume");
    }

    private void rejectOrResolve(PluginCall call, String code, String what) {
        if (code == null) {
            call.resolve();
            return;
        }
        String msg;
        switch (code) {
            case "NOT_RECORDING": msg = "Cannot " + what + ": no recording in progress"; break;
            case "ALREADY_PAUSED": msg = "Cannot pause: recording is already paused"; break;
            case "NOT_PAUSED": msg = "Cannot resume: recording is not paused"; break;
            case "UNSUPPORTED": msg = "Pause/resume is not supported on this camera implementation"; break;
            default: msg = "Failed to " + what + " the recording"; break;
        }
        call.reject(msg, code);
    }

    @PluginMethod()
    public void getRecordingState(PluginCall call) {
        String state = "idle";
        if (fancyCamera != null && fancyCamera.cameraRecording()) {
            state = fancyCamera.cameraPaused() ? "paused" : "recording";
        }
        JSObject ret = new JSObject();
        ret.put("state", state);
        call.resolve(ret);
    }

    @PluginMethod()
    public void flipCamera(PluginCall call) {
        fancyCamera.toggleCamera();

        // Update our tracked camera position
        currentCameraPositionInt = (currentCameraPositionInt == 0) ? 1 : 0;
        android.util.Log.d("VideoRecorder", "Camera flipped to position: " + currentCameraPositionInt);

        // Update camera view to apply correct mirroring for the new camera position
        // Add a small delay to ensure the camera position has been updated
        getActivity().runOnUiThread(new Runnable() {
            @Override
            public void run() {
                new android.os.Handler().postDelayed(new Runnable() {
                    @Override
                    public void run() {
                        updateCameraView(currentFrameConfig);
                    }
                }, 100); // 100ms delay
            }
        });

        call.resolve();
    }

    @PluginMethod()
    public void enableFlash(PluginCall call) {
        this._isFlashEnabled = true;
        call.resolve();
    }

    @PluginMethod()
    public void disableFlash(PluginCall call) {
        this._isFlashEnabled = false;
        call.resolve();
    }

    @PluginMethod()
    public void toggleFlash(PluginCall call) {
        this._isFlashEnabled = !this._isFlashEnabled;
        call.resolve();
    }

    @PluginMethod()
    public void isFlashEnabled(PluginCall call) {
        JSObject object = new JSObject();
        object.put("isEnabled", this._isFlashEnabled);
        call.resolve(object);
    }

    @PluginMethod()
    public void isFlashAvailable(PluginCall call) {
        JSObject object = new JSObject();
        object.put("isAvailable", fancyCamera.hasFlash());
        call.resolve(object);
    }

    @PluginMethod()
    public void getDuration(PluginCall call) {
        JSObject object = new JSObject();
        object.put("value", fancyCamera.getDuration());
        call.resolve(object);
    }

    @PluginMethod()
    public void setPosition(PluginCall call) {
        int position = call.getInt("position");
        fancyCamera.setCameraPosition(position);
        currentCameraPositionInt = position; // Update our tracked position
    }

    @PluginMethod()
    public void setQuality(PluginCall call) {
        int quality = call.getInt("quality");
        fancyCamera.setQuality(quality);
    }

    @PluginMethod()
    public void addPreviewFrameConfig(PluginCall call) {
        if (fancyCamera != null && fancyCamera.cameraStarted()) {
            String layerId = call.getString("id");
            if (layerId.isEmpty()) {
                call.reject("Must provide layer id");
                return;
            }

            FrameConfig config = new FrameConfig(call.getData());

            if (previewFrameConfigs.containsKey(layerId)) {
                editPreviewFrameConfig(call);
                return;
            } else {
                previewFrameConfigs.put(layerId, config);
            }
            call.resolve();
        }
    }

    @PluginMethod()
    public void editPreviewFrameConfig(PluginCall call) {
        if (fancyCamera != null && fancyCamera.cameraStarted()) {
            String layerId = call.getString("id");
            if (layerId.isEmpty()) {
                call.reject("Must provide layer id");
                return;
            }

            FrameConfig updatedConfig = new FrameConfig(call.getData());
            previewFrameConfigs.put(layerId, updatedConfig);

            if (currentFrameConfig.id.equals(layerId)) {
                currentFrameConfig = updatedConfig;
                updateCameraView(currentFrameConfig);
            }

            call.resolve();
        }
    }


    @PluginMethod()
    public void switchToPreviewFrame(PluginCall call) {
        if (fancyCamera != null && fancyCamera.cameraStarted()) {
            String layerId = call.getString("id");
            if (layerId.isEmpty()) {
                call.reject("Must provide layer id");
                return;
            }
            FrameConfig existingConfig = previewFrameConfigs.get(layerId);
            if (existingConfig != null) {
                if (!existingConfig.id.equals(currentFrameConfig.id)) {
                    currentFrameConfig = existingConfig;
                    updateCameraView(currentFrameConfig);
                }

            } else {
                call.reject("Frame config does not exist");
                return;
            }
            call.resolve();
        }
    }

    private int getPixels(int value) {
        return (int) (value * getContext().getResources().getDisplayMetrics().density + 0.5f);
    }

    private void updateCameraView(final FrameConfig frameConfig) {

        DisplayMetrics displayMetrics = new DisplayMetrics();
        getActivity().getWindowManager().getDefaultDisplay().getMetrics(displayMetrics);
        int deviceHeight = displayMetrics.heightPixels;
        int deviceWidth = displayMetrics.widthPixels;
        boolean isLandscape = deviceWidth > deviceHeight;

        if (fancyCamera.getLayoutParams() == null) {
            fancyCamera.setLayoutParams(new ViewGroup.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        }

        // Calculate the aspect ratio dimensions
        int width, height;
        if (isLandscape) {
            width = deviceWidth;
            height = (int) (deviceWidth * 9.0 / 16.0);
        } else {
            width = deviceWidth;
            height = (int) (deviceWidth * 4.0 / 3.0);
        }

        // If the calculated height is greater than the device height, adjust the width and height
        if (height > deviceHeight) {
            height = deviceHeight;
            width = isLandscape ? (int) (deviceHeight * 16.0 / 9.0) : (int) (deviceHeight * 3.0 / 4.0);
        }

        ViewGroup.LayoutParams oldParams = fancyCamera.getLayoutParams();

        boolean fillWidth = frameConfig.width == FrameConfig.FILL;
        boolean fillHeight = frameConfig.height == FrameConfig.FILL;

        if (fillWidth) {
            width = ViewGroup.LayoutParams.MATCH_PARENT;
        } else if (frameConfig.width != -1) {
            width = getPixels(frameConfig.width);
        }

        if (fillHeight) {
            height = ViewGroup.LayoutParams.MATCH_PARENT;
        } else if (frameConfig.height != -1) {
            height = getPixels(frameConfig.height);
        }

        oldParams.width = width;
        oldParams.height = height;
        fancyCamera.setLayoutParams(oldParams);

        // Center the preview frame vertically if y is 0 and height and width are -1
        if (fillHeight) {
            fancyCamera.setY(getPixels((int) frameConfig.y));
        } else if (frameConfig.y == 0 && frameConfig.height == -1 && frameConfig.width == -1) {
            fancyCamera.setY((deviceHeight - height) / 2);
        } else {
            fancyCamera.setY(getPixels((int) frameConfig.y));
        }

        // Center the preview frame horizontally if x is 0 and height and width are -1
        if (isLandscape && frameConfig.x == 0 && frameConfig.height == -1 && frameConfig.width == -1) {
            fancyCamera.setX((float) (deviceWidth - width) / 2);
        } else {
            fancyCamera.setX(getPixels((int) frameConfig.x));
        }

        // Set the background color to black
        ViewParent parent = fancyCamera.getParent();
        if (parent instanceof ViewGroup) {
            ViewGroup parentGroup = (ViewGroup) parent;
            if (parentGroup.getBackground() instanceof ColorDrawable colorDrawable) {
                previousBackgroundColor = colorDrawable.getColor();
            }
            parentGroup.setBackgroundColor(Color.BLACK);
        }

        fancyCamera.setElevation(9);
        bridge.getWebView().setElevation(9);
        bridge.getWebView().setBackgroundColor(Color.argb(0, 0, 0, 0));
        if (frameConfig.stackPosition.equals("front")) {
            getActivity().runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    fancyCamera.bringToFront();
                    bridge.getWebView().getParent().requestLayout();
                    ((CoordinatorLayout) bridge.getWebView().getParent()).invalidate();
                }
            });

        } else if (frameConfig.stackPosition.equals("back")) {
            getActivity().runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (frameConfig.stackPosition.equals("back")) {
                        getBridge().getWebView().bringToFront();
                    }
                    bridge.getWebView().getParent().requestLayout();
                    ((CoordinatorLayout) bridge.getWebView().getParent()).invalidate();
                }
            });
        }

        // Apply mirroring if needed (front camera and mirrorFrontCam true)
        getActivity().runOnUiThread(new Runnable() {
            @Override
            public void run() {
                // Add a small delay to ensure camera position is stable
                new android.os.Handler().postDelayed(new Runnable() {
                    @Override
                    public void run() {
                        // Use our tracked camera position instead of fancyCamera.getCameraPosition()
                        int trackedCameraPosition = currentCameraPositionInt;
                        int fancyCameraPosition = fancyCamera.getCameraPosition();

                        android.util.Log.d("VideoRecorder", "Applying mirroring - Tracked: " + trackedCameraPosition + ", FancyCamera: " + fancyCameraPosition + ", Mirror: " + frameConfig.mirrorFrontCam);

                        // Apply mirroring logic using our tracked position:
                        // - If front camera (1) AND mirrorFrontCam is true: apply mirroring (-1f)
                        // - If front camera (1) AND mirrorFrontCam is false: no mirroring (1f)
                        // - If back camera (0): no mirroring regardless of mirrorFrontCam (1f)
                        if (trackedCameraPosition == 1) { // Front camera
                            if (frameConfig.mirrorFrontCam) {
                                android.util.Log.d("VideoRecorder", "Front camera: Applying mirror effect");
                                fancyCamera.setScaleX(1f);
                            } else {
                                android.util.Log.d("VideoRecorder", "Front camera: No mirror (mirrorFrontCam=false)");
                                fancyCamera.setScaleX(-1f);
                            }
                        } else { // Back camera
                            android.util.Log.d("VideoRecorder", "Back camera: No mirror effect");
                            fancyCamera.setScaleX(1f);
                        }

                        // Force a layout update to ensure the changes are applied
                        fancyCamera.requestLayout();
                        fancyCamera.invalidate();
                    }
                }, 50); // 50ms delay to ensure camera position is stable
            }
        });
    }


    class FrameConfig {
        String id;
        String stackPosition;
        float x;
        float y;
        int width;
        int height;
        float borderRadius;
        DropShadow dropShadow;
        boolean mirrorFrontCam;

        /** Sentinel for the string value 'fill': match the parent view. */
        static final int FILL = -2;

        /** Reads a number, the string 'fill' (FILL), or falls back to -1 (auto aspect-ratio sizing). */
        private static int parseDimension(JSObject object, String key) {
            if ("fill".equals(object.getString(key))) {
                return FILL;
            }
            Integer value = object.getInteger(key, -1);
            return value == null ? -1 : value;
        }

        FrameConfig(JSObject object) {
            id = object.getString("id");
            stackPosition = object.getString("stackPosition", "back");
            x = object.getInteger("x", 0).floatValue();
            y = object.getInteger("y", 0).floatValue();
            width = parseDimension(object, "width");
            height = parseDimension(object, "height");
            borderRadius = object.getInteger("borderRadius", 0);
            JSObject ds = object.getJSObject("dropShadow");
            dropShadow = new DropShadow(ds != null ? ds : new JSObject());
            if (object.has("mirrorFrontCam")) {
                mirrorFrontCam = object.getBool("mirrorFrontCam");
            } else {
                mirrorFrontCam = true;
            }
        }

        class DropShadow {
            float opacity;
            float radius;
            Color color;

            DropShadow(JSObject object) {
                opacity = object.getInteger("opacity", 0).floatValue();
                radius = object.getInteger("radius", 0).floatValue();
            }
        }
    }
}