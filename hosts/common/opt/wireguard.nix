{ pkgs, ... }: {
  networking.wireguard.enable = true;
  boot.kernelModules = [ "wireguard" "i2c-piix4" ];
  environment.systemPackages = with pkgs; [ wireguard-tools ];

  # enable NAT
  networking.nat.enable = true;
  networking.nat.externalInterface = "enp16s0";
  networking.nat.internalInterfaces = [ "wg0" ];
  networking.firewall = {
    allowedUDPPorts =
      [ 51820 53317 52000 41641 8559 8554 52001 5201 27031 27036 ];
    allowedTCPPorts = [ 52000 52001 5201 27036 27037 ];
  };

  networking.wireguard.interfaces = {
    # "wg0" is the network interface name. You can name the interface arbitrarily.
    #wg0 = {
    #  # Determines the IP address and subnet of the server's end of the tunnel interface.
    #  ips = [ "10.100.0.1/24" ];

    #  # The port that WireGuard listens to. Must be accessible by the client.
    #  listenPort = 51820;

    #  # This allows the wireguard server to route your traffic to the internet and hence be like a VPN
    #  # For this to work you have to set the dnsserver IP of your router (or dnsserver of choice) in your clients
    #  postSetup = ''
    #    ${pkgs.iptables}/bin/iptables -t nat -A POSTROUTING -s 10.100.0.0/24 -o eth0 -j MASQUERADE
    #  '';

    #  # This undoes the above command
    #  postShutdown = ''
    #    ${pkgs.iptables}/bin/iptables -t nat -D POSTROUTING -s 10.100.0.0/24 -o eth0 -j MASQUERADE
    #  '';

    #  # Path to the private key file.
    #  #
    #  # Note: The private key can also be included inline via the privateKey option,
    #  # but this makes the private key world-readable; thus, using privateKeyFile is
    #  # recommended.
    #  privateKeyFile = "/home/madhavpcm/Dev/wireguard/privateKey";

    #  peers = [
    #    # List of allowed peers.
    #    {
    #      # Feel free to give a meaningful name
    #      name = "android";
    #      # Public key of the peer (not a file path).
    #      publicKey = "RrAUjpcnJwKZDHVCMybHHVcbfKoIqKl4/2csfc0pRSU=";
    #      # List of IPs assigned to this peer within the tunnel subnet. Used to configure routing.
    #      allowedIPs = [ "10.100.0.2/32" ];
    #    }
    #  ];
    #};
  };
}

