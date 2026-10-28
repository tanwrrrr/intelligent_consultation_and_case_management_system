import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

def test_register_sync_validation_error(client):
    """Test register-sync fails when required fields are missing."""
    res = client.post('/api/auth/register-sync', json={})
    assert res.status_code == 400
    data = res.get_json()
    assert data['success'] is False
    assert data['error']['code'] == 'VALIDATION_ERROR'

def test_register_sync_success(client):
    """Test register-sync succeeds with valid dev token and fields."""
    res = client.post('/api/auth/register-sync', json={
        'id_token': 'dev_test_token_student_uid_test_student@student.edu',
        'email': 'student@student.edu',
        'full_name': 'Test Student',
        'role': 'STUDENT',
        'student_or_staff_id': 'STU-9999',
        'faculty_or_department': 'Faculty of Computing',
        'program': 'Computer Science',
        'year_of_study': 2
    })
    assert res.status_code in [201, 409] # 201 Created or 409 already registered
    data = res.get_json()
    if res.status_code == 201:
        assert data['success'] is True
        assert data['data']['user']['email'] == 'student@student.edu'

def test_login_sync_success(client):
    """Test login-sync returns user info and role."""
    res = client.post('/api/auth/login-sync', json={
        'id_token': 'dev_test_token_lecturer_uid_lecturer@test.edu',
        'email': 'dr.sarah.tan@consultation.edu'
    })
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'user' in data['data']
    assert data['data']['user']['role_name'] in ['LECTURER', 'STUDENT', 'ADMIN']

def test_unauthorized_access(client):
    """Test accessing protected route without auth token returns 401."""
    res = client.get('/api/auth/me')
    assert res.status_code == 401
    data = res.get_json()
    assert data['success'] is False
    assert data['error']['code'] == 'UNAUTHORIZED'

def test_authorized_access_with_token(client):
    """Test accessing /api/auth/me with valid Bearer token."""
    res = client.get('/api/auth/me', headers={
        'Authorization': 'Bearer dev_test_token_student_uid_student@test.edu'
    })
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'user' in data['data']
