package com.jacolee.goldenmountain.spatial.data

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import com.jacolee.goldenmountain.spatial.model.QuotaSnapshot
import com.jacolee.goldenmountain.spatial.model.TelemetrySourceMode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.net.HttpURLConnection
import java.net.URL
import kotlin.coroutines.coroutineContext

/**
 * Discovered macOS GoldenMountainToken bridge running `tools/pico-bridge-server.py`.
 */
data class DiscoveredMacBridge(
    val serviceName: String,
    val host: String,
    val port: Int,
    val fingerprint: String? = null
)

@Serializable
data class PairingSession(
    val bridgeBaseUrl: String,
    val bearerToken: String,
    val macDisplayName: String,
    val tlsFingerprintSha256: String? = null,
    val relayRoomId: String? = null
)

@Serializable
data class PairConfirmResponse(
    val ok: Boolean,
    val token: String = "",
    val macName: String = "",
    val relayRoomId: String? = null,
    val error: String? = null
)

/**
 * Ready-to-wire one-click Mac Bridge client (LAN mDNS discovery + 6-digit PIN pairing).
 * Never transfers agent OAuth tokens or API keys to the headset; only receives sanitized [QuotaSnapshot].
 *
 * v1 keeps DEMO mode active by default per project plan.
 */
class MacBridgeClient(
    private val context: Context? = null,
    private val json: Json = Json { ignoreUnknownKeys = true; isLenient = true }
) {
    companion object {
        const val MDNS_SERVICE_TYPE = "_goldenmountain._tcp."
    }

    private val _discovered = MutableStateFlow<List<DiscoveredMacBridge>>(emptyList())
    val discovered: StateFlow<List<DiscoveredMacBridge>> = _discovered.asStateFlow()

    private val _pairingState = MutableStateFlow<PairingSession?>(null)
    val pairingState: StateFlow<PairingSession?> = _pairingState.asStateFlow()

    private var discoveryListener: NsdManager.DiscoveryListener? = null

    fun startDiscovery() {
        val ctx = context ?: return
        val nsd = ctx.getSystemService(Context.NSD_SERVICE) as? NsdManager ?: return
        stopDiscovery()

        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(regType: String) = Unit
            override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) = Unit
            override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) = Unit
            override fun onDiscoveryStopped(serviceType: String) = Unit

            override fun onServiceFound(serviceInfo: NsdServiceInfo) {
                if (!serviceInfo.serviceType.contains("goldenmountain")) return
                @Suppress("DEPRECATION")
                nsd.resolveService(serviceInfo, object : NsdManager.ResolveListener {
                    override fun onResolveFailed(info: NsdServiceInfo, errorCode: Int) = Unit
                    override fun onServiceResolved(info: NsdServiceInfo) {
                        val host = info.host?.hostAddress ?: return
                        val entry = DiscoveredMacBridge(
                            serviceName = info.serviceName,
                            host = host,
                            port = info.port
                        )
                        val next = (_discovered.value.filterNot { it.host == host && it.port == info.port } + entry)
                        _discovered.value = next
                    }
                })
            }

            override fun onServiceLost(serviceInfo: NsdServiceInfo) {
                _discovered.value = _discovered.value.filterNot { it.serviceName == serviceInfo.serviceName }
            }
        }
        discoveryListener = listener
        runCatching {
            nsd.discoverServices(MDNS_SERVICE_TYPE, NsdManager.PROTOCOL_DNS_SD, listener)
        }
    }

    fun stopDiscovery() {
        val ctx = context ?: return
        val listener = discoveryListener ?: return
        val nsd = ctx.getSystemService(Context.NSD_SERVICE) as? NsdManager ?: return
        runCatching { nsd.stopServiceDiscovery(listener) }
        discoveryListener = null
    }

    suspend fun confirmPairing(baseUrl: String, pinCode: String, deviceName: String = "PICO Space Pro"): Result<PairingSession> =
        withContext(Dispatchers.IO) {
            runCatching {
                val url = URL("${baseUrl.trimEnd('/')}/api/v1/pair/confirm")
                val conn = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 4_000
                    readTimeout = 4_000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                }
                val body = """{"pin":"${pinCode.trim()}","deviceName":"$deviceName"}"""
                conn.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
                val text = conn.inputStream.bufferedReader().use { it.readText() }
                val parsed = json.decodeFromString(PairConfirmResponse.serializer(), text)
                check(parsed.ok && parsed.token.isNotBlank()) { parsed.error ?: "pairing_rejected" }
                PairingSession(
                    bridgeBaseUrl = baseUrl.trimEnd('/'),
                    bearerToken = parsed.token,
                    macDisplayName = parsed.macName.ifBlank { "Mac Bridge" },
                    relayRoomId = parsed.relayRoomId
                ).also { _pairingState.value = it }
            }
        }

    fun asDataSource(session: PairingSession): QuotaDataSource = object : QuotaDataSource {
        override val mode: TelemetrySourceMode = TelemetrySourceMode.LAN_BRIDGE

        override fun snapshots(pollIntervalMs: Long): Flow<QuotaSnapshot> = flow {
            while (coroutineContext.isActive) {
                val snapshot = fetchSnapshot(session)
                emit(snapshot)
                delay(pollIntervalMs.coerceAtLeast(3_000L))
            }
        }
    }

    private suspend fun fetchSnapshot(session: PairingSession): QuotaSnapshot = withContext(Dispatchers.IO) {
        runCatching {
            val url = URL("${session.bridgeBaseUrl}/api/v1/snapshot")
            val conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 4_000
                readTimeout = 4_000
                setRequestProperty("Authorization", "Bearer ${session.bearerToken}")
            }
            val code = conn.responseCode
            check(code in 200..299) { "http_$code" }
            val text = conn.inputStream.bufferedReader().use { it.readText() }
            json.decodeFromString(QuotaSnapshot.serializer(), text)
        }.getOrElse { err ->
            QuotaSnapshot.emptyInvalid("lan_bridge", err.message ?: "bridge_unreachable")
        }
    }

    fun disconnect() {
        _pairingState.value = null
    }
}
