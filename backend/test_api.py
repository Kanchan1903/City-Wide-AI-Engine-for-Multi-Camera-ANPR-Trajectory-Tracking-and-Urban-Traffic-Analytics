"""
Integration test: ANPR API endpoint.
Requires the backend server to be running on localhost:8001.
Skip gracefully if the server is not available.
"""
import os
import glob
import pytest
import requests

BASE_URL = "http://localhost:8001"


def _find_valid_image():
    """Return path to a loadable image for upload."""
    crops = sorted(glob.glob(os.path.join(os.path.dirname(__file__), 'data', 'processed', '*.jpg')))
    for path in crops:
        if os.path.getsize(path) > 500:  # skip tiny/corrupt files
            return path
    return None


def _server_available():
    try:
        requests.get(f"{BASE_URL}/docs", timeout=3)
        return True
    except Exception:
        return False


@pytest.mark.skipif(not _server_available(), reason="Backend server not running on localhost:8001")
def test_anpr_process_image_endpoint():
    """POST /api/anpr/process-image with a real image should return 200 and a results list."""
    img_path = _find_valid_image()
    assert img_path is not None, "No valid test image found in data/processed/"

    with open(img_path, 'rb') as f:
        files = {'file': (os.path.basename(img_path), f, 'image/jpeg')}
        data = {'camera_id': 'TEST_CAM'}
        response = requests.post(f"{BASE_URL}/api/anpr/process-image", files=files, data=data, timeout=60)

    assert response.status_code == 200, f"Expected 200, got {response.status_code}: {response.text}"
    body = response.json()
    assert isinstance(body, (dict, list)), f"Unexpected response shape: {body}"
    print(f"\nANPR endpoint response: {body}")


@pytest.mark.skipif(not _server_available(), reason="Backend server not running on localhost:8001")
def test_health_endpoint():
    """GET /health (or /) should return 200."""
    for path in ["/health", "/"]:
        try:
            r = requests.get(f"{BASE_URL}{path}", timeout=5)
            if r.status_code == 200:
                return
        except Exception:
            pass
    pytest.fail("No health endpoint returned 200")
