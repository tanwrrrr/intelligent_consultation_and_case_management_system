import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

def test_list_lecturers_discovery(client):
    """Test public/student lecturer discovery endpoint."""
    res = client.get('/api/consultations/lecturers')
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'lecturers' in data['data']
    assert len(data['data']['lecturers']) > 0

def test_lecturer_slots_flow(client):
    """Test lecturer creating and listing availability slots."""
    # List slots
    res_list = client.get('/api/consultations/slots', headers={
        'Authorization': 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'
    })
    assert res_list.status_code == 200
    assert 'slots' in res_list.get_json()['data']

    # Create slot
    res_create = client.post('/api/consultations/slots', json={
        'slot_date': '2026-08-20',
        'start_time': '10:00:00',
        'end_time': '11:00:00',
        'recurrence_type': 'NONE'
    }, headers={
        'Authorization': 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'
    })
    assert res_create.status_code in [201, 200]

def test_student_booking_flow(client):
    """Test student booking consultation request."""
    res_book = client.post('/api/consultations/book', json={
        'lecturer_profile_id': 1,
        'consultation_date': '2026-08-20',
        'start_time': '10:00:00',
        'end_time': '11:00:00',
        'category_id': 1,
        'title': 'FYP Architecture Review',
        'description': 'Reviewing clean architecture and database indexes.',
        'mode': 'PHYSICAL',
        'meeting_link_or_venue': 'Block B, Room 302'
    }, headers={
        'Authorization': 'Bearer dev_test_token_student_uid_student@test.edu'
    })
    assert res_book.status_code in [201, 409] # 201 Created or 409 Conflict

def test_consultation_status_update_rejection_requires_reason(client):
    """Test lecturer rejecting consultation requires rejection_reason."""
    res = client.put('/api/consultations/1/status', json={
        'status': 'REJECTED'
        # missing rejection_reason
    }, headers={
        'Authorization': 'Bearer dev_test_token_lecturer_uid_dr.sarah@test.edu'
    })
    assert res.status_code == 400
    assert res.get_json()['error']['code'] == 'VALIDATION_ERROR'
