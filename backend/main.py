import os
import shutil
import uuid
import base64
import hashlib
from datetime import datetime
from typing import List, Optional

from fastapi import (
    FastAPI, Depends, HTTPException, status,
    UploadFile, File, Form, Query, Response,
    WebSocket, WebSocketDisconnect
)
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse, StreamingResponse
from sqlalchemy.orm import Session
from sqlalchemy import func, desc

try:
    from .database import engine, Base, get_db, DB_PATH, SessionLocal
    from .models import (
        User, UserRole, Project, MaterialCategory, Material,
        ProcurementRequest, RequestItem, RequestVerification,
        Supplier, SupplierQuotation, QuotationItem, OwnerApproval,
        PurchaseOrder, PurchaseOrderItem, MaterialInspection,
        InspectionItem, FinalConfirmation, UploadedFile,
        Notification, ActivityLog, WorkflowStage, RequestPriority,
        VerificationDecision, ApprovalDecision, InspectionStatus,
        RequestVendorSelection,
        VendorInvitation, SignedQuotationDocument, DeliveryChallanRequest, ProcurementTimelineEvent,
        SiteDeliveryChallanUpload,
        DeviceToken
    )
    from .schemas import (
        FirstRunSetupRequest, SystemStatusResponse,
        UserCreate, UserResponse, TokenResponse, LoginRequest,
        ProjectCreate, ProjectResponse, MaterialCategoryCreate, MaterialCategoryResponse,
        MaterialCreate, MaterialResponse, ProcurementRequestCreate,
        ProcurementRequestResponse, RequestVerificationCreate,
        SupplierCreate, SupplierResponse, SupplierQuotationCreate,
        SupplierQuotationResponse, QuotationRecommendation,
        OwnerApprovalCreate, OwnerApprovalResponse,
        PurchaseOrderResponse, MaterialInspectionCreate,
        MaterialInspectionResponse, FinalConfirmationCreate,
        FinalConfirmationResponse, UploadedFileResponse,
        NotificationResponse, ActivityLogResponse, DashboardStats,
        VendorInvitationCreate, VendorInvitationResponse,
        OwnerSignQuotationRequest, SignedDocumentResponse,
        DeliveryChallanCreate, DeliveryChallanResponse,
        SiteChallanUploadCreate, SiteChallanUploadResponse,
        TimelineEventResponse, DelaySummaryItem, OwnerMonitoringSummary,
        DeviceTokenRegisterRequest
    )
    from .auth import (
        hash_password, verify_password, create_access_token,
        get_current_user, require_roles
    )
    from .seed import seed_database
    from .reports import generate_po_pdf, generate_signed_quotation_pdf, export_requests_excel, export_requests_csv
    from .notifications import ws_manager, send_fcm_push
    from .storage import storage
    from .mongo_database import mongo_manager
except ImportError:
    from database import engine, Base, get_db, DB_PATH, SessionLocal
    from models import (
        User, UserRole, Project, MaterialCategory, Material,
        ProcurementRequest, RequestItem, RequestVerification,
        Supplier, SupplierQuotation, QuotationItem, OwnerApproval,
        PurchaseOrder, PurchaseOrderItem, MaterialInspection,
        InspectionItem, FinalConfirmation, UploadedFile,
        Notification, ActivityLog, WorkflowStage, RequestPriority,
        VerificationDecision, ApprovalDecision, InspectionStatus,
        RequestVendorSelection,
        VendorInvitation, SignedQuotationDocument, DeliveryChallanRequest, ProcurementTimelineEvent,
        SiteDeliveryChallanUpload,
        DeviceToken
    )
    from schemas import (
        FirstRunSetupRequest, SystemStatusResponse,
        UserCreate, UserResponse, TokenResponse, LoginRequest,
        ProjectCreate, ProjectResponse, MaterialCategoryCreate, MaterialCategoryResponse,
        MaterialCreate, MaterialResponse, ProcurementRequestCreate,
        ProcurementRequestResponse, RequestVerificationCreate,
        SupplierCreate, SupplierResponse, SupplierQuotationCreate,
        SupplierQuotationResponse, QuotationRecommendation,
        OwnerApprovalCreate, OwnerApprovalResponse,
        PurchaseOrderResponse, MaterialInspectionCreate,
        MaterialInspectionResponse, FinalConfirmationCreate,
        FinalConfirmationResponse, UploadedFileResponse,
        NotificationResponse, ActivityLogResponse, DashboardStats,
        VendorInvitationCreate, VendorInvitationResponse,
        OwnerSignQuotationRequest, SignedDocumentResponse,
        DeliveryChallanCreate, DeliveryChallanResponse,
        SiteChallanUploadCreate, SiteChallanUploadResponse,
        TimelineEventResponse, DelaySummaryItem, OwnerMonitoringSummary,
        DeviceTokenRegisterRequest
    )
    from auth import (
        hash_password, verify_password, create_access_token,
        get_current_user, require_roles
    )
    from seed import seed_database
    from reports import generate_po_pdf, generate_signed_quotation_pdf, export_requests_excel, export_requests_csv
    from notifications import ws_manager, send_fcm_push
    from storage import storage
    from mongo_database import mongo_manager

# Initialize DB tables (Starts with clean empty database)
Base.metadata.create_all(bind=engine)
# Connect to MongoDB with automatic fallback
mongo_manager.connect()

# Upload directory setup
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
UPLOAD_DIR = os.path.join(BASE_DIR, "uploads")
PO_DIR = os.path.join(BASE_DIR, "generated_pos")
BACKUP_DIR = os.path.join(BASE_DIR, "backups")
os.makedirs(UPLOAD_DIR, exist_ok=True)
os.makedirs(PO_DIR, exist_ok=True)
os.makedirs(BACKUP_DIR, exist_ok=True)

app = FastAPI(
    title="ProcureTrack Enterprise API",
    description="Full 18-Stage Construction Procurement Management System",
    version="2.0.0"
)

# CORS Middleware (allows Flutter Android mobile app, emulator, and LAN access)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Static file serving for uploads and PDFs
app.mount("/static/uploads", StaticFiles(directory=UPLOAD_DIR), name="uploads")
app.mount("/static/pos", StaticFiles(directory=PO_DIR), name="pos")

# Helper: Log activity
def log_activity(db: Session, user_id: int, action: str, stage: str, details: str, request_id: Optional[int] = None):
    log = ActivityLog(
        request_id=request_id,
        user_id=user_id,
        action=action,
        stage=stage,
        details=details
    )
    db.add(log)
    db.commit()
    try:
        mongo_manager.insert_document("audit_logs", {
            "request_id": request_id,
            "user_id": user_id,
            "action": action,
            "stage": stage,
            "details": details,
            "created_at": datetime.utcnow().isoformat()
        })
    except Exception:
        pass

# Helper: Create Notification with Multi-Channel Sync (Database, Real-time WebSocket, Remote FCM Push)
def send_notification(db: Session, title: str, message: str, stage: str, target_role: Optional[UserRole] = None, user_id: Optional[int] = None, request_id: Optional[int] = None):
    notif = Notification(
        user_id=user_id,
        target_role=target_role,
        title=title,
        message=message,
        stage=stage,
        request_id=request_id
    )
    db.add(notif)
    db.commit()
    try:
        mongo_manager.insert_document("notifications", {
            "user_id": user_id,
            "target_role": target_role.value if target_role else None,
            "title": title,
            "message": message,
            "stage": stage,
            "request_id": request_id,
            "created_at": datetime.utcnow().isoformat()
        })
    except Exception:
        pass

    # 1. Real-time WebSocket broadcast to all connected Android / web clients across any network
    try:
        import asyncio
        event_payload = {
            "type": "notification",
            "title": title,
            "message": message,
            "stage": stage,
            "request_id": request_id,
            "target_role": target_role.value if target_role else None,
            "user_id": user_id,
            "timestamp": datetime.utcnow().isoformat()
        }
        loop = asyncio.get_event_loop()
        if loop.is_running():
            asyncio.ensure_future(ws_manager.broadcast(event_payload))
    except Exception:
        pass

    # 2. Remote FCM push notification to physical Android devices
    try:
        send_fcm_push(
            db=db,
            title=title,
            body=message,
            target_user_id=user_id,
            target_role=target_role,
            data_payload={"stage": str(stage), "request_id": str(request_id or "")}
        )
    except Exception:
        pass


# Helper: Record Timeline Event for Owner Monitoring
def record_timeline_event(
    db: Session,
    request_id: int,
    stage_key: str,
    stage_name: str,
    action_title: str,
    actor_id: int,
    actor_name: str,
    actor_role: str,
    recipient_role: Optional[str] = None,
    details: Optional[str] = None,
    document_ref: Optional[str] = None,
    is_milestone: bool = True
):
    # Calculate time spent since last event for this request
    last_event = db.query(ProcurementTimelineEvent).filter(
        ProcurementTimelineEvent.request_id == request_id
    ).order_by(desc(ProcurementTimelineEvent.created_at)).first()

    time_spent = 0
    if last_event and last_event.created_at:
        time_spent = int((datetime.utcnow() - last_event.created_at).total_seconds())

    event = ProcurementTimelineEvent(
        request_id=request_id,
        stage_key=stage_key,
        stage_name=stage_name,
        action_title=action_title,
        actor_id=actor_id,
        actor_name=actor_name,
        actor_role=actor_role,
        recipient_role=recipient_role,
        details=details,
        document_ref=document_ref,
        time_spent_seconds=time_spent,
        is_milestone=is_milestone
    )
    db.add(event)
    db.commit()
    db.refresh(event)
    return event

# ==========================================
# 1. HEALTH & SYSTEM BACKUP
# ==========================================

@app.get("/api/health")
def health_check(db: Session = Depends(get_db)):
    req_count = db.query(ProcurementRequest).count()
    db_dialect = str(engine.url).split("://")[0]
    return {
        "status": "healthy",
        "service": "Builder ERP 24/7 Cloud API",
        "timestamp": datetime.utcnow().isoformat(),
        "total_requests": req_count,
        "database_dialect": db_dialect,
        "database": "PostgreSQL (Managed Cloud)" if "postgres" in db_dialect else "SQLite (Local Persistent)",
        "active_realtime_clients": len(ws_manager.active_connections) + len(ws_manager.broadcast_pool),
        "fcm_push_configured": os.path.exists(os.getenv("FIREBASE_CREDENTIALS_PATH", "firebase-service-account.json")),
        "storage_mode": os.getenv("STORAGE_TYPE", "local"),
        "mongodb_connected": mongo_manager.is_connected()
    }

@app.get("/api/system/mongodb-status", tags=["System"])
def get_mongodb_status():
    """Return status and document counts for all 17 MongoDB enterprise collections."""
    return mongo_manager.get_status()

# Real-Time WebSocket Synchronization Endpoint
@app.websocket("/api/ws")
@app.websocket("/api/ws/{user_id}")
async def websocket_sync_endpoint(websocket: WebSocket, user_id: Optional[int] = None):
    await ws_manager.connect(websocket, user_id)
    try:
        while True:
            data = await websocket.receive_text()
            if data == "ping":
                await websocket.send_text("pong")
    except WebSocketDisconnect:
        ws_manager.disconnect(websocket, user_id)
    except Exception:
        ws_manager.disconnect(websocket, user_id)

