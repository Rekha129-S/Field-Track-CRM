from fastapi.testclient import TestClient

from main import app


def test_local_flutter_web_origin_can_call_face_api():
    with TestClient(app) as client:
        response = client.options(
            "/face/status",
            headers={
                "Origin": "http://localhost:52641",
                "Access-Control-Request-Method": "GET",
                "Access-Control-Request-Headers": "authorization",
            },
        )

    assert response.status_code == 200
    assert (
        response.headers["access-control-allow-origin"]
        == "http://localhost:52641"
    )
