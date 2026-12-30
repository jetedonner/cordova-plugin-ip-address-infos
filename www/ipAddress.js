var exec = require('cordova/exec');

var IpAddress = {
  /**
   * Returns an object: { ipv4: string|null, ipv6: string|null, interface: string|null }
   * @param {function} success
   * @param {function} error
   */
  getIpAddress: function (success, error, showInactive = false, showAdvanced = false) {
    exec(success, error, 'IpAddress', 'getIpAddress', [{"showInactive": showInactive, "showAdvanced": showAdvanced}]);
  }
};

module.exports = IpAddress;
