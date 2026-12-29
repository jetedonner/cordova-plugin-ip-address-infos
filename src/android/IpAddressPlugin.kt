package ch.kimhauser.cordova.plugins.ipaddressinfos

import org.apache.cordova.CallbackContext
import org.apache.cordova.CordovaPlugin
import org.json.JSONObject
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.NetworkInterface
import java.util.Collections

class IpAddressPlugin : CordovaPlugin() {

    private data class AddressInfo(
        val ipv4: String?,
        val ipv6: String?,
        val iface: String?
    )

    private data class AddressInfos(
        val wlanAddresses: List<AddressInfo>?,
        val isHotspot: Boolean?,
        val hotspotAddresses: AddressInfo?
    )

    override fun execute(
        action: String,
        args: org.json.JSONArray,
        callbackContext: CallbackContext
    ): Boolean {
        if (action == "getIpAddress") {
            cordova.threadPool.execute {
                try {
                    val infos = findLocalAddresses()
                    val result = JSONObject().apply {
                        if(infos.wlanAddresses != null){
                            put("wlanAddresses", infos.wlanAddresses.map { addr ->
                                JSONObject().apply {
                                    put("interface", addr.iface ?: JSONObject.NULL)
                                    put("ipv4", addr.ipv4 ?: JSONObject.NULL)
                                    put("ipv6", addr.ipv6 ?: JSONObject.NULL)
                                }
                            })
                        }
                        if(infos.hotspotAddresses != null){
                            put("hotspotAddresses", infos.hotspotAddresses.run {  //block } { addr ->
                                JSONObject().apply {
                                    put("interface", infos.hotspotAddresses.iface ?: JSONObject.NULL)
                                    put("ipv4", infos.hotspotAddresses.ipv4 ?: JSONObject.NULL)
                                    put("ipv6", infos.hotspotAddresses.ipv6 ?: JSONObject.NULL)
                                }
                            })
                        }
                    }
                    callbackContext.success(result)
                } catch (e: Exception) {
                    callbackContext.error("Failed to read IP address: ${e.message}")
                }
            }
            return true
        }
        return false
    }

    private fun isHotspotInterfaceName(name: String): Boolean {
        val lower = name.lowercase()
        return lower.startsWith("ap") ||
            lower.startsWith("softap") ||
            lower.startsWith("swlan") ||
            lower.startsWith("wlan1") ||
            lower.startsWith("rndis") ||
            lower.startsWith("usb")
    }

    private fun findLocalAddresses(): AddressInfos { 
        var isHotspot = false
        val wlanAddressInfos = mutableListOf<AddressInfo>()
        var hotspotAddr: AddressInfo? = null

        var hotspotIpv4: String? = null
        var hotspotIpv6: String? = null
        var hotspotIface: String? = null

        val interfaces = Collections.list(NetworkInterface.getNetworkInterfaces())
        for (intf in interfaces) {
            if (!intf.isUp || intf.isLoopback) continue

            if(!isHotspot){
                isHotspot = isHotspotInterfaceName(intf.name)
            }

            var intfIpv4: String? = null
            var intfIpv6: String? = null

            val addresses = Collections.list(intf.inetAddresses)
            for (addr in addresses) {
                // if (addr.isLoopbackAddress) continue

                when (addr) {
                    is Inet4Address -> {
                        if (intfIpv4 == null) {
                            intfIpv4 = addr.hostAddress
                        }
                    }
                    is Inet6Address -> {
                        if (intfIpv6 == null && !addr.isLinkLocalAddress) {
                            intfIpv6 = (addr.hostAddress ?: "").substringBefore('%')
                        }
                    }
                }

                if (intfIpv4 != null || intfIpv6 != null) {
                    wlanAddressInfos.add(AddressInfo(
                        ipv4 = intfIpv4,
                        ipv6 = intfIpv6,
                        iface = intf.name
                    ))
                }
            }

            if (intfIpv4 == null && intfIpv6 == null) continue

            if (isHotspot) {
                
                if (hotspotIpv4 == null && intfIpv4 != null) {
                    hotspotIpv4 = intfIpv4
                    hotspotIface = intf.name
                    hotspotAddr = AddressInfo(
                        ipv4 = hotspotIpv4,
                        ipv6 = null,
                        iface = intf.name
                    )
                }
                if (hotspotIpv6 == null && intfIpv6 != null) {
                    hotspotIpv6 = intfIpv6
                    if (hotspotIface == null) hotspotIface = intf.name
                    hotspotAddr = AddressInfo(
                        ipv4 = null,
                        ipv6 = hotspotIpv6,
                        iface = hotspotIface
                    )
                }
            } 
        }

        return AddressInfos(wlanAddressInfos, isHotspot, hotspotAddr)
    }
}
