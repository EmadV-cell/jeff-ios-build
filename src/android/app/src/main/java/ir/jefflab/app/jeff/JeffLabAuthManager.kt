package ir.jefflab.app.jeff

import android.content.Context
import java.util.UUID
import kotlinx.coroutines.launch
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.CoroutineScope
import android.net.Uri
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import ir.jefflab.app.data.model.LLMModel
import ir.jefflab.app.data.model.ModelGroup
import ir.jefflab.app.data.model.ProviderCredential
import ir.jefflab.app.data.model.ProviderInstance
import ir.jefflab.app.data.model.ProviderType
import ir.jefflab.app.data.repository.ProviderRepository
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit
import java.net.ConnectException
import java.net.NoRouteToHostException
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import javax.net.ssl.SSLException

const val JEFF_SITE_ORIGIN = "https://jefflab.ir"
const val JEFF_API_BASE_URL = "https://api.jefflab.ir/v1"
const val JEFF_PROVIDER_ID = "jefflab_primary"
const val JEFF_DEFAULT_GROUP_ID = "jeff_default_group"

data class JeffUserInfo(
    val id: String = "",
    val name: String = "",
    val email: String = "",
    val role: String = "",
)

data class JeffWalletInfo(
    val balanceUsd: Double = 0.0,
    val balanceToman: Long = 0L,
    val balanceDisplay: String = "۰ تومان",
    val energyPercent: Int = 0,
    val isPaidCustomer: Boolean = false,
    val apiAccessEnabled: Boolean = true,
    val allowedConcurrency: Int = 1,
    val validityLabel: String = "",
    val expiresAtJalali: String = "",
)

data class JeffRemoteModel(
    val id: String,
    val name: String,
    val role: String = "",
    val contextLength: Int? = null,
    val maxOutputTokens: Int? = null,
)

enum class JeffNetworkErrorType {
    NONE,
    NO_INTERNET,
    TIMEOUT,
    SSL_ERROR,
    SERVER_ERROR,
    BANNED,
    UNKNOWN,
}

data class JeffAuthState(
    val initialized: Boolean = false,
    val loading: Boolean = false,
    val authenticated: Boolean = false,
    val isBanned: Boolean = false,
    val banReason: String? = null,
    val user: JeffUserInfo? = null,
    val wallet: JeffWalletInfo? = null,
    val subscription: JeffActiveSubscription? = null,
    val models: List<JeffRemoteModel> = emptyList(),
    val lastSyncedAt: Long = 0L,
    val lastError: String? = null,
    val hasSavedSession: Boolean = false,
    val startupErrorType: JeffNetworkErrorType = JeffNetworkErrorType.NONE,
    val startupErrorMessage: String? = null,
)

object JeffLabAuthManager {
    private const val PREFS_FILE = "jefflab_secure_prefs_v2"
    private const val KEY_SESSION_TOKEN = "session_token"
    private const val KEY_API_KEY = "api_key"
    private const val KEY_API_BASE = "api_base_url"
    private const val KEY_CACHED_BOOTSTRAP = "cached_bootstrap_json"
    private const val KEY_PENDING_PAYMENT_ORDER = "pending_payment_order_id"
    private val bgScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    @Volatile private var lastProviderRepository: ProviderRepository? = null
    private val _paymentState = MutableStateFlow(JeffPaymentUiState())
    val paymentState: StateFlow<JeffPaymentUiState> = _paymentState.asStateFlow()

    private val JSON_MEDIA = "application/json; charset=utf-8".toMediaType()

    private val http = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(25, TimeUnit.SECONDS)
        .writeTimeout(20, TimeUnit.SECONDS)
        .build()

    private val _state = MutableStateFlow(JeffAuthState())
    val state: StateFlow<JeffAuthState> = _state.asStateFlow()

    @Volatile
    private var prefsCache: SharedPreferences? = null

