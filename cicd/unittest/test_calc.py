# Unit tests voor calc.py (uitgebreid: alle 4 functies, ook delen door nul)
# Uitvoeren: python3 test_calc.py   of   python3 -m unittest -v test_calc.py
import unittest
import calc


class TestCalc(unittest.TestCase):

    def test_add(self):
        self.assertEqual(calc.add(100, 10), 110)
        self.assertEqual(calc.add(-1, 1), 0)
        self.assertEqual(calc.add(-1, -1), -2)

    def test_subtract(self):
        self.assertEqual(calc.subtract(100, 10), 90)
        self.assertEqual(calc.subtract(-1, 1), -2)
        self.assertEqual(calc.subtract(-1, -1), 0)

    def test_multiply(self):
        self.assertEqual(calc.multiply(100, 10), 1000)
        self.assertEqual(calc.multiply(-1, 1), -1)
        self.assertEqual(calc.multiply(-1, -1), 1)

    def test_divide(self):
        self.assertEqual(calc.divide(100, 10), 10)
        self.assertEqual(calc.divide(-1, 1), -1)
        self.assertEqual(calc.divide(5, 2), 2.5)

    def test_divide_by_zero(self):
        self.assertEqual(calc.divide(10, 0), "Error: Division by Zero")


if __name__ == "__main__":
    unittest.main()
