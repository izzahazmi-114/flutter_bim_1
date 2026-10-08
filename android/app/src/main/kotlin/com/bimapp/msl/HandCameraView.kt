package com.bimapp.msl

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.View
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult
import io.flutter.FlutterInjector
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class HandCameraViewFactory(private val lifecycleOwner: LifecycleOwner) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val front = (args as? Map<*, *>)?.get("front") as? Boolean ?: true
        return HandCameraView(context, lifecycleOwner, front)
    }
}

/**
 * Camera preview + MediaPipe HandLandmarker.
 *
 * Only the landmarks (not the camera frames) are sent to Dart, which keeps the
 * platform channel cheap. Coordinates are normalised to the upright,
 * un-mirrored analysis image, exactly like the training data.
 */
class HandCameraView(
    private val context: Context,
    private val lifecycleOwner: LifecycleOwner,
    private val frontCamera: Boolean,
) : PlatformView {

    private val previewView = PreviewView(context).apply {
        // TextureView-based so it composes correctly inside a Flutter platform view.
        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
        // Same aspect ratio as the analysis image, so Dart can overlay landmarks 1:1.
        scaleType = PreviewView.ScaleType.FIT_CENTER
    }
    private val analysisExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private var cameraProvider: ProcessCameraProvider? = null
    private var preview: Preview? = null
    private var analysis: ImageAnalysis? = null
    private var landmarker: HandLandmarker? = null
    @Volatile private var disposed = false
    private var reportedNoModel = false
    // Why the hand model failed to load, re-sent instead of "not loaded yet".
    private var modelError: String? = null

    // Size of the image handed to MediaPipe, keyed by its timestamp.
    @Volatile private var frameWidth = 0
    @Volatile private var frameHeight = 0
    @Volatile private var frameStartedAt = 0L

    // Tablets can rotate even though the app asks for portrait (Android 16
    // ignores the lock on large screens). The camera only reads the screen's
    // rotation when it starts, so keep it up to date: otherwise MediaPipe
    // gets a sideways picture and no hand is found.
    private val displayManager = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) {}
        override fun onDisplayRemoved(displayId: Int) {}
        override fun onDisplayChanged(displayId: Int) {
            val rotation = previewView.display?.rotation ?: return
            preview?.targetRotation = rotation
            analysis?.targetRotation = rotation
        }
    }

    init {
        displayManager.registerDisplayListener(displayListener, Handler(Looper.getMainLooper()))
        analysisExecutor.execute { createLandmarker() }
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            if (disposed) return@addListener
            try {
                cameraProvider = future.get()
                bindCamera()
            } catch (t: Throwable) {
                HandEvents.error("Could not start camera: ${t.message}")
            }
        }, ContextCompat.getMainExecutor(context))
    }

    private fun createLandmarker() {
        try {
            val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(MODEL_ASSET)
            val bytes = context.assets.open(key).use { it.readBytes() }
            val buffer = ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder()).put(bytes)
            buffer.rewind()
            val options = HandLandmarker.HandLandmarkerOptions.builder()
                .setBaseOptions(BaseOptions.builder().setModelAssetBuffer(buffer).setDelegate(Delegate.CPU).build())
                .setRunningMode(RunningMode.LIVE_STREAM)
                .setNumHands(2)
                .setMinHandDetectionConfidence(0.5f)
                .setMinHandPresenceConfidence(0.5f)
                .setMinTrackingConfidence(0.5f)
                .setResultListener { result, _ -> onResult(result) }
                .setErrorListener { e -> HandEvents.error(e.message ?: "HandLandmarker error") }
                .build()
            landmarker = HandLandmarker.createFromOptions(context, options)
        } catch (e: Throwable) {
            Log.e(TAG, "Could not load hand model", e)
            modelError = "Could not load hand model: ${e.javaClass.simpleName}: ${e.message}"
            HandEvents.error(modelError!!)
        }
    }

    private fun bindCamera() {
        val provider = cameraProvider ?: return
        val selector = ResolutionSelector.Builder()
            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
            .build()
        val analysisSelector = ResolutionSelector.Builder()
            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
            .setResolutionStrategy(
                ResolutionStrategy(Size(640, 480), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER)
            )
            .build()

        val preview = Preview.Builder().setResolutionSelector(selector).build()
            .also { it.surfaceProvider = previewView.surfaceProvider }
        val analysis = ImageAnalysis.Builder()
            .setResolutionSelector(analysisSelector)
            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
            .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
            .build()
            .also { it.setAnalyzer(analysisExecutor, ::analyze) }

        val camera = if (frontCamera) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA
        try {
            this.preview = preview
            this.analysis = analysis
            provider.bindToLifecycle(lifecycleOwner, camera, preview, analysis)
        } catch (e: Throwable) {
            HandEvents.error("Could not open camera: ${e.message}")
        }
    }

    private fun analyze(image: ImageProxy) {
        // Anything thrown on this camera thread would kill the whole app, so report it instead.
        try {
            val detector = landmarker
            if (detector == null || disposed) {
                image.close()
                if (!disposed && !reportedNoModel) {
                    reportedNoModel = true
                    HandEvents.error(modelError ?: "Hand model not loaded yet")
                }
                return
            }
            val bitmap = image.use { proxy ->
                val raw = proxy.toBitmap()
                val rotation = proxy.imageInfo.rotationDegrees
                if (rotation == 0) raw
                else Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, Matrix().apply { postRotate(rotation.toFloat()) }, true)
            }
            // MediaPipe requires strictly increasing timestamps.
            val now = maxOf(SystemClock.uptimeMillis(), frameStartedAt + 1)
            frameWidth = bitmap.width
            frameHeight = bitmap.height
            frameStartedAt = now
            detector.detectAsync(BitmapImageBuilder(bitmap).build(), now)
        } catch (t: Throwable) {
            HandEvents.error("Frame analysis failed: ${t.javaClass.simpleName}: ${t.message}")
        }
    }

    private fun onResult(result: HandLandmarkerResult) {
        if (disposed) return
        try {
            sendResult(result)
        } catch (t: Throwable) {
            HandEvents.error("Result handling failed: ${t.javaClass.simpleName}: ${t.message}")
        }
    }

    private fun sendResult(result: HandLandmarkerResult) {
        val hands = result.landmarks().mapIndexed { i, lms ->
            val flat = FloatArray(63)
            lms.forEachIndexed { j, p ->
                flat[j * 3] = p.x()
                flat[j * 3 + 1] = p.y()
                flat[j * 3 + 2] = p.z()
            }
            val category = result.handedness().getOrNull(i)?.firstOrNull()
            mapOf(
                "landmarks" to flat,
                "handedness" to (category?.categoryName() ?: ""),
                "score" to (category?.score()?.toDouble() ?: 0.0),
            )
        }
        HandEvents.send(
            mapOf(
                "width" to frameWidth,
                "height" to frameHeight,
                "front" to frontCamera,
                "hands" to hands,
                "inferenceMs" to (SystemClock.uptimeMillis() - result.timestampMs()),
            )
        )
    }

    override fun getView(): View = previewView

    override fun dispose() {
        if (disposed) return
        disposed = true
        displayManager.unregisterDisplayListener(displayListener)
        analysis?.clearAnalyzer()
        // Only unbind our own use cases: a new camera view may already be bound.
        cameraProvider?.unbind(*listOfNotNull(preview, analysis).toTypedArray())
        analysisExecutor.execute {
            try {
                landmarker?.close()
            } catch (_: Throwable) {
            }
            landmarker = null
        }
        analysisExecutor.shutdown()
    }

    companion object {
        // Declared as a Flutter asset in pubspec.yaml (single copy, shared with ml/).
        private const val TAG = "HandCameraView"
        private const val MODEL_ASSET = "ml/models/hand_landmarker.task"
    }
}
