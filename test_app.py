"""Unit-Tests vor dem Build (laufen auf dem Host, ohne Container)."""
import unittest

from app import greeting, health


class TestApp(unittest.TestCase):
    def test_greeting_contains_hallo_welt_and_version(self):
        self.assertEqual(greeting("v1"), "Hallo Welt (v1)")

    def test_health_ok(self):
        self.assertEqual(health("v2"), {"status": "ok", "version": "v2"})


if __name__ == "__main__":
    unittest.main()
