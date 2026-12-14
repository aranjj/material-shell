"""NetworkManager snapshot without reading saved secrets."""
import json
import gi
gi.require_version("NM", "1.0")
from gi.repository import NM

Flags = getattr(NM, "80211ApSecurityFlags")

def name(ssid):
    return ssid.get_data().decode("utf-8", "replace") if ssid else ""

def security(ap):
    flags = ap.get_rsn_flags() | ap.get_wpa_flags()
    if flags & Flags.KEY_MGMT_802_1X:
        return "Enterprise"
    if flags & Flags.KEY_MGMT_SAE:
        return "WPA3"
    if flags & Flags.KEY_MGMT_OWE:
        return "Enhanced open"
    if flags:
        return "WPA2" if ap.get_rsn_flags() else "WPA"
    return "WEP" if ap.get_flags() & 1 else "Open"

def snapshot(client):
    devices = client.get_devices()
    wifi = [d for d in devices if isinstance(d, NM.DeviceWifi)]
    profiles = [c for c in client.get_connections() if c.get_setting_wireless()
                and c.get_setting_wireless().get_mode() in (None, "infrastructure")]
    active = {}
    aps = {}
    for dev in wifi:
        current = dev.get_active_connection()
        if current and dev.get_state() == NM.DeviceState.ACTIVATED:
            active[current.get_uuid()] = dev
        for ap in dev.get_access_points():
            key = name(ap.get_ssid()), security(ap)
            if key[0] and (key not in aps or ap.get_strength() > aps[key].get_strength()):
                aps[key] = ap

    rows = []
    used = set()
    def add(ssid, ap, profile=None, dev=None):
        ip = dev.get_ip4_config() if dev else None
        addresses = ip.get_addresses() if ip else []
        rows.append(dict(ssid=ssid, uuid=profile.get_uuid() if profile else "",
                         profile=profile.get_id() if profile else "",
                         autoJoin=bool(profile and profile.get_setting_connection().get_autoconnect()),
                         active=bool(dev), saved=bool(profile), nearby=bool(ap),
                         signal=ap.get_strength() if ap else 0,
                         security=security(ap) if ap else "",
                         frequency=ap.get_frequency() if ap else 0,
                         interface=dev.get_iface() if dev else "",
                         ip=addresses[0].get_address() if addresses else ""))
    for c in profiles:
        ssid = name(c.get_setting_wireless().get_ssid())
        dev = active.get(c.get_uuid())
        ap = dev.get_active_access_point() if dev else None
        if not ap:
            sec = c.get_setting_wireless_security()
            mode = sec.get_key_mgmt() if sec else ""
            allowed = {"": ["Open"], "owe": ["Enhanced open"], "wpa-eap": ["Enterprise"],
                       "sae": ["WPA3"], "wpa-psk": ["WPA2", "WPA3", "WPA"]}.get(mode, [])
            ap = next((aps[ssid, k] for k in allowed if (ssid, k) in aps), None)
        if ap:
            used.add((ssid, security(ap)))
        add(ssid, ap, c, dev)
    for key, ap in aps.items():
        if key not in used:
            add(key[0], ap)
    rows.sort(key=lambda r: (not r["active"], not r["nearby"], not r["saved"], -r["signal"], r["ssid"].lower()))
    return dict(enabled=client.wireless_get_enabled(), available=bool(wifi),
                ethernet=any(isinstance(d, NM.DeviceEthernet) and d.get_state() == NM.DeviceState.ACTIVATED for d in devices),
                networks=rows)

if __name__ == "__main__":
    print(json.dumps(snapshot(NM.Client.new(None))))
