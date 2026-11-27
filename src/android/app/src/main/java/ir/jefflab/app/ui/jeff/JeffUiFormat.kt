package ir.jefflab.app.ui.jeff

import android.content.Context
import ir.jefflab.app.R
import ir.jefflab.app.jeff.JeffWalletInfo
import java.text.NumberFormat
import java.util.Locale

internal fun isPersianLocale(context: Context): Boolean {
    val lang = context.resources.configuration.locales[0]?.language?.lowercase().orEmpty()
    return lang == "fa"
}

internal fun formatJeffBalance(context: Context, wallet: JeffWalletInfo): String {
    val isFa = isPersianLocale(context)
    val nf = NumberFormat.getIntegerInstance(if (isFa) Locale("fa", "IR") else Locale.US)
    val num = nf.format(wallet.balanceToman)
    return context.getString(R.string.jeff_balance_toman_format, num)
}

internal fun formatJeffValidity(context: Context, raw: String): String {
    val clean = raw.trim()
    if (clean.isEmpty()) return ""
    if (isPersianLocale(context)) return clean
    val ascii = clean.map { ch ->
        when (ch) {
            in '۰'..'۹' -> ('0' + (ch - '۰'))
            in '٠'..'٩' -> ('0' + (ch - '٠'))
            else -> ch
        }
    }.joinToString("")
    return when {
        "نامحدود" in ascii && "ادمین" in ascii ->
            context.getString(R.string.jeff_validity_unlimited_admin)
        "نامحدود" in ascii || "بدون انقضا" in ascii || "دائمی" in ascii ->
            context.getString(R.string.jeff_validity_unlimited)
        "سال" in ascii -> {
            val num = Regex("\\d+").find(ascii)?.value
            if (num != null) context.getString(R.string.jeff_validity_years, num) else ""
        }
        "منقضی" in ascii ->
            context.getString(R.string.jeff_validity_expired)
        "روز" in ascii -> {
            val num = Regex("\\d+").find(ascii)?.value
            if (num != null) context.getString(R.string.jeff_validity_days, num) else ""
        }
        "ماه" in ascii -> {
            val num = Regex("\\d+").find(ascii)?.value
            if (num != null) context.getString(R.string.jeff_validity_months, num) else ""
        }
        ascii.any { it in '\u0600'..'\u06FF' } -> ""
        else -> clean
    }
}

internal fun localizeJeffError(context: Context, raw: String?): String {
    val msg = raw?.trim().orEmpty()
    if (msg.isEmpty()) return context.getString(R.string.jeff_error_generic)
    if (isPersianLocale(context)) return msg
    if ("فاصله" in msg || "Space" in msg) return context.getString(R.string.jeff_pw_err_space)
    if ("کیبورد" in msg || "فارسی" in msg || "ایموجی" in msg) return context.getString(R.string.jeff_pw_err_non_ascii)
    if (msg.any { it in '\u0600'..'\u06FF' }) {
        return when {
            "کد" in msg && ("نادرست" in msg || "اشتباه" in msg || "منقضی" in msg || "نامعتبر" in msg) ->
                context.getString(R.string.jeff_error_invalid_otp)
            ("رمز" in msg || "گذرواژه" in msg) && ("نادرست" in msg || "اشتباه" in msg || "نامعتبر" in msg) ->
                context.getString(R.string.jeff_error_invalid_credentials)
            "ایمیل" in msg && ("تکراری" in msg || "ثبت" in msg || "وجود" in msg) ->
                context.getString(R.string.jeff_error_email_exists)
            "یافت" in msg || "پیدا" in msg ->
                context.getString(R.string.jeff_error_account_not_found)
            "مسدود" in msg || "بن" in msg ->
                context.getString(R.string.jeff_error_account_suspended)
            "محدودیت" in msg || "تعداد" in msg || "صبر" in msg ->
                context.getString(R.string.jeff_error_rate_limited)
            "اعتبار" in msg || "کیف پول" in msg || "موجودی" in msg ->
                context.getString(R.string.jeff_error_insufficient_balance)
            "زمان اتصال" in msg || "طول کشید" in msg || "timeout" in msg.lowercase() ->
                context.getString(R.string.jeff_error_timeout)
            "امن" in msg || "ssl" in msg.lowercase() ->
                context.getString(R.string.jeff_error_ssl)
            "در دسترس نیست" in msg || "بروزرسانی" in msg || "شلوغ" in msg ->
                context.getString(R.string.jeff_error_server)
            "اینترنت" in msg || "شبکه" in msg || "اتصال" in msg ->
                context.getString(R.string.jeff_error_network)
            else -> context.getString(R.string.jeff_error_generic)
        }
    }
    return msg
}

fun isInsufficientCreditError(raw: String?): Boolean {
    val msg = raw?.trim().orEmpty()
    if (msg.isEmpty()) return false
    val lower = msg.lowercase()
    return "insufficient_quota" in lower ||
        "insufficient" in lower ||
        "402" in lower ||
        "payment required" in lower ||
        "topup" in lower ||
        "top up" in lower ||
        "اعتبار" in msg ||
        "کیف پول" in msg ||
        "شارژ" in msg ||
        ("موجودی" in msg && ("کافی" in msg || "پایان" in msg || "تمام" in msg))
}
