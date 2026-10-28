import pytest
from app import create_app

ADMIN_TOKEN = 'Bearer dev_test_token_admin_uid_admin@test.edu'
STUDENT_TOKEN = 'Bearer dev_test_token_student_uid_student@test.edu'

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client


def test_admin_summary_success(client):
    """Admin can retrieve the platform summary analytics."""
    res = client.get('/api/analytics/admin/summary', headers={'Authorization': ADMIN_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    body = data['data']
    assert 'users' in body
    assert 'consultations' in body
    assert 'cases' in body
    assert 'feedback' in body
    assert 'waiting_list' in body


def test_admin_summary_user_counts(client):
    """Summary users section contains expected role keys."""
    res = client.get('/api/analytics/admin/summary', headers={'Authorization': ADMIN_TOKEN})
    assert res.status_code == 200
    users = res.get_json()['data']['users']
    assert 'total' in users
    assert 'by_role' in users
    assert users['total'] >= 0


def test_admin_summary_consultation_fields(client):
    """Summary consultations section has all required KPI fields."""
    res = client.get('/api/analytics/admin/summary', headers={'Authorization': ADMIN_TOKEN})
    c = res.get_json()['data']['consultations']
    for key in ['total', 'completed', 'completion_rate_pct', 'status_breakdown',
                'weekly_trend', 'category_breakdown', 'mode_breakdown']:
        assert key in c, f"Missing key: {key}"


def test_admin_summary_forbidden_for_student(client):
    """Students must not be able to access admin analytics."""
    res = client.get('/api/analytics/admin/summary', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 403


def test_lecturer_workload_success(client):
    """Admin can retrieve lecturer workload metrics."""
    res = client.get('/api/analytics/lecturer/workload', headers={'Authorization': ADMIN_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'lecturers' in data['data']
    assert isinstance(data['data']['lecturers'], list)


def test_lecturer_workload_fields(client):
    """Each lecturer in workload has required fields."""
    res = client.get('/api/analytics/lecturer/workload', headers={'Authorization': ADMIN_TOKEN})
    lecturers = res.get_json()['data']['lecturers']
    if lecturers:
        lec = lecturers[0]
        for key in ['lecturer_id', 'name', 'department', 'total_consultations',
                    'completed', 'completion_rate_pct', 'active_cases', 'avg_rating']:
            assert key in lec, f"Missing field: {key}"


def test_lecturer_workload_forbidden_for_student(client):
    """Students must not be able to access lecturer workload."""
    res = client.get('/api/analytics/lecturer/workload', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 403


def test_feedback_overview_success(client):
    """Admin can retrieve the feedback analytics overview."""
    res = client.get('/api/analytics/feedback/overview', headers={'Authorization': ADMIN_TOKEN})
    assert res.status_code == 200
    data = res.get_json()['data']
    assert 'total_reviews' in data
    assert 'rating_distribution' in data
    assert 'by_category' in data


def test_feedback_overview_rating_distribution(client):
    """Rating distribution has exactly 5 entries (1–5 stars)."""
    res = client.get('/api/analytics/feedback/overview', headers={'Authorization': ADMIN_TOKEN})
    dist = res.get_json()['data']['rating_distribution']
    assert len(dist) == 5
    stars = [d['star'] for d in dist]
    assert stars == [1, 2, 3, 4, 5]
