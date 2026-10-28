import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

def test_get_categories(client):
    """Test fetching all active categories."""
    res = client.get('/api/profile/categories')
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'categories' in data['data']
    assert len(data['data']['categories']) > 0

def test_student_profile_rbac(client):
    """Test student profile access: allowed for student, forbidden for others."""
    # Student accessing student profile
    res_student = client.get('/api/profile/student', headers={
        'Authorization': 'Bearer dev_test_token_student_uid_student@test.edu'
    })
    assert res_student.status_code == 200

    # Lecturer trying to access student profile
    res_lecturer = client.get('/api/profile/student', headers={
        'Authorization': 'Bearer dev_test_token_lecturer_uid_lecturer@test.edu'
    })
    assert res_lecturer.status_code == 403
    assert res_lecturer.get_json()['error']['code'] == 'FORBIDDEN_ROLE'

def test_lecturer_profile_rbac(client):
    """Test lecturer profile access: allowed for lecturer, forbidden for student."""
    # Lecturer accessing lecturer profile
    res_lecturer = client.get('/api/profile/lecturer', headers={
        'Authorization': 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'
    })
    assert res_lecturer.status_code == 200

    # Student trying to access lecturer profile
    res_student = client.get('/api/profile/lecturer', headers={
        'Authorization': 'Bearer dev_test_token_student_uid_student@test.edu'
    })
    assert res_student.status_code == 403
    assert res_student.get_json()['error']['code'] == 'FORBIDDEN_ROLE'

def test_admin_user_management_rbac(client):
    """Test admin users list access: allowed for admin, forbidden for student/lecturer."""
    # Admin accessing
    res_admin = client.get('/api/profile/admin/users', headers={
        'Authorization': 'Bearer dev_test_token_admin_uid_admin@test.edu'
    })
    assert res_admin.status_code == 200
    assert 'users' in res_admin.get_json()['data']

    # Student trying to access admin users list
    res_student = client.get('/api/profile/admin/users', headers={
        'Authorization': 'Bearer dev_test_token_student_uid_student@test.edu'
    })
    assert res_student.status_code == 403
