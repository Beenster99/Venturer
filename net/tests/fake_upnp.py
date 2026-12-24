"""A pretend home router's UPnP service, for run_routers.py. Usage: fake_upnp.py <inside address> <outside address> <manner>
Manners: open, refuse, taken (the first port belongs to someone else), behind (a second router), shared (a provider's shared address)."""
import http.server, re, socket, struct, subprocess, sys, threading

inner, outer, manner = sys.argv[1:]
SERVICE = "urn:schemas-upnp-org:service:WANIPConnection:1"
lines = {}  # what each opened port changed
SAID = {"behind": "192.168.0.5", "shared": "100.64.7.7"}.get(manner, outer)
PAGE = f"""<?xml version="1.0"?><root xmlns="urn:schemas-upnp-org:device-1-0"><URLBase>http://{inner}:5000</URLBase><device>
<deviceType>urn:schemas-upnp-org:device:InternetGatewayDevice:1</deviceType><deviceList><device><deviceType>urn:schemas-upnp-org:device:WANDevice:1</deviceType>
<serviceList><service><serviceType>urn:schemas-upnp-org:service:WANCommonInterfaceConfig:1</serviceType><serviceId>urn:upnp-org:serviceId:WANCommonIFC1</serviceId>
<controlURL>/cif</controlURL><eventSubURL>/cife</eventSubURL><SCPDURL>/cif.xml</SCPDURL></service></serviceList><deviceList><device><deviceType>urn:schemas-upnp-org:device:WANConnectionDevice:1</deviceType><serviceList><service><serviceType>{SERVICE}</serviceType>
<serviceId>urn:upnp-org:serviceId:WANIPConn1</serviceId><controlURL>/ctl</controlURL><eventSubURL>/evt</eventSubURL><SCPDURL>/scpd.xml</SCPDURL></service>
</serviceList></device></deviceList></device></deviceList></device></root>"""


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def answer(self, text, status=200):
        self.send_response(status); self.send_header("Content-Type", "text/xml"); self.send_header("Content-Length", str(len(text))); self.end_headers()
        self.wfile.write(text.encode())
    def do_GET(self): self.answer(PAGE)
    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"])).decode()
        action = self.headers["SOAPAction"].strip('"').split("#")[1]
        field = lambda name: (re.search(f"<{name}[^>]*>([^<]*)<", body) or [0, ""])[1]
        out, port, error = "", field("NewExternalPort"), 0
        if action == "GetExternalIPAddress": out = f"<NewExternalIPAddress>{SAID}</NewExternalIPAddress>"
        elif action == "GetStatusInfo": out = "<NewConnectionStatus>Connected</NewConnectionStatus><NewLastConnectionError>ERROR_NONE</NewLastConnectionError><NewUptime>9</NewUptime>"
        elif action == "AddPortMapping":
            if manner == "refuse": error = 606
            elif manner == "taken" and port == "24642": error = 718
            elif manner in ("open", "taken"):
                to = field("NewInternalClient")
                for line in lines.setdefault(port, [f"-t nat -I PREROUTING -d {outer} -p udp --dport {port} -j DNAT --to {to}:{field('NewInternalPort')}",
                             f"-I FORWARD -d {to} -p udp --dport {field('NewInternalPort')} -j ACCEPT",
                             f"-t nat -I POSTROUTING -s 192.168.1.0/24 -d {to} -p udp --dport {field('NewInternalPort')} -j MASQUERADE"]):  # lets it round
                    subprocess.run(["iptables"] + line.split(), check=True)
        elif action == "DeletePortMapping":
            for line in lines.pop(port, []): subprocess.run(["iptables"] + line.replace("-I ", "-D ").split(), check=True)
        if error:
            return self.answer(f'<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><s:Fault><faultcode>s:Client</faultcode>'
                f'<faultstring>UPnPError</faultstring><detail><UPnPError xmlns="urn:schemas-upnp-org:control-1-0"><errorCode>{error}</errorCode></UPnPError></detail></s:Fault></s:Body></s:Envelope>', 500)
        self.answer(f'<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:{action}Response xmlns:u="{SERVICE}">{out}</u:{action}Response></s:Body></s:Envelope>')


threading.Thread(target=http.server.ThreadingHTTPServer((inner, 5000), Handler).serve_forever, daemon=True).start()
sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); sock.bind(("", 1900))
sock.setsockopt(socket.IPPROTO_IP, socket.IP_ADD_MEMBERSHIP, socket.inet_aton("239.255.255.250") + socket.inet_aton(inner))
while True:
    data, who = sock.recvfrom(2000)
    wanted = re.search(rb"\nST: *(\S+)", data)
    if data.startswith(b"M-SEARCH") and wanted and b"InternetGatewayDevice" in wanted[1]:
        sock.sendto((f"HTTP/1.1 200 OK\r\nCACHE-CONTROL: max-age=100\r\nST: {wanted[1].decode()}\r\nUSN: uuid:pretend::{wanted[1].decode()}\r\n"
            f"LOCATION: http://{inner}:5000/root.xml\r\nSERVER: pretend\r\n\r\n").encode(), who)
