"""One BlueZ operation. Pairing agent exists only for the selected device."""
import json
import sys
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus = dbus.SystemBus()
loop = GLib.MainLoop()
action, path = sys.argv[1:3]
dev = dbus.Interface(bus.get_object("org.bluez", path), "org.bluez.Device1")
agent_iface = "org.bluez.Agent1"
agent_path = "/org/quickshell/Pairing"
success = False

def send(kind, message):
    print(json.dumps({"kind": kind, "message": message}), flush=True)

def done(*args):
    global success
    success = True
    loop.quit()

def failed(error):
    name = error.get_dbus_name().split(".")[-1] if isinstance(error, dbus.DBusException) else ""
    send("error", {"AuthenticationFailed": "Pairing failed. Check the code and retry.",
                   "AuthenticationCanceled": "Pairing cancelled.",
                   "AuthenticationRejected": "The device declined pairing.",
                   "InProgress": "A request is already in progress.",
                   "NotReady": "Turn on Bluetooth and try again."}.get(name,
                   "Could not " + action.lower() + ". Check that the device is nearby and ready."))
    loop.quit()

class Rejected(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Rejected"

class Agent(dbus.service.Object):
    pending = None

    def ask(self, device, kind, message, reply, reject):
        if str(device) != path or self.pending:
            reject(Rejected())
            return
        self.pending = (kind, reply, reject)
        send(kind, message)

    @dbus.service.method(agent_iface, in_signature="ou", out_signature="", async_callbacks=("reply", "reject"))
    def RequestConfirmation(self, device, number, reply, reject):
        self.ask(device, "confirm", f"Does {number:06d} match the code on your device?", reply, reject)

    @dbus.service.method(agent_iface, in_signature="o", out_signature="", async_callbacks=("reply", "reject"))
    def RequestAuthorization(self, device, reply, reject):
        self.ask(device, "confirm", "Allow pairing with this device?", reply, reject)

    @dbus.service.method(agent_iface, in_signature="o", out_signature="s", async_callbacks=("reply", "reject"))
    def RequestPinCode(self, device, reply, reject):
        self.ask(device, "pin", "Enter the device PIN", reply, reject)

    @dbus.service.method(agent_iface, in_signature="o", out_signature="u", async_callbacks=("reply", "reject"))
    def RequestPasskey(self, device, reply, reject):
        self.ask(device, "number", "Enter the six-digit passkey", reply, reject)

    @dbus.service.method(agent_iface, in_signature="ouq", out_signature="")
    def DisplayPasskey(self, device, number, entered):
        if str(device) != path:
            raise Rejected()
        send("display", f"Type {number:06d} on the device and press Enter.")

    @dbus.service.method(agent_iface, in_signature="os", out_signature="")
    def DisplayPinCode(self, device, code):
        if str(device) != path:
            raise Rejected()
        send("display", f"Enter {code} on the device.")

    @dbus.service.method(agent_iface, in_signature="", out_signature="")
    def Cancel(self):
        self.pending = None
        send("display", "Waiting for device…")

    @dbus.service.method(agent_iface, in_signature="", out_signature="")
    def Release(self):
        loop.quit()

    def receive(self, source, condition):
        line = source.readline()
        if not line or line.strip() == "cancel":
            try:
                dev.CancelPairing(timeout=3)
            except dbus.DBusException:
                pass
            loop.quit()
            return False
        if self.pending:
            kind, reply, reject = self.pending
            self.pending = None
            value = json.loads(line)
            if kind == "confirm" and value == "yes":
                reply()
            elif kind == "pin" and 0 < len(value) <= 16:
                reply(value)
            elif kind == "number" and value.isascii() and value.isdigit() and len(value) == 6:
                reply(dbus.UInt32(int(value)))
            else:
                reject(Rejected())
        return True

opts = dict(reply_handler=done, error_handler=failed, timeout=70)
try:
    if action == "Pair":
        agent = Agent(bus, agent_path)
        manager = dbus.Interface(bus.get_object("org.bluez", "/org/bluez"), "org.bluez.AgentManager1")
        manager.RegisterAgent(agent_path, "KeyboardDisplay")
        GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, agent.receive)
        dev.Pair(**opts)
    elif action == "Unpair":
        adapter = dbus.Interface(bus.get_object("org.bluez", path.rsplit("/", 1)[0]), "org.bluez.Adapter1")
        adapter.RemoveDevice(dbus.ObjectPath(path), **opts)
    elif action in ("Connect", "Disconnect"):
        getattr(dev, action)(**opts)
    else:
        raise ValueError(action)
    loop.run()
except dbus.DBusException as error:
    failed(error)
sys.exit(0 if success else 1)
