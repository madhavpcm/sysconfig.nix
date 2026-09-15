{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    curl
    dnsutils # dig, nslookup, host
    iputils # ping (icmp), arping, tracepath
    mtr # mtr - network diagnosis
    nmap # network scanner
    socat # netcat on steroids
    tcpdump # packet capture
    traceroute
    whois
  ];
}