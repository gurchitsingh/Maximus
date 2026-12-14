# R8 / ProGuard rules for release builds (minify + shrink are on).
# Flutter's Gradle plugin already adds the Flutter engine rules. Add a rule here
# only when a release build fails or a plugin breaks at runtime.

# Flutter references Play Core (deferred components) classes this app does not ship.
-dontwarn com.google.android.play.core.**
