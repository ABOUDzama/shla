#!/usr/bin/env python3
"""Geometry checks for a motion preview, independent of the deliverable PNGs."""
import unittest

import numpy as np
from PIL import Image, ImageDraw

from sibling_preview import FLIGHT, FLIGHT_FRAMES, GUIDES, pose


class SiblingPreviewTest(unittest.TestCase):
    def setUp(self):
        self.image = Image.new('RGBA', (240, 240))
        draw = ImageDraw.Draw(self.image)
        draw.ellipse((85, 29, 155, 208), fill=(116, 89, 57, 255))
        draw.ellipse((9, 104, 230, 151), fill=(33, 99, 160, 255))
        self.original = np.asarray(self.image)

    def test_rest_is_exact_and_the_wings_move_without_touching_the_torso(self):
        for bird, guides in GUIDES.items():
            with self.subTest(bird=bird):
                self.assertTrue(np.array_equal(np.asarray(pose(self.image, guides, 0)), self.original))
                first = int(guides[0] * 239) + 1
                last = int(guides[1] * 239)
                for amplitude in (-.085, .085):
                    actual = np.asarray(pose(self.image, guides, amplitude))
                    self.assertFalse(np.array_equal(actual, self.original))
                    self.assertTrue(np.array_equal(actual[:, first:last], self.original[:, first:last]))
                    self.assertTrue(np.array_equal(actual[:39], self.original[:39]))
                    self.assertTrue(np.array_equal(actual[224:], self.original[224:]))

    def test_cycle_contains_both_extremes_with_no_duplicate_boundary(self):
        phases = list(FLIGHT.values())
        self.assertEqual(len(phases), FLIGHT_FRAMES)
        self.assertAlmostEqual(min(phases), -.085)
        self.assertAlmostEqual(max(phases), .085)
        self.assertNotAlmostEqual(phases[0], phases[-1])
        self.assertLessEqual(abs(phases[-1]-phases[0]), .043)


if __name__ == '__main__':
    unittest.main()