# FCM Device Registration for Remote Push Notifications
@app.post("/api/notifications/register-device")
def register_device_token(
    req: DeviceTokenRegisterRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    token = db.query(DeviceToken).filter(DeviceToken.fcm_token == req.fcm_token).first()
    if token:
        token.user_id = current_user.id
        token.device_type = req.device_type or "android"
        token.updated_at = datetime.utcnow()
    else:
        token = DeviceToken(
            user_id=current_user.id,
            fcm_token=req.fcm_token,
            device_type=req.device_type or "android"
        )
        db.add(token)
    db.commit()
    return {"status": "success", "message": "Device registered for remote push alerts"}

@app.post("/api/system/backup")
def backup_database(db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN]))):
    timestamp = datetime.utcnow().strftime("%Y%m%d_%H%M%S")
    os.makedirs(BACKUP_DIR, exist_ok=True)
    
    # 1. Physical copy if SQLite
    if os.path.exists(DB_PATH):
        backup_file = os.path.join(BACKUP_DIR, f"procurement_backup_{timestamp}.db")
        shutil.copy2(DB_PATH, backup_file)
    
    # 2. JSON structured dump (works identically on PostgreSQL and SQLite)
    json_backup_file = os.path.join(BACKUP_DIR, f"database_snapshot_{timestamp}.json")
    requests_data = [
        {
            "id": r.id,
            "request_number": r.request_number,
            "status": r.status.value if hasattr(r.status, 'value') else str(r.status),
            "priority": r.priority.value if hasattr(r.priority, 'value') else str(r.priority),
            "created_at": r.created_at.isoformat() if r.created_at else None
        }
        for r in db.query(ProcurementRequest).all()
    ]
    with open(json_backup_file, "w", encoding="utf-8") as f:
        import json
        json.dump({"timestamp": timestamp, "requests_count": len(requests_data), "requests": requests_data}, f, indent=2)

    return {
        "message": "Database backup and snapshot created successfully",
        "snapshot_filename": os.path.basename(json_backup_file),
        "timestamp": timestamp
    }


# ==========================================
# 2. AUTHENTICATION & USERS (FIRST RUN & RBAC)
# ==========================================

@app.get("/api/auth/system-status")
def get_system_status(db: Session = Depends(get_db)):
    user_count = db.query(User).count()
    return {
        "is_initialized": user_count > 0,
        "user_count": user_count
    }

@app.post("/api/auth/setup-admin", response_model=TokenResponse)
def setup_first_admin(data: FirstRunSetupRequest, db: Session = Depends(get_db)):
    user_count = db.query(User).count()
    if user_count > 0:
        raise HTTPException(
            status_code=400,
            detail="System is already initialized. Please log in with existing administrator credentials."
        )

    # Create root admin user
    admin_user = User(
        email=data.email.strip().lower(),
        full_name=data.full_name.strip(),
        hashed_password=hash_password(data.password),
        role=UserRole.ADMIN,
        phone=data.phone,
        is_active=True
    )
    db.add(admin_user)
    db.commit()
    db.refresh(admin_user)

    log_activity(db, admin_user.id, "FIRST_RUN_SETUP", "SYSTEM", f"Initial administrator {admin_user.full_name} created.")
    access_token = create_access_token(data={"sub": str(admin_user.id), "role": admin_user.role.value})
    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": admin_user
    }

@app.post("/api/auth/register", response_model=UserResponse)
def register_user(user_data: UserCreate, db: Session = Depends(get_db)):
    existing = db.query(User).filter(User.email == user_data.email.strip().lower()).first()
    if existing:
        raise HTTPException(status_code=400, detail="User with this email already exists")

    new_user = User(
        email=user_data.email.strip().lower(),
        full_name=user_data.full_name.strip(),
        hashed_password=hash_password(user_data.password),
        role=user_data.role,
        phone=user_data.phone
    )
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    return new_user

@app.post("/api/auth/login", response_model=TokenResponse)
def login(creds: LoginRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == creds.email).first()
    if not user or not verify_password(creds.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password"
        )
    if not user.is_active:
        raise HTTPException(status_code=400, detail="User account is deactivated")

    # Role enforcement: if expected_role is specified, the user must match that role or be a system administrator
    if creds.expected_role:
        expected_role_str = creds.expected_role.strip().lower()
        user_role_str = user.role.value.strip().lower() if hasattr(user.role, 'value') else str(user.role).lower()
        if user_role_str != expected_role_str and user_role_str != "admin":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Security access denied: Your account role is '{user_role_str.upper()}', which cannot access the '{expected_role_str.upper()}' portal."
            )

    access_token = create_access_token(data={"sub": str(user.id), "role": user.role.value})
    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": user
    }

@app.get("/api/auth/me", response_model=UserResponse)
def get_current_user_profile(current_user: User = Depends(get_current_user)):
    return current_user

@app.get("/api/auth/users", response_model=List[UserResponse])
def get_users(db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN]))):
    return db.query(User).all()

@app.post("/api/auth/users", response_model=UserResponse)
def create_user(user_data: UserCreate, db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN]))):
    existing = db.query(User).filter(User.email == user_data.email).first()
    if existing:
        raise HTTPException(status_code=400, detail="User with this email already exists")

    new_user = User(
        email=user_data.email,
        full_name=user_data.full_name,
        hashed_password=hash_password(user_data.password),
        role=user_data.role,
        phone=user_data.phone
    )
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    return new_user

# ==========================================
# 3. MASTER DATA: PROJECTS, CATEGORIES, MATERIALS, SUPPLIERS
# ==========================================

@app.get("/api/projects", response_model=List[ProjectResponse])
def list_projects(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(Project).all()

@app.post("/api/projects", response_model=ProjectResponse)
def create_project(data: ProjectCreate, db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN]))):
    new_prj = Project(**data.dict())
    db.add(new_prj)
    db.commit()
    db.refresh(new_prj)
    return new_prj

@app.post("/api/materials/categories", response_model=MaterialCategoryResponse)
def create_category(data: MaterialCategoryCreate, db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))):
    cat = MaterialCategory(name=data.name, description=data.description)
    db.add(cat)
    db.commit()
    db.refresh(cat)
    return cat

@app.get("/api/materials/categories", response_model=List[MaterialCategoryResponse])
def list_categories(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(MaterialCategory).all()

@app.get("/api/materials", response_model=List[MaterialResponse])
def list_materials(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(Material).all()

@app.post("/api/materials", response_model=MaterialResponse)
def create_material(data: MaterialCreate, db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))):
    mat = Material(**data.dict())
    db.add(mat)
    db.commit()
    db.refresh(mat)
    return mat

@app.get("/api/suppliers", response_model=List[SupplierResponse])
def list_suppliers(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(Supplier).filter(Supplier.is_active == True).all()

@app.post("/api/suppliers", response_model=SupplierResponse)
def create_supplier(data: SupplierCreate, db: Session = Depends(get_db), current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))):
    sup = Supplier(**data.dict())
    db.add(sup)
    db.commit()
    db.refresh(sup)
    return sup

# ==========================================
# 4. STAGE 1: REQUIREMENT COLLECTION
# ==========================================

@app.get("/api/requests", response_model=List[ProcurementRequestResponse])
def list_requests(
    stage: Optional[str] = None,
    project_id: Optional[int] = None,
    priority: Optional[str] = None,
    search: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    query = db.query(ProcurementRequest)

    # Filter for Seller role: show only requests where invited or submitted quotation
    if current_user.role == UserRole.SELLER:
        sup = db.query(Supplier).filter((Supplier.email == current_user.email) | (Supplier.contact_person == current_user.full_name)).first()
        if sup:
            invited_ids = [inv.request_id for inv in db.query(VendorInvitation).filter(VendorInvitation.supplier_id == sup.id).all()]
            quoted_ids = [q.request_id for q in db.query(SupplierQuotation).filter(SupplierQuotation.supplier_id == sup.id).all()]
            allowed_ids = set(invited_ids + quoted_ids)
            if allowed_ids:
                query = query.filter(ProcurementRequest.id.in_(allowed_ids))
            else:
                query = query.filter(ProcurementRequest.current_stage.in_([
                    WorkflowStage.STAGE_7, WorkflowStage.STAGE_8, WorkflowStage.STAGE_9,
                    WorkflowStage.STAGE_10, WorkflowStage.STAGE_11, WorkflowStage.STAGE_12,
                    WorkflowStage.STAGE_13
                ]))
        else:
            query = query.filter(ProcurementRequest.current_stage != WorkflowStage.STAGE_1)
            query = query.filter(ProcurementRequest.current_stage != WorkflowStage.STAGE_2)

    if stage:
        query = query.filter(ProcurementRequest.current_stage == stage)
    if project_id:
        query = query.filter(ProcurementRequest.project_id == project_id)
    if priority:
        query = query.filter(ProcurementRequest.priority == priority)
    if search:
        query = query.filter(
            (ProcurementRequest.request_number.ilike(f"%{search}%")) |
            (ProcurementRequest.intended_usage.ilike(f"%{search}%")) |
            (ProcurementRequest.site_location.ilike(f"%{search}%"))
        )

    requests = query.order_by(desc(ProcurementRequest.created_at)).all()
    # Attach files & selected vendors to response objects
    for req in requests:
        req.files = db.query(UploadedFile).filter(
            UploadedFile.entity_type == "request",
            UploadedFile.entity_id == req.id
        ).all()
        selections = db.query(RequestVendorSelection).filter(RequestVendorSelection.request_id == req.id).all()
        req.selected_vendor_ids = [s.supplier_id for s in selections]
        req.selected_vendors = [s.supplier for s in selections if s.supplier]
    return requests

@app.post("/api/requests", response_model=ProcurementRequestResponse)
def create_procurement_request(
    data: ProcurementRequestCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.ONSITE_TEAM]))
):
    # Auto-generate Request Number: REQ-YYYY-XXXX
    year = datetime.utcnow().year
    count = db.query(ProcurementRequest).count() + 1
    req_number = f"REQ-{year}-{count:04d}"

    new_req = ProcurementRequest(
        request_number=req_number,
        project_id=data.project_id,
        site_location=data.site_location,
        priority=data.priority,
        intended_usage=data.intended_usage,
        required_delivery_date=data.required_delivery_date,
        description=data.description,
        current_stage=WorkflowStage.STAGE_1,
        status="Draft" if data.is_draft else "Submitted for Verification",
        is_draft=data.is_draft,
        created_by_id=current_user.id
    )
    db.add(new_req)
    db.commit()
    db.refresh(new_req)

    # Add Request Items
    for item_data in data.items:
        item = RequestItem(
            request_id=new_req.id,
            material_id=item_data.material_id,
            material_name=item_data.material_name,
            category=item_data.category,
            quantity=item_data.quantity,
            unit=item_data.unit,
            specifications=item_data.specifications,
            remarks=item_data.remarks
        )
        db.add(item)
    db.commit()

    # Save Site Engineer's Selected Vendors
    selected_vendor_names = []
    if data.selected_vendor_ids:
        for s_id in data.selected_vendor_ids:
            sup = db.query(Supplier).filter(Supplier.id == s_id).first()
            if sup:
                sel = RequestVendorSelection(
                    request_id=new_req.id,
                    supplier_id=sup.id,
                    selected_by_id=current_user.id
                )
                db.add(sel)
                selected_vendor_names.append(sup.company_name)
        db.commit()

    db.refresh(new_req)

    # Mirror to MongoDB collections
    try:
        mongo_manager.upsert_document("procurement_requests", {"request_number": req_number}, {
            "id": new_req.id,
            "request_number": req_number,
            "project_id": new_req.project_id,
            "site_location": new_req.site_location,
            "priority": new_req.priority,
            "intended_usage": new_req.intended_usage,
            "required_delivery_date": str(new_req.required_delivery_date),
            "description": new_req.description,
            "current_stage": str(new_req.current_stage),
            "status": new_req.status,
            "is_draft": new_req.is_draft,
            "created_by_id": new_req.created_by_id,
            "created_at": datetime.utcnow().isoformat(),
        })
        for item in new_req.items:
            mongo_manager.upsert_document("material_items", {"request_id": new_req.id, "material_name": item.material_name}, {
                "id": item.id,
                "request_id": new_req.id,
                "material_name": item.material_name,
                "category": item.category,
                "quantity": item.quantity,
                "unit": item.unit,
                "specifications": item.specifications,
                "remarks": item.remarks,
            })
    except Exception:
        pass

    # Log and Notify if submitted
    if not data.is_draft:
        log_activity(
            db, current_user.id, "Request Submitted",
            "1_REQUIREMENT_COLLECTION",
            f"Material request {req_number} submitted with {len(data.items)} items.",
            new_req.id
        )
        send_notification(
            db,
            title=f"New Material Request: {req_number}",
            message=f"Site Engineer {current_user.full_name} submitted a new request for {new_req.site_location}.",
            stage="2_REQUEST_VERIFICATION",
            target_role=UserRole.PURCHASE_TEAM,
            request_id=new_req.id
        )
        record_timeline_event(
            db=db,
            request_id=new_req.id,
            stage_key="1_START",
            stage_name="Requirement Identification & Collection",
            action_title=f"Material Requirement Submitted ({req_number})",
            actor_id=current_user.id,
            actor_name=current_user.full_name,
            actor_role="On-Site Engineer",
            recipient_role="Purchase Team",
            details=f"Site Engineer submitted request with {len(data.items)} items for {new_req.site_location}.",
            is_milestone=True
        )

    new_req.files = []
    return new_req

