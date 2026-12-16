# Flutter & Play Store ProGuard / R8 Keep Rules for Ninabumi
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep flutter_foreground_task service & receivers for background persistence
-keep class com.pravera.flutter_foreground_task.** { *; }

# Keep flutter_local_notifications receivers & scheduled alarm handlers (GSON serialization)
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod
