import Foundation

@objc(IpAddressPlugin)
class IpAddressPlugin: CDVPlugin {

    private struct AddressInfo {
        let ipv4: String?
        let ipv6: String?
        let iface: String?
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

            do {
                let infos = try self.findLocalAddresses()
                var result: [String: Any] = [:]

                if let wlanAddresses = infos.wlanAddresses {
                    result["wlanAddresses"] = wlanAddresses.map { addr in
                        [
                            "interface": addr.iface ?? nil,
                            "ipv4": addr.ipv4 ?? nil,
                            "ipv6": addr.ipv6 ?? nil
                        ]
                    }
                }

                if let isHotspot = infos.isHotspot {
                    result["isHotspot"] = isHotspot
                }

                if let hotspotAddresses = infos.hotspotAddresses {
                    result["hotspotAddresses"] = [
                        "interface": hotspotAddresses.iface ?? nil,
                        "ipv4": hotspotAddresses.ipv4 ?? nil,
                        "ipv6": hotspotAddresses.ipv6 ?? nil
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

    private func findLocalAddresses() throws -> AddressInfos {
        var isHotspot = false
        var wlanAddressInfos: [AddressInfo] = []

        var hotspotIpv4: String?
        var hotspotIpv6: String?
        var hotspotIface: String?

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        let status = getifaddrs(&ifaddr)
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

            if isUp && !isLoopback, let addr = iface.ifa_addr {
                let ifaceName = String(cString: iface.ifa_name)
                let family = Int32(addr.pointee.sa_family)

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
                }

                if intfIpv4 != nil || intfIpv6 != nil {
                    wlanAddressInfos.append(
                        AddressInfo(ipv4: intfIpv4, ipv6: intfIpv6, iface: ifaceName)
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
            ? AddressInfo(ipv4: hotspotIpv4, ipv6: hotspotIpv6, iface: hotspotIface)
            : nil

        return AddressInfos(
            wlanAddresses: wlanAddressInfos,
            isHotspot: isHotspot,
            hotspotAddresses: hotspotAddr
        )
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
