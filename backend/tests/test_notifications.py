import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

STUDENT_TOKEN = 'Bearer dev_test_token_student_uid_student@test.edu'
LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'
ADMIN_TOKEN = 'Bearer dev_test_token_admin_uid_admin@test.edu'

def test_get_notifications_requires_auth(client):
    """Notification endpoint requires authentication."""
    res = client.get('/api/notifications')
    assert res.status_code == 401

def test_get_notifications_list(client):
    """Authenticated user can fetch notifications."""
    res = client.get('/api/notifications', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    json_data = res.get_json()
    assert json_data['success'] is True
    assert 'data' in json_data
    assert 'unread_count' in json_data

def test_get_unread_notification_count(client):
    """Authenticated user can fetch unread count badge."""
    res = client.get('/api/notifications/unread-count', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    json_data = res.get_json()
    assert json_data['success'] is True
    assert 'unread_count' in json_data
    assert isinstance(json_data['unread_count'], int)

def test_create_test_notification(client):
    """User can trigger a test notification."""
    res = client.post('/api/notifications/test', json={
        'title': 'Consultation Scheduled',
        'body': 'Your consultation with Dr. Sarah Tan is confirmed for tomorrow.',
        'type': 'BOOKING',
        'reference_id': 101,
        'reference_type': 'CONSULTATION'
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 201
    json_data = res.get_json()
    assert json_data['success'] is True
    assert 'notification_id' in json_data

def test_register_fcm_token(client):
    """User can register device FCM push token."""
    res = client.post('/api/notifications/fcm-token', json={
        'fcm_token': 'sample_device_fcm_token_xyz123'
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    assert res.get_json()['success'] is True

def test_register_fcm_token_missing(client):
    """Missing fcm_token returns 400."""
    res = client.post('/api/notifications/fcm-token', json={}, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 400

def test_mark_all_read(client):
    """User can mark all unread notifications as read."""
    res = client.put('/api/notifications/mark-all-read', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    json_data = res.get_json()
    assert json_data['success'] is True
    assert json_data['unread_count'] == 0