    private fun prefs(context: Context): SharedPreferences {
        prefsCache?.let { return it }
        return synchronized(this) {
            prefsCache?.let { return it }
            val created = try {
                val masterKey = MasterKey.Builder(context.applicationContext)
                    .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
                    .build()
                EncryptedSharedPreferences.create(
                    context.applicationContext,
                    PREFS_FILE,
                    masterKey,
                    EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                    EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
                )
            } catch (_: Throwable) {
                context.applicationContext.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE)
            }
            prefsCache = created
            created
        }
    }

    private fun classifyThrowable(e: Throwable): Pair<JeffNetworkErrorType, String> {
        val cause = e.cause
        return when {
            e is UnknownHostException || cause is UnknownHostException ||
                e is ConnectException || cause is ConnectException ||
                e is NoRouteToHostException || cause is NoRouteToHostException ->
                JeffNetworkErrorType.NO_INTERNET to "اتصال به اینترنت برقرار نیست. لطفاً Wi-Fi، اینترنت همراه یا VPN خود را بررسی کنید."
            e is SocketTimeoutException || cause is SocketTimeoutException ->
                JeffNetworkErrorType.TIMEOUT to "زمان اتصال به سرور Jeff به پایان رسید. لطفاً دوباره تلاش کنید."
            e is SSLException || cause is SSLException ->
                JeffNetworkErrorType.SSL_ERROR to "خطا در برقراری اتصال امن (SSL). لطفاً تاریخ گوشی یا تنظیمات VPN را بررسی کنید."
            else ->
                JeffNetworkErrorType.NO_INTERNET to "خطا در اتصال به سرور Jeff. لطفاً وضعیت اینترنت را بررسی کنید."
        }
    }

    private fun classifyHttpStatus(code: Int, serverDetail: String? = null): Pair<JeffNetworkErrorType, String> {
        val clean = serverDetail?.trim().orEmpty()
        return when {
            code == 429 -> JeffNetworkErrorType.SERVER_ERROR to (
                clean.ifBlank { "تعداد درخواست‌ها بیش از حد مجاز است. لطفاً چند ثانیه صبر کرده و دوباره تلاش کنید." }
            )
            code in 500..599 -> JeffNetworkErrorType.SERVER_ERROR to "سرور Jeff موقتاً در دسترس نیست (کد $code). لطفاً لحظاتی دیگر تلاش کنید."
            else -> JeffNetworkErrorType.UNKNOWN to (
                clean.ifBlank { "خطا در همگام‌سازی حساب با سرور (کد $code)." }
            )
        }
    }

    fun init(context: Context) {
        if (_state.value.initialized) return
        val hasToken = getSessionToken(context).isNotBlank()
        _state.value = _state.value.copy(
            initialized = true,
            hasSavedSession = hasToken,
            loading = hasToken,
            startupErrorType = JeffNetworkErrorType.NONE,
            startupErrorMessage = null,
        )
    }

    private fun restoreCachedState(data: JSONObject) {
        val isAuth = data.optBoolean("authenticated", false)
        val userObj = data.optJSONObject("user")
        if (!isAuth || userObj == null) {
            _state.value = _state.value.copy(initialized = true)
            return
        }
        _state.value = JeffAuthState(
            initialized = true,
            loading = false,
            authenticated = true,
            isBanned = false,
            user = parseUser(userObj),
            wallet = data.optJSONObject("wallet")?.let(::parseWallet),
            models = parseBootstrapModels(data.optJSONArray("available_models")),
            lastSyncedAt = System.currentTimeMillis(),
        )
    }

    fun getSessionToken(context: Context): String =
        prefs(context).getString(KEY_SESSION_TOKEN, "").orEmpty().trim()

    private fun getStoredApiKey(context: Context): String =
        prefs(context).getString(KEY_API_KEY, "").orEmpty().trim()

    private fun saveSessionToken(context: Context, token: String) {
        if (token.isNotBlank()) {
            prefs(context).edit().putString(KEY_SESSION_TOKEN, token.trim()).apply()
        }
    }

    // ─── ۱. ورود مستقیم (POST /api/v1/auth/login) ─────────────────────────────
    suspend fun login(
        context: Context,
        email: String,
        password: String,
        providerRepository: ProviderRepository,
    ): Result<Unit> = withContext(Dispatchers.IO) {
        _state.value = _state.value.copy(loading = true, lastError = null)
        try {
            val body = JSONObject()
                .put("email", email.trim())
                .put("password", password)
                .put("terms_accepted", true)
                .toString()

            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/auth/login")
                .header("Accept", "application/json")
                .header("X-JeffGram-Client", "1")
                .post(body.toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (obj.optBoolean("is_banned", false)) {
                    val msg = obj.optString("detail", "حساب کاربری شما مسدود شده است.")
                    _state.value = _state.value.copy(loading = false, isBanned = true, banReason = msg)
                    return@withContext Result.failure(IllegalStateException(msg))
                }
                val token = obj.optString("token", "").ifBlank { obj.optString("jeff_token", "") }.trim()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false) || token.isBlank()) {
                    val msg = obj.optString("detail", "ایمیل یا رمز عبور صحیح نیست.")
                    _state.value = _state.value.copy(loading = false, lastError = msg)
                    return@withContext Result.failure(IllegalStateException(msg))
                }
                saveSessionToken(context, token)
                val synced = syncAndProvision(context, providerRepository)
                if (synced) Result.success(Unit)
                else Result.failure(IllegalStateException(_state.value.lastError ?: "خطا در همگام‌سازی حساب"))
            }
        } catch (e: Throwable) {
            val msg = classifyThrowable(e).second
            _state.value = _state.value.copy(loading = false, lastError = msg)
            Result.failure(IllegalStateException(msg))
        }
    }

    // ─── ۲. ارسال کد ۶ رقمی ثبت‌نام (POST /api/v1/auth/send-otp) ──────────────
    suspend fun sendSignupOtp(
        name: String,
        email: String,
        password: String,
        birthDateIso: String,
        referralCode: String = "",
    ): Result<String> = withContext(Dispatchers.IO) {
        try {
            val body = JSONObject()
                .put("name", name.trim())
                .put("email", email.trim())
                .put("password", password)
                .put("birth_date", birthDateIso.trim())
                .put("referral_code", referralCode.trim())
                .put("terms_accepted", true)
                .toString()

            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/auth/send-otp")
                .header("Accept", "application/json")
                .post(body.toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(
                        IllegalStateException(obj.optString("detail", "خطا در ارسال کد تایید ایمیل.")),
                    )
                }
                Result.success(obj.optString("message", "کد تایید ۶ رقمی به ایمیل شما ارسال شد."))
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    // ─── ۳. تایید کد ۶ رقمی ثبت‌نام (POST /api/v1/auth/verify-otp) ────────────
    suspend fun verifySignupOtp(
        context: Context,
        email: String,
        otpCode: String,
        providerRepository: ProviderRepository,
    ): Result<Unit> = withContext(Dispatchers.IO) {
        _state.value = _state.value.copy(loading = true, lastError = null)
        try {
            val body = JSONObject()
                .put("email", email.trim())
                .put("otp_code", otpCode.trim())
                .toString()

            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/auth/verify-otp")
                .header("Accept", "application/json")
                .post(body.toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                val token = obj.optString("token", "").ifBlank { obj.optString("jeff_token", "") }.trim()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false) || token.isBlank()) {
                    val msg = obj.optString("detail", "کد تایید واردشده صحیح نیست.")
                    _state.value = _state.value.copy(loading = false, lastError = msg)
                    return@withContext Result.failure(IllegalStateException(msg))
                }
                saveSessionToken(context, token)
                val synced = syncAndProvision(context, providerRepository)
                if (synced) Result.success(Unit)
                else Result.failure(IllegalStateException(_state.value.lastError ?: "خطا در فعال‌سازی حساب"))
            }
        } catch (e: Throwable) {
            val msg = classifyThrowable(e).second
            _state.value = _state.value.copy(loading = false, lastError = msg)
            Result.failure(IllegalStateException(msg))
        }
    }

    // ─── ۴. فراموشی رمز عبور (POST /api/v1/auth/forgot-password) ─────────────
    suspend fun sendForgotPasswordOtp(email: String): Result<String> = withContext(Dispatchers.IO) {
        try {
            val body = JSONObject().put("email", email.trim()).toString()
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/auth/forgot-password")
                .header("Accept", "application/json")
                .post(body.toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(
                        IllegalStateException(obj.optString("detail", "حساب کاربری با این ایمیل یافت نشد.")),
                    )
                }
                Result.success(obj.optString("message", "کد ۶ رقمی بازیابی به ایمیل شما ارسال شد."))
            }
        } catch (_: Throwable) {
            Result.failure(IllegalStateException("خطا در ارتباط با سرور Jeff."))
        }
    }

    // ─── ۵. تغییر رمز عبور (POST /api/v1/auth/reset-password) ────────────────
    suspend fun resetPassword(
        context: Context,
        email: String,
        otpCode: String,
        newPassword: String,
        providerRepository: ProviderRepository,
    ): Result<Unit> = withContext(Dispatchers.IO) {
        _state.value = _state.value.copy(loading = true, lastError = null)
        try {
            val body = JSONObject()
                .put("email", email.trim())
                .put("otp_code", otpCode.trim())
                .put("new_password", newPassword)
                .toString()

            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/auth/reset-password")
                .header("Accept", "application/json")
                .post(body.toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                val token = obj.optString("token", "").ifBlank { obj.optString("jeff_token", "") }.trim()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false) || token.isBlank()) {
                    val msg = obj.optString("detail", "خطا در تغییر رمز عبور.")
                    _state.value = _state.value.copy(loading = false, lastError = msg)
                    return@withContext Result.failure(IllegalStateException(msg))
                }
                saveSessionToken(context, token)
                val synced = syncAndProvision(context, providerRepository)
                if (synced) Result.success(Unit)
                else Result.failure(IllegalStateException(_state.value.lastError ?: "خطا در ورود مجدد"))
            }
        } catch (e: Throwable) {
            val msg = classifyThrowable(e).second
            _state.value = _state.value.copy(loading = false, lastError = msg)
            Result.failure(IllegalStateException(msg))
        }
    }

    // ─── ۶. همگام‌سازی خودکار کلید اختصاصی، مدل‌ها و کیف پول ────────────────
    suspend fun syncAndProvision(
        context: Context,
        providerRepository: ProviderRepository?,
        silent: Boolean = false,
    ): Boolean = withContext(Dispatchers.IO) {
        if (providerRepository != null) lastProviderRepository = providerRepository
        init(context)
        val savedToken = getSessionToken(context)
        if (savedToken.isBlank()) {
            _state.value = _state.value.copy(
                initialized = true,
                hasSavedSession = false,
                loading = false,
                authenticated = false,
                startupErrorType = JeffNetworkErrorType.NONE,
                startupErrorMessage = null,
            )
            return@withContext false
        }

        _state.value = _state.value.copy(
            initialized = true,
            hasSavedSession = true,
            loading = if (silent) _state.value.loading else true,
            lastError = null,
            startupErrorType = JeffNetworkErrorType.NONE,
            startupErrorMessage = null,
        )
        try {
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/jeffgram/bootstrap")
                .header("Accept", "application/json")
                .header("Authorization", "Bearer $savedToken")
                .header("X-JeffGram-Client", "1")
                .get()
                .build()

            http.newCall(req).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (resp.code == 401 || resp.code == 403) {
                    val obj = runCatching { JSONObject(bodyStr) }.getOrNull()
                    if (obj?.optBoolean("is_banned", false) == true) {
                        val banMsg = obj.optString("detail", "حساب کاربری شما مسدود شده است.")
                        prefs(context).edit().clear().apply()
                        providerRepository?.let(::purgeAllProviders)
                        _state.value = JeffAuthState(
                            initialized = true,
                            hasSavedSession = false,
                            loading = false,
                            authenticated = false,
                            isBanned = true,
                            banReason = banMsg,
                            startupErrorType = JeffNetworkErrorType.BANNED,
                            startupErrorMessage = banMsg,
                            lastSyncedAt = System.currentTimeMillis(),
                        )
                        return@withContext false
                    }
                    prefs(context).edit().clear().apply()
                    providerRepository?.let(::purgeAllProviders)
                    _state.value = JeffAuthState(
                        initialized = true,
                        hasSavedSession = false,
                        loading = false,
                        authenticated = false,
                        startupErrorType = JeffNetworkErrorType.NONE,
                        startupErrorMessage = null,
                        lastSyncedAt = System.currentTimeMillis(),
                    )
                    return@withContext false
                }
                if (!resp.isSuccessful || bodyStr.isBlank()) {
                    val detail = runCatching { JSONObject(bodyStr).optString("detail", "") }.getOrNull()
                    val (errType, errMsg) = classifyHttpStatus(resp.code, detail)
                    _state.value = _state.value.copy(
                        initialized = true,
                        hasSavedSession = true,
                        loading = false,
                        lastError = errMsg,
                        startupErrorType = errType,
                        startupErrorMessage = errMsg,
                    )
                    return@withContext false
                }
                return@withContext applyBootstrapJson(context, JSONObject(bodyStr), providerRepository)
            }
        } catch (e: Throwable) {
            val (errType, errMsg) = classifyThrowable(e)
            _state.value = _state.value.copy(
                initialized = true,
                hasSavedSession = true,
                loading = false,
                lastError = errMsg,
                startupErrorType = errType,
                startupErrorMessage = errMsg,
            )
            return@withContext false
        }
    }

    private suspend fun applyBootstrapJson(
        context: Context,
        data: JSONObject,
        providerRepository: ProviderRepository?,
    ): Boolean {
        val p = prefs(context)
        if (data.optBoolean("is_banned", false)) {
            val banMsg = data.optString("detail", "حساب کاربری شما مسدود شده است.")
            p.edit().clear().apply()
            _state.value = JeffAuthState(
                initialized = true,
                hasSavedSession = false,
                loading = false,
                authenticated = false,
                isBanned = true,
                banReason = banMsg,
                startupErrorType = JeffNetworkErrorType.BANNED,
                startupErrorMessage = banMsg,
                lastSyncedAt = System.currentTimeMillis(),
            )
            providerRepository?.let(::purgeAllProviders)
            return false
        }

        val isAuth = data.optBoolean("authenticated", false)
        val userObj = data.optJSONObject("user")
        if (!isAuth || userObj == null) {
            p.edit().clear().apply()
            providerRepository?.let(::purgeAllProviders)
            _state.value = JeffAuthState(
                initialized = true,
                hasSavedSession = false,
                loading = false,
                authenticated = false,
                user = null,
                wallet = null,
                startupErrorType = JeffNetworkErrorType.NONE,
                startupErrorMessage = null,
                lastSyncedAt = System.currentTimeMillis(),
            )
            return false
        }

        val sessionToken = data.optString("session_token", "").trim().ifBlank { getSessionToken(context) }
        val apiKey = data.optString("api_key", "").trim().ifBlank { getStoredApiKey(context) }
        val apiBaseUrl = data.optString("api_base_url", JEFF_API_BASE_URL).trim().ifBlank { JEFF_API_BASE_URL }

        val user = parseUser(userObj)
        val wallet = data.optJSONObject("wallet")?.let(::parseWallet)
        val subscription = data.optJSONObject("subscription")?.let(::parseSubscription)
        val bootstrapModels = parseBootstrapModels(data.optJSONArray("available_models"))
        val liveGatewayModels = if (apiKey.isNotBlank()) fetchLiveGatewayModels(apiBaseUrl, apiKey) else emptyList()
        val mergedModels = mergeModels(bootstrapModels, liveGatewayModels)

        val editor = p.edit()
        if (sessionToken.isNotBlank()) editor.putString(KEY_SESSION_TOKEN, sessionToken)
        if (apiKey.isNotBlank()) editor.putString(KEY_API_KEY, apiKey)
        editor.putString(KEY_API_BASE, apiBaseUrl)
        editor.putString(KEY_CACHED_BOOTSTRAP, data.toString())
        editor.apply()

        _state.value = JeffAuthState(
            initialized = true,
            hasSavedSession = true,
            loading = false,
            authenticated = true,
            isBanned = false,
            banReason = null,
            user = user,
            wallet = wallet,
            subscription = subscription,
            models = mergedModels,
            lastSyncedAt = System.currentTimeMillis(),
            lastError = null,
            startupErrorType = JeffNetworkErrorType.NONE,
            startupErrorMessage = null,
        )

        if (providerRepository != null && apiKey.isNotBlank()) {
            provisionLockedJeffProvider(providerRepository, apiBaseUrl, apiKey, mergedModels)
        }
        return true
    }

    private fun parseUser(u: JSONObject) = JeffUserInfo(
        id = u.optString("id", ""),
        name = u.optString("name", ""),
        email = u.optString("email", ""),
        role = u.optString("role", ""),
    )

    private fun parseWallet(w: JSONObject) = JeffWalletInfo(
        balanceUsd = w.optDouble("balance_usd", 0.0),
        balanceToman = w.optLong("balance_toman", 0L),
        balanceDisplay = w.optString("balance_display", "۰ تومان"),
        energyPercent = w.optInt("energy_percent", 0).coerceIn(0, 100),
        isPaidCustomer = w.optBoolean("is_paid_customer", false),
        apiAccessEnabled = w.optBoolean("api_access_enabled", true),
        allowedConcurrency = w.optInt("allowed_concurrency", 1).coerceAtLeast(1),
        validityLabel = w.optString("validity_label", ""),
        expiresAtJalali = w.optString("expires_at_jalali", ""),
    )

    private fun parseBootstrapModels(arr: JSONArray?): List<JeffRemoteModel> {
        if (arr == null || arr.length() == 0) return emptyList()
        val list = mutableListOf<JeffRemoteModel>()
        for (i in 0 until arr.length()) {
            val m = arr.optJSONObject(i) ?: continue
            val id = m.optString("id", "").trim()
            if (id.isBlank()) continue
            val ctx = m.optInt("context_length", -1).takeIf { it > 0 }
                ?: m.optInt("context_window", -1).takeIf { it > 0 }
            val maxOut = m.optInt("max_output_tokens", -1).takeIf { it > 0 }
                ?: m.optInt("max_tokens", -1).takeIf { it > 0 }
            list.add(
                JeffRemoteModel(
                    id = id,
                    name = m.optString("name", id).ifBlank { id },
                    role = m.optString("role", ""),
                    contextLength = ctx,
                    maxOutputTokens = maxOut,
                ),
            )
        }
        return list
    }

    private fun fetchLiveGatewayModels(apiBaseUrl: String, apiKey: String): List<JeffRemoteModel> {
        return try {
            val cleanBase = apiBaseUrl.trimEnd('/')
            val url = if (cleanBase.endsWith("/v1")) "$cleanBase/models" else "$cleanBase/v1/models"
            val req = Request.Builder()
                .url(url)
                .header("Authorization", "Bearer $apiKey")
                .header("Accept", "application/json")
                .get()
                .build()
            http.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return emptyList()
                val raw = resp.body?.string().orEmpty()
                val arr = JSONObject(raw).optJSONArray("data") ?: return emptyList()
                val out = mutableListOf<JeffRemoteModel>()
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val id = o.optString("id", "").trim()
                    if (id.isBlank()) continue
                    val ctx = o.optInt("context_length", -1).takeIf { it > 0 }
                        ?: o.optInt("context_window", -1).takeIf { it > 0 }
                    val maxOut = o.optInt("max_output_tokens", -1).takeIf { it > 0 }
                        ?: o.optInt("max_tokens", -1).takeIf { it > 0 }
                    val display = o.optString("display_name", "").ifBlank { o.optString("name", id) }.ifBlank { id }
                    out.add(JeffRemoteModel(id = id, name = display, contextLength = ctx, maxOutputTokens = maxOut))
                }
                out
            }
        } catch (_: Throwable) {
            emptyList()
        }
    }

    private fun mergeModels(
        bootstrap: List<JeffRemoteModel>,
        gateway: List<JeffRemoteModel>,
    ): List<JeffRemoteModel> {
        val byId = linkedMapOf<String, JeffRemoteModel>()
        for (m in bootstrap) byId[m.id.lowercase()] = m
        for (g in gateway) {
            val k = g.id.lowercase()
            val prev = byId[k]
            byId[k] = if (prev == null) g else prev.copy(
                name = prev.name.ifBlank { g.name },
                contextLength = g.contextLength ?: prev.contextLength,
                maxOutputTokens = g.maxOutputTokens ?: prev.maxOutputTokens,
            )
        }
        if (byId.isEmpty()) {
            return listOf(
                JeffRemoteModel("jeff-4.0-lite", "Jeff 4.0 Lite", contextLength = 1_048_576, maxOutputTokens = 128_000),
                JeffRemoteModel("jeff-4.0-thund", "Jeff 4.0 Thund", contextLength = 1_048_576, maxOutputTokens = 128_000),
                JeffRemoteModel("jeff-4.0-max", "Jeff 4.0 Max", contextLength = 1_048_576, maxOutputTokens = 128_000),
                JeffRemoteModel("jeff-4.0-ultra", "Jeff 4.0 Ultra", contextLength = 1_048_576, maxOutputTokens = 128_000),
            )
        }
        return byId.values.toList()
    }

    private suspend fun provisionLockedJeffProvider(
        providerRepository: ProviderRepository,
        apiBaseUrl: String,
        apiKey: String,
        models: List<JeffRemoteModel>,
    ) {
        runCatching { providerRepository.awaitConfigLoaded() }

        for (inst in providerRepository.instances.toList()) {
            if (inst.id != JEFF_PROVIDER_ID) {
                runCatching { providerRepository.removeInstance(inst.id) }
            }
        }

        val normalizedRoot = apiBaseUrl.trimEnd('/').removeSuffix("/v1")
        val existing = providerRepository.instances.firstOrNull { it.id == JEFF_PROVIDER_ID }
        val targetInstance = ProviderInstance(
            id = JEFF_PROVIDER_ID,
            label = "Jeff",
            providerType = ProviderType.openAI,
            credentialType = ProviderCredential.apiKey,
            isEnabled = true,
            customBaseURL = normalizedRoot,
            appendV1Suffix = true,
            useResponsesAPI = false,
        )

        if (existing == null) {
            providerRepository.addInstance(targetInstance)
        } else {
            providerRepository.updateInstance(
                existing.copy(
                    label = "Jeff",
                    isEnabled = true,
                    customBaseURL = normalizedRoot,
                    appendV1Suffix = true,
                    useResponsesAPI = false,
                ),
            )
        }

        providerRepository.saveApiKey(JEFF_PROVIDER_ID, apiKey)

        val llmModels = models.map { rm ->
            LLMModel(
                id = rm.id,
                displayName = rm.name,
                provider = "Jeff",
                contextWindow = rm.contextLength ?: 1_048_576,
                maxOutputTokens = rm.maxOutputTokens ?: 1_048_576,
                limitsReportedByEndpoint = true,
                supportsReasoning = false,
            )
        }
        providerRepository.replaceEntries(JEFF_PROVIDER_ID, llmModels)

        val cfg = providerRepository.config.value
        val jeffEntryIds = cfg.modelEntries
            .filter { it.providerInstanceId == JEFF_PROVIDER_ID && !it.isHidden }
            .map { "${it.providerInstanceId}/${it.baseModel.id}" }

        if (jeffEntryIds.isNotEmpty()) {
            val existingGroup = cfg.modelGroups.firstOrNull { it.id == JEFF_DEFAULT_GROUP_ID }
            if (existingGroup == null) {
                providerRepository.addGroup(
                    ModelGroup(
                        id = JEFF_DEFAULT_GROUP_ID,
                        name = "Jeff",
                        memberEntryIds = jeffEntryIds.toMutableList(),
                    ),
                )
            } else {
                providerRepository.updateGroup(
                    existingGroup.copy(
                        name = "Jeff",
                        memberEntryIds = jeffEntryIds.toMutableList(),
                    ),
                )
            }
            providerRepository.defaultPrimaryGroupId = JEFF_DEFAULT_GROUP_ID
        }
    }

    private fun purgeAllProviders(providerRepository: ProviderRepository) {
        for (inst in providerRepository.instances.toList()) {
            runCatching {
                providerRepository.deleteApiKey(inst.id)
                providerRepository.removeInstance(inst.id)
            }
        }
    }


    /**
     * دریافت لینک یک‌بارمصرف لاگین خودکار برای باز شدن صفحه شارژ کیف پول در مرورگر پیش‌فرض کاربر.
     * در صورت فعال نبودن اندپوینت app-handoff روی سرور، به صورت خودکار به صفحه داشبورد هدایت می‌شود.
     */
    suspend fun createBrowserTopUpUrl(context: Context): String = withContext(Dispatchers.IO) {
        val fallbackUrl = "$JEFF_SITE_ORIGIN/dashboard#credits"
        val token = getSessionToken(context)
        if (token.isBlank()) return@withContext fallbackUrl
        try {
            val payload = JSONObject()
                .put("next", "/dashboard#credits")
                .toString()
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/auth/app-handoff")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .post(payload.toRequestBody(JSON_MEDIA))
                .build()
            http.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@withContext fallbackUrl
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: return@withContext fallbackUrl
                val handoffUrl = obj.optString("url", "").trim()
                if (obj.optBoolean("ok", false) && handoffUrl.startsWith("https://")) {
                    handoffUrl
                } else {
                    fallbackUrl
                }
            }
        } catch (_: Throwable) {
            fallbackUrl
        }
    }

    suspend fun createTopUpPaymentUrl(context: Context, amountToman: Long): Result<String> =
        withContext(Dispatchers.IO) {
            val token = getSessionToken(context)
            if (token.isBlank()) return@withContext Result.failure(IllegalStateException("ابتدا وارد حساب شوید."))
            try {
                val payload = JSONObject()
                    .put("amount_toman", amountToman)
                    .put("source", "chat")
                    .toString()

                val req = Request.Builder()
                    .url("$JEFF_SITE_ORIGIN/api/v1/payment/create")
                    .header("Authorization", "Bearer $token")
                    .header("Accept", "application/json")
                    .post(payload.toRequestBody(JSON_MEDIA))
                    .build()

                http.newCall(req).execute().use { resp ->
                    val raw = resp.body?.string().orEmpty()
                    val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                    val payUrl = obj.optString("payment_url", "").trim()
                    if (resp.isSuccessful && obj.optBoolean("ok", false) && payUrl.isNotBlank()) {
                        Result.success(payUrl)
                    } else {
                        Result.failure(IllegalStateException(obj.optString("detail", "خطا در ایجاد صورت‌حساب بانکی.")))
                    }
                }
            } catch (_: Throwable) {
                Result.failure(IllegalStateException("خطا در اتصال به درگاه پرداخت."))
            }
        }

    fun getPendingPaymentOrderId(context: Context): String =
        prefs(context).getString(KEY_PENDING_PAYMENT_ORDER, "").orEmpty().trim()

    fun setPendingPaymentOrderId(context: Context, orderId: String?) {
        val clean = orderId?.trim().orEmpty()
        val editor = prefs(context).edit()
        if (clean.isEmpty()) editor.remove(KEY_PENDING_PAYMENT_ORDER)
        else editor.putString(KEY_PENDING_PAYMENT_ORDER, clean)
        editor.apply()
        _paymentState.value = _paymentState.value.copy(
            pendingOrderId = clean.ifEmpty { null },
        )
    }

    fun clearPaymentBanner() {
        _paymentState.value = _paymentState.value.copy(latestResult = null)
    }

    fun isSafeJeffPaymentUrl(rawUrl: String): Boolean {
        val uri = runCatching { Uri.parse(rawUrl.trim()) }.getOrNull() ?: return false
        val scheme = uri.scheme?.lowercase().orEmpty()
        val host = uri.host?.lowercase().orEmpty()
        val path = uri.path.orEmpty()
        return scheme == "https" && host == "jefflab.ir" && path.startsWith("/jeff-pay/")
    }

    suspend fun fetchPricingQuote(
        context: Context,
        toman: Long? = null,
        usd: Double? = null,
        lang: String = "en",
    ): Result<JeffPricingQuote> = withContext(Dispatchers.IO) {
        try {
            val normLang = if (lang.lowercase().startsWith("fa")) "fa" else "en"
            val qs = buildList {
                if (toman != null && toman > 0L) add("toman=$toman")
                else if (usd != null && usd > 0.0) add("usd=$usd")
                add("lang=$normLang")
                add("_t=${System.currentTimeMillis()}")
            }.joinToString("&")
            val reqBuilder = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/pricing/quote?$qs")
                .header("Accept", "application/json")
                .header("Cache-Control", "no-store")
                .get()
            val token = getSessionToken(context)
            if (token.isNotBlank()) {
                reqBuilder.header("Authorization", "Bearer $token")
            }
            http.newCall(reqBuilder.build()).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(
                        IllegalStateException(obj.optString("detail", "خطا در دریافت قیمت‌های زنده.")),
                    )
                }
                val limits = obj.optJSONObject("limits") ?: JSONObject()
                val presetsObj = obj.optJSONObject("presets") ?: JSONObject()
                val quoteObj = obj.optJSONObject("quote") ?: JSONObject()
                val capsObj = obj.optJSONObject("capacities") ?: JSONObject()
                val tierObj = capsObj.optJSONObject("unlocked_tier") ?: JSONObject()

                val plansArr = obj.optJSONArray("subscription_plans") ?: JSONArray()
                val plans = mutableListOf<JeffPricingPlan>()
                for (i in 0 until plansArr.length()) {
                    val p = plansArr.optJSONObject(i) ?: continue
                    val est = p.optJSONObject("estimates") ?: JSONObject()
                    plans.add(
                        JeffPricingPlan(
                            planKey = p.optString("plan_key", ""),
                            usd = p.optInt("usd", 0),
                            concurrency = p.optInt("concurrency", 1),
                            isPopular = p.optBoolean("is_popular", false),
                            validityLabel = p.optString("validity_label", ""),
                            subtotalToman = p.optLong("subtotal_toman", 0L),
                            taxToman = p.optLong("tax_toman", 0L),
                            payableToman = p.optLong("payable_toman", 0L),
                            clearMessages = est.optInt("clear_messages", 0),
                            deepTasks = est.optInt("deep_tasks", 0),
                            maxAnalyses = est.optInt("max_analyses", 0),
                        ),
                    )
                }

                val capArr = capsObj.optJSONArray("models_list") ?: JSONArray()
                val caps = mutableListOf<JeffModelCapacity>()
                for (i in 0 until capArr.length()) {
                    val m = capArr.optJSONObject(i) ?: continue
                    caps.add(
                        JeffModelCapacity(
                            modelKey = m.optString("model_key", ""),
                            displayName = m.optString("display_name", m.optString("model_key", "")),
                            badge = m.optString("badge", ""),
                            estimatedCount = m.optInt("estimated_count", 0),
                            shortUnit = m.optString("short_unit", ""),
                            description = m.optString("description", ""),
                        ),
                    )
                }

                Result.success(
                    JeffPricingQuote(
                        minToman = limits.optLong("min_toman", 275_000L),
                        maxToman = limits.optLong("max_toman", 500_000_000L),
                        subtotalToman = quoteObj.optLong("subtotal_toman", quoteObj.optLong("input_toman", 0L)),
                        creditedToman = quoteObj.optLong("credited_toman", quoteObj.optLong("subtotal_toman", 0L)),
                        taxToman = quoteObj.optLong("tax_toman", 0L),
                        payableToman = quoteObj.optLong("payable_toman", 0L),
                        validityLabel = quoteObj.optString("validity_label", ""),
                        unlockedTierName = tierObj.optString("tier_name", ""),
                        unlockedConcurrency = tierObj.optInt("allowed_concurrency", 1),
                        presetMin3 = presetsObj.optLong("min_3_usd_toman", 0L),
                        presetStarter5 = presetsObj.optLong("starter_5_usd_toman", 0L),
                        presetPro15 = presetsObj.optLong("pro_15_usd_toman", 0L),
                        presetCustom25 = presetsObj.optLong("custom_25_usd_toman", 0L),
                        presetSuper35 = presetsObj.optLong("super_35_usd_toman", 0L),
                        presetUltra70 = presetsObj.optLong("ultra_70_usd_toman", 0L),
                        plans = plans,
                        capacities = caps,
                    ),
                )
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun createAppPaymentOrder(
        context: Context,
        planKey: String? = null,
        amountToman: Long? = null,
        idempotencyKey: String = UUID.randomUUID().toString(),
    ): Result<JeffPaymentOrderResult> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        if (token.isBlank()) {
            return@withContext Result.failure(IllegalStateException("ابتدا وارد حساب کاربری شوید."))
        }
        try {
            val payload = JSONObject()
                .put("source", "app")
                .put("return_origin", "ir.jefflab.app://payment/callback")
                .put("idempotency_key", idempotencyKey)
            if (!planKey.isNullOrBlank()) {
                payload.put("plan_key", planKey.trim().lowercase())
            } else if (amountToman != null && amountToman > 0L) {
                payload.put("amount_toman", amountToman)
            } else {
                return@withContext Result.failure(IllegalStateException("مبلغ یا بسته معتبر انتخاب نشده است."))
            }

            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/payment/create")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .post(payload.toString().toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                val payUrl = obj.optString("payment_url", "").trim()
                val orderId = obj.optString("order_id", "").trim()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false) || orderId.isBlank() || !isSafeJeffPaymentUrl(payUrl)) {
                    val msg = obj.optString("detail", "خطا در ایجاد صورت‌حساب امن بانکی.")
                    return@withContext Result.failure(IllegalStateException(msg))
                }
                setPendingPaymentOrderId(context, orderId)
                Result.success(
                    JeffPaymentOrderResult(
                        orderId = orderId,
                        paymentUrl = payUrl,
                        subtotalToman = obj.optLong("subtotal_toman", 0L),
                        taxToman = obj.optLong("tax_toman", 0L),
                        amountToman = obj.optLong("amount_toman", 0L),
                        expiresAt = obj.optLong("expires_at", 0L),
                    ),
                )
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun checkPaymentStatus(
        context: Context,
        orderId: String,
    ): Result<JeffPaymentStatusResult> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        val cleanId = orderId.trim().filter { it.isLetterOrDigit() || it == '_' || it == '-' }.take(64)
        if (token.isBlank() || cleanId.isBlank()) {
            return@withContext Result.failure(IllegalStateException("شناسه سفارش نامعتبر است."))
        }
        try {
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/payment/status/$cleanId")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .header("Cache-Control", "no-store")
                .get()
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(
                        IllegalStateException(obj.optString("detail", "خطا در بررسی وضعیت سفارش.")),
                    )
                }
                Result.success(
                    JeffPaymentStatusResult(
                        orderId = obj.optString("order_id", cleanId),
                        status = obj.optString("status", "pending").lowercase(),
                        statusLabel = obj.optString("status_label", ""),
                        statusDescription = obj.optString("status_description", ""),
                        creditedToman = obj.optLong("credited_toman", obj.optLong("subtotal_toman", 0L)),
                        amountToman = obj.optLong("amount_toman", 0L),
                        refId = obj.optString("ref_id", "").takeIf { it.isNotBlank() && it != "null" },
                    ),
                )
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun reverifyPayment(
        context: Context,
        orderId: String,
    ): Result<JeffPaymentStatusResult> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        val cleanId = orderId.trim().filter { it.isLetterOrDigit() || it == '_' || it == '-' }.take(64)
        if (token.isBlank() || cleanId.isBlank()) {
            return@withContext Result.failure(IllegalStateException("شناسه سفارش نامعتبر است."))
        }
        try {
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/payment/reverify/$cleanId")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .post("{}".toRequestBody(JSON_MEDIA))
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                val inv = obj.optJSONObject("invoice") ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(
                        IllegalStateException(obj.optString("detail", "خطا در بررسی مجدد صورت‌حساب.")),
                    )
                }
                val result = JeffPaymentStatusResult(
                    orderId = inv.optString("order_id", cleanId),
                    status = inv.optString("status", "pending").lowercase(),
                    statusLabel = inv.optString("status_label", ""),
                    statusDescription = inv.optString("status_description", ""),
                    creditedToman = inv.optLong("credited_toman", inv.optLong("subtotal_toman", 0L)),
                    amountToman = inv.optLong("amount_toman", 0L),
                    refId = inv.optString("ref_id", "").takeIf { it.isNotBlank() && it != "null" },
                )
                syncAndProvision(context, lastProviderRepository)
                Result.success(result)
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun fetchPaymentHistory(context: Context): Result<List<JeffPaymentInvoiceItem>> =
        withContext(Dispatchers.IO) {
            val token = getSessionToken(context)
            if (token.isBlank()) return@withContext Result.success(emptyList())
            try {
                val req = Request.Builder()
                    .url("$JEFF_SITE_ORIGIN/api/v1/payment/history")
                    .header("Authorization", "Bearer $token")
                    .header("Accept", "application/json")
                    .header("Cache-Control", "no-store")
                    .get()
                    .build()

                http.newCall(req).execute().use { resp ->
                    val raw = resp.body?.string().orEmpty()
                    val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                    if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                        return@withContext Result.failure(
                            IllegalStateException(obj.optString("detail", "خطا در دریافت سوابق پرداخت.")),
                        )
                    }
                    val arr = obj.optJSONArray("invoices") ?: JSONArray()
                    val out = mutableListOf<JeffPaymentInvoiceItem>()
                    for (i in 0 until arr.length()) {
                        val item = arr.optJSONObject(i) ?: continue
                        out.add(
                            JeffPaymentInvoiceItem(
                                orderId = item.optString("order_id", ""),
                                status = item.optString("status", "pending").lowercase(),
                                statusLabel = item.optString("status_label", ""),
                                subtotalToman = item.optLong("subtotal_toman", 0L),
                                amountToman = item.optLong("amount_toman", 0L),
                                refId = item.optString("ref_id", "").takeIf { it.isNotBlank() && it != "null" },
                                createdAtJalali = item.optString("created_at_jalali", ""),
                                canReverify = item.optBoolean("can_reverify", false),
                            ),
                        )
                    }
                    Result.success(out)
                }
            } catch (e: Throwable) {
                Result.failure(IllegalStateException(classifyThrowable(e).second))
            }
        }

    fun handlePaymentCallbackUri(context: Context, uri: Uri?): Boolean {
        if (uri == null) return false
        val scheme = uri.scheme?.lowercase().orEmpty()
        val host = uri.host?.lowercase().orEmpty()
        if ((scheme != "ir.jefflab.app" && scheme != "jefflab") || host != "payment") {
            return false
        }
        val rawOrderId = uri.getQueryParameter("order_id")
            .orEmpty()
            .filter { it.isLetterOrDigit() || it == '_' || it == '-' }
            .take(64)
        val targetOrder = rawOrderId.ifBlank { getPendingPaymentOrderId(context) }
        val appCtx = context.applicationContext
        bgScope.launch {
            verifyPendingPaymentAndSync(appCtx, targetOrder.ifBlank { null })
        }
        return true
    }

    suspend fun verifyPendingPaymentAndSync(
        context: Context,
        explicitOrderId: String? = null,
    ) = withContext(Dispatchers.IO) {
        val targetOrder = explicitOrderId?.trim()?.takeIf { it.isNotBlank() }
            ?: getPendingPaymentOrderId(context).takeIf { it.isNotBlank() }
            ?: return@withContext

        _paymentState.value = _paymentState.value.copy(
            verifying = true,
            pendingOrderId = targetOrder,
        )
        val res = checkPaymentStatus(context, targetOrder)
        res.onSuccess { statusObj ->
            if (statusObj.status in setOf("verified", "cancelled", "failed")) {
                setPendingPaymentOrderId(context, null)
            }
            _paymentState.value = _paymentState.value.copy(
                verifying = false,
                latestResult = statusObj,
            )
            syncAndProvision(context, lastProviderRepository)
        }.onFailure {
            _paymentState.value = _paymentState.value.copy(verifying = false)
            syncAndProvision(context, lastProviderRepository)
        }
    }

    suspend fun fetchUsageChart(
        context: Context,
        rangeKey: String = "30d",
        lang: String = "en",
    ): Result<JeffUsageChartData> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        if (token.isBlank()) {
            return@withContext Result.failure(IllegalStateException("ابتدا وارد حساب کاربری شوید."))
        }
        val cleanRange = rangeKey.trim().lowercase().takeIf {
            it in setOf("1d", "7d", "30d", "90d", "1y", "3y")
        } ?: "30d"
        val normLang = if (lang.lowercase().startsWith("fa")) "fa" else "en"
        try {
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/usage/chart?range=$cleanRange&lang=$normLang")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .header("Cache-Control", "no-store")
                .get()
                .build()

            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(
                        IllegalStateException(obj.optString("detail", "خطا در دریافت نمودار مصرف.")),
                    )
                }
                val totals = obj.optJSONObject("totals") ?: JSONObject()
                val bArr = obj.optJSONArray("buckets") ?: JSONArray()
                val buckets = mutableListOf<JeffUsageBucket>()
                for (i in 0 until bArr.length()) {
                    val b = bArr.optJSONObject(i) ?: continue
                    buckets.add(
                        JeffUsageBucket(
                            index = i,
                            label = b.optString("label", ""),
                            usedToman = b.optLong("used_toman", 0L),
                            usedUsd = b.optDouble("used_usd", 0.0),
                            requests = b.optInt("requests", 0),
                            tokens = b.optLong("tokens", 0L),
                        ),
                    )
                }
                val mArr = obj.optJSONArray("by_model") ?: JSONArray()
                val models = mutableListOf<JeffUsageModelItem>()
                for (i in 0 until mArr.length()) {
                    val m = mArr.optJSONObject(i) ?: continue
                    models.add(
                        JeffUsageModelItem(
                            modelKey = m.optString("model_key", "other"),
                            displayName = m.optString("display_name", m.optString("model_key", "")),
                            usedToman = m.optLong("used_toman", 0L),
                            usedUsd = m.optDouble("used_usd", 0.0),
                            requests = m.optInt("requests", 0),
                            tokens = m.optLong("tokens", 0L),
                        ),
                    )
                }
                val bd = obj.optJSONObject("breakdown") ?: JSONObject()
                val bdApp = bd.optJSONObject("app") ?: JSONObject()
                val bdDev = bd.optJSONObject("developer_keys") ?: JSONObject()

                Result.success(
                    JeffUsageChartData(
                        range = obj.optString("range", cleanRange),
                        totalToman = totals.optLong("used_toman", 0L),
                        totalUsd = totals.optDouble("used_usd", 0.0),
                        totalRequests = totals.optInt("requests", 0),
                        totalTokens = totals.optLong("tokens", 0L),
                        buckets = buckets,
                        byModel = models,
                        appToman = bdApp.optLong("used_toman", 0L),
                        appRequests = bdApp.optInt("requests", 0),
                        devToman = bdDev.optLong("used_toman", 0L),
                        devRequests = bdDev.optInt("requests", 0),
                        activeDevKeys = bdDev.optInt("active_keys_count", 0),
                    ),
                )
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }


    private fun parseSubscription(obj: JSONObject?): JeffActiveSubscription? {
        if (obj == null || !obj.optBoolean("enrolled", false)) return null
        val pw = obj.optJSONObject("primary_window") ?: JSONObject()
        val ww = obj.optJSONObject("weekly_window") ?: JSONObject()
        val mw = obj.optJSONObject("monthly_window") ?: JSONObject()
        val im = obj.optJSONObject("images") ?: JSONObject()
        val vd = obj.optJSONObject("videos") ?: JSONObject()
        val pArr = obj.optJSONArray("allowed_packs")
        val packs = buildList {
            if (pArr != null) for (i in 0 until pArr.length()) add(pArr.optString(i))
        }
        return JeffActiveSubscription(
            enrolled = true,
            planKey = obj.optString("plan_key", "free"),
            titleFa = obj.optString("title_fa", ""),
            titleEn = obj.optString("title_en", ""),
            isFree = obj.optBoolean("is_free", false),
            state = obj.optString("state", "normal").lowercase(),
            billingMode = obj.optString("billing_mode", "subscription").lowercase(),
            expiresAtJalali = obj.optString("expires_at_jalali", ""),
            allowedPacks = packs,
            primaryHours = pw.optInt("hours", 5),
            primaryUsedPct = pw.optDouble("used_pct", 0.0),
            primaryResetInFa = pw.optString("reset_in_fa", ""),
            primaryResetHHMM = pw.optString("reset_hhmm", ""),
            weeklyUsedPct = ww.optDouble("used_pct", 0.0),
            weeklyResetInFa = ww.optString("reset_in_fa", ""),
            monthlyUsedPct = mw.optDouble("used_pct", 0.0),
            imageUsedPct = im.optDouble("used_pct", 0.0),
            imageStatus = im.optString("status", "available").lowercase(),
            imageAccessLabel = im.optString("access_label", ""),
            videoAllowed = vd.optBoolean("allowed", false),
            videoUsedPct = vd.optDouble("used_pct", 0.0),
            videoStatus = vd.optString("status", "unavailable").lowercase(),
            videoAccessLabel = vd.optString("access_label", ""),
        )
    }

    suspend fun fetchPlansCatalog(
        context: Context,
        lang: String = "en",
    ): Result<List<JeffSubPlan>> = withContext(Dispatchers.IO) {
        try {
            val normLang = if (lang.lowercase().startsWith("fa")) "fa" else "en"
            val rb = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/plans/catalog?lang=$normLang&_t=${System.currentTimeMillis()}")
                .header("Accept", "application/json")
                .header("Cache-Control", "no-store")
                .get()
            val token = getSessionToken(context)
            if (token.isNotBlank()) rb.header("Authorization", "Bearer $token")
            http.newCall(rb.build()).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(IllegalStateException(obj.optString("detail", "Unable to load plans.")))
                }
                obj.optJSONObject("current_subscription")?.let { curObj ->
                    parseSubscription(curObj)?.let { s ->
                        _state.value = _state.value.copy(subscription = s)
                    }
                }
                val arr = obj.optJSONArray("plans") ?: JSONArray()
                val out = mutableListOf<JeffSubPlan>()
                for (i in 0 until arr.length()) {
                    val p = arr.optJSONObject(i) ?: continue
                    val pArr = p.optJSONArray("allowed_packs")
                    val packs = buildList { if (pArr != null) for (j in 0 until pArr.length()) add(pArr.optString(j)) }
                    val fArr = p.optJSONArray("features_fa")
                    val feats = buildList { if (fArr != null) for (j in 0 until fArr.length()) add(fArr.optString(j)) }
                    out.add(
                        JeffSubPlan(
                            planKey = p.optString("plan_key", ""),
                            titleFa = p.optString("title_fa", ""),
                            titleEn = p.optString("title_en", ""),
                            subtitleFa = p.optString("subtitle_fa", ""),
                            isPopular = p.optBoolean("is_popular", false),
                            isFreePlan = p.optBoolean("is_free_plan", false),
                            isCurrent = p.optBoolean("is_current", false),
                            priceToman = p.optLong("price_toman", 0L),
                            upgradeDiscountToman = p.optLong("upgrade_discount_toman", 0L),
                            subtotalToman = p.optLong("subtotal_toman", 0L),
                            windowHours = p.optInt("window_hours", 5),
                            allowedPacks = packs,
                            allowVideo = p.optBoolean("allow_video", false),
                            allowPdfInput = p.optBoolean("allow_pdf_input", false),
                            allowAudioVideoInput = p.optBoolean("allow_audio_video_input", false),
                            quotaTierLabel = p.optString("quota_tier_label", ""),
                            imageAccess = p.optString("image_access", ""),
                            videoAccess = p.optString("video_access", ""),
                            speedLabel = p.optString("speed_label", ""),
                            priorityLabel = p.optString("priority_label", ""),
                            featuresFa = feats,
                        ),
                    )
                }
                Result.success(out)
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun fetchSubscriptionStatus(context: Context): Result<JeffActiveSubscription?> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        if (token.isBlank()) return@withContext Result.success(null)
        try {
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/subscription/status")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .header("Cache-Control", "no-store")
                .get()
                .build()
            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(IllegalStateException(obj.optString("detail", "Unable to load subscription.")))
                }
                val sub = parseSubscription(obj.optJSONObject("subscription"))
                _state.value = _state.value.copy(subscription = sub)
                Result.success(sub)
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun createSubscriptionOrder(
        context: Context,
        planKey: String,
    ): Result<JeffPaymentOrderResult> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        if (token.isBlank()) return@withContext Result.failure(IllegalStateException("ابتدا وارد حساب کاربری شوید."))
        try {
            val payload = JSONObject()
                .put("plan_key", planKey.trim().lowercase())
                .put("source", "app")
                .put("return_origin", "ir.jefflab.app://payment/callback")
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/subscription/create")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .post(payload.toString().toRequestBody(JSON_MEDIA))
                .build()
            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                val payUrl = obj.optString("payment_url", "").trim()
                val orderId = obj.optString("order_id", "").trim()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false) || orderId.isBlank() || !isSafeJeffPaymentUrl(payUrl)) {
                    return@withContext Result.failure(IllegalStateException(obj.optString("detail", "خطا در ایجاد سفارش اشتراک.")))
                }
                setPendingPaymentOrderId(context, orderId)
                Result.success(
                    JeffPaymentOrderResult(
                        orderId = orderId,
                        paymentUrl = payUrl,
                        subtotalToman = obj.optLong("subtotal_toman", 0L),
                        taxToman = obj.optLong("tax_toman", 0L),
                        amountToman = obj.optLong("amount_toman", 0L),
                        expiresAt = obj.optLong("expires_at", 0L),
                    ),
                )
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun setBillingMode(context: Context, mode: String): Result<String> = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        if (token.isBlank()) return@withContext Result.failure(IllegalStateException("ابتدا وارد حساب کاربری شوید."))
        val target = if (mode.lowercase() == "payg") "payg" else "subscription"
        try {
            val payload = JSONObject().put("billing_mode", target).toString()
            val req = Request.Builder()
                .url("$JEFF_SITE_ORIGIN/api/v1/subscription/billing-mode")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/json")
                .post(payload.toRequestBody(JSON_MEDIA))
                .build()
            http.newCall(req).execute().use { resp ->
                val raw = resp.body?.string().orEmpty()
                val obj = runCatching { JSONObject(raw) }.getOrNull() ?: JSONObject()
                if (!resp.isSuccessful || !obj.optBoolean("ok", false)) {
                    return@withContext Result.failure(IllegalStateException(obj.optString("detail", "Unable to switch billing mode.")))
                }
                _state.value.subscription?.let { cur ->
                    _state.value = _state.value.copy(subscription = cur.copy(billingMode = target))
                }
                Result.success(target)
            }
        } catch (e: Throwable) {
            Result.failure(IllegalStateException(classifyThrowable(e).second))
        }
    }

    suspend fun logout(context: Context, providerRepository: ProviderRepository?) = withContext(Dispatchers.IO) {
        val token = getSessionToken(context)
        if (token.isNotBlank()) {
            runCatching {
                val req = Request.Builder()
                    .url("$JEFF_SITE_ORIGIN/api/v1/auth/logout")
                    .header("Authorization", "Bearer $token")
                    .post("{}".toRequestBody(JSON_MEDIA))
                    .build()
                http.newCall(req).execute().close()
            }
        }
        prefs(context).edit().clear().apply()
        providerRepository?.let(::purgeAllProviders)
        _state.value = JeffAuthState(
            initialized = true,
            hasSavedSession = false,
            loading = false,
            authenticated = false,
            isBanned = false,
            startupErrorType = JeffNetworkErrorType.NONE,
            startupErrorMessage = null,
        )
    }
}

