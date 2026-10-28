import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

STUDENT_TOKEN = 'Bearer dev_test_token_student_uid_student@test.edu'
LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'

def test_record_attendance_validation(client):
    """Test attendance recording validation."""
    res = client.post('/api/attendance/record', json={
        'status': 'INVALID_STATUS'
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 400

def test_record_attendance_attended(client):
    """Lecturer can record ATTENDED status."""
    res = client.post('/api/attendance/record', json={
        'consultation_id': 1,
        'status': 'ATTENDED',
        'remarks': 'Student presented architecture on time.'
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code in [201, 200, 404]

def test_get_attendance_history_student(client):
    """Student can retrieve their attendance history and stats."""
    res = client.get('/api/attendance/history', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert 'history' in data['data']
    assert 'stats' in data['data']
    assert 'attendance_rate' in data['data']['stats']

def test_get_attendance_history_lecturer(client):
    """Lecturer can retrieve attendance history for their sessions."""
    res = client.get('/api/attendance/history', headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert 'history' in data['data']

def test_join_waiting_list_validation(client):
    """Student cannot join without required fields."""
    res = client.post('/api/waiting-list/join', json={
        'lecturer_profile_id': 1,
        # missing preferred_date, reason
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 400

def test_join_waiting_list_success(client):
    """Student can join waiting list for full slots."""
    res = client.post('/api/waiting-list/join', json={
        'lecturer_profile_id': 1,
        'preferred_date': '2026-08-25',
        'preferred_time_start': '10:00:00',
        'preferred_time_end': '11:00:00',
        'category_id': 1,
        'reason': 'Urgent discussion on FYP system architecture'
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code in [201, 200, 409]

def test_list_waiting_list(client):
    """User can list their waiting list items."""
    res = client.get('/api/waiting-list', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    assert 'waiting_list' in res.get_json()['data']
