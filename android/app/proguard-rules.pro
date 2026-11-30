# Keep app classes registered via AndroidManifest or JNI/MethodChannels
-keep class com.chathushka.workouts.** { *; }

# Keep Flutter embedding & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# Keep Jetpack Glance / WorkManager constructors used by system AppWidgetManager
-keep class androidx.glance.** { *; }
-dontwarn androidx.glance.**

# Keep Google Health Connect plugin & AndroidX client classes
-keep class cachet.plugins.health.** { *; }
-keep class androidx.health.connect.** { *; }
-dontwarn cachet.plugins.health.**

-dontwarn org.apache.tika.**
-dontwarn javax.annotation.**
-dontwarn com.google.errorprone.annotations.**
