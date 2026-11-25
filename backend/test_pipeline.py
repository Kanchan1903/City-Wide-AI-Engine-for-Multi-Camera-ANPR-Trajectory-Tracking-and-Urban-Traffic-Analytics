import cv2
import json
import os
import glob
import logging
import pytest

logging.basicConfig(level=logging.INFO)

from services.pipeline import ANPRPipeline


def _find_test_image():
    """Find an available test image in known locations."""
    # Prefer processed crops — they are real ANPR images
    crops = sorted(glob.glob(os.path.join(os.path.dirname(__file__), 'data', 'processed', '*.jpg')))
    for path in crops:
        img = cv2.imread(path)
        if img is not None:
            return path, img

    # Fallback to any jpg in root
    root = os.path.dirname(__file__)
    for name in os.listdir(root):
        if name.lower().endswith(('.jpg', '.jpeg', '.png')):
            path = os.path.join(root, name)
            img = cv2.imread(path)
            if img is not None:
                return path, img

    return None, None


def test_pipeline_with_valid_image():
    """Pipeline should process a valid image without raising."""
    img_path, img = _find_test_image()
    assert img is not None, "No loadable test image found under backend/data/processed/ or backend/"

    pipeline = ANPRPipeline()
    results = pipeline.process_image(img, "TEST_CAM")

    # Basic contract: result must be a list (may be empty for non-plate images)
    assert isinstance(results, list), f"Expected list, got {type(results)}"
    print(f"\nProcessed: {img_path}")
    print(json.dumps(results, indent=2))


def test_pipeline_rejects_none_image():
    """Pipeline should handle None gracefully (not crash with AttributeError)."""
    pipeline = ANPRPipeline()
    results = pipeline.process_image(None, "TEST_CAM")
    # Must return an empty list, not raise
    assert results == [], f"Expected [] for None input, got {results}"
