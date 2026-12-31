import Foundation
import Darwin

@objc(IpAddressPlugin)
class IpAddressPlugin: CDVPlugin {

    private struct AddressInfo {
        let ipv4: String?
        let ipv6: String?
        let iface: String?
        let isActive: Bool?
        let mtu: UInt32?
        let isPointToPoint: Bool?
        let isVirtual: Bool?
        let suppoortsMulticast: Bool?
    }

    private struct AddressInfos {
        let wlanAddresses: [AddressInfo]?
        let isHotspot: Bool?
        let hotspotAddresses: AddressInfo?
    }

    @objc(getIpAddress:)
    func getIpAddress(command: CDVInvokedUrlCommand) {
        self.commandDelegate?.run(inBackground: { [weak self] in
            guard let self = self else { return }
            
            let options = command.argument(at: 0) as? [String: Any]
            let showInactive = options?["showInactive"] as? Bool ?? false

            // let options = command.argument(at: 0) as? [String: Any]
            // let showInactive = options?["showInactive"] as? Bool ?? false
            let showAdvanced = options?["showAdvanced"] as? Bool ?? false
            
            do {
                let infos = try self.findLocalAddresses(showInactive: showInactive, showAdvanced: showAdvanced)
                var result: [String: Any] = [:]

                if let wlanAddresses = infos.wlanAddresses {
                    result["wlanAddresses"] = wlanAddresses.map { addr in
                        [
                            "interface": addr.iface,
                            "ipv4": addr.ipv4,
                            "ipv6": addr.ipv6,
                            "isActive": addr.isActive,
                            "mtu": addr.mtu,
                            "isPointToPoint": addr.isPointToPoint,
                            "isVirtual": addr.isVirtual,
                            "suppoortsMulticast": addr.suppoortsMulticast
                        ]
                    }
                }

                if let isHotspot = infos.isHotspot {
                    result["isHotspot"] = isHotspot
                }

                if let hotspotAddresses = infos.hotspotAddresses {
                    result["hotspotAddresses"] = [
                        "interface": hotspotAddresses.iface,
                        "ipv4": hotspotAddresses.ipv4,
                        "ipv6": hotspotAddresses.ipv6,
                        "isActive": hotspotAddresses.isActive,
                        "mtu": hotspotAddresses.mtu,
                        "isPointToPoint": hotspotAddresses.isPointToPoint,
                        "isVirtual": hotspotAddresses.isVirtual,
                        "suppoortsMulticast": hotspotAddresses.suppoortsMulticast
                    ]
                }

                let pluginResult = CDVPluginResult(
                    status: CDVCommandStatus_OK,
                    messageAs: result
                )
                self.commandDelegate?.send(pluginResult, callbackId: command.callbackId)
            } catch {
                let pluginResult = CDVPluginResult(
                    status: CDVCommandStatus_ERROR,
                    messageAs: "Failed to read IP address: \(error.localizedDescription)"
                )
                self.commandDelegate?.send(pluginResult, callbackId: command.callbackId)
            }
        })
    }

    private func isHotspotInterfaceName(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.hasPrefix("ap") ||
            lower.hasPrefix("softap") ||
            lower.hasPrefix("swlan") ||
            lower.hasPrefix("wlan1") ||
            lower.hasPrefix("rndis") ||
            lower.hasPrefix("usb")
    }

    private enum NetworkError: LocalizedError {
        case getIfAddrsFailed(Int32)

        var errorDescription: String? {
            switch self {
            case .getIfAddrsFailed(let code):
                return "getifaddrs failed with errno \(code)"
            }
        }
    }