@app.get("/api/requests/{request_id}")
def get_request_detail(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Procurement request not found")

    raw_items = db.query(RequestItem).filter(RequestItem.request_id == req.id).all()
    raw_files = db.query(UploadedFile).filter(UploadedFile.entity_type == "request", UploadedFile.entity_id == req.id).all()
    raw_verifications = db.query(RequestVerification).filter(RequestVerification.request_id == req.id).all()
    raw_quotations = db.query(SupplierQuotation).filter(SupplierQuotation.request_id == req.id).all()
    raw_approvals = db.query(OwnerApproval).filter(OwnerApproval.request_id == req.id).all()
    raw_pos = db.query(PurchaseOrder).filter(PurchaseOrder.request_id == req.id).all()

    def serialize_file(f):
        return {
            "id": f.id,
            "file_name": f.file_name,
            "original_name": f.original_name,
            "file_path": f.file_path or f"/static/uploads/{f.file_name}",
            "file_url": f"/static/uploads/{f.file_name}",
            "file_type": f.mime_type,
            "mime_type": f.mime_type,
            "file_size": f.file_size,
            "entity_type": f.entity_type,
            "entity_id": f.entity_id,
            "uploaded_at": f.created_at.strftime("%Y-%m-%d %H:%M") if f.created_at else None,
            "created_at": f.created_at.isoformat() if f.created_at else None
        }

    items = [
        {
            "id": i.id,
            "material_name": i.material_name,
            "category": i.category or "General",
            "quantity": i.quantity,
            "unit": i.unit,
            "specifications": i.specifications or "",
            "remarks": i.remarks or ""
        }
        for i in raw_items
    ]

    files = [serialize_file(f) for f in raw_files]

    verifications = [
        {
            "id": v.id,
            "decision": v.decision.value if hasattr(v.decision, 'value') else str(v.decision),
            "comments": v.comments or "",
            "verified_at": v.verified_at.strftime("%Y-%m-%d %H:%M") if v.verified_at else None,
            "verified_by_name": v.verified_by.full_name if v.verified_by else "Purchase Team"
        }
        for v in raw_verifications
    ]

    formatted_quotes = []
    for q in raw_quotations:
        q_items = db.query(QuotationItem).filter(QuotationItem.quotation_id == q.id).all()
        q_files = db.query(UploadedFile).filter(UploadedFile.entity_type == "quotation", UploadedFile.entity_id == q.id).all()
        formatted_quotes.append({
            "id": q.id,
            "supplier_id": q.supplier_id,
            "supplier": {
                "id": q.supplier.id,
                "name": q.supplier.company_name if hasattr(q.supplier, 'company_name') else "Supplier",
                "company_name": q.supplier.company_name if hasattr(q.supplier, 'company_name') else "Supplier",
                "contact_person": q.supplier.contact_person,
                "phone": q.supplier.phone,
                "email": q.supplier.email,
                "gst_number": q.supplier.gst_number,
                "is_verified": getattr(q.supplier, 'is_active', True),
                "rating": q.supplier.rating
            } if q.supplier else None,
            "subtotal": q.subtotal,
            "gst_amount": q.gst_amount,
            "transportation_cost": q.transportation_cost,
            "additional_charges": q.additional_charges,
            "total_amount": q.total_amount,
            "delivery_timeline_days": q.delivery_timeline_days,
            "validity_date": q.validity_date,
            "terms_and_conditions": q.terms_and_conditions or "",
            "is_recommended": q.is_recommended,
            "recommendation_reason": q.recommendation_reason or "",
            "items": [
                {
                    "id": qi.id,
                    "quotation_id": qi.quotation_id,
                    "material_name": qi.material_name,
                    "quantity": qi.quantity,
                    "unit": qi.unit,
                    "unit_price": qi.unit_price,
                    "gst_rate": qi.gst_rate,
                    "total_price": qi.total_price
                }
                for qi in q_items
            ],
            "files": [serialize_file(f) for f in q_files],
            "created_at": q.created_at.strftime("%Y-%m-%d %H:%M") if q.created_at else None
        })

    approvals = [
        {
            "id": a.id,
            "quotation_id": a.quotation_id,
            "decision": a.decision.value if hasattr(a.decision, 'value') else str(a.decision),
            "comments": a.comments or "",
            "approved_amount": a.approved_amount,
            "approved_at": a.decided_at.strftime("%Y-%m-%d %H:%M") if a.decided_at else None,
            "approved_by_name": a.approved_by.full_name if a.approved_by else "Owner"
        }
        for a in raw_approvals
    ]

    pos = []
    for p in raw_pos:
        po_items = db.query(PurchaseOrderItem).filter(PurchaseOrderItem.purchase_order_id == p.id).all()
        pos.append({
            "id": p.id,
            "po_number": p.po_number,
            "quotation_id": p.quotation_id,
            "supplier_id": p.supplier_id,
            "supplier_name": p.supplier.company_name if getattr(p, 'supplier', None) and hasattr(p.supplier, 'company_name') else "Supplier",
            "total_payable_amount": p.total_payable_amount,
            "delivery_address": p.delivery_address,
            "payment_terms": p.payment_terms,
            "expected_delivery_date": p.expected_delivery_date,
            "status": p.status,
            "pdf_url": f"/static/pos/{os.path.basename(p.pdf_path)}" if p.pdf_path else None,
            "created_at": p.issued_at.strftime("%Y-%m-%d %H:%M") if p.issued_at else None,
            "items": [
                {
                    "id": poi.id,
                    "material_name": poi.material_name,
                    "quantity": poi.quantity,
                    "unit": poi.unit,
                    "unit_price": poi.unit_price,
                    "gst_rate": poi.gst_rate,
                    "total_price": poi.total_price
                }
                for poi in po_items
            ]
        })

    # Inspection details if PO exists
    inspection_info = None
    confirmation_info = None
    if raw_pos:
        latest_po = raw_pos[0]
        insp = db.query(MaterialInspection).filter(MaterialInspection.purchase_order_id == latest_po.id).first()
        if insp:
            insp_items = db.query(InspectionItem).filter(InspectionItem.inspection_id == insp.id).all()
            insp_files = db.query(UploadedFile).filter(UploadedFile.entity_type == "inspection", UploadedFile.entity_id == insp.id).all()
            inspection_info = {
                "id": insp.id,
                "challan_number": insp.delivery_challan_number,
                "status": insp.inspection_status.value if hasattr(insp.inspection_status, 'value') else str(insp.inspection_status),
                "total_ordered": insp.total_ordered_qty,
                "total_received": insp.total_received_qty,
                "total_accepted": insp.total_accepted_qty,
                "total_rejected": insp.total_rejected_qty,
                "discrepancies": insp.discrepancy_details or "",
                "remarks": insp.remarks or "",
                "inspected_at": insp.inspected_at.strftime("%Y-%m-%d %H:%M") if insp.inspected_at else None,
                "inspector_name": insp.inspected_by.full_name if insp.inspected_by else "Inspector",
                "items": [
                    {
                        "id": ii.id,
                        "material_name": ii.material_name,
                        "ordered_quantity": getattr(ii, 'po_qty', getattr(ii, 'requested_qty', 0.0)),
                        "received_quantity": getattr(ii, 'delivered_qty', 0.0),
                        "accepted_quantity": getattr(ii, 'accepted_qty', 0.0),
                        "rejected_quantity": getattr(ii, 'damaged_qty', 0.0) + getattr(ii, 'missing_qty', 0.0),
                        "unit": ii.unit,
                        "condition_status": ii.condition_status,
                        "remarks": ii.remarks or ""
                    }
                    for ii in insp_items
                ],
                "files": [serialize_file(f) for f in insp_files]
            }

            conf = db.query(FinalConfirmation).filter(FinalConfirmation.inspection_id == insp.id).first()
            if conf:
                conf_files = db.query(UploadedFile).filter(UploadedFile.entity_type == "confirmation", UploadedFile.entity_id == conf.id).all()
                confirmation_info = {
                    "id": conf.id,
                    "confirmed_at": conf.confirmed_at.strftime("%Y-%m-%d %H:%M") if conf.confirmed_at else None,
                    "remarks": conf.remarks or "",
                    "site_engineer_signature": conf.site_engineer_signature or "",
                    "confirmed_by": conf.confirmed_by.full_name if conf.confirmed_by else "Site Engineer",
                    "acknowledged_at": conf.acknowledged_at.strftime("%Y-%m-%d %H:%M") if conf.acknowledged_at else None,
                    "acknowledged_by": conf.acknowledged_by.full_name if conf.acknowledged_by else None,
                    "files": [serialize_file(f) for f in conf_files]
                }

    selections = db.query(RequestVendorSelection).filter(RequestVendorSelection.request_id == req.id).all()
    selected_vendors_data = [
        {
            "id": s.supplier.id,
            "company_name": s.supplier.company_name,
            "contact_person": s.supplier.contact_person,
            "phone": s.supplier.phone,
            "email": s.supplier.email,
            "address": s.supplier.address,
            "rating": s.supplier.rating or 4.5
        }
        for s in selections if s.supplier
    ]

    return {
        "request": {
            "id": req.id,
            "request_number": req.request_number,
            "project_id": req.project_id,
            "project_name": req.project.name if req.project else "",
            "project_code": req.project.code if req.project else "",
            "site_location": req.site_location,
            "priority": req.priority.value if hasattr(req.priority, 'value') else str(req.priority),
            "intended_usage": req.intended_usage,
            "required_delivery_date": req.required_delivery_date,
            "description": req.description or "",
            "current_stage": req.current_stage.value if hasattr(req.current_stage, 'value') else str(req.current_stage),
            "status": req.status,
            "is_draft": req.is_draft,
            "created_by_name": req.created_by.full_name if req.created_by else "",
            "created_at": req.created_at.strftime("%Y-%m-%d %H:%M") if req.created_at else None,
            "updated_at": req.updated_at.strftime("%Y-%m-%d %H:%M") if req.updated_at else None
        },
        "items": items,
        "files": files,
        "verifications": verifications,
        "quotations": formatted_quotes,
        "approvals": approvals,
        "purchase_orders": pos,
        "inspection": inspection_info,
        "final_confirmation": confirmation_info,
        "selected_vendors": selected_vendors_data,
        "site_challan_uploads": [
            {
                "id": u.id,
                "purchase_order_id": u.purchase_order_id,
                "request_id": u.request_id,
                "uploaded_by_id": u.uploaded_by_id,
                "uploaded_by_name": u.uploaded_by.full_name if u.uploaded_by else "Site Engineer",
                "photo_file_path": u.photo_file_path,
                "optional_remarks": u.optional_remarks,
                "created_at": u.created_at.strftime("%Y-%m-%d %H:%M") if u.created_at else None,
                "status": u.status
            }
            for u in db.query(SiteDeliveryChallanUpload).filter(SiteDeliveryChallanUpload.request_id == req.id).all()
        ]
    }

# ==========================================
# 5. WORKFLOW STAGES (1 TO 18)
# ==========================================

# STAGE 6: Purchase Team Verifies Material Request
@app.post("/api/requests/{request_id}/verify")
def verify_request(
    request_id: int,
    data: RequestVerificationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    verification = RequestVerification(
        request_id=req.id,
        verified_by_id=current_user.id,
        decision=data.decision,
        comments=data.comments
    )
    db.add(verification)

    if data.decision == VerificationDecision.APPROVED:
        req.current_stage = WorkflowStage.STAGE_6
        req.status = "Verified by Purchase Team"
        log_msg = f"Request verified and approved by {current_user.full_name}. Stage 6 complete."
        target_role = UserRole.PURCHASE_TEAM
    elif data.decision == VerificationDecision.MODIFICATIONS_REQUESTED:
        req.current_stage = WorkflowStage.STAGE_4
        req.status = "Modifications Requested"
        log_msg = f"Purchase team requested modifications: {data.comments}"
        target_role = UserRole.ONSITE_TEAM
    else:
        req.current_stage = WorkflowStage.REJECTED
        req.status = "Rejected during Verification"
        log_msg = f"Request rejected by {current_user.full_name}. Reason: {data.comments}"
        target_role = UserRole.ONSITE_TEAM

    db.commit()

    log_activity(db, current_user.id, f"Verification: {data.decision.value}", "6_PURCHASE_VERIFIES_REQUEST", log_msg, req.id)
    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="6_PURCHASE_VERIFIES_REQUEST",
        stage_name="Purchase Team Verifies Request",
        action_title=f"Verification Decision: {data.decision.value}",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Purchase Team",
        recipient_role="On-site Team" if data.decision != VerificationDecision.APPROVED else "Purchase Team",
        details=log_msg,
        is_milestone=True
    )
    send_notification(
        db,
        title=f"Verification Update: {req.request_number}",
        message=log_msg,
        stage=req.current_stage.value,
        target_role=target_role,
        request_id=req.id
    )

    return {"message": "Verification completed", "stage": req.current_stage.value, "status": req.status}

# STAGE 4 & 5 (Operational Steps 4 & 5): Purchase Team Manually Selects Vendors & Sends RFQ
@app.post("/api/requests/{request_id}/invite-vendors")
def invite_selected_vendors(
    request_id: int,
    data: VendorInvitationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    if not data.supplier_ids:
        raise HTTPException(status_code=400, detail="Please select at least one vendor to invite")

    created_invitations = []
    invited_names = []

    for s_id in data.supplier_ids:
        supplier = db.query(Supplier).filter(Supplier.id == s_id).first()
        if not supplier:
            continue
        
        # Check if already invited
        existing = db.query(VendorInvitation).filter(
            VendorInvitation.request_id == req.id,
            VendorInvitation.supplier_id == s_id
        ).first()

        if not existing:
            inv = VendorInvitation(
                request_id=req.id,
                supplier_id=s_id,
                invited_by_id=current_user.id,
                deadline_date=data.deadline_date or req.required_delivery_date,
                instructions=data.instructions or "Please submit competitive itemized quotation.",
                status="INVITED"
            )
            db.add(inv)
            created_invitations.append(inv)
        invited_names.append(supplier.company_name)

    req.current_stage = WorkflowStage.STAGE_7
    req.status = f"RFQ Sent to {len(invited_names)} Selected Vendors"
    db.commit()

    log_msg = f"Purchase Team {current_user.full_name} sent RFQ to selected vendors: {', '.join(invited_names)}."
    log_activity(db, current_user.id, "Vendors Selected & Invited", "7_SEND_LIST_TO_SELLERS", log_msg, req.id)
    
    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="7_SEND_LIST_TO_SELLERS",
        stage_name="Send Material List to Selected Sellers",
        action_title=f"Quotation Request Sent to {len(invited_names)} Selected Vendors",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Purchase Team",
        recipient_role="Selected Vendors",
        details=f"Invited vendors: {', '.join(invited_names)}. Deadline: {data.deadline_date or req.required_delivery_date}",
        is_milestone=True
    )

    send_notification(
        db,
        title=f"Quotation Request: {req.request_number}",
        message=f"You have been selected to submit a quotation for {req.site_location}.",
        stage="7_SEND_LIST_TO_SELLERS",
        target_role=UserRole.SELLER,
        request_id=req.id
    )

    return {
        "message": f"Successfully invited {len(invited_names)} vendors",
        "stage": req.current_stage.value,
        "invited_vendors": invited_names
    }

@app.get("/api/requests/{request_id}/invitations", response_model=List[VendorInvitationResponse])
def get_request_vendor_invitations(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    invs = db.query(VendorInvitation).filter(VendorInvitation.request_id == request_id).all()
    res = []
    for inv in invs:
        res.append(VendorInvitationResponse(
            id=inv.id,
            request_id=inv.request_id,
            supplier_id=inv.supplier_id,
            supplier_name=inv.supplier.company_name if inv.supplier else "Vendor",
            invited_at=inv.invited_at,
            status=inv.status,
            deadline_date=inv.deadline_date,
            instructions=inv.instructions
        ))
    return res

# STAGE 7: Send Material List to Sellers (Fallback / General Broadcast)
@app.post("/api/requests/{request_id}/send-to-sellers")
def send_material_list_to_sellers(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    req.current_stage = WorkflowStage.STAGE_7
    req.status = "Material List Shared with Sellers"
    db.commit()

    log_msg = f"Purchase team {current_user.full_name} shared material list with verified sellers."
    log_activity(db, current_user.id, "Shared with Sellers", "7_SEND_LIST_TO_SELLERS", log_msg, req.id)
    send_notification(
        db,
        title=f"Quotation Invitation: {req.request_number}",
        message=f"New requirement list shared for {req.site_location}. Submit bids.",
        stage="7_SEND_LIST_TO_SELLERS",
        target_role=UserRole.SELLER,
        request_id=req.id
    )
    return {"message": "Material list sent to sellers", "stage": req.current_stage.value}

# STAGE 8: Sellers Submit Quotations
@app.post("/api/requests/{request_id}/quotations")
def submit_quotation(
    request_id: int,
    data: SupplierQuotationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM, UserRole.SELLER]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    new_quote = SupplierQuotation(
        request_id=req.id,
        supplier_id=data.supplier_id,
        subtotal=data.subtotal,
        gst_amount=data.gst_amount,
        transportation_cost=data.transportation_cost,
        additional_charges=data.additional_charges,
        total_amount=data.total_amount,
        delivery_timeline_days=data.delivery_timeline_days,
        validity_date=data.validity_date,
        terms_and_conditions=data.terms_and_conditions,
        submitted_by_id=current_user.id
    )
    db.add(new_quote)
    db.commit()
    db.refresh(new_quote)

    for item_data in data.items:
        q_item = QuotationItem(
            quotation_id=new_quote.id,
            material_name=item_data.material_name,
            quantity=item_data.quantity,
            unit=item_data.unit,
            unit_price=item_data.unit_price,
            gst_rate=item_data.gst_rate,
            total_price=(item_data.quantity * item_data.unit_price) * (1 + item_data.gst_rate / 100.0)
        )
        db.add(q_item)

    req.current_stage = WorkflowStage.STAGE_8
    req.status = "Quotations Received from Sellers"
    db.commit()

    supplier = db.query(Supplier).filter(Supplier.id == data.supplier_id).first()
    sup_name = supplier.company_name if supplier else "Seller"

    log_activity(
        db, current_user.id, "Quotation Submitted",
        "8_SELLERS_SUBMIT_QUOTATIONS",
        f"Quotation of ₹{data.total_amount:,.2f} submitted by {sup_name}.",
        req.id
    )

    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="8_SELLERS_SUBMIT_QUOTATIONS",
        stage_name="Sellers Submit Quotations",
        action_title=f"Quotation Submitted by {sup_name}",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Seller / Vendor",
        recipient_role="Purchase Team",
        details=f"Itemized bid total: ₹{data.total_amount:,.2f}. Validity: {data.validity_date or 'N/A'}.",
        is_milestone=True
    )

    send_notification(
        db,
        title=f"Quotation Received: {req.request_number}",
        message=f"{sup_name} submitted quotation of ₹{data.total_amount:,.2f}.",
        stage="8_SELLERS_SUBMIT_QUOTATIONS",
        target_role=UserRole.PURCHASE_TEAM,
        request_id=req.id
    )

    return {"message": "Quotation submitted successfully", "quotation_id": new_quote.id, "id": new_quote.id, "stage": req.current_stage.value}

# STAGE 9: Purchase Team Compares Quotations
@app.post("/api/quotations/{quotation_id}/recommend")
def compare_and_recommend_quotation(
    quotation_id: int,
    data: QuotationRecommendation,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))
):
    quote = db.query(SupplierQuotation).filter(SupplierQuotation.id == quotation_id).first()
    if not quote:
        raise HTTPException(status_code=404, detail="Quotation not found")

    db.query(SupplierQuotation).filter(SupplierQuotation.request_id == quote.request_id).update({"is_recommended": False})
    quote.is_recommended = data.is_recommended
    quote.recommendation_reason = data.recommendation_reason

    req = quote.request
    req.current_stage = WorkflowStage.STAGE_9
    req.status = "Quotations Compared — Recommended for Owner Review"
    db.commit()

    log_activity(
        db, current_user.id, "Quotations Compared & Recommended",
        "9_PURCHASE_COMPARES_QUOTATIONS",
        f"Purchase team compared bids and recommended {quote.supplier.company_name} (₹{quote.total_amount:,.2f}).",
        req.id
    )

    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="9_PURCHASE_COMPARES_QUOTATIONS",
        stage_name="Purchase Team Compares Quotations",
        action_title=f"Quotation Recommended: {quote.supplier.company_name}",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Purchase Team",
        recipient_role="Owner / Supervisor",
        details=f"Recommended {quote.supplier.company_name} (₹{quote.total_amount:,.2f}). Reason: {data.recommendation_reason or 'Best price/timeline'}",
        is_milestone=True
    )

    send_notification(
        db,
        title=f"Comparison Ready: {req.request_number}",
        message=f"Purchase team finished comparison and recommended {quote.supplier.company_name}.",
        stage="9_PURCHASE_COMPARES_QUOTATIONS",
        target_role=UserRole.OWNER_SUPERVISOR,
        request_id=req.id
    )

    return {"message": "Quotations compared and recommendation recorded", "stage": req.current_stage.value}

