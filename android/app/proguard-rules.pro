# MediaPipe Tasks and LiteRT/TFLite use reflection and JNI; keep them intact in release builds.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-keep class org.tensorflow.** { *; }
-keep class com.google.ai.edge.litert.** { *; }
# MediaPipe logs through Flogger, which finds its caller by class name on the stack:
# renamed classes make MediaPipe fail to start ("no caller found on the stack").
-keep class com.google.common.flogger.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.protobuf.**
-dontwarn org.tensorflow.**
-dontwarn com.google.ai.edge.litert.**
-dontwarn com.google.common.flogger.**
-dontwarn javax.annotation.**
-dontwarn com.google.auto.value.**
