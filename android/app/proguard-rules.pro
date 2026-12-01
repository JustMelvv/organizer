# Keep Organizer native classes, HomeWidget providers, Health Connect, and Notifications
-keep class dev.personal.personal_os.** { *; }
-keep class es.antonborri.home_widget.** { *; }
-keep class androidx.health.connect.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class io.flutter.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep <methods>;
}
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
