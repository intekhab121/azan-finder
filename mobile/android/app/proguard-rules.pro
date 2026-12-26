# Keep flutter_local_notifications & Gson classes from R8 stripping in release builds
-keep class com.dexterous.** { *; }
-keepclassmembers class com.dexterous.** { *; }
-keep class androidx.media3.** { *; }
-keepclassmembers class androidx.media3.** { *; }
-keep class io.flutter.plugins.videoplayer.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
