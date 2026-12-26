# Optional Google ML Kit text recognition language packs not bundled in this app
# (this app uses TextRecognitionScript.latin only).
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Flutter Local Notifications (exact alarm receivers, Gson models, scheduled tasks)
-keep class com.dexterous.** { *; }
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepclassmembers class com.google.gson.reflect.TypeToken { *; }
-keep class com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.reflect.TypeToken

# Google Sign-In & Play Services Auth
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }

# Firebase Auth, Firestore, Analytics, Crashlytics, and App Check
-keep class com.google.firebase.** { *; }
-keepattributes SourceFile,LineNumberTable
-keep public class * extends java.lang.Exception
-keep class com.google.android.play.core.integrity.** { *; }
-dontwarn com.google.android.play.core.**
