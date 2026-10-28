import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'
STUDENT_TOKEN = 'Bearer dev_test_token_student_uid_student@test.edu'

def test_lecturer_can_list_cases(client):
    """Lecturer can retrieve their case list."""
    res = client.get('/api/cases', headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'cases' in data['data']

def test_student_can_view_own_cases(client):
    """Student can retrieve their own cases."""
    res = client.get('/api/cases', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'cases' in data['data']

def test_lecturer_create_case_validation(client):
    """Case creation without required fields returns 400."""
    res = client.post('/api/cases', json={
        'title': 'Incomplete Case',
        # Missing description and student_profile_id
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 400
    assert res.get_json()['error']['code'] == 'VALIDATION_ERROR'

def test_lecturer_create_case_success(client):
    """Lecturer can successfully create a case in dev mode."""
    res = client.post('/api/cases', json={
        'title': 'FYP Research Methodology Support',
        'description': 'Ongoing support for research methodology and literature review.',
        'student_profile_id': 1,
        'category_id': 2,
        'priority': 'HIGH'
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code in [201, 200]

def test_get_case_detail_dev_mode(client):
    """Case detail endpoint returns case + followups in dev mode."""
    res = client.get('/api/cases/1', headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert 'case' in data['data']
    assert 'followups' in data['data']

def test_add_followup_validation(client):
    """Follow-up without required notes returns 400."""
    res = client.post('/api/cases/1/followups', json={
        'title': 'Session 2',
        # missing 'notes'
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 400

def test_add_followup_success(client):
    """Lecturer can add a follow-up record in dev mode."""
    res = client.post('/api/cases/1/followups', json={
        'title': 'Literature Review Session',
        'notes': 'Reviewed draft literature review. Needs more peer-reviewed sources.',
        'action_items': '1. Add 10 journal sources\n2. Rewrite Section 2.3',
        'progress_percentage': 60
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code in [201, 200]

def test_update_case_status_resolved_requires_summary(client):
    """RESOLVED status without resolution_summary returns 400."""
    res = client.put('/api/cases/1/status', json={
        'status': 'RESOLVED'
        # missing resolution_summary
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 400

def test_update_case_status_in_progress(client):
    """Updating case to IN_PROGRESS succeeds without summary."""
    res = client.put('/api/cases/1/status', json={
        'status': 'IN_PROGRESS',
        'progress_percentage': 50
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 200

def test_get_consultable_students(client):
    """Lecturer can retrieve list of students they have consulted."""
    res = client.get('/api/cases/students', headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code == 200
    assert 'students' in res.get_json()['data']
