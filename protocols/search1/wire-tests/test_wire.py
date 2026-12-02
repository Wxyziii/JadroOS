"""Exercise Search1 introspection and fixture replies on a disposable session bus."""

import json
import unittest
from pathlib import Path

from gi.repository import Gio, GLib


ROOT = Path(__file__).resolve().parents[1]
NAME = "org.jadroos.Search1"
PATH = "/org/jadroos/Search1"
ERROR_PREFIX = f"{NAME}.Error."
FIELDS = ("id", "kind", "title", "subtitle", "icon", "actionToken")
TIMEOUT_MS = 2000


class SearchWireTest(unittest.TestCase):
    def setUp(self):
        bus = Gio.TestDBus.new(Gio.TestDBusFlags.NONE)
        bus.up()
        self.addCleanup(bus.down)
        flags = (Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT
                 | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION)
        self.service, self.client, self.other_client = (
            self.connect(bus.get_bus_address(), flags) for _ in range(3)
        )
        self.assertEqual(self.service.call_sync(
            "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
            "RequestName", GLib.Variant("(su)", (NAME, 0)), GLib.VariantType.new("(u)"),
            Gio.DBusCallFlags.NONE, TIMEOUT_MS, None,
        ).unpack(), (1,))
        xml = (ROOT / f"{NAME}.xml").read_text()
        info = Gio.DBusNodeInfo.new_for_xml(xml)
        self.registration = self.service.register_object(
            PATH, info.interfaces[0], self.respond, None, None,
        )
        self.addCleanup(self.service.unregister_object, self.registration)
        fixtures = json.loads((ROOT / "fixtures.json").read_text())
        self.rows = fixtures["queries"][0]["response"]["results"]
        self.pending = {}
        self.issued = {}

    def connect(self, address, flags):
        connection = Gio.DBusConnection.new_for_address_sync(address, flags, None, None)
        self.addCleanup(connection.close_sync, None)
        return connection

    def respond(self, _connection, sender, _path, _interface, method, args, invocation):
        # A fixture responder for the wire test. It never opens targets.
        if method == "Search":
            query, generation, limit = args.unpack()
            if query == "pending":
                self.pending[sender, generation] = invocation
                return
            if not 1 <= limit <= 50:
                invocation.return_dbus_error(ERROR_PREFIX + "InvalidQuery", "Invalid limit")
                return
            rows = [tuple(row[field] for field in FIELDS) for row in self.rows[:limit]]
            self.issued[sender] = {row[-1] for row in rows}
            invocation.return_value(GLib.Variant("(ua(ssssss))", (generation, rows)))
        elif method == "Cancel":
            generation, = args.unpack()
            pending = self.pending.pop((sender, generation), None)
            if pending is not None:
                pending.return_dbus_error(ERROR_PREFIX + "Cancelled", "Cancelled")
            invocation.return_value(GLib.Variant("(b)", (pending is not None,)))
        elif method == "Activate":
            token, _wayland_token = args.unpack()
            issued = self.issued.get(sender, set())
            if token in issued:
                issued.remove(token)
                invocation.return_value(GLib.Variant("()", ()))
            else:
                invocation.return_dbus_error(ERROR_PREFIX + "InvalidToken", "Invalid token")
        elif method == "GetCapabilities":
            invocation.return_value(GLib.Variant("(b)", (True,)))

    def request(self, client, method, signature, values, reply_signature):
        result = []

        def finished(connection, message, _data):
            try:
                result.append(connection.call_finish(message).unpack())
            except GLib.Error as error:
                result.append(error)

        client.call(
            NAME, PATH, NAME, method, GLib.Variant(signature, values),
            GLib.VariantType.new(reply_signature), Gio.DBusCallFlags.NONE,
            TIMEOUT_MS, None, finished, None,
        )
        return result

    def receive(self, result):
        context = GLib.MainContext.default()
        while not result:
            context.iteration(True)
        reply, = result
        if isinstance(reply, GLib.Error):
            raise reply
        return reply

    def assert_remote_error(self, suffix, result):
        with self.assertRaises(GLib.Error) as caught:
            self.receive(result)
        self.assertEqual(Gio.DBusError.get_remote_error(caught.exception), ERROR_PREFIX + suffix)

    def test_search_activation_and_errors(self):
        capabilities = self.request(self.client, "GetCapabilities", "()", (), "(b)")
        self.assertEqual(self.receive(capabilities), (True,))
        generation = 2**32 - 1
        request = self.request(
            self.client, "Search", "(suu)", ("notes", generation, 2), "(ua(ssssss))",
        )
        echoed, rows = self.receive(request)
        self.assertEqual(echoed, generation)
        self.assertEqual(rows, [tuple(row[field] for field in FIELDS) for row in self.rows[:2]])
        token = rows[0][-1]
        self.assert_remote_error("InvalidToken", self.request(
            self.other_client, "Activate", "(ss)", (token, ""), "()",
        ))
        self.assertEqual(self.receive(self.request(
            self.client, "Activate", "(ss)", (token, "mock-wayland-token"), "()",
        )), ())
        self.assert_remote_error("InvalidToken", self.request(
            self.client, "Activate", "(ss)", (token, ""), "()",
        ))
        self.assert_remote_error("InvalidQuery", self.request(
            self.other_client, "Search", "(suu)", ("notes", 1, 0), "(ua(ssssss))",
        ))

    def test_cancel_cannot_cross_senders(self):
        search = self.request(
            self.client, "Search", "(suu)", ("pending", 1, 5), "(ua(ssssss))",
        )
        # This reply on the same connection is a barrier for dispatching Search.
        capabilities = self.request(self.client, "GetCapabilities", "()", (), "(b)")
        self.assertEqual(self.receive(capabilities), (True,))
        self.assertEqual(self.receive(self.request(
            self.other_client, "Cancel", "(u)", (1,), "(b)",
        )), (False,))
        self.assertEqual(self.receive(self.request(
            self.client, "Cancel", "(u)", (1,), "(b)",
        )), (True,))
        self.assert_remote_error("Cancelled", search)
        self.assertEqual(self.receive(self.request(
            self.client, "Cancel", "(u)", (1,), "(b)",
        )), (False,))


if __name__ == "__main__":
    unittest.main()
