# cordova-plugin-ip-address-infos

[![npm version](https://img.shields.io/npm/v/%40jetedonner%2Fcordova-plugin-ip-address-infos)](https://www.npmjs.com/package/@jetedonner/cordova-plugin-ip-address-infos)
[![npm downloads](https://img.shields.io/npm/dm/%40jetedonner%2Fcordova-plugin-ip-address-infos)](https://www.npmjs.com/package/@jetedonner/cordova-plugin-ip-address-infos)

Read the device's current **local network interface addresses** from a Cordova app on Android or iOS.

The plugin exposes an asynchronous JavaScript method that returns IPv4 and IPv6 addresses, along with the name of the interface that reported each address. An optional advanced mode also returns interface metadata such as MTU, point-to-point status, virtual status, and multicast support where available. It uses native platform APIs; it does not contact a server to look up the device's public internet address.

> **Important:** Interface enumeration is best-effort. The operating system, device manufacturer, active network configuration, VPNs, and platform version can affect which interfaces and addresses are visible. Do not treat an address as a stable device identifier.

## Contents

- [What this plugin does](#what-this-plugin-does)
- [Requirements](#requirements)
- [Installation](#installation)
- [Build and setup](#build-and-setup)
- [Usage](#usage)
- [API reference](#api-reference)
- [Understanding the response](#understanding-the-response)
- [Permissions and privacy](#permissions-and-privacy)
- [Troubleshooting](#troubleshooting)
- [Development and contributions](#development-and-contributions)
- [License](#license)

## What this plugin does

Call `getIpAddress` to enumerate IP addresses from active, non-loopback network interfaces by default. The `showInactive` option can include interfaces that are not up. The result can include addresses associated with Wi-Fi, mobile data, VPNs, USB networking, or other interfaces exposed by the operating system. The plugin does not promise that every device or OS version will expose every interface.

The plugin also reports hotspot-related information where available. It uses interface-name heuristics (for example, names beginning with `ap`, `softap`, `swlan`, `wlan1`, `rndis`, or `usb`). This is not a definitive way to detect tethering or to identify the interface currently carrying internet traffic.

### What it does not do

- It does not discover the public IP address seen by a remote website.
- It does not scan the local network or enumerate other devices.
- It does not monitor network changes; call the method again when you need a fresh snapshot.
- It does not provide a guaranteed Wi-Fi-only address or a guaranteed single address.

## Requirements

- A Cordova application with the Cordova CLI and at least one native platform added.
- **Android:** the plugin declares `cordova-android >= 8.0.0` and uses Kotlin. Your Android SDK and Gradle toolchain must be installed and compatible with the Cordova Android version used by your project.
- **iOS:** `cordova-ios >= 6.0.0` and an iOS Cordova project built with Xcode on macOS.

The plugin's Android Gradle configuration supplies Kotlin integration. Its build script defaults to compile SDK 34 and minimum SDK 21 when the Cordova project does not provide those values; project-provided SDK settings take precedence.

## Installation

### Install from npm

Add the scoped npm package from your Cordova application directory:

```bash
cordova plugin add @jetedonner/cordova-plugin-ip-address-infos
```

### Install from this GitHub repository checkout

The repository root is the installable plugin directory. Clone the repository, then add it to your app:

```bash
git clone https://github.com/jetedonner/cordova-plugin-ip-address-infos.git
cd your-cordova-app
cordova plugin add /path/to/cordova-plugin-ip-address-infos
```

Replace `/path/to/` with the directory where you cloned the repository. You can also use a relative path, as long as it points to the plugin directory containing `plugin.xml` and `package.json`.

Confirm installation with:

```bash
cordova plugin list
```

The plugin ID is `cordova-plugin-ip-address-infos`.

## Build and setup

Add whichever native platforms your app targets, then build them:

```bash
cordova platform add android
cordova platform add ios
cordova build android
cordova build ios
```

Only add/build the platforms you intend to support. iOS builds require macOS and Xcode. Android builds require the Android SDK and a working Java/Gradle toolchain as required by your Cordova Android version.

Cordova installs the JavaScript bridge and native implementation from the plugin's `plugin.xml`. After adding or removing plugins, rebuild the native app so the platform projects are regenerated with the plugin included. **A browser refresh or live reload alone does not install native plugin code.**

## Usage

Wait for Cordova's `deviceready` event before calling the native plugin. `getIpAddress` uses success and error callbacks and does not synchronously return the address object.

```javascript
document.addEventListener('deviceready', function () {
  cordova.plugins.ipAddress.getIpAddress(
    function (result) {
      console.log('Network address information:', result);
    },
    function (error) {
      console.error('Could not read network addresses:', error);
    },
    false, // do not include inactive interfaces
    false  // do not request advanced information such as MTU
  );
}, false);
```

The plugin also exposes the same JavaScript module as the global `IpAddress` alias:

```javascript
IpAddress.getIpAddress(onSuccess, onError);
```

Prefer `cordova.plugins.ipAddress` in application code because its namespace makes the Cordova plugin dependency explicit. Both aliases are provided by the plugin.

### Render an address in the app

Always check that an address is present before displaying it. The example below handles both `null` values and empty strings, which can occur depending on platform:

```javascript
function showAddresses(result) {
  var addresses = (result.wlanAddresses || [])
    .map(function (item) {
      return item.ipv4 || item.ipv6;
    })
    .filter(Boolean);

  document.getElementById('ip-addresses').textContent =
    addresses.length > 0 ? addresses.join(', ') : 'No address found';
}

document.addEventListener('deviceready', function () {
  cordova.plugins.ipAddress.getIpAddress(
    showAddresses,
    function (error) {
      console.error('Could not read network addresses:', error);
    }
  );
}, false);
```

`wlanAddresses` is the historical response property name. It is not a guarantee that every item represents a Wi-Fi interface: the native code enumerates eligible interfaces generally.

## API reference

### `getIpAddress(success, error, showInactive, showAdvanced)`

Starts a native query and invokes one of the supplied callbacks.

| Parameter | Type | Description |
| --- | --- | --- |
| `success` | `function(result)` | Called with the response object when the native query succeeds. |
| `error` | `function(error)` | Called with an error message if the native query fails. |
| `showInactive` | `boolean` | Optional; defaults to `false`. When `true`, include interfaces that are not up. Loopback interfaces remain excluded. |
| `showAdvanced` | `boolean` | Optional; defaults to `false`. When `true`, request advanced interface metadata, including MTU where available. |

The call runs asynchronously on a native background thread. In JavaScript, pass the two option values positionally after the callbacks.

**Success result:** an object containing `wlanAddresses` and `isHotspot`, plus `hotspotAddresses` when an address candidate is found. Address records include `isActive`; advanced interface metadata is platform-dependent. See [Understanding the response](#understanding-the-response).

**Error result:** a platform error message. Both Android and iOS prefix enumeration errors with `Failed to read IP address:`; an iOS `getifaddrs` failure includes its errno description after the prefix.

## Understanding the response

### Fields

| Field | Description |
| --- | --- |
| `wlanAddresses` | Array of address records for eligible interfaces. Records may include `interface`, `ipv4`, `ipv6`, and `isActive`; they are not restricted to Wi-Fi despite the historical field name. |
| `hotspotAddresses` | Optional candidate address record produced by the plugin's hotspot/interface heuristics. It may be omitted and should not be treated as verified hotspot-interface data. |
| `isHotspot` | Boolean indicating whether the native implementation detected a hotspot-like interface name. This is a name-based heuristic, not a definitive tethering status. |
| `mtu` | Optional MTU value. When `showAdvanced` is enabled, Android includes it when available. iOS reads it from interface data when available and constructs the field even when advanced mode is off; its value may be null or omitted by serialization. |
| `isPointToPoint` | Point-to-point interface flag. Android includes it only with `showAdvanced`; iOS includes it in address records regardless of that option. |
| `isVirtual` | Whether the interface is considered virtual. Android includes it only with `showAdvanced`; iOS includes it in address records regardless of that option. |
| `supportsMulticast` / `suppoortsMulticast` | Multicast-support flag. Android returns `supportsMulticast` only with `showAdvanced`. The current iOS implementation uses the misspelled key `suppoortsMulticast` and includes it regardless of `showAdvanced`. |

Each address record has this conceptual shape:

```javascript
{
  interface: 'en0',
  ipv4: '192.168.1.24',
  ipv6: '2001:db8::1234',
  isActive: true
}
```

The example values are illustrative only. An interface may have only IPv4 or only IPv6, and the same interface can appear in multiple `wlanAddresses` entries because native enumeration reports addresses individually. By default, the plugin filters out loopback and inactive interfaces; setting `showInactive` includes interfaces that are not up, but loopback remains excluded. IPv6 link-local addresses are excluded, and IPv6 scope suffixes are removed.

When `showAdvanced` is enabled, Android adds `mtu`, `isPointToPoint`, `isVirtual`, and `supportsMulticast` to records. iOS includes `isPointToPoint`, `isVirtual`, and the currently misspelled `suppoortsMulticast` key in address records regardless of the option; it reads `mtu` only when advanced information is requested and suitable interface data is available. The iOS `mtu` value may be null or omitted by serialization.

When a value is unavailable, the corresponding property may be `null` or omitted, depending on platform serialization. Treat these properties as optional:

| Platform | `isActive` | MTU |
| --- | --- | --- |
| Android | Included on each record | Added with advanced metadata when available |
| iOS | Included on each record | Collected only with `showAdvanced`; the field is constructed for records |

The advanced flags are not exposed consistently between platforms: Android uses `supportsMulticast`, while iOS currently serializes this value under the misspelled key `suppoortsMulticast`. Account for both spellings when consuming advanced results.

`wlanAddresses` is returned as an array and may be empty when no eligible IP address is found. `hotspotAddresses` is optional on both platforms; `isHotspot` is returned as a boolean. Code consuming this plugin should tolerate absent optional keys, `null`, and empty arrays.

On iOS, `hotspotAddresses.isActive` is currently set to `true` by the native implementation rather than read from the interface flags. Do not rely on that field to verify the candidate interface's actual activity.

Example shape on Android (values are illustrative):

```javascript
{
  wlanAddresses: [
    { interface: 'wlan0', ipv4: '192.168.1.24', ipv6: null, isActive: true }
  ],
  hotspotAddresses: {
    interface: 'ap0',
    ipv4: '192.168.43.1',
    ipv6: null,
    isActive: true
  },
  isHotspot: true
}
```

Example shape on iOS (values are illustrative):

```javascript
{
  wlanAddresses: [
    { interface: 'en0', ipv4: '192.168.1.24', ipv6: null, isActive: true, mtu: null }
  ],
  isHotspot: false
}
```

The JavaScript options can be passed explicitly as the third and fourth arguments:

```javascript
cordova.plugins.ipAddress.getIpAddress(onSuccess, onError, true, true);
```

This includes inactive interfaces and requests advanced interface metadata.

The result is a snapshot, not an event stream. If your application needs to react to connectivity changes, listen for network changes using your own connectivity solution and call `getIpAddress` again after a change.

## Permissions and privacy

The plugin does not declare Android permissions in `plugin.xml` and does not request runtime permissions. It reads local interface address information using the platform's networking APIs. It does not send the result anywhere; your application decides whether and how to use it.

Local IP addresses and interface details can still be sensitive operational data. Avoid logging or transmitting them unless that is necessary, disclosed to users, and consistent with your privacy policy. A local address can change, can be shared by multiple devices behind network translation, and should not be used as an authentication credential or persistent user/device identifier.

## Troubleshooting

### `cordova.plugins.ipAddress` is undefined

- Ensure the plugin appears in `cordova plugin list`.
- Call it only after `deviceready`.
- Rebuild and reinstall the native application after adding the plugin.
- Confirm that you are running on Android or iOS. The plugin has no browser implementation.

### The success callback returns no addresses

The device may have no active non-loopback interface with an address visible to the app, or the operating system may not expose an address for the current network. Check that the device is connected, try again after connecting, and inspect the entire result rather than assuming a single Wi-Fi address.

### A hotspot field is missing or looks unexpected

Hotspot identification is based on interface-name prefixes and is best-effort. Interface names vary across OS versions and manufacturers, and the reported address is not guaranteed to belong to an active tethering interface. Both platforms return `isHotspot`, but it should be treated as a heuristic rather than a definitive tethering status.

### Android build fails while configuring Kotlin or Gradle

Review the Android build error alongside the Cordova Android, Android Gradle Plugin, Gradle, Kotlin, Java, and SDK versions used by your project. This plugin enables Kotlin in its Cordova configuration and includes its own Gradle integration. Keep the platform toolchain versions compatible; changing plugin files inside `platforms/android` directly is usually temporary because Cordova regenerates that directory.

### The example works in native builds but not in `cordova serve`

That is expected. The plugin calls native code through Cordova's `exec` bridge, which is not available in a regular desktop browser.

## Development and contributions

The GitHub repository contains the installable Cordova plugin in `cordova-plugin-ip-address-infos/` and a test application in `cordova-plugin-ip-address-infos-testapp/`. When developing, install the plugin into the test app using a local path, rebuild the target platform, and verify behavior on a real device or emulator. Network-interface availability and hotspot naming can differ between emulators and physical devices.

The test app lockfile currently resolves `cordova-android` 15.1.0 and `cordova-ios` 8.2.0. These are the test app's locked versions, not the plugin's minimum platform requirements.

Bug reports and pull requests are welcome. When reporting an issue, include the platform, OS version, Cordova platform version, relevant build-tool versions, and a redacted example of the result or error. Do not include private addresses or identifiers unless needed to reproduce the issue.

## License

This plugin is distributed under the [MIT License](./LICENSE).

## Author

[Kim-David Hauser (@jetedonner)](https://github.com/jetedonner)