# STAGE 10: Owner / Supervisor Reviews and Supervises Quotation
@app.post("/api/requests/{request_id}/owner-review")
@app.post("/api/requests/{request_id}/approve")
def owner_supervisor_review(
    request_id: int,
    data: OwnerApprovalCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.OWNER_SUPERVISOR]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    quote = db.query(SupplierQuotation).filter(SupplierQuotation.id == data.quotation_id).first()
    if not quote:
        raise HTTPException(status_code=404, detail="Quotation not found")

    approval = OwnerApproval(
        request_id=req.id,
        quotation_id=quote.id,
        approved_by_id=current_user.id,
        decision=data.decision,
        approved_amount=quote.total_amount,
        comments=data.comments
    )
    db.add(approval)

    req.current_stage = WorkflowStage.STAGE_10
    req.status = "Quotation Reviewed & Supervised by Owner"
    db.commit()

    log_msg = f"Owner / Supervisor {current_user.full_name} reviewed quotation: {data.comments or 'Supervision approved'}"
    log_activity(db, current_user.id, "Owner Quotation Review", "10_OWNER_REVIEWS_QUOTATION", log_msg, req.id)

    send_notification(
        db,
        title=f"Owner Review Completed: {req.request_number}",
        message=log_msg,
        stage="10_OWNER_REVIEWS_QUOTATION",
        target_role=UserRole.PURCHASE_TEAM,
        request_id=req.id
    )

    return {"message": "Owner review recorded", "stage": req.current_stage.value}

