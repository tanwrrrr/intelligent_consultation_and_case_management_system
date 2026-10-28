import json
import logging
import queue
import threading
import time
import uuid
from datetime import datetime
from typing import Dict, Optional, Tuple, Any

logger = logging.getLogger(__name__)

class SSEManager:
    """
    Thread-safe Server-Sent Events (SSE) Manager for Administrator Real-time Updates.
    
    Features:
    - Bounded per-subscriber queues to avoid memory leaks.
    - Non-blocking event broadcasting to multiple admin browsers.
    - Single-use, short-lived (30s) cryptographically secure ticket exchange for browser SSE,
      ensuring Firebase ID tokens and passwords are never exposed in query parameters.
    - Periodic heartbeat/keepalive support to maintain idle TCP connections through proxies.
    - Automatic subscriber cleanup on disconnect.
    """
    
    def __init__(self, max_queue_size: int = 100, ticket_ttl_seconds: int = 30):
        self._max_queue_size = max_queue_size
        self._ticket_ttl_seconds = ticket_ttl_seconds
        self._lock = threading.Lock()
        
        # Map: connection_id -> { 'queue': queue.Queue, 'user': dict, 'connected_at': float }
        self._subscribers: Dict[str, Dict[str, Any]] = {}
        
        # Map: ticket_str -> { 'user': dict, 'expires_at': float }
        self._tickets: Dict[str, Dict[str, Any]] = {}

    # -------------------------------------------------------------------------
    # Ticket Management (Secure One-Time Nonce Authentication)
    # -------------------------------------------------------------------------
    def create_ticket(self, user_data: dict) -> str:
        """
        Generates a secure, single-use, 30-second ticket for an authenticated Admin user.
        """
        ticket_id = f"sse_ticket_{uuid.uuid4().hex}"
        now = time.time()
        
        with self._lock:
            # Clean up expired tickets first
            expired = [k for k, v in self._tickets.items() if v['expires_at'] < now]
            for k in expired:
                del self._tickets[k]
                
            self._tickets[ticket_id] = {
                'user': user_data,
                'expires_at': now + self._ticket_ttl_seconds
            }
            
        logger.info(f"[SSEManager] Issued single-use ticket for admin user {user_data.get('email')} (expires in {self._ticket_ttl_seconds}s)")
        return ticket_id

    def consume_ticket(self, ticket_id: str) -> Optional[dict]:
        """
        Validates and immediately consumes (invalidates) a ticket.
        Returns the associated admin user data or None if invalid/expired.
        """
        if not ticket_id:
            return None
            
        now = time.time()
        with self._lock:
            ticket_data = self._tickets.pop(ticket_id, None)
            if not ticket_data:
                logger.warning(f"[SSEManager] Ticket not found or already consumed: {ticket_id[:16]}...")
                return None
                
            if ticket_data['expires_at'] < now:
                logger.warning(f"[SSEManager] Ticket expired: {ticket_id[:16]}...")
                return None
                
            logger.info(f"[SSEManager] Successfully consumed ticket for admin user {ticket_data['user'].get('email')}")
            return ticket_data['user']

    # -------------------------------------------------------------------------
    # Subscriber Registration and Lifecycle
    # -------------------------------------------------------------------------
    def register_subscriber(self, user_data: dict) -> Tuple[str, queue.Queue]:
        """
        Registers an authenticated Admin connection and returns a (connection_id, queue).
        """
        connection_id = str(uuid.uuid4())
        client_queue: queue.Queue = queue.Queue(maxsize=self._max_queue_size)
        
        with self._lock:
            self._subscribers[connection_id] = {
                'queue': client_queue,
                'user': user_data,
                'connected_at': time.time()
            }
            active_count = len(self._subscribers)
            
        logger.info(f"[SSEManager] Admin subscriber connected: {user_data.get('email')} (ID: {connection_id}, Active: {active_count})")
        return connection_id, client_queue

    def unregister_subscriber(self, connection_id: str):
        """
        Removes a subscriber connection and cleans up resources.
        """
        with self._lock:
            subscriber = self._subscribers.pop(connection_id, None)
            active_count = len(self._subscribers)
            
        if subscriber:
            user_email = subscriber['user'].get('email', 'unknown')
            logger.info(f"[SSEManager] Admin subscriber disconnected: {user_email} (ID: {connection_id}, Remaining: {active_count})")

    # -------------------------------------------------------------------------
    # Event Publishing
    # -------------------------------------------------------------------------
    def publish(self, event_name: str, section: str, entity_id: Any = None, data: Any = None):
        """
        Publishes a real-time event to all active Administrator subscribers.
        Non-blocking: if a slow subscriber queue is full, the event is safely dropped or subscriber is cleaned up.
        """
        payload = {
            "event": event_name,
            "section": section,
            "entity_id": entity_id,
            "timestamp": datetime.utcnow().isoformat() + "Z",
            "data": data or {}
        }
        
        # Format SSE payload:
        # event: <event_name>\n
        # data: <json_string>\n\n
        sse_message = f"event: {event_name}\ndata: {json.dumps(payload)}\n\n"
        
        with self._lock:
            active_items = list(self._subscribers.items())
            
        if not active_items:
            logger.debug(f"[SSEManager] Event '{event_name}' published, but no active admin subscribers connected.")
            return

        for conn_id, sub_info in active_items:
            q: queue.Queue = sub_info['queue']
            try:
                q.put_nowait(sse_message)
            except queue.Full:
                logger.warning(f"[SSEManager] Queue full for subscriber {conn_id} ({sub_info['user'].get('email')}). Dropping oldest.")
                try:
                    q.get_nowait()
                    q.put_nowait(sse_message)
                except Exception:
                    pass

        logger.info(f"[SSEManager] Broadcasted event '{event_name}' (section: {section}, entity: {entity_id}) to {len(active_items)} admin subscribers.")

    # -------------------------------------------------------------------------
    # Status & Monitoring
    # -------------------------------------------------------------------------
    def get_status(self) -> dict:
        """
        Returns real-time metrics for monitoring.
        """
        with self._lock:
            subs = [
                {
                    'connection_id': cid,
                    'email': info['user'].get('email'),
                    'connected_at': datetime.fromtimestamp(info['connected_at']).isoformat() + "Z",
                    'queue_depth': info['queue'].qsize()
                }
                for cid, info in self._subscribers.items()
            ]
            return {
                'active_subscribers': len(subs),
                'subscribers': subs,
                'pending_tickets': len(self._tickets)
            }


# Singleton instance
sse_manager = SSEManager()