    private func findLocalAddresses(showInactive: Bool = false, showAdvanced: Bool = false) throws -> AddressInfos {
        var isHotspot = false
        var wlanAddressInfos: [AddressInfo] = []

        var hotspotIpv4: String?
        var hotspotIpv6: String?
        var hotspotIface: String?

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        let status = getifaddrs(&ifaddr)
        var mtu: UInt32?
        var isVirtual = false

        guard status == 0, let firstAddr = ifaddr else {
            throw NetworkError.getIfAddrsFailed(errno)
        }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let iface = current.pointee
            let flags = Int32(iface.ifa_flags)
            let isUp = (flags & IFF_UP) == IFF_UP
            let isLoopback = (flags & IFF_LOOPBACK) == IFF_LOOPBACK

            // let flags = Int32(iface.ifa_flags)
            // let isUp = (flags & IFF_UP) == IFF_UP
            // let isLoopback = (flags & IFF_LOOPBACK) == IFF_LOOPBACK
            let isPointToPoint = (flags & IFF_POINTOPOINT) != 0
            let suppoortsMulticast = (flags & IFF_MULTICAST) != 0
            // var isVirtual = false
            

            if (isUp || showInactive) && !isLoopback, let addr = iface.ifa_addr {
                let ifaceName = String(cString: iface.ifa_name)
                let family = Int32(addr.pointee.sa_family)
                
                isVirtual = isVirtualInterface(name: ifaceName, flags: flags)

                if !isHotspot {
                    isHotspot = isHotspotInterfaceName(ifaceName)
                }

                var intfIpv4: String?
                var intfIpv6: String?

                if family == AF_INET {
                    if let ip = numericAddress(from: addr) {
                        intfIpv4 = ip
                    }
                } else if family == AF_INET6 {
                    if let rawIp = numericAddress(from: addr) {
                        let ip = rawIp.components(separatedBy: "%").first ?? rawIp
                        if !ip.lowercased().hasPrefix("fe80") {
                            intfIpv6 = ip
                        }
                    }
                // }else if /*let sa = addr.pointee.sa_data,*/
                    //     /*sa.pointee.sa_family*/ family == UInt8(AF_LINK) { //},
                    //                          let dataPtr = addr.pointee.sa_data // {
                }else if showAdvanced && family == AF_LINK, let dataPtr = iface.ifa_data {
                    let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                    mtu = ifData.ifi_mtu
                    // ifData.ifi_point
                }

                if intfIpv4 != nil || intfIpv6 != nil {
                    wlanAddressInfos.append(
                        AddressInfo(ipv4: intfIpv4, ipv6: intfIpv6, iface: ifaceName, isActive: isUp, mtu: mtu, isPointToPoint: isPointToPoint, isVirtual: isVirtual, suppoortsMulticast: suppoortsMulticast)
                    )
                }

                if isHotspotInterfaceName(ifaceName) {
                    if hotspotIpv4 == nil, let ip4 = intfIpv4 {
                        hotspotIpv4 = ip4
                        hotspotIface = ifaceName
                    }
                    if hotspotIpv6 == nil, let ip6 = intfIpv6 {
                        hotspotIpv6 = ip6
                        if hotspotIface == nil {
                            hotspotIface = ifaceName
                        }
                    }
                }
            }

            ptr = iface.ifa_next
        }

        let hotspotAddr: AddressInfo? = (hotspotIpv4 != nil || hotspotIpv6 != nil)
            ? AddressInfo(ipv4: hotspotIpv4, ipv6: hotspotIpv6, iface: hotspotIface, isActive: true, mtu: mtu, isPointToPoint: false, isVirtual: isVirtual, suppoortsMulticast: false)
            : nil

        return AddressInfos(
            wlanAddresses: wlanAddressInfos,
            isHotspot: isHotspot,
            hotspotAddresses: hotspotAddr
        )
    }

    private func isVirtualInterface(name: String, flags: Int32) -> Bool {
        let isLoopback = (flags & IFF_LOOPBACK) != 0
        let isPointToPoint = (flags & IFF_POINTOPOINT) != 0

        // Loopback, tunnels/VPNs, bridges/AWDL/LLW, and synthetic interfaces are virtual/non-physical.
        if isLoopback || isPointToPoint {
            return true
        }

        let virtualPrefixes = [
            "lo",      // loopback
            "utun",    // VPN / iCloud Private Relay / NEPacketTunnel
            "ipsec",   // IPsec tunnel
            "gif",     // generic tunnel
            "stf",     // 6to4 tunnel
            "bridge",  // virtual bridge
            "awdl",    // Apple Wireless Direct Link (virtual)
            "llw",     // Low Latency WLAN (virtual)
            "ap",      // soft-AP / hotspot virtual interface
            "anpi",    // internal virtual/USB-host interface
            "XHC"      // host controller / virtualized link
        ]

        return virtualPrefixes.contains { name.hasPrefix($0) }
    }

    private func numericAddress(from sockaddrPtr: UnsafeMutablePointer<sockaddr>) -> String? {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let result = getnameinfo(
            sockaddrPtr,
            socklen_t(sockaddrPtr.pointee.sa_len),
            &host,
            socklen_t(host.count),
            nil,
            0,
            NI_NUMERICHOST
        )
        guard result == 0 else { return nil }
        return String(cString: host)
    }
}