# STAGE 11: Finalize Selected Seller
@app.post("/api/requests/{request_id}/finalize-seller")
def finalize_selected_seller(
    request_id: int,
    quotation_id: int = Query(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM, UserRole.OWNER_SUPERVISOR]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    quote = db.query(SupplierQuotation).filter(SupplierQuotation.id == quotation_id).first()
    if not quote:
        raise HTTPException(status_code=404, detail="Quotation not found")

    req.current_stage = WorkflowStage.STAGE_11
    req.status = f"Seller Finalized: {quote.supplier.company_name}"
    db.commit()

    log_msg = f"Seller {quote.supplier.company_name} finalized for {req.request_number} at ₹{quote.total_amount:,.2f}."
    log_activity(db, current_user.id, "Seller Finalized", "11_FINALIZE_SELECTED_SELLER", log_msg, req.id)
    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="11_FINALIZE_SELECTED_SELLER",
        stage_name="Finalize Selected Seller",
        action_title=f"Seller Finalized: {quote.supplier.company_name}",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Purchase Team / Owner",
        recipient_role="Selected Vendor",
        details=log_msg,
        is_milestone=True
    )

    send_notification(
        db,
        title=f"Seller Finalized: {req.request_number}",
        message=log_msg,
        stage="11_FINALIZE_SELECTED_SELLER",
        target_role=UserRole.PURCHASE_TEAM,
        request_id=req.id
    )

    return {"message": "Selected seller finalized successfully", "stage": req.current_stage.value}

# ADDENDUM STEP 9: Owner Personally Reviews and Signs Quotation Document
@app.post("/api/requests/{request_id}/owner-sign-quotation", response_model=SignedDocumentResponse)
def owner_sign_quotation(
    request_id: int,
    data: OwnerSignQuotationRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.OWNER_SUPERVISOR]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    quote = db.query(SupplierQuotation).filter(SupplierQuotation.id == data.quotation_id).first()
    if not quote:
        raise HTTPException(status_code=404, detail="Quotation not found")

    # Record or update owner approval
    existing_approval = db.query(OwnerApproval).filter(
        OwnerApproval.request_id == req.id,
        OwnerApproval.quotation_id == quote.id
    ).first()
    if not existing_approval:
        approval = OwnerApproval(
            request_id=req.id,
            quotation_id=quote.id,
            approved_by_id=current_user.id,
            decision=data.decision,
            approved_amount=quote.total_amount,
            comments=data.comments or "Quotation reviewed and touch-signed by Owner"
        )
        db.add(approval)
    else:
        existing_approval.decision = data.decision
        existing_approval.comments = data.comments or existing_approval.comments

    # Process Touch Signature Image
    sig_dir = os.path.join(UPLOAD_DIR, "signatures")
    os.makedirs(sig_dir, exist_ok=True)
    sig_filename = f"owner_sig_req_{req.id}_quote_{quote.id}.png"
    sig_filepath = os.path.join(sig_dir, sig_filename)

    sig_data_clean = data.signature_data
    if "," in sig_data_clean:
        sig_data_clean = sig_data_clean.split(",", 1)[1]

    try:
        sig_bytes = base64.b64decode(sig_data_clean)
        with open(sig_filepath, "wb") as f:
            f.write(sig_bytes)
    except Exception:
        with open(sig_filepath, "wb") as f:
            f.write(b"")

    # Compile Quotation Data for Document Generator
    q_items = db.query(QuotationItem).filter(QuotationItem.quotation_id == quote.id).all()
    supplier = quote.supplier

    quotation_data = {
        "request_number": req.request_number,
        "quotation_id": quote.id,
        "site_location": req.site_location,
        "delivery_timeline_days": quote.delivery_timeline_days or 7,
        "validity_date": quote.validity_date or "As per agreement",
        "subtotal": quote.subtotal,
        "gst_amount": quote.gst_amount,
        "transportation_cost": quote.transportation_cost,
        "additional_charges": quote.additional_charges,
        "total_amount": quote.total_amount,
        "supplier": {
            "company_name": supplier.company_name if supplier else "Vendor",
            "contact_person": supplier.contact_person if supplier else "N/A",
            "phone": supplier.phone if supplier else "N/A",
            "email": supplier.email if supplier else "N/A",
            "gst_number": supplier.gst_number if supplier else "N/A",
            "address": supplier.address if supplier else "N/A"
        },
        "items": [
            {
                "material_name": qi.material_name,
                "quantity": qi.quantity,
                "unit": qi.unit,
                "unit_price": qi.unit_price,
                "gst_rate": qi.gst_rate,
                "total_price": qi.total_price
            }
            for qi in q_items
        ]
    }

    # Generate Signed Quotation Document
    clean_req_no = req.request_number.replace("/", "_").replace("-", "_")
    signed_filename = f"signed_quote_{clean_req_no}_{quote.id}.pdf"
    signed_filepath = os.path.join(PO_DIR, signed_filename)

    generate_signed_quotation_pdf(
        quotation_data=quotation_data,
        output_path=signed_filepath,
        signature_img_path=sig_filepath,
        signer_name=current_user.full_name,
        doc_hash="COMPUTING_INTEGRITY_SEAL"
    )

    # Compute SHA-256 hash
    with open(signed_filepath, "rb") as f:
        file_bytes = f.read()
        doc_hash = hashlib.sha256(file_bytes).hexdigest()

    # Re-stamp with exact calculated hash
    generate_signed_quotation_pdf(
        quotation_data=quotation_data,
        output_path=signed_filepath,
        signature_img_path=sig_filepath,
        signer_name=current_user.full_name,
        doc_hash=doc_hash
    )

    doc_web_path = f"/static/pos/{signed_filename}"

    # Save to SignedQuotationDocument
    signed_doc = db.query(SignedQuotationDocument).filter(
        SignedQuotationDocument.request_id == req.id,
        SignedQuotationDocument.quotation_id == quote.id
    ).first()

    if not signed_doc:
        signed_doc = SignedQuotationDocument(
            request_id=req.id,
            quotation_id=quote.id,
            supplier_id=quote.supplier_id,
            owner_id=current_user.id,
            original_doc_path=None,
            signed_doc_path=doc_web_path,
            doc_hash=doc_hash,
            status="TRANSMITTED",
            notes=data.comments
        )
        db.add(signed_doc)
    else:
        signed_doc.owner_id = current_user.id
        signed_doc.signed_doc_path = doc_web_path
        signed_doc.doc_hash = doc_hash
        signed_doc.signed_at = datetime.utcnow()
        signed_doc.status = "TRANSMITTED"
        signed_doc.notes = data.comments

    # Advance request stage to Step 10
    req.current_stage = WorkflowStage.STAGE_10
    req.status = f"Quotation Signed by Owner — Transmitted to {supplier.company_name if supplier else 'Vendor'}"
    db.commit()
    db.refresh(signed_doc)

    log_msg = f"Owner {current_user.full_name} reviewed & touch-signed quotation document for {supplier.company_name if supplier else 'Vendor'}. Hash: {doc_hash[:16]}..."
    log_activity(db, current_user.id, "Owner Document Signed", "10_OWNER_REVIEWS_QUOTATION", log_msg, req.id)

    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="10_OWNER_REVIEWS_QUOTATION",
        stage_name="Owner Review & Document Signing",
        action_title="Owner Digitally Signed Quotation Document",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Owner / Supervisor",
        recipient_role="Selected Vendor",
        details=f"Owner approved & applied digital touch signature. Total: ₹{quote.total_amount:,.2f}. SHA-256: {doc_hash[:16]}...",
        document_ref=doc_web_path,
        is_milestone=True
    )

    send_notification(
        db=db,
        title=f"Quotation Approved & Signed: {req.request_number}",
        message=f"Your quotation for {req.site_location} has been signed and confirmed by the Project Owner.",
        stage="10_OWNER_REVIEWS_QUOTATION",
        target_role=UserRole.SELLER,
        request_id=req.id
    )

    return signed_doc

# ADDENDUM STEP 10: Fetch Signed Document for Selected Vendor & Owner
@app.get("/api/requests/{request_id}/signed-document", response_model=SignedDocumentResponse)
def get_signed_quotation_document(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    signed_doc = db.query(SignedQuotationDocument).filter(
        SignedQuotationDocument.request_id == request_id
    ).order_by(desc(SignedQuotationDocument.signed_at)).first()

    if not signed_doc:
        raise HTTPException(status_code=404, detail="No signed quotation document found for this request")
    return signed_doc

# ADDENDUM STEP 10: Vendor Formally Acknowledges Signed Quotation
@app.post("/api/requests/{request_id}/vendor-acknowledge-signature")
def vendor_acknowledge_signature(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.SELLER]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    signed_doc = db.query(SignedQuotationDocument).filter(
        SignedQuotationDocument.request_id == req.id
    ).order_by(desc(SignedQuotationDocument.signed_at)).first()

    if not signed_doc:
        raise HTTPException(status_code=400, detail="Cannot acknowledge: No signed document exists")

    signed_doc.vendor_acknowledged_at = datetime.utcnow()
    signed_doc.status = "ACKNOWLEDGED"

    req.current_stage = WorkflowStage.STAGE_11
    req.status = "Signed Quotation Acknowledged by Vendor — Awaiting PO"
    db.commit()

    log_msg = f"Vendor {current_user.full_name} acknowledged receipt of the signed quotation document."
    log_activity(db, current_user.id, "Vendor Acknowledged Signed Document", "11_FINALIZE_SELECTED_SELLER", log_msg, req.id)

    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="11_FINALIZE_SELECTED_SELLER",
        stage_name="Vendor Acknowledgment & Finalization",
        action_title="Vendor Acknowledged Signed Quotation",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Selected Vendor",
        recipient_role="Purchase Team",
        details="Vendor formally acknowledged the signed quotation agreement.",
        document_ref=signed_doc.signed_doc_path,
        is_milestone=True
    )

    return {"message": "Signed quotation acknowledged successfully", "status": signed_doc.status}

