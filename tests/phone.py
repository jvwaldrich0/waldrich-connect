#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""A made-up phone that speaks the protocol of KDE Connect (version 8), to test against the real daemon.

usage: phone.py ADDRESS [--name NAME] [--type phone|tablet|desktop] [--dir DIR] [--ask]
Everything that it receives is written as lines of JSON in DIR/received.log, and each line of JSON
written to DIR/send is sent to the computer. --ask: the phone asks to pair, otherwise it accepts.
"""
import argparse, base64, datetime, json, os, socket, ssl, threading, time, uuid

IN = """battery clipboard clipboard.connect findmyphone.request lock.request lock mousepad.request mpris.request
notification.request notification.reply notification.action ping runcommand.request sftp.request share.request
share.request.update sms.request sms.request_conversations sms.request_conversation sms.request_attachment
systemvolume.request telephony.request_mute virtualmonitor.request virtualmonitor contacts.request_all_uids_timestamps mpris runcommand""".split()
OUT = """battery clipboard clipboard.connect connectivity_report findmyphone.request lock lock.request mousepad.request
mousepad.echo mousepad.keyboardstate mpris mpris.request notification notification.request ping presenter
runcommand runcommand.request sftp share.request sms.messages sms.attachment_file systemvolume telephony
virtualmonitor virtualmonitor.request contacts.response_uids_timestamps""".split()

parser = argparse.ArgumentParser()
parser.add_argument("address")
parser.add_argument("--name", default="Pixel 9")
parser.add_argument("--type", default="phone")
parser.add_argument("--dir", default="/tmp/waldrich-phone")
parser.add_argument("--from", dest="source", default="", help="address of the phone")
parser.add_argument("--ask", action="store_true")
parser.add_argument("--art", help="cover of the album, a file")
args = parser.parse_args()
os.makedirs(args.dir, exist_ok=True)
log = open(f"{args.dir}/received.log", "a", buffering=1)


def identity():
    """The key and the certificate, kept so that the phone stays paired."""
    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    pem, name = f"{args.dir}/phone.pem", f"{args.dir}/id"
    if not os.path.exists(pem):
        ident = uuid.uuid4().hex
        key = ec.generate_private_key(ec.SECP256R1())
        subject = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, ident), x509.NameAttribute(x509.NameOID.ORGANIZATION_NAME, "KDE"),
                             x509.NameAttribute(x509.NameOID.ORGANIZATIONAL_UNIT_NAME, "KDE Connect")])
        now = datetime.datetime.now(datetime.timezone.utc)
        cert = (x509.CertificateBuilder().subject_name(subject).issuer_name(subject).public_key(key.public_key()).serial_number(10)
                .not_valid_before(now - datetime.timedelta(days=365)).not_valid_after(now + datetime.timedelta(days=3650)).sign(key, hashes.SHA256()))
        with open(pem, "wb") as file:
            file.write(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
            file.write(cert.public_bytes(serialization.Encoding.PEM))
        open(name, "w").write(ident)
    return pem, open(name).read()


PEM, ID = identity()
MINUTE = 60000
now = int(time.time() * 1000)


def text(uid, thread, body, sent, ago, who, attachments=None):
    message = {"_id": uid, "thread_id": thread, "body": body, "type": 2 if sent else 1, "read": 1, "date": now - int(ago * MINUTE), "event": 1,
               "addresses": [{"address": a} for a in who], "sub_id": 1}
    if attachments:
        message["attachments"] = attachments
    return message


OLD = ["Did you see the new route at the gym?", "The blue one? I fell three times", "Same here", "Let's try it again on Thursday", "Deal. Bring the chalk", "Always do", "How was the trip?",
       "Long, but the view was worth it", "Send me the pictures", "Tonight, I promise", "Do you still have my tent?", "Yes, it's dry and packed", "Keep it for next month", "Good idea"]
THREADS = {
    1: [text(100 + i, 1, OLD[i % len(OLD)], i % 2 == 1, 9000 - i * 10, ["+15550142"]) for i in range(42)]
       + [text(150, 1, "Are we still on for Friday?", False, 64, ["+15550142"]), text(151, 1, "Yes! 7 pm at the usual place", True, 61, ["+15550142"]),
          text(152, 1, "Perfect. I'll bring the board games 🎲", False, 58, ["+15550142"]), text(153, 1, "The plans are at https://example.org/friday", False, 57, ["+15550142"])],
    2: [text(200, 2, "Your package was delivered at the front door.", False, 190, ["72727"])],
    3: [text(300, 3, "Train leaves at <b>8:10</b>", False, 1500, ["+15550177", "+15550188"]), text(301, 3, "I'll be there early", True, 1490, ["+15550177", "+15550188"])],
}
NOTES = [
    {"id": "0|mail|7", "appName": "Mail", "title": "Lena Fischer", "text": "The photos from the weekend are ready, have a look when you can.", "ticker": "Lena Fischer: The photos", "isClearable": True, "silent": True,
     "actions": ["Archive", "Mark as read"]},
    {"id": "0|chat|8", "appName": "Messages", "title": "Marco", "text": "Are you coming to the climbing gym later?", "ticker": "Marco: Are you coming", "isClearable": True, "silent": True, "requestReplyId": "r-8"},
    {"id": "0|cal|9", "appName": "Calendar", "title": "Design review", "text": "Today, 15:30 – 16:00", "ticker": "Design review", "isClearable": True, "silent": True},
    {"id": "0|clock|1", "appName": "Clock", "title": "Next alarm", "text": "Tomorrow, 07:30", "ticker": "Alarm", "isClearable": False, "silent": True},
]
media = {"player": "Tidewave", "title": "Northern Lights", "artist": "Paper Lanterns", "album": "Slow Season", "isPlaying": True, "pos": 74000, "length": 214000,
         "volume": 62, "canPause": True, "canPlay": True, "canGoNext": True, "canGoPrevious": True, "canSeek": True}
if args.art:
    media["albumArtUrl"] = "file:///cover.png"
started = time.time()
COMMANDS = {"c1": {"name": "Lights off", "command": "x"}, "c2": {"name": "Start the coffee", "command": "y"}, "c3": {"name": "Do not disturb", "command": "z"}}
sinks = [{"name": "media", "description": "Media", "volume": 9, "maxVolume": 15, "muted": False, "enabled": True}, {"name": "ring", "description": "Ringtone", "volume": 4, "maxVolume": 7, "muted": False, "enabled": False}]
state = {"locked": False}


class Phone:
    asked = False  # whether this device is the one that asked to pair
    def __init__(self):
        self.lock = threading.Lock()
        self.paired = os.path.exists(f"{args.dir}/paired")

    def send(self, kind, body=None, payload=None):
        packet = {"id": int(time.time() * 1000), "type": "kdeconnect." + kind, "body": body or {}}
        if payload is not None:
            packet["payloadSize"] = len(payload)
            packet["payloadTransferInfo"] = {"port": self.serve(payload)}
        with self.lock:
            self.tls.sendall(json.dumps(packet).encode() + b"\n")

    def serve(self, payload):
        """Gives a file to the computer, which comes for it."""
        server = socket.create_server(("0.0.0.0", 0))
        def give():
            plain, _ = server.accept()
            with self.context().wrap_socket(plain, server_side=True) as tls:
                tls.sendall(payload)
        threading.Thread(target=give, daemon=True).start()
        return server.getsockname()[1]

    def take(self, packet):
        """Fetches a file that the computer offers."""
        body, size = packet["body"], packet["payloadSize"]
        client = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        client.check_hostname, client.verify_mode = False, ssl.CERT_NONE
        client.load_cert_chain(PEM)
        with client.wrap_socket(socket.create_connection((args.address, packet["payloadTransferInfo"]["port"]), source_address=(args.source, 0))) as tls:
            data = b""
            while len(data) < size:
                part = tls.recv(65536)
                if not part:
                    break
                data += part
        os.makedirs(f"{args.dir}/files", exist_ok=True)
        with open(f"{args.dir}/files/" + os.path.basename(body.get("filename", "file")), "wb") as file:
            file.write(data)

    def context(self):
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(PEM)
        context.verify_mode = ssl.CERT_NONE
        return context

    def run(self):
        plain = socket.create_connection((args.address, 1716), source_address=(args.source, 0))
        hello = {"deviceId": ID, "deviceName": args.name, "protocolVersion": 8}
        target = open(f"{args.dir}/computer").read().strip()
        first = dict(hello, targetDeviceId=target, targetProtocolVersion=8)
        plain.sendall(json.dumps({"id": 0, "type": "kdeconnect.identity", "body": first}).encode() + b"\n")
        self.tls = self.context().wrap_socket(plain, server_side=True)
        self.send("identity", dict(hello, deviceType=args.type, incomingCapabilities=["kdeconnect." + c for c in IN], outgoingCapabilities=["kdeconnect." + c for c in OUT]))
        threading.Thread(target=self.fifo, daemon=True).start()
        if self.paired:
            self.greet()
        elif args.ask:
            self.send("pair", {"pair": True, "timestamp": int(time.time())})
        stream = self.tls.makefile("rb")
        for line in stream:
            packet = json.loads(line)
            log.write(json.dumps({"type": packet["type"], "body": packet["body"]}) + "\n")
            self.answer(packet["type"].removeprefix("kdeconnect."), packet["body"], packet)

    def fifo(self):
        path = f"{args.dir}/send"
        if os.path.exists(path):
            os.unlink(path)
        os.mkfifo(path)
        while True:
            for line in open(path):
                order = json.loads(line)
                if order["type"] == "media":
                    media.update(order["body"])
                    self.media()
                elif order["type"] == "file":
                    self.send("share.request", {"filename": order["name"]}, order["data"].encode())
                else:
                    self.asked = order["type"] == "pair"
                    self.send(order["type"], order["body"])

    def greet(self):
        self.send("battery", {"currentCharge": 78, "isCharging": False, "thresholdEvent": 0})
        self.send("connectivity_report", {"signalStrengths": {"1": {"networkType": "5G", "signalStrength": 3}}})
        self.send("mousepad.keyboardstate", {"state": True})
        self.send("lock", {"isLocked": state["locked"]})
        for note in NOTES:
            self.send("notification", note)
        if args.type != "phone":
            self.send("systemvolume", {"sinkList": sinks})

    def media(self, player=None):
        global started
        if player not in (None, media["player"]):
            self.send("mpris", {"player": player, "isPlaying": False, "volume": 50, "canPlay": True})
            return
        body = dict(media)
        if media["isPlaying"]:
            body["pos"] = int(media["pos"] + (time.time() - started) * 1000)
        self.send("mpris", body)

    def paired_now(self):
        self.paired = True
        open(f"{args.dir}/paired", "w").close()
        time.sleep(0.4)
        self.greet()

    def answer(self, kind, body, packet):
        global started
        if kind == "pair":
            if not body["pair"]:
                self.paired = False
                if os.path.exists(f"{args.dir}/paired"):
                    os.unlink(f"{args.dir}/paired")
            elif (args.ask or self.asked) and not self.paired:
                self.asked = False
                self.paired_now()
            elif not os.path.exists(f"{args.dir}/refuse"):
                time.sleep(float(os.environ.get("THINK", 0)))
                self.send("pair", {"pair": True})
                self.paired_now()
            else:
                self.send("pair", {"pair": False})
        elif packet.get("payloadSize"):
            threading.Thread(target=self.take, args=(packet,), daemon=True).start()
        elif kind == "mpris.request":
            if body.get("requestPlayerList"):
                self.send("mpris", {"playerList": ["Tidewave", "Podcasts"], "supportAlbumArtPayload": True})
            if body.get("requestNowPlaying"):
                self.media(body["player"])
            if "albumArtUrl" in body and args.art:
                self.send("mpris", {"player": body["player"], "albumArtUrl": body["albumArtUrl"], "transferringAlbumArt": True}, open(args.art, "rb").read())
            if "SetPosition" in body:
                media["pos"], started = body["SetPosition"], time.time()
                self.media()
            if "setVolume" in body:
                media["volume"] = body["setVolume"]
                self.media()
            if body.get("action") in ("PlayPause", "Play", "Pause"):
                if media["isPlaying"]:
                    media["pos"] += int((time.time() - started) * 1000)
                started = time.time()
                media["isPlaying"] = not media["isPlaying"]
                self.media()
            if body.get("action") in ("Next", "Previous"):
                media.update(title="Harbour" if media["title"] == "Northern Lights" else "Northern Lights", pos=0)
                started = time.time()
                self.media()
        elif kind == "runcommand.request" and body.get("requestCommandList"):
            self.send("runcommand", {"commandList": json.dumps(COMMANDS), "canAddCommand": True})
        elif kind == "systemvolume.request":
            if body.get("requestSinks"):
                self.send("systemvolume", {"sinkList": sinks})
            for sink in sinks:
                if sink["name"] == body.get("name"):
                    sink.update({k: v for k, v in body.items() if k in ("volume", "muted")})
                    self.send("systemvolume", dict(body))
        elif kind == "lock.request" and "setLocked" in body:
            state["locked"] = body["setLocked"]
            self.send("lock", {"isLocked": state["locked"]})
        elif kind == "notification.request" and "cancel" in body:
            self.send("notification", {"id": body["cancel"], "isCancel": True})
        elif kind == "sms.request_conversations":
            for thread in THREADS.values():
                self.send("sms.messages", {"version": 2, "messages": thread[-1:]})
        elif kind == "sms.request_conversation":
            thread, start, count = THREADS.get(body["threadID"], []), body.get("rangeStartTimestamp", -1), body.get("numberToRequest", 25)
            old = [m for m in thread if start < 0 or m["date"] <= start]
            self.send("sms.messages", {"version": 2, "messages": old[-count:]})
        elif kind == "sms.request":
            who = [a["address"] for a in body["addresses"]]
            thread = next((i for i, t in THREADS.items() if [a["address"] for a in t[0]["addresses"]] == who), len(THREADS) + 1)
            message = text(int(time.time()) % 10**8, thread, body.get("messageBody", ""), True, 0, who)
            message["date"] = int(time.time() * 1000)
            THREADS.setdefault(thread, []).append(message)
            self.send("sms.messages", {"version": 2, "messages": [message]})


while True:
    try:
        Phone().run()
    except (OSError, ssl.SSLError) as error:
        print("connection:", error, flush=True)
    time.sleep(1)
