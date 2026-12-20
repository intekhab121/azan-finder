# Keep flutter_local_notifications & Gson classes from R8 stripping in release builds
-keep class com.dexterous.** { *; }
-keepclassmembers class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