# STAGE 12: Purchase Team Issues Purchase Order
@app.post("/api/requests/{request_id}/generate-po", response_model=PurchaseOrderResponse)
def generate_purchase_order(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    quote = db.query(SupplierQuotation).filter(
        SupplierQuotation.request_id == req.id,
        SupplierQuotation.is_recommended == True
    ).first()
    if not quote:
        quote = db.query(SupplierQuotation).filter(SupplierQuotation.request_id == req.id).first()

    if not quote:
        raise HTTPException(status_code=400, detail="Cannot issue PO: No quotation available for this request")

    year = datetime.utcnow().year
    po_count = db.query(PurchaseOrder).count() + 1
    po_number = f"PO-{year}-{po_count:04d}"

    po = PurchaseOrder(
        po_number=po_number,
        request_id=req.id,
        quotation_id=quote.id,
        supplier_id=quote.supplier_id,
        project_id=req.project_id,
        total_payable_amount=quote.total_amount,
        delivery_address=req.site_location,
        expected_delivery_date=req.required_delivery_date,
        payment_terms="Payment against verified site material inspection & valid tax invoice.",
        status="Issued",
        issued_by_id=current_user.id
    )
    db.add(po)
    db.commit()
    db.refresh(po)

    po_items_for_pdf = []
    for q_item in quote.items:
        po_item = PurchaseOrderItem(
            purchase_order_id=po.id,
            material_name=q_item.material_name,
            quantity=q_item.quantity,
            unit=q_item.unit,
            unit_price=q_item.unit_price,
            gst_rate=q_item.gst_rate,
            total_price=q_item.total_price
        )
        db.add(po_item)
        po_items_for_pdf.append({
            "material_name": q_item.material_name,
            "quantity": q_item.quantity,
            "unit": q_item.unit,
            "unit_price": q_item.unit_price,
            "gst_rate": q_item.gst_rate,
            "total_price": q_item.total_price
        })

    pdf_filename = f"{po_number}.pdf"
    pdf_filepath = os.path.join(PO_DIR, pdf_filename)
    po_data = {
        "po_number": po_number,
        "date": datetime.utcnow().strftime("%d-%b-%Y"),
        "supplier": {
            "company_name": quote.supplier.company_name,
            "contact_person": quote.supplier.contact_person,
            "phone": quote.supplier.phone,
            "email": quote.supplier.email,
            "gst_number": quote.supplier.gst_number,
            "address": quote.supplier.address
        },
        "project": {
            "name": req.project.name if req.project else "General Project",
            "code": req.project.code if req.project else "PRJ-01"
        },
        "delivery_address": req.site_location,
        "expected_delivery_date": req.required_delivery_date,
        "payment_terms": po.payment_terms,
        "approved_by_name": current_user.full_name,
        "items": po_items_for_pdf,
        "subtotal": quote.subtotal,
        "gst_amount": quote.gst_amount,
        "transportation_cost": quote.transportation_cost,
        "total_payable_amount": quote.total_amount
    }
    generate_po_pdf(po_data, pdf_filepath)
    po.pdf_path = f"/static/pos/{pdf_filename}"

    req.current_stage = WorkflowStage.STAGE_12
    req.status = "Purchase Order Issued — Awaiting Seller Supply"
    db.commit()
    db.refresh(po)

    log_activity(
        db, current_user.id, "PO Issued",
        "12_PURCHASE_ISSUES_PO",
        f"Purchase order {po_number} issued to {quote.supplier.company_name} (₹{quote.total_amount:,.2f}).",
        req.id
    )

    send_notification(
        db,
        title=f"PO Issued: {po_number}",
        message=f"Purchase order {po_number} sent to {quote.supplier.company_name}.",
        stage="12_PURCHASE_ISSUES_PO",
        target_role=UserRole.SELLER,
        request_id=req.id
    )

    return po

# STAGE 13: Seller Supplies Materials
@app.post("/api/purchase-orders/{po_id}/dispatch")
def seller_supplies_materials(
    po_id: int,
    delivery_challan_number: str = Query(...),
    dispatch_remarks: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.SELLER, UserRole.PURCHASE_TEAM]))
):
    po = db.query(PurchaseOrder).filter(PurchaseOrder.id == po_id).first()
    if not po:
        raise HTTPException(status_code=404, detail="Purchase Order not found")

    po.status = "Dispatched / In-Transit"
    req = po.request
    req.current_stage = WorkflowStage.STAGE_13
    req.status = f"Materials Supplied under Challan #{delivery_challan_number}"
    db.commit()

    log_msg = f"Seller dispatched materials for {po.po_number}. Challan: #{delivery_challan_number}. Remarks: {dispatch_remarks or 'None'}"
    log_activity(db, current_user.id, "Materials Supplied", "13_SELLER_SUPPLIES_MATERIALS", log_msg, req.id)

    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="13_SELLER_SUPPLIES_MATERIALS",
        stage_name="Seller Supplies Materials",
        action_title=f"Materials Dispatched — Challan #{delivery_challan_number}",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Seller / Vendor",
        recipient_role="On-site Team",
        details=log_msg,
        is_milestone=True
    )

    send_notification(
        db,
        title=f"Materials Supplied: {po.po_number}",
        message=f"Delivery challan #{delivery_challan_number} dispatched. On-site team check required.",
        stage="13_SELLER_SUPPLIES_MATERIALS",
        target_role=UserRole.ONSITE_TEAM,
        request_id=req.id
    )

    return {"message": "Material supply recorded", "stage": req.current_stage.value, "challan": delivery_challan_number}

# ADDENDUM STEP 13: Vendor Submits Full Delivery Challan with Vehicle & File Attachments
@app.post("/api/requests/{request_id}/delivery-challan", response_model=DeliveryChallanResponse)
def submit_delivery_challan_request(
    request_id: int,
    data: DeliveryChallanCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.SELLER, UserRole.PURCHASE_TEAM]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    po = db.query(PurchaseOrder).filter(PurchaseOrder.id == data.purchase_order_id).first()
    if not po:
        raise HTTPException(status_code=404, detail="Purchase order not found")

    challan = DeliveryChallanRequest(
        purchase_order_id=po.id,
        supplier_id=po.supplier_id,
        challan_number=data.challan_number,
        expected_delivery_date=data.expected_delivery_date,
        vehicle_number=data.vehicle_number,
        driver_contact=data.driver_contact,
        dispatch_notes=data.dispatch_notes,
        challan_file_path=data.challan_file_path,
        status="DISPATCHED"
    )
    db.add(challan)

    req.current_stage = WorkflowStage.STAGE_13
    req.status = f"Material Dispatched (Challan #{data.challan_number}) — Expected {data.expected_delivery_date}"
    po.status = "Dispatched by Supplier"
    db.commit()
    db.refresh(challan)

    log_msg = f"Delivery scheduled by vendor under Challan #{data.challan_number}. Vehicle: {data.vehicle_number or 'N/A'}. Expected: {data.expected_delivery_date}."
    log_activity(db, current_user.id, "Delivery Challan Registered", "13_DELIVERY_ON_SITE", log_msg, req.id)

    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="13_DELIVERY_ON_SITE",
        stage_name="Delivery on Site",
        action_title=f"Delivery Dispatched — Challan #{data.challan_number}",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="Vendor / Supplier",
        recipient_role="On-site Team",
        details=f"Challan #{data.challan_number}, Vehicle: {data.vehicle_number or 'N/A'}, Expected: {data.expected_delivery_date}",
        document_ref=data.challan_file_path,
        is_milestone=True
    )

    send_notification(
        db=db,
        title=f"Delivery Scheduled: {po.po_number}",
        message=f"Vendor dispatched materials under Challan #{data.challan_number}. Expected: {data.expected_delivery_date}.",
        stage="13_DELIVERY_ON_SITE",
        target_role=UserRole.ONSITE_TEAM,
        request_id=req.id
    )

    return challan

@app.get("/api/requests/{request_id}/delivery-challans", response_model=List[DeliveryChallanResponse])
def get_request_delivery_challans(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    pos = db.query(PurchaseOrder).filter(PurchaseOrder.request_id == request_id).all()
    po_ids = [p.id for p in pos]
    challans = db.query(DeliveryChallanRequest).filter(DeliveryChallanRequest.purchase_order_id.in_(po_ids)).all()
    return challans

# ==========================================
# PHOTO-ONLY SITE DELIVERY CHALLAN UPLOAD
# ==========================================
@app.post("/api/site-challans/upload", response_model=SiteChallanUploadResponse)
def upload_site_delivery_challan(
    data: SiteChallanUploadCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.ONSITE_TEAM]))
):
    po = db.query(PurchaseOrder).filter(PurchaseOrder.id == data.purchase_order_id).first()
    if not po:
        raise HTTPException(status_code=404, detail="Purchase order not found")

    req = po.request
    if not req:
        raise HTTPException(status_code=404, detail="Procurement request not found")

    upload = SiteDeliveryChallanUpload(
        purchase_order_id=po.id,
        request_id=req.id,
        uploaded_by_id=current_user.id,
        photo_file_path=data.photo_file_path,
        optional_remarks=data.optional_remarks,
        status="CONFIRMED"
    )
    db.add(upload)

    # Automatically advance stage to STAGE_14
    req.current_stage = WorkflowStage.STAGE_14
    req.status = f"Delivery Challan Photo Confirmed by Site Engineer ({current_user.full_name})"
    po.status = "Challan Received on Site"
    db.commit()
    db.refresh(upload)

    # Timeline event
    record_timeline_event(
        db=db,
        request_id=req.id,
        stage_key="14_ONSITE_CHECKS_DELIVERY",
        stage_name="Delivery on Site",
        action_title="Site Engineer Uploaded Delivery Challan Photo",
        actor_id=current_user.id,
        actor_name=current_user.full_name,
        actor_role="On-site Engineer",
        recipient_role="Purchase Team / Owner",
        details=f"Challan photo confirmed on site. Remarks: {data.optional_remarks or 'No remarks'}.",
        document_ref=data.photo_file_path,
        is_milestone=True
    )

    # Notify Purchase Team and Owner
    send_notification(
        db=db,
        title=f"Challan Photo Received: {po.po_number}",
        message=f"Site Engineer {current_user.full_name} confirmed material arrival and uploaded delivery challan.",
        stage="14_ONSITE_CHECKS_DELIVERY",
        target_role=UserRole.PURCHASE_TEAM,
        request_id=req.id
    )

    log_msg = f"Site delivery challan photo uploaded by {current_user.full_name}. PO: {po.po_number}."
    log_activity(db, current_user.id, "Site Challan Uploaded", "14_ONSITE_CHECKS_DELIVERY", log_msg, req.id)

    res = SiteChallanUploadResponse(
        id=upload.id,
        purchase_order_id=upload.purchase_order_id,
        request_id=upload.request_id,
        uploaded_by_id=upload.uploaded_by_id,
        uploaded_by_name=current_user.full_name,
        photo_file_path=upload.photo_file_path,
        optional_remarks=upload.optional_remarks,
        created_at=upload.created_at,
        status=upload.status
    )
    return res

