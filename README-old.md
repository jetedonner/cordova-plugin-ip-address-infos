# cordova-plugin-ip-address-infos

Get the device's current local IP address information on Android and iOS.

## Table of Contents

1. [Introduction](#introduction)
2. [Installation](#installation)
3. [Usage](#usage)
4. [Testing](#testing)
5. [License](#license)

## Introduction

The `cordova-plugin-ip-address-infos` plugin allows you to retrieve the device's current local IP address information on both Android and iOS platforms. This can be useful for various applications that require network information.

## Installation

To install the plugin, you can use the Cordova CLI. Open your terminal and run the following command:

```bash
cordova plugin add cordova-plugin-ip-address-infos
```

Alternatively, you can add the plugin from the GitHub repository:

```bash
cordova plugin add https://github.com/kimhauser/cordova-plugin-ip-address-infos.git
```

## Usage

Once the plugin is installed, you can use it in your Cordova application to get the device's local IP address information. Here's a basic example of how to use the plugin:

1. **Import the Plugin:**

   ```javascript
   document.addEventListener('deviceready', onDeviceReady, false);

   function onDeviceReady() {
       // Access the plugin through cordova.plugins.ipAddress
       console.log(cordova.plugins.ipAddress.getIpAddress());
   }
   ```

2. **Methods:**

   - `getIpAddress()`: This method returns the device's current local IP address.

   Example:

   ```javascript
   document.addEventListener('deviceready', function() {
       var ipAddress = cordova.plugins.ipAddress.getIpAddress();
       console.log('Device IP Address:', ipAddress);
   }, false);
   ```

## Testing

To test the plugin, you can use the provided test project located in the `cordova-plugin-ip-address-infos-testapp` directory. This project is a basic Cordova application that demonstrates how to use the plugin.

### Steps to Test:

1. **Clone the Repository:**

   ```bash
   git clone https://github.com/kimhauser/cordova-plugin-ip-address-infos.git
   cd cordova-plugin-ip-address-infos
   ```

2. **Install Dependencies:**

   ```bash
   cd cordova-plugin-ip-address-infos-testapp
   npm install
   ```

3. **Add Platforms:**

   ```bash
   cordova platform add android
   cordova platform add ios
   ```

4. **Build and Run the Project:**

   For Android:

   ```bash
   cordova run android
   ```

   For iOS:

   ```bash
   cordova run ios
   ```

   The test app will display the device's local IP address in the console.

## License

This plugin is released under the MIT License. You can find the full license text in the `LICENSE` file.

## Author

- [Kim-David Hauser](https://github.com/jetedonner)

## Contributing

We welcome contributions to this plugin. Please feel free to open issues and submit pull requests to help improve the plugin.