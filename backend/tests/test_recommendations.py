import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

def test_get_recommendation_weights(client):
    """Test retrieving recommendation scoring formula configuration."""
    res = client.get('/api/recommendations/weights')
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    weights = data['data']['weights']
    assert 'expertise_weight' in weights
    assert 'availability_weight' in weights
    assert 'rating_weight' in weights
    # Weights should sum to 1.0
    total = weights['expertise_weight'] + weights['availability_weight'] + weights['rating_weight']
    assert abs(total - 1.0) < 0.001

def test_get_recommendations_post(client):
    """Test computing rule-based recommendations via POST with criteria."""
    res = client.post('/api/recommendations/lecturers', json={
        'category_id': 1,
        'description': 'Need help with Flutter state management and API integration',
        'preferred_date': '2026-08-20',
        'preferred_time_start': '10:00:00',
        'preferred_time_end': '11:00:00',
        'mode': 'PHYSICAL'
    })
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    recs = data['data']['recommendations']
    assert len(recs) > 0

    # Ensure results are sorted descending by final score
    scores = [r['final_score'] for r in recs]
    assert scores == sorted(scores, reverse=True)

    # Verify score breakdown fields
    first = recs[0]
    assert 'score_breakdown' in first
    assert 'expertise_score' in first['score_breakdown']
    assert 'availability_score' in first['score_breakdown']
    assert 'rating_score' in first['score_breakdown']
    assert 'match_reasons' in first
    assert 'relevant_expertise' in first

def test_get_recommendations_get_query(client):
    """Test computing recommendations via GET query parameters."""
    res = client.get('/api/recommendations/lecturers?category_id=3&keywords=database%20normalization')
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    recs = data['data']['recommendations']
    assert len(recs) > 0
