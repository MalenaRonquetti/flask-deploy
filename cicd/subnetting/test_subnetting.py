# Unit tests voor subnetting.py
# Uitvoeren: python3 test_subnetting.py   of   python3 -m unittest -v test_subnetting.py
import unittest
import subnetting as sn


class TestSubnetting(unittest.TestCase):

    def test_prefix_for_hosts(self):
        self.assertEqual(sn.prefix_for_hosts(2), 30)
        self.assertEqual(sn.prefix_for_hosts(6), 29)
        self.assertEqual(sn.prefix_for_hosts(7), 28)
        self.assertEqual(sn.prefix_for_hosts(50), 26)
        self.assertEqual(sn.prefix_for_hosts(62), 26)
        self.assertEqual(sn.prefix_for_hosts(63), 25)
        self.assertEqual(sn.prefix_for_hosts(250), 24)

    def test_invalid_input(self):
        for bad in (0, 1, 251, 1000, -5):
            with self.assertRaises(ValueError):
                sn.prefix_for_hosts(bad)

    def test_subnet_mask(self):
        self.assertEqual(sn.subnet_mask(24), "255.255.255.0")
        self.assertEqual(sn.subnet_mask(26), "255.255.255.192")
        self.assertEqual(sn.subnet_mask(30), "255.255.255.252")

    def test_addresses(self):
        self.assertEqual(sn.total_addresses(26), 64)
        self.assertEqual(sn.usable_addresses(26), 62)
        self.assertEqual(sn.usable_addresses(30), 2)

    def test_subnets(self):
        s = sn.subnets(26)
        self.assertEqual(len(s), 4)
        self.assertEqual(s[0], {"network": "192.168.0.0", "first": "192.168.0.1",
                                "last": "192.168.0.62", "broadcast": "192.168.0.63"})
        self.assertEqual(s[3]["network"], "192.168.0.192")
        self.assertEqual(s[3]["broadcast"], "192.168.0.255")
        self.assertEqual(len(sn.subnets(30)), 64)


if __name__ == "__main__":
    unittest.main()
