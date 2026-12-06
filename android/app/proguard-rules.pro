# Keep the Android entry point and Flutter-generated plugin registrant.
-keep class com.example.shjj.MainActivity { *; }
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Local notification receivers are instantiated by the Android framework.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
