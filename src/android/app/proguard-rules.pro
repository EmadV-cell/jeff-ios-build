# Jeff Lab Production Release Hardening (R8 / ProGuard)
-dontwarn com.google.errorprone.annotations.**
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**

# RealTimeCutVAD JNI callbacks invoked by C++
-keep class io.codeconcept.realtimecutvadlibrary.** { *; }

# Keep native / JNI / Go rclone callbacks safely
-keepclasseswithmembernames class * {
    native <methods>;
}
-keep class com.openminis.rclone.** { *; }

# Keep Kotlinx Serialization & JSON models used via reflection
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keepclassmembers class * {
    @kotlinx.serialization.SerialName <fields>;
}
-keep class ir.jefflab.app.jeff.JeffUserInfo { *; }
-keep class ir.jefflab.app.jeff.JeffWalletInfo { *; }
-keep class ir.jefflab.app.jeff.JeffRemoteModel { *; }
-keep class ir.jefflab.app.jeff.JeffSubPlan { *; }
-keep class ir.jefflab.app.jeff.JeffActiveSubscription { *; }
-keep class ir.jefflab.app.jeff.JeffPricingQuote { *; }
-keep class ir.jefflab.app.jeff.JeffPricingPlan { *; }
-keep class ir.jefflab.app.jeff.JeffModelCapacity { *; }
-keep class ir.jefflab.app.jeff.JeffPaymentOrderResult { *; }
-keep class ir.jefflab.app.jeff.JeffPaymentStatusResult { *; }
-keep class ir.jefflab.app.jeff.JeffPaymentInvoiceItem { *; }
-keep class ir.jefflab.app.jeff.JeffUsageChartData { *; }
-keep class ir.jefflab.app.jeff.JeffUsageBucket { *; }
-keep class ir.jefflab.app.jeff.JeffUsageModelItem { *; }

# Keep Data models & Room entities safe under R8 full mode
-keep class ir.jefflab.app.data.model.** { *; }
-keep class * extends androidx.room.RoomDatabase
-keep @androidx.room.Entity class * { *; }

# Keep OkHttp / Retrofit / Gson / Koin / Coroutines internals clean
-dontwarn okhttp3.**
-dontwarn okio.**
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute JeffLab

# Strip verbose/debug logs in Release APK to prevent reverse-engineering leaks
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# ACRA / ServiceLoader legacy package guard
-dontwarn com.openminis.app.**
