import os
import json
from typing import Dict, List, Optional
from fastapi import WebSocket
from sqlalchemy.orm import Session
try:
    from .models import DeviceToken, UserRole, User
except ImportError:
    from models import DeviceToken, UserRole, User

# WebSocket Connection Manager for Real-Time Sync across internet/remote clients
class ConnectionManager:
    def __init__(self):
        # Maps user_id -> List[WebSocket]
        self.active_connections: Dict[int, List[WebSocket]] = {}
        # Unauthenticated / guest listeners
        self.broadcast_pool: List[WebSocket] = []

    async def connect(self, websocket: WebSocket, user_id: Optional[int] = None):
        await websocket.accept()
        if user_id:
            if user_id not in self.active_connections:
                self.active_connections[user_id] = []
            self.active_connections[user_id].append(websocket)
        else:
            self.broadcast_pool.append(websocket)

    def disconnect(self, websocket: WebSocket, user_id: Optional[int] = None):
        if user_id and user_id in self.active_connections:
            if websocket in self.active_connections[user_id]:
                self.active_connections[user_id].remove(websocket)
            if not self.active_connections[user_id]:
                del self.active_connections[user_id]
        elif websocket in self.broadcast_pool:
            self.broadcast_pool.remove(websocket)

    async def broadcast(self, message: dict):
        """Broadcasts event to all active connected clients across mobile data/Wi-Fi"""
        payload = json.dumps(message)
        # 1. Send to user specific connections
        for user_id, conns in list(self.active_connections.items()):
            for conn in list(conns):
                try:
                    await conn.send_text(payload)
                except Exception:
                    self.disconnect(conn, user_id)
        # 2. Send to broadcast pool
        for conn in list(self.broadcast_pool):
            try:
                await conn.send_text(payload)
            except Exception:
                self.disconnect(conn)

    async def send_personal(self, user_id: int, message: dict):
        """Send message specifically to a user's devices"""
        payload = json.dumps(message)
        if user_id in self.active_connections:
            for conn in list(self.active_connections[user_id]):
                try:
                    await conn.send_text(payload)
                except Exception:
                    self.disconnect(conn, user_id)

ws_manager = ConnectionManager()


# Firebase Cloud Messaging (FCM) Integration
FCM_INITIALIZED = False
FIREBASE_CRED_PATH = os.getenv("FIREBASE_CREDENTIALS_PATH", "firebase-service-account.json")

def init_firebase():
    global FCM_INITIALIZED
    if FCM_INITIALIZED:
        return True
    try:
        import firebase_admin
        from firebase_admin import credentials
        if os.path.exists(FIREBASE_CRED_PATH):
            cred = credentials.Certificate(FIREBASE_CRED_PATH)
            firebase_admin.initialize_app(cred)
            FCM_INITIALIZED = True
            print("[Notifications] Firebase Cloud Messaging initialized with service account.")
            return True
        else:
            print(f"[Notifications] Note: FCM service account file '{FIREBASE_CRED_PATH}' not found. In-app and WebSocket notifications active.")
            return False
    except Exception as e:
        print(f"[Notifications] FCM initialization note: {e}")
        return False

init_firebase()

def send_fcm_push(
    db: Session,
    title: str,
    body: str,
    target_user_id: Optional[int] = None,
    target_role: Optional[UserRole] = None,
    data_payload: Optional[dict] = None
):
    """
    Sends native Android push notification to target devices via Firebase Cloud Messaging.
    Gracefully falls back to persistent in-app notifications if FCM credentials not set.
    """
    if not FCM_INITIALIZED:
        return

    try:
        from firebase_admin import messaging

        tokens = []
        if target_user_id:
            user_tokens = db.query(DeviceToken).filter(DeviceToken.user_id == target_user_id).all()
            tokens = [t.fcm_token for t in user_tokens]
        elif target_role:
            role_users = db.query(User).filter(User.role == target_role).all()
            user_ids = [u.id for u in role_users]
            role_tokens = db.query(DeviceToken).filter(DeviceToken.user_id.in_(user_ids)).all()
            tokens = [t.fcm_token for t in role_tokens]

        if not tokens:
            return

        # Prepare push message
        clean_data = {k: str(v) for k, v in (data_payload or {}).items()}
        notification = messaging.Notification(title=title, body=body)

        for token in tokens:
            try:
                message = messaging.Message(
                    notification=notification,
                    data=clean_data,
                    token=token,
                    android=messaging.AndroidConfig(
                        priority='high',
                        notification=messaging.AndroidNotification(
                            channel_id='procurement_alerts',
                            icon='ic_notification',
                            color='#1E3A8A',
                            sound='default'
                        )
                    )
                )
                messaging.send(message)
            except Exception as e:
                # Token may be expired or invalid
                print(f"[FCM] Failed to deliver to token {token[:12]}...: {e}")
    except Exception as e:
        print(f"[FCM] Error dispatching push: {e}")