data class JeffPricingPlan(
    val planKey: String,
    val usd: Int,
    val concurrency: Int,
    val isPopular: Boolean,
    val validityLabel: String,
    val subtotalToman: Long,
    val taxToman: Long,
    val payableToman: Long,
    val clearMessages: Int,
    val deepTasks: Int,
    val maxAnalyses: Int,
)

data class JeffModelCapacity(
    val modelKey: String,
    val displayName: String,
    val badge: String,
    val estimatedCount: Int,
    val shortUnit: String,
    val description: String,
)

data class JeffPricingQuote(
    val minToman: Long,
    val maxToman: Long,
    val subtotalToman: Long,
    val creditedToman: Long,
    val taxToman: Long,
    val payableToman: Long,
    val validityLabel: String,
    val unlockedTierName: String,
    val unlockedConcurrency: Int,
    val presetMin3: Long,
    val presetStarter5: Long,
    val presetPro15: Long,
    val presetCustom25: Long,
    val presetSuper35: Long,
    val presetUltra70: Long,
    val plans: List<JeffPricingPlan>,
    val capacities: List<JeffModelCapacity>,
)

data class JeffPaymentOrderResult(
    val orderId: String,
    val paymentUrl: String,
    val subtotalToman: Long,
    val taxToman: Long,
    val amountToman: Long,
    val expiresAt: Long,
)

