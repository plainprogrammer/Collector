require "ipaddr"
require "action_dispatch"

module WyrmsHoard
  # Reverse proxies whose X-Forwarded-For is trusted: Rails' private/loopback defaults plus the
  # comma-separated IPs or CIDRs in WYRMS_HOARD_TRUSTED_PROXIES (spec 004 AC-4.8).
  module TrustedProxies
    # The reverse proxies whose X-Forwarded-For Rails trusts, from the operator's comma-separated setting, added to Rails'
    # own private ranges (spec 004 AC-4.8). A malformed entry raises at boot, so a typo can't silently trust nothing.
    #
    # @param value [String, nil] the setting's value, as read from the environment
    # @return [Array<IPAddr>] Rails' defaults followed by the parsed addresses
    # @raise [IPAddr::InvalidAddressError] when an entry isn't an address or a CIDR range
    def self.parse(value)
      ActionDispatch::RemoteIp::TRUSTED_PROXIES +
        value.to_s.split(",").map(&:strip).reject(&:empty?).map { |proxy| IPAddr.new(proxy) }
    end
  end
end
