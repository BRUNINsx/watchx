# Luminote — R8 rules.

# The JavaScript bridge is called by name from the WebView: keep the class and
# every @JavascriptInterface method (and the annotation itself).
-keepattributes JavascriptInterface
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-keep class com.luminote.game.LuminoteBridge { *; }

# Keep line numbers for readable crash reports.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
