package com.satria.play

import android.content.Context
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import java.net.NetworkInterface

/**
 * Multi-layered Android native network security guard that detects:
 * 1. Active VPN / local VpnService capture tunnels (e.g. Reqable standalone capture,
 *    HTTP Canary, PCAPdroid, WireGuard, OpenVPN, Clash) via ConnectivityManager
 *    TRANSPORT_VPN and active kernel tunnel interfaces (tun/ppp/wg/utun/ipsec).
 * 2. Active HTTP/HTTPS/SOCKS/PAC proxies (Wi-Fi proxy, Reqable proxy, Charles,
 *    Proxyman, HTTP Toolkit) via ConnectivityManager.defaultProxy, JVM proxy
 *    properties, and Settings.Global.HTTP_PROXY.
 */
class NetworkSecurityGuard(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var defaultCallback: ConnectivityManager.NetworkCallback? = null
    private var vpnCallback: ConnectivityManager.NetworkCallback? = null
    private var listener: ((Map<String, Any>) -> Unit)? = null
    private var lastSignature: String? = null

    fun inspect(): Map<String, Any> {
        val vpnDetails = detectVpnSignals()
        val proxyDetails = detectProxySignals()
        val vpnDetected = vpnDetails.isNotEmpty()
        val proxyDetected = proxyDetails.isNotEmpty()
        val blocked = vpnDetected || proxyDetected

        return mapOf(
            "isBlocked" to blocked,
            "isVpnDetected" to vpnDetected,
            "isProxyDetected" to proxyDetected,
            "vpnDetail" to vpnDetails.joinToString(", "),
            "proxyDetail" to proxyDetails.joinToString(", ")
        )
    }

    fun startMonitoring(onChanged: (Map<String, Any>) -> Unit) {
        stopMonitoring()
        listener = onChanged

        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        if (cm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val defCb = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) = scheduleNotify()
                override fun onLost(network: Network) = scheduleNotify()
                override fun onCapabilitiesChanged(
                    network: Network,
                    networkCapabilities: NetworkCapabilities
                ) = scheduleNotify()
                override fun onLinkPropertiesChanged(
                    network: Network,
                    linkProperties: LinkProperties
                ) = scheduleNotify()
            }
            try {
                cm.registerDefaultNetworkCallback(defCb)
                defaultCallback = defCb
            } catch (_: Exception) {
            }

            val vpnReq = NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_VPN)
                .removeCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
                .build()
            val vCb = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) = scheduleNotify()
                override fun onLost(network: Network) = scheduleNotify()
                override fun onCapabilitiesChanged(
                    network: Network,
                    networkCapabilities: NetworkCapabilities
                ) = scheduleNotify()
            }
            try {
                cm.registerNetworkCallback(vpnReq, vCb)
                vpnCallback = vCb
            } catch (_: Exception) {
            }
        }

        notifyIfChanged(force = true)
    }

    fun stopMonitoring() {
        mainHandler.removeCallbacksAndMessages(null)
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        if (cm != null) {
            defaultCallback?.let {
                try {
                    cm.unregisterNetworkCallback(it)
                } catch (_: Exception) {
                }
            }
            vpnCallback?.let {
                try {
                    cm.unregisterNetworkCallback(it)
                } catch (_: Exception) {
                }
            }
        }
        defaultCallback = null
        vpnCallback = null
        listener = null
    }

    fun notifyIfChanged(force: Boolean = false) {
        val status = inspect()
        val sig = "${status["isBlocked"]}|${status["isVpnDetected"]}|${status["isProxyDetected"]}|${status["vpnDetail"]}|${status["proxyDetail"]}"
        if (!force && sig == lastSignature) return
        lastSignature = sig
        mainHandler.post {
            listener?.invoke(status)
        }
    }

    private fun scheduleNotify() {
        mainHandler.removeCallbacksAndMessages(null)
        mainHandler.postDelayed({ notifyIfChanged(force = false) }, 120L)
    }

    private fun detectVpnSignals(): List<String> {
        val signals = LinkedHashSet<String>()
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        if (cm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val active = cm.activeNetwork
                if (active != null) {
                    val caps = cm.getNetworkCapabilities(active)
                    if (caps?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true) {
                        signals.add("TRANSPORT_VPN")
                    }
                }
            } catch (_: Exception) {
            }
            try {
                @Suppress("DEPRECATION")
                val networks = cm.allNetworks
                for (net in networks) {
                    val caps = cm.getNetworkCapabilities(net)
                    if (caps?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true) {
                        signals.add("TRANSPORT_VPN")
                        break
                    }
                }
            } catch (_: Exception) {
            }
        }

        try {
            val ifaces = NetworkInterface.getNetworkInterfaces()
            if (ifaces != null) {
                while (ifaces.hasMoreElements()) {
                    val iface = ifaces.nextElement()
                    if (!iface.isUp || iface.isLoopback) continue
                    val name = iface.name?.lowercase()?.trim() ?: continue
                    val isTunnel = name.startsWith("tun") ||
                        name.startsWith("ppp") ||
                        name.startsWith("pptp") ||
                        name.startsWith("wg") ||
                        name.startsWith("utun") ||
                        name.startsWith("ipsec") ||
                        name.startsWith("l2tp") ||
                        name.startsWith("tailscale")
                    if (isTunnel) {
                        signals.add("iface:$name")
                    }
                }
            }
        } catch (_: Exception) {
        }

        return signals.toList()
    }

    private fun detectProxySignals(): List<String> {
        val signals = LinkedHashSet<String>()

        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        if (cm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val defaultProxy = cm.defaultProxy
                if (defaultProxy != null) {
                    val host = defaultProxy.host?.trim().orEmpty()
                    val port = defaultProxy.port
                    val pac = defaultProxy.pacFileUrl
                    if (host.isNotEmpty() && port > 0) {
                        signals.add("$host:$port")
                    } else if (pac != null && pac != Uri.EMPTY && pac.toString().isNotBlank()) {
                        signals.add("pac:${pac.host ?: "configured"}")
                    }
                }
            } catch (_: Exception) {
            }
        }

        val propPairs = listOf(
            "http.proxyHost" to "http.proxyPort",
            "https.proxyHost" to "https.proxyPort",
            "socksProxyHost" to "socksProxyPort"
        )
        for ((hostKey, portKey) in propPairs) {
            val host = System.getProperty(hostKey)?.trim().orEmpty()
            if (host.isNotEmpty()) {
                val port = System.getProperty(portKey)?.trim().orEmpty()
                signals.add(if (port.isNotEmpty()) "$host:$port" else host)
            }
        }

        try {
            val globalProxy = Settings.Global.getString(
                context.contentResolver,
                Settings.Global.HTTP_PROXY
            )?.trim().orEmpty()
            if (globalProxy.isNotEmpty() &&
                globalProxy != ":0" &&
                !globalProxy.equals("null", ignoreCase = true)
            ) {
                signals.add("global:$globalProxy")
            }
        } catch (_: Exception) {
        }

        return signals.toList()
    }
}
