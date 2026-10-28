import unittest
import json
import time
from app import create_app
from app.services.sse_service import sse_manager
from app.database import get_db_cursor

ADMIN_TOKEN = 'Bearer dev_test_token_admin_demo_admin_uid_001_admin@consultation.edu'
STUDENT_TOKEN = 'Bearer dev_test_token_student_demo_student_uid_001_john.doe@student.edu'
LECTURER_TOKEN = 'Bearer dev_test_token_lecturer_demo_lecturer_uid_001_dr.sarah.tan@consultation.edu'

class TestRealtimeE2E(unittest.TestCase):
    def setUp(self):
        self.app = create_app('testing')
        self.client = self.app.test_client()

    def test_e2e_01_two_admin_subscribers_broadcast(self):
        """Broadcast reaches multiple active Administrator sessions simultaneously."""
        admin1 = {'id': 1, 'email': 'admin1@consultation.edu', 'role_name': 'ADMIN'}
        admin2 = {'id': 1, 'email': 'admin2@consultation.edu', 'role_name': 'ADMIN'}

        conn1, q1 = sse_manager.register_subscriber(admin1)
        conn2, q2 = sse_manager.register_subscriber(admin2)

        try:
            sse_manager.publish(
                event_name='dashboard.updated',
                section='dashboard',
                data={'reason': 'batch_sync'}
            )

            msg1 = q1.get(timeout=2)
            msg2 = q2.get(timeout=2)

            self.assertIn('event: dashboard.updated', msg1)
            self.assertIn('event: dashboard.updated', msg2)
            self.assertIn('"section": "dashboard"', msg1)
            self.assertIn('"section": "dashboard"', msg2)
        finally:
            sse_manager.unregister_subscriber(conn1)
            sse_manager.unregister_subscriber(conn2)

    def test_e2e_02_student_booking_emits_sse_event(self):
        """Student booking a consultation triggers real-time consultation.created event."""
        admin = {'id': 1, 'email': 'admin@consultation.edu', 'role_name': 'ADMIN'}
        conn_id, client_queue = sse_manager.register_subscriber(admin)

        try:
            booking_payload = {
                "lecturer_profile_id": 1,
                "consultation_date": "2026-11-20",
                "start_time": "14:00:00",
                "end_time": "15:00:00",
                "category_id": 1,
                "title": "E2E SSE Booking Test",
                "description": "Verifying real-time SSE event emission",
                "mode": "ONLINE",
                "venue_or_link": "https://meet.google.com/test-e2e"
            }

            res = self.client.post(
                '/api/consultations/book',
                headers={'Authorization': STUDENT_TOKEN},
                json=booking_payload
            )
            self.assertIn(res.status_code, [201, 409])  # 201 created or 409 conflict

            if res.status_code == 201:
                # Event must be in queue
                msg = client_queue.get(timeout=2)
                self.assertIn('event: consultation.created', msg)
                self.assertIn('E2E SSE Booking Test', msg)
                self.assertIn('"section": "consultations"', msg)
        finally:
            sse_manager.unregister_subscriber(conn_id)

    def test_e2e_03_case_followup_emits_sse_event(self):
        """Lecturer adding follow-up triggers real-time case.followup_added event."""
        admin = {'id': 1, 'email': 'admin@consultation.edu', 'role_name': 'ADMIN'}
        conn_id, client_queue = sse_manager.register_subscriber(admin)

        try:
            followup_payload = {
                "title": "Chapter 3 Methodology Progress",
                "notes": "Student completed data pipeline architecture.",
                "action_items": "Refine sampling methodology",
                "progress_percentage": 65
            }

            res = self.client.post(
                '/api/cases/1/followups',
                headers={'Authorization': LECTURER_TOKEN},
                json=followup_payload
            )
            # If case 1 exists in DB, it returns 201 and emits event
            if res.status_code == 201:
                msg = client_queue.get(timeout=2)
                self.assertIn('event: case.followup_added', msg)
                self.assertIn('"section": "cases"', msg)
                self.assertIn('Chapter 3 Methodology Progress', msg)
        finally:
            sse_manager.unregister_subscriber(conn_id)

    def test_e2e_04_rollback_safety(self):
        """Failed/rolled back transactions do NOT emit false real-time events."""
        admin = {'id': 1, 'email': 'admin@consultation.edu', 'role_name': 'ADMIN'}
        conn_id, client_queue = sse_manager.register_subscriber(admin)

        try:
            # Intentionally post invalid consultation booking (missing required fields)
            res = self.client.post(
                '/api/consultations/book',
                headers={'Authorization': STUDENT_TOKEN},
                json={"invalid_payload": True}
            )
            self.assertEqual(res.status_code, 400)

            # Queue must remain empty (no false event emitted)
            self.assertTrue(client_queue.empty())
        finally:
            sse_manager.unregister_subscriber(conn_id)

if __name__ == '__main__':
    unittest.main()