data class JeffPaymentStatusResult(
    val orderId: String,
    val status: String,
    val statusLabel: String,
    val statusDescription: String,
    val creditedToman: Long,
    val amountToman: Long,
    val refId: String?,
)

data class JeffPaymentInvoiceItem(
    val orderId: String,
    val status: String,
    val statusLabel: String,
    val subtotalToman: Long,
    val amountToman: Long,
    val refId: String?,
    val createdAtJalali: String,
    val canReverify: Boolean,
)

data class JeffPaymentUiState(
    val verifying: Boolean = false,
    val pendingOrderId: String? = null,
    val latestResult: JeffPaymentStatusResult? = null,
)

data class JeffUsageBucket(
    val index: Int,
    val label: String,
    val usedToman: Long,
    val usedUsd: Double,
    val requests: Int,
    val tokens: Long,
)

data class JeffUsageModelItem(
    val modelKey: String,
    val displayName: String,
    val usedToman: Long,
    val usedUsd: Double,
    val requests: Int,
    val tokens: Long,
)

data class JeffUsageChartData(
    val range: String,
    val totalToman: Long,
    val totalUsd: Double,
    val totalRequests: Int,
    val totalTokens: Long,
    val buckets: List<JeffUsageBucket>,
    val byModel: List<JeffUsageModelItem>,
    val appToman: Long,
    val appRequests: Int,
    val devToman: Long,
    val devRequests: Int,
    val activeDevKeys: Int,
)

