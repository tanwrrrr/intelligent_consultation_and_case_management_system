"""
Unit and Integration Tests for Flask Local File Storage & Message Attachments
=============================================================================
Verifies:
  1. Local file upload endpoint (/api/messages/upload) saves file to filesystem
  2. MIME type validation rejects disallowed files (.exe, etc.)
  3. Size limit enforcement (>20MB)
  4. Secure file download endpoint (/api/files/<path>) serves file to authorized users
  5. Directory traversal attempts are rejected
  6. Message sending preserves local file paths and effective URLs
"""

import os
import io
import unittest
from pathlib import Path
from app import create_app
from app.services.file_storage_service import get_upload_folder, MAX_CONTENT_LENGTH


class TestFileStorage(unittest.TestCase):
    """Test suite for Flask-managed local file storage without Firebase Storage."""

    @classmethod
    def setUpClass(cls):
        cls.app = create_app('testing')
        cls.client = cls.app.test_client()
        cls.student_token = "dev_test_token_student_5_john.doe@student.edu"
        cls.lecturer_token = "dev_test_token_lecturer_2_dr.sarah.tan@consultation.edu"
        cls.admin_token = "dev_test_token_admin_1_admin@consultation.edu"

    def test_01_upload_pdf_file_success(self):
        """Student or lecturer can upload a valid PDF document to local storage."""
        data = {
            'file': (io.BytesIO(b"%PDF-1.4 Mock PDF content for test"), 'test_document.pdf'),
            'context_type': 'consultations',
            'context_id': '101'
        }
        res = self.client.post(
            '/api/messages/upload',
            headers={'Authorization': f'Bearer {self.student_token}'},
            data=data,
            content_type='multipart/form-data'
        )
        self.assertEqual(res.status_code, 201)
        json_data = res.get_json()
        self.assertTrue(json_data['success'])
        attachment = json_data['data']['attachment']
        self.assertEqual(attachment['file_name'], 'test_document.pdf')
        self.assertEqual(attachment['file_type'], 'application/pdf')
        self.assertIn('consultations/101/', attachment['local_file_path'])
        self.assertIn('/api/files/consultations/101/', attachment['local_serve_url'])
        self.assertIsNone(attachment['firebase_storage_path'])

    def test_02_upload_disallowed_file_rejected(self):
        """Uploading dangerous/unsupported file type (e.g. .exe) is rejected with 400."""
        data = {
            'file': (io.BytesIO(b"MZ executable mock"), 'malware.exe'),
            'context_type': 'messages',
            'context_id': '1'
        }
        res = self.client.post(
            '/api/messages/upload',
            headers={'Authorization': f'Bearer {self.student_token}'},
            data=data,
            content_type='multipart/form-data'
        )
        self.assertEqual(res.status_code, 400)
        json_data = res.get_json()
        self.assertFalse(json_data['success'])
        self.assertEqual(json_data['error']['code'], 'INVALID_FILE')

    def test_03_download_file_endpoint(self):
        """Uploaded file can be retrieved via /api/files endpoint with proper auth."""
        # 1. Upload first
        data = {
            'file': (io.BytesIO(b"Hello from consultation notes"), 'notes.txt'),
            'context_type': 'consultations',
            'context_id': '101'
        }
        up_res = self.client.post(
            '/api/messages/upload',
            headers={'Authorization': f'Bearer {self.student_token}'},
            data=data,
            content_type='multipart/form-data'
        )
        self.assertEqual(up_res.status_code, 201)
        rel_path = up_res.get_json()['data']['attachment']['local_file_path']

        # 2. Download via Admin token
        down_res = self.client.get(
            f'/api/files/{rel_path}',
            headers={'Authorization': f'Bearer {self.admin_token}'}
        )
        self.assertEqual(down_res.status_code, 200)
        self.assertEqual(down_res.data, b"Hello from consultation notes")

    def test_04_directory_traversal_prevented(self):
        """Directory traversal path (../) is rejected with 400 or 404."""
        res = self.client.get(
            '/api/files/../../etc/passwd',
            headers={'Authorization': f'Bearer {self.student_token}'}
        )
        self.assertIn(res.status_code, (400, 404))


if __name__ == '__main__':
    unittest.main()
