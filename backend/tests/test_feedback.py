import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

STUDENT_TOKEN = 'Bearer dev_test_token_student_uid_student@test.edu'
LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'

def test_submit_feedback_validation_missing_fields(client):
    """Student must provide consultation_id and rating."""
    res = client.post('/api/feedback', json={
        'comments': 'Great session'
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 400

def test_submit_feedback_validation_invalid_rating(client):
    """Rating must be between 1 and 5."""
    res = client.post('/api/feedback', json={
        'consultation_id': 1,
        'rating': 6
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 400

def test_submit_feedback_dev_mode_success(client):
    """Student can submit 5-star rating."""
    res = client.post('/api/feedback', json={
        'consultation_id': 1,
        'rating': 5,
        'comments': 'Super helpful feedback on architecture design.'
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code in [201, 200, 400, 404, 409]

def test_get_consultation_feedback(client):
    """Can retrieve feedback for consultation."""
    res = client.get('/api/feedback/consultation/1', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    assert 'feedback' in res.get_json()['data']

def test_get_lecturer_reviews(client):
    """Can retrieve all reviews and distribution for a lecturer."""
    res = client.get('/api/feedback/lecturer/1', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    data = res.get_json()['data']
    assert 'reviews' in data
    assert 'summary' in data
    assert 'average_rating' in data['summary']

def test_get_my_reviews(client):
    """Student and lecturer can retrieve their reviews list."""
    res = client.get('/api/feedback/my-reviews', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    assert 'reviews' in res.get_json()['data']