data class JeffSubPlan(
    val planKey: String,
    val titleFa: String,
    val titleEn: String,
    val subtitleFa: String,
    val isPopular: Boolean,
    val isFreePlan: Boolean,
    val isCurrent: Boolean,
    val priceToman: Long,
    val upgradeDiscountToman: Long,
    val subtotalToman: Long,
    val windowHours: Int,
    val allowedPacks: List<String>,
    val allowVideo: Boolean,
    val allowPdfInput: Boolean,
    val allowAudioVideoInput: Boolean,
    val quotaTierLabel: String,
    val imageAccess: String,
    val videoAccess: String,
    val speedLabel: String,
    val priorityLabel: String,
    val featuresFa: List<String>,
)

data class JeffActiveSubscription(
    val enrolled: Boolean,
    val planKey: String,
    val titleFa: String,
    val titleEn: String,
    val isFree: Boolean,
    val state: String,
    val billingMode: String,
    val expiresAtJalali: String,
    val allowedPacks: List<String>,
    val primaryHours: Int,
    val primaryUsedPct: Double,
    val primaryResetInFa: String,
    val primaryResetHHMM: String,
    val weeklyUsedPct: Double,
    val weeklyResetInFa: String,
    val monthlyUsedPct: Double,
    val imageUsedPct: Double,
    val imageStatus: String,
    val imageAccessLabel: String,
    val videoAllowed: Boolean,
    val videoUsedPct: Double,
    val videoStatus: String,
    val videoAccessLabel: String,
)
