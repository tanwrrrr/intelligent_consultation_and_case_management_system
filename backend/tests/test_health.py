import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

def test_health_check_endpoint(client):
    """
    Test that the /api/health endpoint returns a 200/503 status code with expected JSON structure.
    """
    response = client.get('/api/health')
    assert response.status_code in [200, 503]
    json_data = response.get_json()
    assert json_data is not None
    assert 'data' in json_data
    assert json_data['data']['service'] == 'Intelligent Consultation & Case Management System API'
    assert 'recommendation_weights' in json_data['data']
    assert json_data['data']['recommendation_weights']['expertise'] == 0.50
    assert json_data['data']['recommendation_weights']['availability'] == 0.30
    assert json_data['data']['recommendation_weights']['rating'] == 0.20
