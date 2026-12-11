"""
Integration tests for FastAPI backend endpoints and SQLAlchemy database operations.
Uses an isolated temporary SQLite database so production/dev data is never modified.
"""
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from database.database import Base, get_db
import models.all_models  # noqa: F401
import models.processing_models  # noqa: F401
from main import app


@pytest.fixture()
def client(tmp_path):
    db_file = tmp_path / "test_anpr.db"
    engine = create_engine(
        f"sqlite:///{db_file}",
        connect_args={"check_same_thread": False},
    )
    TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    Base.metadata.create_all(bind=engine)

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()
    engine.dispose()


def _register_and_login(client: TestClient, username: str = "admin_test", role: str = "ADMIN"):
    reg = client.post(
        "/auth/register",
        json={"username": username, "password": "TestPassword123!", "role": role},
    )
    assert reg.status_code == 200, reg.text
    login = client.post(
        "/auth/login",
        data={"username": username, "password": "TestPassword123!"},
    )
    assert login.status_code == 200, login.text
    token = login.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_health_and_root(client: TestClient):
    r_root = client.get("/")
    assert r_root.status_code == 200
    assert "message" in r_root.json()

    r_health = client.get("/health")
    assert r_health.status_code == 200
    assert r_health.json() == {"status": "healthy"}


def test_protected_routes_require_auth(client: TestClient):
    for path in ("/cameras", "/blacklist", "/alerts"):
        res = client.get(path)
        assert res.status_code == 401


def test_camera_and_blacklist_crud(client: TestClient):
    headers = _register_and_login(client)

    cam_payload = {
        "id": "CAM-TEST-1",
        "name": "Test Junction",
        "latitude": 18.5204,
        "longitude": 73.8567,
        "location": "Pune Test",
        "status": "ONLINE",
    }
    r_create = client.post("/cameras", json=cam_payload, headers=headers)
    assert r_create.status_code == 200, r_create.text
    assert r_create.json()["camera_id"] == "CAM-TEST-1"

    r_list = client.get("/cameras", headers=headers)
    assert r_list.status_code == 200
    assert len(r_list.json()) == 1

    r_get = client.get("/cameras/CAM-TEST-1", headers=headers)
    assert r_get.status_code == 200
    assert r_get.json()["name"] == "Test Junction"

    bl_payload = {
        "plate_number": "MH12ZZ9999",
        "category": "STOLEN",
        "reason": "Unit test blacklist",
    }
    r_bl = client.post("/blacklist", json=bl_payload, headers=headers)
    assert r_bl.status_code == 200, r_bl.text
    assert r_bl.json()["plate_number"] == "MH12ZZ9999"

    r_bl_list = client.get("/blacklist", headers=headers)
    assert r_bl_list.status_code == 200
    assert any(item["plate_number"] == "MH12ZZ9999" for item in r_bl_list.json())

    r_bl_del = client.delete("/blacklist/MH12ZZ9999", headers=headers)
    assert r_bl_del.status_code == 200


def test_analytics_ocr_and_trajectory_endpoints(client: TestClient):
    for path in (
        "/api/analytics/density",
        "/api/analytics/od-pairs",
        "/api/analytics/congestion",
        "/api/analytics/heatmap",
        "/api/analytics/avg-speed",
        "/api/analytics/route-density",
        "/api/alerts",
        "/api/anpr/detections",
    ):
        res = client.get(path)
        assert res.status_code == 200, f"{path} failed: {res.text}"

    r_ocr = client.post(
        "/api/ocr/process",
        json={"base_plate": "MH12AB1234", "force_quality_issues": ["blur"]},
    )
    assert r_ocr.status_code == 200
    assert r_ocr.json()["status"] == "success"
    assert len(r_ocr.json()["detections"]) == 1

    r_traj = client.get("/api/trajectory/MH12AB1234")
    assert r_traj.status_code == 200
    assert r_traj.json()["plate_text"] == "MH12AB1234"
