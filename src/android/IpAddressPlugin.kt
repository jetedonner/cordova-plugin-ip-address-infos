package ch.kimhauser.cordova.plugins.ipaddressinfos

import org.apache.cordova.CallbackContext
import org.apache.cordova.CordovaPlugin
import org.json.JSONObject
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.NetworkInterface
import java.util.Collections

class IpAddressPlugin : CordovaPlugin() {

    private data class AdvancedAddressInfo(
        val mtu: Int?,
        val isPointToPoint: Boolean?,
        val isVirtual: Boolean?,
        val supportsMulticast: Boolean?
        //,
        // val isPointToPoint: Boolean?,
        // val isLoopback: Boolean?
    )

    private data class AddressInfo(
        val ipv4: String?,
        val ipv6: String?,
        val iface: String?,
        val isActive: Boolean?,
        val advancedInfos: AdvancedAddressInfo?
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
        val firstArg: JSONObject? = args.getJSONObject(0)
        var showInactive = firstArg?.getBoolean("showInactive") ?: false

        val secondArg: JSONObject? = args.getJSONObject(0)
        var showAdvanced = secondArg?.getBoolean("showAdvanced") ?: false

         
        if (action == "getIpAddress") {
            cordova.threadPool.execute {
                try {
                    val infos = findLocalAddresses(showInactive, showAdvanced)
                    val result = JSONObject().apply {
                        if(infos.wlanAddresses != null){
                            put("wlanAddresses", infos.wlanAddresses.map { addr ->
                                JSONObject().apply {
                                    put("interface", addr.iface)
                                    put("ipv4", addr.ipv4)
                                    put("ipv6", addr.ipv6)
                                    put("isActive", addr.isActive)
                                    if(showAdvanced && addr.advancedInfos != null){
                                        put("mtu", addr.advancedInfos.mtu)
                                        put("isPointToPoint", addr.advancedInfos.isPointToPoint)
                                        put("isVirtual", addr.advancedInfos.isVirtual)
                                        put("supportsMulticast", addr.advancedInfos.supportsMulticast)
                                    }
                                }
                            })
                        }
                        if(infos.hotspotAddresses != null){
                            put("hotspotAddresses", infos.hotspotAddresses.run {  //block } { addr ->
                                JSONObject().apply {
                                    put("interface", infos.hotspotAddresses.iface)
                                    put("ipv4", infos.hotspotAddresses.ipv4)
                                    put("ipv6", infos.hotspotAddresses.ipv6)
                                    put("isActive", infos.hotspotAddresses.isActive)
                                    if(showAdvanced && infos.hotspotAddresses.advancedInfos != null){
                                        put("mtu", infos.hotspotAddresses.advancedInfos.mtu)
                                        put("isPointToPoint", infos.hotspotAddresses.advancedInfos.isPointToPoint)
                                        put("isVirtual", infos.hotspotAddresses.advancedInfos.isVirtual)
                                        put("supportsMulticast", infos.hotspotAddresses.advancedInfos.supportsMulticast)
                                    }
                                }
                            })
                        }
                        put("isHotspot", infos.isHotspot ?: false)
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

    private fun findLocalAddresses(showInactive: Boolean = false, showAdvanced: Boolean = false): AddressInfos { 
        var isHotspot = false
        val wlanAddressInfos = mutableListOf<AddressInfo>()
        var hotspotAddr: AddressInfo? = null

        var hotspotIpv4: String? = null
        var hotspotIpv6: String? = null
        var hotspotIface: String? = null

        val interfaces = Collections.list(NetworkInterface.getNetworkInterfaces())
        for (intf in interfaces) {
            if ((!showInactive && !intf.isUp) || intf.isLoopback) continue

            if(!isHotspot){
                isHotspot = isHotspotInterfaceName(intf.name)
            }

            var intfIpv4: String? = null
            var intfIpv6: String? = null

            var advancedInfos: AdvancedAddressInfo? = null
            var advancedHotspotInfos: AdvancedAddressInfo? = null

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
                    if(showAdvanced) {
                        advancedInfos = AdvancedAddressInfo(intf.mtu, intf.isPointToPoint, intf.isVirtual, intf.supportsMulticast())
                    }
                    wlanAddressInfos.add(AddressInfo(
                        ipv4 = intfIpv4,
                        ipv6 = intfIpv6,
                        iface = intf.name,
                        intf.isUp,
                        advancedInfos
                    ))
                }
            }

            if (intfIpv4 == null && intfIpv6 == null) continue

            if (isHotspot) {
                if(showAdvanced) {
                    advancedHotspotInfos = AdvancedAddressInfo(intf.mtu, intf.isPointToPoint, intf.isVirtual, intf.supportsMulticast())
                }
                if (hotspotIpv4 == null && intfIpv4 != null) {
                    hotspotIpv4 = intfIpv4
                    hotspotIface = intf.name
                    hotspotAddr = AddressInfo(
                        ipv4 = hotspotIpv4,
                        ipv6 = null,
                        iface = intf.name,
                        intf.isUp,
                        advancedHotspotInfos
                    )
                }
                if (hotspotIpv6 == null && intfIpv6 != null) {
                    hotspotIpv6 = intfIpv6
                    if (hotspotIface == null) hotspotIface = intf.name
                    hotspotAddr = AddressInfo(
                        ipv4 = null,
                        ipv6 = hotspotIpv6,
                        iface = hotspotIface,
                        intf.isUp,
                        advancedHotspotInfos
                    )
                }
            } 
        }

        return AddressInfos(wlanAddressInfos, isHotspot, hotspotAddr)
    }
}
