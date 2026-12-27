#!/usr/bin/env python3
"""portal.py: the desktop's settings as programs ask for them on the session's bus (org.freedesktop.portal.Settings), light at
first. A line on stdin, "dark" or "light", is the person's choice, which every program hears of; "ok" back."""
import sys

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

SETTINGS, SPACE, KEY = "org.freedesktop.portal.Settings", "org.freedesktop.appearance", "color-scheme"
LOOKS = {"dark": dbus.UInt32(1), "light": dbus.UInt32(2)}


class Portal(dbus.service.Object):
    scheme = LOOKS["light"]

    def one(self, space: str, key: str) -> dbus.UInt32:
        if (space, key) != (SPACE, KEY):
            raise dbus.DBusException("no such setting", name="org.freedesktop.portal.Error.NotFound")
        return self.scheme

    @dbus.service.method(SETTINGS, in_signature="ss", out_signature="v")
    def Read(self, space, key):
        value = self.one(space, key)
        return dbus.UInt32(int(value), variant_level=2)

    @dbus.service.method(SETTINGS, in_signature="ss", out_signature="v")
    def ReadOne(self, space, key):
        return self.one(space, key)

    @dbus.service.signal(SETTINGS, signature="ssv")
    def SettingChanged(self, space, key, value):
        pass

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        if name != "version":
            raise dbus.DBusException("no such property", name="org.freedesktop.DBus.Error.UnknownProperty")
        return dbus.UInt32(2)

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return {"version": dbus.UInt32(2)}


dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
name = dbus.service.BusName("org.freedesktop.portal.Desktop", bus)
portal, loop = Portal(bus, "/org/freedesktop/portal/desktop"), GLib.MainLoop()


def heard(stream, _condition) -> bool:
    line = stream.readline().strip()
    if not line:
        loop.quit()
        return False
    portal.scheme = LOOKS[line]
    portal.SettingChanged(SPACE, KEY, portal.scheme)
    print("ok", flush=True)
    return True


GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, heard)
print("ready", flush=True)
loop.run()
