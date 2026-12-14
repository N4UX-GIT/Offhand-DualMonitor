"""The watcher's check shares one X connection for its lookups (window.shared_connection)."""
import threading
import unittest
from unittest import mock

from offhand_companion import window


class FakeXError(Exception):
    pass


class FakeX:
    opened = []

    class error:
        XError = FakeXError

    def __init__(self):
        self.closed = False
        FakeX.opened.append(self)

    def close(self):
        self.closed = True

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()


class SharedConnection(unittest.TestCase):
    def setUp(self):
        FakeX.opened = []
        patcher = mock.patch.object(window, "X11", FakeX)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_lookups_in_a_check_share_one_connection_closed_at_the_end(self):
        with window.shared_connection():
            seen = {window._with_x(lambda x: id(x)) for _ in range(5)}
        self.assertEqual(len(FakeX.opened), 1)
        self.assertEqual(seen, {id(FakeX.opened[0])})
        self.assertTrue(FakeX.opened[0].closed)
        window._with_x(lambda x: None)            # outside a check: a connection of its own again
        self.assertEqual(len(FakeX.opened), 2)

    def test_a_check_inside_another_uses_the_outer_connection(self):
        with window.shared_connection():
            with window.shared_connection():
                window._with_x(lambda x: None)
            self.assertFalse(FakeX.opened[0].closed)     # still open for the rest of the outer block
            window._with_x(lambda x: None)
        self.assertEqual(len(FakeX.opened), 1)
        self.assertTrue(FakeX.opened[0].closed)

    def test_changes_to_a_window_always_use_their_own_connection(self):
        with window.shared_connection():
            used = window._with_x(lambda x: x, own=True)
        self.assertIsNot(used, FakeX.opened[0])
        self.assertTrue(used.closed)              # closed, so what it sent reached the server right away

    def test_a_window_that_closed_mid_check_keeps_the_connection(self):
        def gone(x):
            raise FakeXError("BadWindow")
        with window.shared_connection():
            self.assertEqual(window._with_x(gone, "default"), "default")
            window._with_x(lambda x: None)
        self.assertEqual(len(FakeX.opened), 1)

    def test_a_broken_connection_falls_back_to_fresh_ones(self):
        calls = []

        def look(x):
            calls.append(x)
            if x is FakeX.opened[0]:
                raise ConnectionResetError("X server went away")
            return "fresh"
        with window.shared_connection():
            self.assertEqual(window._with_x(look), "fresh")
            self.assertEqual(window._with_x(look), "fresh")
        self.assertTrue(FakeX.opened[0].closed)
        self.assertEqual(len(FakeX.opened), 3)    # the broken one, then one per lookup as before

    def test_no_x_server_reports_the_default(self):
        with mock.patch.object(window, "X11", side_effect=OSError("no display")):
            with window.shared_connection():
                self.assertEqual(window._with_x(lambda x: 1, "none"), "none")

    def test_other_threads_never_use_the_checks_connection(self):
        got = []
        with window.shared_connection():
            t = threading.Thread(target=lambda: got.append(window._with_x(lambda x: x)))
            t.start()
            t.join()
        self.assertIsNot(got[0], FakeX.opened[0])


if __name__ == "__main__":
    unittest.main()