@app.get("/api/requests/{request_id}/site-challans", response_model=List[SiteChallanUploadResponse])
def get_site_delivery_challans(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    uploads = db.query(SiteDeliveryChallanUpload).filter(SiteDeliveryChallanUpload.request_id == request_id).all()
    results = []
    for u in uploads:
        results.append(SiteChallanUploadResponse(
            id=u.id,
            purchase_order_id=u.purchase_order_id,
            request_id=u.request_id,
            uploaded_by_id=u.uploaded_by_id,
            uploaded_by_name=u.uploaded_by.full_name if u.uploaded_by else "Site Engineer",
            photo_file_path=u.photo_file_path,
            optional_remarks=u.optional_remarks,
            created_at=u.created_at,
            status=u.status
        ))
    return results

# STAGE 14: On-site Team Checks Delivered Materials
@app.post("/api/purchase-orders/{po_id}/inspect", response_model=MaterialInspectionResponse)
def conduct_material_inspection(
    po_id: int,
    data: MaterialInspectionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.ONSITE_TEAM]))
):
    po = db.query(PurchaseOrder).filter(PurchaseOrder.id == po_id).first()
    if not po:
        raise HTTPException(status_code=404, detail="Purchase Order not found")

    total_ordered = sum(item.po_qty or item.requested_qty for item in data.items)
    total_received = sum(item.delivered_qty for item in data.items)
    total_accepted = sum(item.accepted_qty for item in data.items)
    total_rejected = sum((item.delivered_qty - item.accepted_qty) for item in data.items)

    inspection = MaterialInspection(
        purchase_order_id=po.id,
        inspected_by_id=current_user.id,
        delivery_challan_number=data.delivery_challan_number,
        inspection_status=data.inspection_status,
        total_ordered_qty=total_ordered,
        total_received_qty=total_received,
        total_accepted_qty=total_accepted,
        total_rejected_qty=total_rejected,
        discrepancy_details=data.discrepancy_details,
        remarks=data.remarks
    )
    db.add(inspection)
    db.commit()
    db.refresh(inspection)

    for item_data in data.items:
        insp_item = InspectionItem(
            inspection_id=inspection.id,
            material_name=item_data.material_name,
            requested_qty=item_data.requested_qty,
            po_qty=item_data.po_qty,
            delivered_qty=item_data.delivered_qty,
            accepted_qty=item_data.accepted_qty,
            missing_qty=item_data.missing_qty,
            damaged_qty=item_data.damaged_qty,
            spec_differences=item_data.spec_differences,
            unit=item_data.unit,
            condition_status=item_data.condition_status,
            remarks=item_data.remarks
        )
        db.add(insp_item)

    req = po.request
    req.current_stage = WorkflowStage.STAGE_14
    req.status = "Delivered Materials Checked by On-Site Team"
    po.status = "Inspected on Site"
    db.commit()
    db.refresh(inspection)

    log_activity(
        db, current_user.id, "On-site Check Completed",
        "14_ONSITE_CHECKS_DELIVERY",
        f"Materials for {po.po_number} checked under Challan #{data.delivery_challan_number}. Accepted: {total_accepted}.",
        req.id
    )

    send_notification(
        db,
        title=f"On-site Check Completed: {po.po_number}",
        message=f"On-site team completed check for Challan #{data.delivery_challan_number}.",
        stage="14_ONSITE_CHECKS_DELIVERY",
        target_role=UserRole.ONSITE_TEAM,
        request_id=req.id
    )

    inspection.items = db.query(InspectionItem).filter(InspectionItem.inspection_id == inspection.id).all()
    inspection.files = db.query(UploadedFile).filter(UploadedFile.entity_type == "inspection", UploadedFile.entity_id == inspection.id).all()
    inspection.inspected_by_name = current_user.full_name
    return inspection

# STAGE 15: Compare Materials with Original Requirements
@app.post("/api/requests/{request_id}/compare-materials")
def compare_materials_with_requirements(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.ONSITE_TEAM, UserRole.PURCHASE_TEAM]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    pos = db.query(PurchaseOrder).filter(PurchaseOrder.request_id == req.id).all()
    if not pos:
        raise HTTPException(status_code=400, detail="No Purchase Order found for comparison")

    po = pos[0]
    insp = db.query(MaterialInspection).filter(MaterialInspection.purchase_order_id == po.id).first()
    if not insp:
        raise HTTPException(status_code=400, detail="No material inspection found to compare")

    req.current_stage = WorkflowStage.STAGE_15
    req.status = "Comparison with Original Requirements Completed"
    db.commit()

    log_msg = f"Requirements vs Delivered comparison verified for {req.request_number}."
    log_activity(db, current_user.id, "Comparison Completed", "15_COMPARE_WITH_ORIGINAL", log_msg, req.id)

    return {
        "message": "Comparison with original requirements completed",
        "stage": req.current_stage.value,
        "discrepancies": insp.discrepancy_details
    }

# STAGE 16: Site Engineer Sends Selection / Check Details to Purchase Team
@app.post("/api/inspections/{inspection_id}/submit-check-details", response_model=FinalConfirmationResponse)
@app.post("/api/inspections/{inspection_id}/confirm", response_model=FinalConfirmationResponse)
def site_engineer_submits_check_details(
    inspection_id: int,
    data: FinalConfirmationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.ONSITE_TEAM]))
):
    insp = db.query(MaterialInspection).filter(MaterialInspection.id == inspection_id).first()
    if not insp:
        raise HTTPException(status_code=404, detail="Inspection not found")

    confirmation = FinalConfirmation(
        purchase_order_id=insp.purchase_order_id,
        inspection_id=insp.id,
        confirmed_by_id=current_user.id,
        remarks=data.remarks,
        site_engineer_signature=data.site_engineer_signature or f"Signed by {current_user.full_name}"
    )
    db.add(confirmation)

    req = insp.purchase_order.request
    req.current_stage = WorkflowStage.STAGE_16
    req.status = "Selection / Check Details Sent to Purchase Team"
    db.commit()
    db.refresh(confirmation)

    log_msg = f"Site Engineer {current_user.full_name} submitted inspection check details to Purchase Team."
    log_activity(db, current_user.id, "Check Details Sent", "16_ENGINEER_SENDS_CHECK_DETAILS", log_msg, req.id)

    send_notification(
        db,
        title=f"Check Details Submitted: {insp.purchase_order.po_number}",
        message=f"Site engineer completed verification. Purchase confirmation needed.",
        stage="16_ENGINEER_SENDS_CHECK_DETAILS",
        target_role=UserRole.PURCHASE_TEAM,
        request_id=req.id
    )

    confirmation.confirmed_by_name = current_user.full_name
    return confirmation

# STAGE 17: Purchase Team Confirms Material Details
@app.post("/api/confirmations/{confirmation_id}/confirm-details")
@app.post("/api/confirmations/{confirmation_id}/acknowledge")
def purchase_team_confirms_details(
    confirmation_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM]))
):
    conf = db.query(FinalConfirmation).filter(FinalConfirmation.id == confirmation_id).first()
    if not conf:
        raise HTTPException(status_code=404, detail="Final confirmation not found")

    conf.acknowledged_by_id = current_user.id
    conf.acknowledged_at = datetime.utcnow()

    req = conf.purchase_order.request
    req.current_stage = WorkflowStage.STAGE_18
    req.status = "Process Complete"
    for po in req.purchase_orders:
        po.status = "Completed"
    db.commit()

    log_msg = f"Purchase Team {current_user.full_name} confirmed material details. Process Complete for {req.request_number}."
    log_activity(db, current_user.id, "Process Complete", "18_PROCESS_COMPLETE", log_msg, req.id)

    return {"message": "Material details confirmed by Purchase Team", "stage": req.current_stage.value}

# STAGE 18: Process Complete
@app.post("/api/requests/{request_id}/complete")
def mark_process_complete(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.PURCHASE_TEAM, UserRole.OWNER_SUPERVISOR]))
):
    req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")

    req.current_stage = WorkflowStage.STAGE_18
    req.status = "Process Complete"

    for po in req.purchase_orders:
        po.status = "Completed"

    db.commit()

    log_msg = f"Procurement lifecycle marked complete for {req.request_number}."
    log_activity(db, current_user.id, "Process Complete", "18_PROCESS_COMPLETE", log_msg, req.id)

    send_notification(
        db,
        title=f"Procurement Complete: {req.request_number}",
        message=f"All 18 workflow stages successfully completed for {req.request_number}.",
        stage="18_PROCESS_COMPLETE",
        request_id=req.id
    )

    return {"message": "Procurement process marked complete", "stage": req.current_stage.value}

