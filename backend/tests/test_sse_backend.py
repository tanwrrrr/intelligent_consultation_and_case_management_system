import unittest
import json
import time
import threading
from app import create_app
from app.services.sse_service import sse_manager

ADMIN_TOKEN = 'Bearer dev_test_token_admin_demo_admin_uid_001_admin@consultation.edu'
STUDENT_TOKEN = 'Bearer dev_test_token_student_demo_student_uid_001_john.doe@student.edu'
LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_demo_lecturer_uid_001_dr.sarah.tan@consultation.edu'

class TestSSEBackend(unittest.TestCase):
    def setUp(self):
        self.app = create_app('testing')
        self.client = self.app.test_client()

    def test_01_admin_ticket_generation(self):
        """Admin can request a single-use SSE ticket."""
        res = self.client.post(
            '/api/admin/events/ticket',
            headers={'Authorization': ADMIN_TOKEN}
        )
        self.assertEqual(res.status_code, 200)
        data = res.get_json()['data']
        self.assertIn('ticket', data)
        self.assertTrue(data['ticket'].startswith('sse_ticket_'))
        self.assertEqual(data['expires_in_seconds'], 30)

    def test_02_student_rejected_from_ticket(self):
        """Students must be rejected with 403 Forbidden."""
        res = self.client.post(
            '/api/admin/events/ticket',
            headers={'Authorization': STUDENT_TOKEN}
        )
        self.assertEqual(res.status_code, 403)

    def test_03_lecturer_rejected_from_ticket(self):
        """Lecturers must be rejected with 403 Forbidden."""
        res = self.client.post(
            '/api/admin/events/ticket',
            headers={'Authorization': LECTURER_TOKEN}
        )
        self.assertEqual(res.status_code, 403)

    def test_04_unauthenticated_rejected(self):
        """Unauthenticated access must be rejected with 401 Unauthorized."""
        res = self.client.post('/api/admin/events/ticket')
        self.assertEqual(res.status_code, 401)

    def test_05_ticket_is_single_use(self):
        """A ticket can only be consumed once."""
        res = self.client.post(
            '/api/admin/events/ticket',
            headers={'Authorization': ADMIN_TOKEN}
        )
        ticket = res.get_json()['data']['ticket']

        # First consumption
        user1 = sse_manager.consume_ticket(ticket)
        self.assertIsNotNone(user1)

        # Second consumption must fail (None)
        user2 = sse_manager.consume_ticket(ticket)
        self.assertIsNone(user2)

    def test_06_sse_streaming_connection(self):
        """Admin can connect to SSE stream with Authorization header and receive connection greeting."""
        response = self.client.get(
            '/api/admin/events',
            headers={'Authorization': ADMIN_TOKEN}
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.mimetype, 'text/event-stream')

        # Read the first event (connection.established)
        line_generator = response.iter_encoded()
        first_chunk = next(line_generator).decode('utf-8')
        self.assertIn('event: connection.established', first_chunk)
        self.assertIn('Connected to Administrator Real-time Event Stream', first_chunk)

    def test_07_event_publishing_to_subscriber(self):
        """Published events reach registered subscribers in correct SSE format."""
        user_data = {'id': 1, 'email': 'admin@consultation.edu', 'role_name': 'ADMIN'}
        conn_id, client_queue = sse_manager.register_subscriber(user_data)

        try:
            # Publish event
            sse_manager.publish(
                event_name='consultation.created',
                section='consultations',
                entity_id=999,
                data={'status': 'PENDING', 'title': 'Test Consultation'}
            )

            # Check message in queue
            msg = client_queue.get(timeout=2)
            self.assertIn('event: consultation.created', msg)
            self.assertIn('"section": "consultations"', msg)
            self.assertIn('"entity_id": 999', msg)
            self.assertIn('"status": "PENDING"', msg)
        finally:
            sse_manager.unregister_subscriber(conn_id)

    def test_08_sse_status_endpoint(self):
        """Admin can retrieve SSE monitoring status."""
        res = self.client.get(
            '/api/admin/events/status',
            headers={'Authorization': ADMIN_TOKEN}
        )
        self.assertEqual(res.status_code, 200)
        data = res.get_json()['data']
        self.assertIn('active_subscribers', data)

if __name__ == '__main__':
    unittest.main()
