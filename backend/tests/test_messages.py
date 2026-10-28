import pytest
from app import create_app

@pytest.fixture
def client():
    app = create_app('testing')
    with app.test_client() as client:
        yield client

STUDENT_TOKEN = 'Bearer dev_test_token_student_demo_student_uid_001_john.doe@student.edu'
LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_demo_lecturer_uid_001_dr.sarah.tan@consultation.edu'

def test_list_conversations(client):
    """Test retrieving conversation list."""
    res = client.get('/api/messages/conversations', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'conversations' in data['data']

def test_get_conversation_messages(client):
    """Test retrieving messages for a specific conversation."""
    res = client.get('/api/messages/conversations/2', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert data['success'] is True
    assert 'messages' in data['data']
    assert len(data['data']['messages']) > 0

def test_send_message_validation_no_receiver(client):
    """Test validation error when receiver_id is missing."""
    res = client.post('/api/messages', json={
        'message_text': 'Hello without receiver'
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 400
    assert res.get_json()['error']['code'] == 'VALIDATION_ERROR'

def test_send_message_validation_empty_content(client):
    """Test validation error when both text and attachments are empty."""
    res = client.post('/api/messages', json={
        'receiver_id': 2,
        'message_text': '   ',
        'attachments': []
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 400

def test_send_text_message_success(client):
    """Test sending a text message successfully in dev mode."""
    res = client.post('/api/messages', json={
        'receiver_id': 2,
        'message_text': 'Hello Dr. Sarah, I have a question about my project architecture.',
        'consultation_id': 101,
        'case_id': 1
    }, headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code in [201, 200]
    data = res.get_json()
    assert data['success'] is True
    assert data['data']['message']['message_text'] == 'Hello Dr. Sarah, I have a question about my project architecture.'

def test_send_message_with_attachment_success(client):
    """Test sending message with Firebase Storage document metadata."""
    res = client.post('/api/messages', json={
        'receiver_id': 1,
        'message_text': 'Here is the review notes document.',
        'consultation_id': 101,
        'case_id': 1,
        'attachments': [
            {
                'file_name': 'Review_Notes.pdf',
                'file_type': 'application/pdf',
                'file_size': 1048576,
                'firebase_storage_path': 'consultations/101/Review_Notes.pdf',
                'download_url': 'https://firebasestorage.googleapis.com/v0/b/demo.appspot.com/o/Review_Notes.pdf'
            }
        ]
    }, headers={'Authorization': LECTURER_TOKEN})
    assert res.status_code in [201, 200]
    data = res.get_json()
    assert data['data']['message']['has_attachment'] == 1
    assert len(data['data']['message']['attachments']) == 1

def test_get_shared_files_consultation(client):
    """Test retrieving shared files for a consultation."""
    res = client.get('/api/messages/files?consultation_id=101', headers={'Authorization': STUDENT_TOKEN})
    assert res.status_code == 200
    data = res.get_json()
    assert 'files' in data['data']