@app.get("/api/purchase-orders", response_model=List[PurchaseOrderResponse])
def list_purchase_orders(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(PurchaseOrder).order_by(desc(PurchaseOrder.issued_at)).all()

@app.get("/api/purchase-orders/{po_id}/pdf")
def download_po_pdf(po_id: int, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    po = db.query(PurchaseOrder).filter(PurchaseOrder.id == po_id).first()
    if not po or not po.pdf_path:
        raise HTTPException(status_code=404, detail="Purchase Order PDF not found")
    full_path = os.path.join(BASE_DIR, po.pdf_path.lstrip("/static/").replace("pos/", "generated_pos/"))
    if not os.path.exists(full_path):
        raise HTTPException(status_code=404, detail="File missing on disk")
    return FileResponse(full_path, media_type="application/pdf", filename=f"{po.po_number}.pdf")

# ==========================================
# 6. IMAGE & FILE UPLOADS (CAMERA, GALLERY, PDF)
# ==========================================

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".pdf"}

@app.post("/api/uploads", response_model=UploadedFileResponse)
def upload_file(
    file: UploadFile = File(...),
    entity_type: str = Form(...), # request, quotation, po, inspection, confirmation
    entity_id: int = Form(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    original_name = file.filename or "attachment"
    ext = os.path.splitext(original_name)[1].lower()

    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported file format '{ext}'. Allowed: {', '.join(ALLOWED_EXTENSIONS)}"
        )

    # Secure random filename to prevent collision and path traversal
    safe_name = f"{uuid.uuid4().hex}_{datetime.utcnow().strftime('%Y%m%d%H%M%S')}{ext}"
    dest_path = os.path.join(UPLOAD_DIR, safe_name)

    # Save to disk
    file_size = 0
    with open(dest_path, "wb") as buffer:
        while chunk := file.file.read(1024 * 64): # 64KB chunks
            file_size += len(chunk)
            buffer.write(chunk)

    uploaded = UploadedFile(
        file_name=safe_name,
        original_name=original_name,
        file_path=f"/static/uploads/{safe_name}",
        file_size=file_size,
        mime_type=file.content_type or "application/octet-stream",
        entity_type=entity_type,
        entity_id=entity_id,
        uploaded_by_id=current_user.id
    )
    db.add(uploaded)
    db.commit()
    db.refresh(uploaded)

    return uploaded

@app.delete("/api/uploads/{file_id}")
def delete_file(
    file_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    uploaded = db.query(UploadedFile).filter(UploadedFile.id == file_id).first()
    if not uploaded:
        raise HTTPException(status_code=404, detail="File not found")

    # Only admin or the uploader can delete
    if current_user.role != UserRole.ADMIN and uploaded.uploaded_by_id != current_user.id:
        raise HTTPException(status_code=403, detail="Not authorized to delete this file")

    local_path = os.path.join(UPLOAD_DIR, uploaded.file_name)
    if os.path.exists(local_path):
        try:
            os.remove(local_path)
        except Exception:
            pass

    db.delete(uploaded)
    db.commit()
    return {"message": "File deleted successfully"}

# ==========================================
# 12. NOTIFICATIONS & ACTIVITY LOGS
# ==========================================

@app.get("/api/notifications", response_model=List[NotificationResponse])
def get_notifications(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    # Retrieve user-specific or role-targeted notifications
    query = db.query(Notification).filter(
        (Notification.user_id == current_user.id) |
        (Notification.target_role == current_user.role) |
        ((Notification.user_id == None) & (Notification.target_role == None))
    ).order_by(desc(Notification.created_at)).limit(50)
    return query.all()

@app.put("/api/notifications/{notification_id}/read")
def mark_notification_read(notification_id: int, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    notif = db.query(Notification).filter(Notification.id == notification_id).first()
    if notif:
        notif.is_read = True
        db.commit()
    return {"message": "Marked as read"}

@app.put("/api/notifications/read-all")
def mark_all_notifications_read(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    db.query(Notification).filter(
        (Notification.user_id == current_user.id) |
        (Notification.target_role == current_user.role)
    ).update({"is_read": True})
    db.commit()
    return {"message": "All notifications marked as read"}

@app.get("/api/activity-logs", response_model=List[ActivityLogResponse])
def get_activity_logs(
    request_id: Optional[int] = None,
    limit: int = 50,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    query = db.query(ActivityLog)
    if request_id:
        query = query.filter(ActivityLog.request_id == request_id)
    logs = query.order_by(desc(ActivityLog.created_at)).limit(limit).all()
    for log in logs:
        log.user_name = log.user.full_name if log.user else "System"
    return logs

# ==========================================
# 12B. OWNER MONITORING TIMELINE & BOTTLENECK DETECTION
# ==========================================

@app.get("/api/requests/{request_id}/timeline", response_model=List[TimelineEventResponse])
def get_procurement_timeline(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.OWNER_SUPERVISOR]))
):
    """
    Owner-Only Monitoring Timeline:
    Displays exact timestamped chronological records, actors, time in stage, and documents.
    Strictly restricted to Owner and Admin.
    """
    events = db.query(ProcurementTimelineEvent).filter(
        ProcurementTimelineEvent.request_id == request_id
    ).order_by(ProcurementTimelineEvent.created_at.asc()).all()

    # If no events exist yet for an existing request, create a fallback baseline event
    if not events:
        req = db.query(ProcurementRequest).filter(ProcurementRequest.id == request_id).first()
        if req:
            base_event = ProcurementTimelineEvent(
                request_id=req.id,
                stage_key=req.current_stage.value,
                stage_name="Procurement Request Initialized",
                action_title=f"Request Created: {req.request_number}",
                actor_id=req.created_by_id,
                actor_name=req.created_by.full_name if req.created_by else "On-Site Engineer",
                actor_role="On-Site Engineer",
                recipient_role="Purchase Team",
                details=f"Site Location: {req.site_location}. Priority: {req.priority.value}",
                created_at=req.created_at,
                time_spent_seconds=0,
                is_milestone=True
            )
            db.add(base_event)
            db.commit()
            db.refresh(base_event)
            events = [base_event]

    return events

@app.get("/api/owner/delay-monitoring", response_model=OwnerMonitoringSummary)
def get_owner_delay_monitoring(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles([UserRole.ADMIN, UserRole.OWNER_SUPERVISOR]))
):
    """
    Owner Bottleneck & Delay Detection Dashboard:
    Monitors all active requests, computes elapsed time in current stage,
    identifies responsible party and pending action, flags overdue bottlenecks.
    """
    active_requests = db.query(ProcurementRequest).filter(
        ~ProcurementRequest.current_stage.in_([WorkflowStage.STAGE_18, WorkflowStage.REJECTED])
    ).all()

    delays = []
    delayed_count = 0
    awaiting_owner = 0
    awaiting_purchase = 0
    awaiting_vendor = 0
    awaiting_delivery = 0
    awaiting_site = 0

    now = datetime.utcnow()

    STAGE_SLA = {
        WorkflowStage.STAGE_1: (24.0, "Site Engineer", "Submit material requirement list to Purchase Team"),
        WorkflowStage.STAGE_2: (24.0, "Purchase Team", "Verify material specifications and approve/return request"),
        WorkflowStage.STAGE_5: (24.0, "Purchase Team", "Verify material list and initiate RFQ"),
        WorkflowStage.STAGE_6: (24.0, "Purchase Team", "Select vendors and send RFQ"),
        WorkflowStage.STAGE_7: (48.0, "Selected Vendors", "Submit itemized price quotations"),
        WorkflowStage.STAGE_8: (24.0, "Purchase Team", "Compare vendor quotations and prepare recommendation"),
        WorkflowStage.STAGE_9: (24.0, "Owner / Supervisor", "Review quotation comparison and sign document"),
        WorkflowStage.STAGE_10: (24.0, "Selected Vendor", "Acknowledge signed quotation document"),
        WorkflowStage.STAGE_11: (24.0, "Purchase Team", "Issue formal Purchase Order"),
        WorkflowStage.STAGE_12: (72.0, "Selected Vendor", "Dispatch materials and submit delivery challan"),
        WorkflowStage.STAGE_13: (24.0, "On-site Team", "Receive delivery and conduct physical material inspection"),
        WorkflowStage.STAGE_14: (24.0, "On-site Team", "Verify delivery against requirements and record check details"),
        WorkflowStage.STAGE_15: (24.0, "On-site Team", "Submit confirmed check details to Purchase Team"),
        WorkflowStage.STAGE_16: (24.0, "Purchase Team", "Review inspection results and verify invoice"),
        WorkflowStage.STAGE_17: (24.0, "Owner / Supervisor", "Sign off on final completion and process closure")
    }

    for req in active_requests:
        last_event = db.query(ProcurementTimelineEvent).filter(
            ProcurementTimelineEvent.request_id == req.id
        ).order_by(desc(ProcurementTimelineEvent.created_at)).first()

        entered_at = last_event.created_at if last_event else req.created_at
        elapsed_hours = (now - entered_at).total_seconds() / 3600.0

        sla_hours, resp_role, pending_action = STAGE_SLA.get(
            req.current_stage,
            (48.0, "Procurement Team", "Advance procurement workflow")
        )

        is_overdue = elapsed_hours > sla_hours
        if is_overdue:
            delayed_count += 1
            status_label = "Delayed / Overdue"
        elif elapsed_hours > (sla_hours * 0.7):
            status_label = "Awaiting Action"
        else:
            status_label = "On Track"

        if "Owner" in resp_role:
            awaiting_owner += 1
        elif "Purchase" in resp_role:
            awaiting_purchase += 1
        elif "Vendor" in resp_role:
            if req.current_stage in [WorkflowStage.STAGE_12, WorkflowStage.STAGE_13]:
                awaiting_delivery += 1
            else:
                awaiting_vendor += 1
        elif "Site" in resp_role or "On-site" in resp_role:
            awaiting_site += 1

        delays.append(DelaySummaryItem(
            request_id=req.id,
            request_number=req.request_number,
            site_location=req.site_location,
            current_stage=req.current_stage.value,
            responsible_role=resp_role,
            responsible_person=None,
            pending_action=pending_action,
            entered_stage_at=entered_at,
            elapsed_hours=round(elapsed_hours, 1),
            is_overdue=is_overdue,
            status_label=status_label
        ))

    delays.sort(key=lambda x: (not x.is_overdue, -x.elapsed_hours))

    return OwnerMonitoringSummary(
        total_active_requests=len(active_requests),
        delayed_count=delayed_count,
        awaiting_owner_signature=awaiting_owner,
        awaiting_purchase_action=awaiting_purchase,
        awaiting_vendor_bids=awaiting_vendor,
        awaiting_delivery=awaiting_delivery,
        awaiting_site_inspection=awaiting_site,
        delays=delays
    )

# ==========================================
# 13. DASHBOARD & ANALYTICS
# ==========================================

@app.get("/api/dashboard/stats", response_model=DashboardStats)
def get_dashboard_stats(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    total_req = db.query(ProcurementRequest).count()
    completed = db.query(ProcurementRequest).filter(ProcurementRequest.current_stage == WorkflowStage.STAGE_18).count()
    rejected = db.query(ProcurementRequest).filter(ProcurementRequest.current_stage == WorkflowStage.REJECTED).count()
    pending = total_req - completed - rejected

    awaiting_ver = db.query(ProcurementRequest).filter(
        ProcurementRequest.current_stage.in_([WorkflowStage.STAGE_5, WorkflowStage.STAGE_6])
    ).count()
    quotes_rec = db.query(ProcurementRequest).filter(
        ProcurementRequest.current_stage.in_([WorkflowStage.STAGE_8, WorkflowStage.STAGE_9])
    ).count()
    awaiting_own = db.query(ProcurementRequest).filter(
        ProcurementRequest.current_stage.in_([WorkflowStage.STAGE_9, WorkflowStage.STAGE_10, WorkflowStage.STAGE_11])
    ).count()
    pos_issued = db.query(PurchaseOrder).count()
    awaiting_insp = db.query(ProcurementRequest).filter(
        ProcurementRequest.current_stage.in_([WorkflowStage.STAGE_12, WorkflowStage.STAGE_13, WorkflowStage.STAGE_14])
    ).count()

    # Total spend from issued POs
    total_spend = db.query(func.sum(PurchaseOrder.total_payable_amount)).scalar() or 0.0

    # Project-wise expenditure
    project_spend = []
    projects = db.query(Project).all()
    for p in projects:
        p_total = db.query(func.sum(PurchaseOrder.total_payable_amount)).filter(PurchaseOrder.project_id == p.id).scalar() or 0.0
        project_spend.append({"project": p.name, "amount": float(p_total)})

    # Supplier-wise expenditure
    supplier_spend = []
    suppliers = db.query(Supplier).all()
    for s in suppliers:
        s_total = db.query(func.sum(PurchaseOrder.total_payable_amount)).filter(PurchaseOrder.supplier_id == s.id).scalar() or 0.0
        if s_total > 0:
            supplier_spend.append({"supplier": s.company_name, "amount": float(s_total)})

    # Stage distribution
    stage_dist = []
    for stage in WorkflowStage:
        count = db.query(ProcurementRequest).filter(ProcurementRequest.current_stage == stage).count()
        stage_dist.append({"stage": stage.value, "count": count})

    # Recent activities
    recent = db.query(ActivityLog).order_by(desc(ActivityLog.created_at)).limit(10).all()
    for r in recent:
        r.user_name = r.user.full_name if r.user else "System"

    # Monthly expenditure
    monthly = [
        {"month": "Nov 2026", "amount": float(total_spend)},
        {"month": "Dec 2026", "amount": 0.0}
    ]

    return {
        "total_requests": total_req,
        "pending_requests": pending,
        "awaiting_verification": awaiting_ver,
        "quotations_received": quotes_rec,
        "awaiting_owner_approval": awaiting_own,
        "purchase_orders_issued": pos_issued,
        "awaiting_inspection": awaiting_insp,
        "completed_requests": completed,
        "rejected_requests": rejected,
        "total_expenditure": float(total_spend),
        "monthly_expenditure": monthly,
        "project_expenditure": project_spend,
        "supplier_expenditure": supplier_spend,
        "stage_distribution": stage_dist,
        "recent_activities": recent
    }

# ==========================================
# 14. EXPORTS & REPORTS (EXCEL & CSV)
# ==========================================

@app.get("/api/reports/excel")
def export_excel(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    requests = db.query(ProcurementRequest).all()
    data = []
    for r in requests:
        data.append({
            "request_number": r.request_number,
            "project_name": r.project.name if r.project else "N/A",
            "site_location": r.site_location,
            "priority": r.priority.value,
            "current_stage": r.current_stage.value,
            "status": r.status,
            "intended_usage": r.intended_usage,
            "required_delivery_date": r.required_delivery_date,
            "items_count": len(r.items),
            "created_at": r.created_at.strftime("%Y-%m-%d %H:%M")
        })
    excel_stream = export_requests_excel(data)
    headers = {'Content-Disposition': 'attachment; filename="procurement_lifecycle_report.xlsx"'}
    return Response(content=excel_stream.getvalue(), media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", headers=headers)

@app.get("/api/reports/csv")
def export_csv(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    requests = db.query(ProcurementRequest).all()
    data = []
    for r in requests:
        data.append({
            "request_number": r.request_number,
            "project_name": r.project.name if r.project else "N/A",
            "site_location": r.site_location,
            "priority": r.priority.value,
            "current_stage": r.current_stage.value,
            "status": r.status,
            "intended_usage": r.intended_usage,
            "required_delivery_date": r.required_delivery_date,
            "created_at": r.created_at.strftime("%Y-%m-%d %H:%M")
        })
    csv_str = export_requests_csv(data)
    headers = {'Content-Disposition': 'attachment; filename="procurement_lifecycle_report.csv"'}
    return Response(content=csv_str, media_type="text/csv", headers=headers)

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
