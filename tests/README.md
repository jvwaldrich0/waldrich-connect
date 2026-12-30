# Trying it without a phone

`lab.sh` runs a command next to the real daemon of KDE Connect and a made-up phone, in a network, a home and a session bus of their own. It can't reach your network, your devices or your settings.

```sh
PAIRED=1 tests/lab.sh build/waldrich-connect
```

| Variable | |
|---|---|
| `PAIRED=1` | The phone is already paired |
| `MORE=1` | Also a tablet and a laptop |
| `ALONE=1` | No phone |
| `ART=file.png` | The cover of the music |
| `COLORS=file.colors` | A color scheme |
| `LAB=folder` | Where to keep everything, instead of a new folder in `/tmp` |

In that folder, `phone/received.log` has what the phone received, and each line of JSON written to `phone/send` is a packet that it sends:

```sh
echo '{"type": "battery", "body": {"currentCharge": 9, "isCharging": false, "thresholdEvent": 0}}' > phone/send
```

It needs Python with `cryptography`, `iproute2`, `gdbus` and unprivileged user namespaces.
