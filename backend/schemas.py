from datetime import datetime
from typing import List, Optional
from pydantic import BaseModel
try:
    from .models import (
        UserRole, WorkflowStage, RequestPriority,
        VerificationDecision, ApprovalDecision, InspectionStatus
    )
except ImportError:
    from models import (
        UserRole, WorkflowStage, RequestPriority,
        VerificationDecision, ApprovalDecision, InspectionStatus
    )

# System Status & First-Run Setup Schemas
class SystemStatusResponse(BaseModel):
    is_initialized: bool
    user_count: int

class FirstRunSetupRequest(BaseModel):
    email: str
    full_name: str
    password: str
    phone: Optional[str] = None
    company_name: Optional[str] = None

# User Schemas
class UserBase(BaseModel):
    email: str
    full_name: str
    role: UserRole
    phone: Optional[str] = None

class UserCreate(UserBase):
    password: str

class UserResponse(UserBase):
    id: int
    is_active: bool
    created_at: datetime
    class Config:
        from_attributes = True

class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse

class LoginRequest(BaseModel):
    email: str
    password: str
    expected_role: Optional[str] = None

# Project Schemas
class ProjectCreate(BaseModel):
    name: str
    code: str
    location: str
    client_name: Optional[str] = None
    budget: float = 0.0

class ProjectResponse(ProjectCreate):
    id: int
    status: str
    created_at: datetime
    class Config:
        from_attributes = True

# Material Category & Material
class MaterialCategoryCreate(BaseModel):
    name: str
    description: Optional[str] = None

class MaterialCategoryResponse(BaseModel):
    id: int
    name: str
    description: Optional[str] = None
    class Config:
        from_attributes = True

class MaterialCreate(BaseModel):
    category_id: Optional[int] = None
    name: str
    unit: str
    standard_specs: Optional[str] = None

class MaterialResponse(MaterialCreate):
    id: int
    created_at: datetime
    class Config:
        from_attributes = True

# Request Item Schemas
class RequestItemCreate(BaseModel):
    material_id: Optional[int] = None
    material_name: str
    category: Optional[str] = None
    quantity: float
    unit: str
    specifications: Optional[str] = None
    remarks: Optional[str] = None

class RequestItemResponse(RequestItemCreate):
    id: int
    request_id: int
    class Config:
        from_attributes = True

# Uploaded File Schemas
class UploadedFileResponse(BaseModel):
    id: int
    file_name: str
    original_name: str
    file_path: str
    file_size: int
    mime_type: str
    entity_type: str
    entity_id: int
    created_at: datetime
    class Config:
        from_attributes = True

# Supplier Schemas (Stage 3)
class SupplierCreate(BaseModel):
    company_name: str
    contact_person: str
    email: str
    phone: str
    address: str
    gst_number: Optional[str] = None
    category: Optional[str] = None

class SupplierResponse(SupplierCreate):
    id: int
    rating: float
    is_active: bool
    created_at: datetime
    class Config:
        from_attributes = True

# Procurement Request Schemas (Stage 1)
class ProcurementRequestCreate(BaseModel):
    project_id: int
    site_location: str
    priority: RequestPriority = RequestPriority.MEDIUM
    intended_usage: str
    required_delivery_date: str
    description: Optional[str] = None
    is_draft: bool = False
    items: List[RequestItemCreate]
    selected_vendor_ids: Optional[List[int]] = []

class ProcurementRequestResponse(BaseModel):
    id: int
    request_number: str
    project_id: int
    site_location: str
    priority: RequestPriority
    intended_usage: str
    required_delivery_date: str
    description: Optional[str] = None
    current_stage: WorkflowStage
    status: str
    is_draft: bool
    created_by_id: int
    created_at: datetime
    updated_at: datetime
    project: Optional[ProjectResponse] = None
    items: List[RequestItemResponse] = []
    files: List[UploadedFileResponse] = []
    selected_vendor_ids: Optional[List[int]] = []
    selected_vendors: Optional[List[SupplierResponse]] = []
    class Config:
        from_attributes = True

# Verification Schemas (Stage 2)
class RequestVerificationCreate(BaseModel):
    decision: VerificationDecision
    comments: Optional[str] = None

class RequestVerificationResponse(BaseModel):
    id: int
    request_id: int
    verified_by_id: int
    decision: VerificationDecision
    comments: Optional[str] = None
    verified_at: datetime
    verified_by_name: Optional[str] = None
    class Config:
        from_attributes = True

class QuotationItemCreate(BaseModel):
    material_name: str
    quantity: float
    unit: str
    unit_price: float
    gst_rate: float = 18.0

class SupplierQuotationCreate(BaseModel):
    request_id: int
    supplier_id: int
    subtotal: float
    gst_amount: float
    transportation_cost: float = 0.0
    additional_charges: float = 0.0
    total_amount: float
    delivery_timeline_days: int
    validity_date: str
    terms_and_conditions: Optional[str] = None
    items: List[QuotationItemCreate]

class QuotationRecommendation(BaseModel):
    is_recommended: bool
    recommendation_reason: str

class QuotationItemResponse(QuotationItemCreate):
    id: int
    quotation_id: int
    total_price: float
    class Config:
        from_attributes = True

class SupplierQuotationResponse(BaseModel):
    id: int
    request_id: int
    supplier_id: int
    subtotal: float
    gst_amount: float
    transportation_cost: float
    additional_charges: float
    total_amount: float
    delivery_timeline_days: int
    validity_date: str
    terms_and_conditions: Optional[str] = None
    is_recommended: bool
    recommendation_reason: Optional[str] = None
    supplier: Optional[SupplierResponse] = None
    items: List[QuotationItemResponse] = []
    files: List[UploadedFileResponse] = []
    created_at: datetime
    class Config:
        from_attributes = True

# Owner Approval Schemas (Stage 4)
class OwnerApprovalCreate(BaseModel):
    quotation_id: int
    decision: ApprovalDecision
    comments: Optional[str] = None

class OwnerApprovalResponse(BaseModel):
    id: int
    request_id: int
    quotation_id: int
    approved_by_id: int
    decision: ApprovalDecision
    approved_amount: float
    comments: Optional[str] = None
    decided_at: datetime
    approved_by_name: Optional[str] = None
    class Config:
        from_attributes = True

# Purchase Order Schemas (Stage 5)
class PurchaseOrderResponse(BaseModel):
    id: int
    po_number: str
    request_id: int
    quotation_id: int
    supplier_id: int
    project_id: int
    total_payable_amount: float
    delivery_address: str
    expected_delivery_date: str
    payment_terms: str
    status: str
    issued_by_id: int
    pdf_path: Optional[str] = None
    issued_at: datetime
    supplier: Optional[SupplierResponse] = None
    project: Optional[ProjectResponse] = None
    class Config:
        from_attributes = True

# Material Inspection Schemas (Stage 14 & 15)
class InspectionItemCreate(BaseModel):
    material_name: str
    requested_qty: float = 0.0
    po_qty: float = 0.0
    delivered_qty: float = 0.0
    accepted_qty: float = 0.0
    missing_qty: float = 0.0
    damaged_qty: float = 0.0
    spec_differences: Optional[str] = None
    unit: str
    condition_status: str = "good"
    remarks: Optional[str] = None

class MaterialInspectionCreate(BaseModel):
    purchase_order_id: int
    delivery_challan_number: str
    inspection_status: InspectionStatus
    discrepancy_details: Optional[str] = None
    remarks: Optional[str] = None
    items: List[InspectionItemCreate]

class InspectionItemResponse(InspectionItemCreate):
    id: int
    inspection_id: int
    class Config:
        from_attributes = True

class MaterialInspectionResponse(BaseModel):
    id: int
    purchase_order_id: int
    inspected_by_id: int
    delivery_challan_number: str
    inspection_status: InspectionStatus
    total_ordered_qty: float
    total_received_qty: float
    total_accepted_qty: float
    total_rejected_qty: float
    discrepancy_details: Optional[str] = None
    remarks: Optional[str] = None
    inspected_at: datetime
    items: List[InspectionItemResponse] = []
    files: List[UploadedFileResponse] = []
    inspected_by_name: Optional[str] = None
    class Config:
        from_attributes = True

# Final Confirmation Schemas (Stage 7)
class FinalConfirmationCreate(BaseModel):
    purchase_order_id: int
    inspection_id: int
    remarks: Optional[str] = None
    site_engineer_signature: Optional[str] = None

class FinalConfirmationResponse(BaseModel):
    id: int
    purchase_order_id: int
    inspection_id: int
    confirmed_by_id: int
    remarks: Optional[str] = None
    site_engineer_signature: Optional[str] = None
    confirmed_at: datetime
    acknowledged_by_id: Optional[int] = None
    acknowledged_at: Optional[datetime] = None
    confirmed_by_name: Optional[str] = None
    acknowledged_by_name: Optional[str] = None
    class Config:
        from_attributes = True

# Notifications & Activity Log
class NotificationResponse(BaseModel):
    id: int
    title: str
    message: str
    stage: Optional[str] = None
    request_id: Optional[int] = None
    is_read: bool
    created_at: datetime
    class Config:
        from_attributes = True

class ActivityLogResponse(BaseModel):
    id: int
    request_id: Optional[int] = None
    user_id: int
    action: str
    stage: str
    details: Optional[str] = None
    created_at: datetime
    user_name: Optional[str] = None
    class Config:
        from_attributes = True

# Dashboard Analytics Schema
class DashboardStats(BaseModel):
    total_requests: int
    pending_requests: int
    awaiting_verification: int
    quotations_received: int
    awaiting_owner_approval: int
    purchase_orders_issued: int
    awaiting_inspection: int
    completed_requests: int
    rejected_requests: int
    total_expenditure: float
    monthly_expenditure: List[dict]
    project_expenditure: List[dict]
    supplier_expenditure: List[dict]
    stage_distribution: List[dict]
    recent_activities: List[ActivityLogResponse]

# Vendor Invitation Schemas (Step 4 & 5)
class VendorInvitationCreate(BaseModel):
    supplier_ids: List[int]
    deadline_date: Optional[str] = None
    instructions: Optional[str] = None

class VendorInvitationResponse(BaseModel):
    id: int
    request_id: int
    supplier_id: int
    supplier_name: Optional[str] = None
    invited_at: datetime
    status: str
    deadline_date: Optional[str] = None
    instructions: Optional[str] = None
    class Config:
        from_attributes = True

# Owner Document Signing Schemas (Step 9)
class OwnerSignQuotationRequest(BaseModel):
    quotation_id: int
    signature_data: str # Base64 png or svg drawn signature
    decision: ApprovalDecision = ApprovalDecision.APPROVED
    comments: Optional[str] = None
    signature_page: int = 1
    sig_x: float = 350.0
    sig_y: float = 120.0

class SignedDocumentResponse(BaseModel):
    id: int
    request_id: int
    quotation_id: int
    supplier_id: int
    original_doc_path: Optional[str] = None
    signed_doc_path: str
    doc_hash: Optional[str] = None
    signed_at: datetime
    vendor_acknowledged_at: Optional[datetime] = None
    status: str
    notes: Optional[str] = None
    class Config:
        from_attributes = True

# Delivery Challan Request Schema (Step 13)
class DeliveryChallanCreate(BaseModel):
    purchase_order_id: int
    challan_number: str
    expected_delivery_date: str
    vehicle_number: Optional[str] = None
    driver_contact: Optional[str] = None
    dispatch_notes: Optional[str] = None
    challan_file_path: Optional[str] = None

class DeliveryChallanResponse(BaseModel):
    id: int
    purchase_order_id: int
    challan_number: str
    expected_delivery_date: str
    vehicle_number: Optional[str] = None
    driver_contact: Optional[str] = None
    dispatch_notes: Optional[str] = None
    challan_file_path: Optional[str] = None
    created_at: datetime
    status: str
    class Config:
        from_attributes = True

# Site Team Photo-Only Delivery Challan Schemas
class SiteChallanUploadCreate(BaseModel):
    purchase_order_id: int
    photo_file_path: str
    optional_remarks: Optional[str] = None

class SiteChallanUploadResponse(BaseModel):
    id: int
    purchase_order_id: int
    request_id: int
    uploaded_by_id: int
    uploaded_by_name: Optional[str] = None
    photo_file_path: str
    optional_remarks: Optional[str] = None
    created_at: datetime
    status: str
    class Config:
        from_attributes = True

# Owner Timeline & Delay Detection Schemas
class TimelineEventResponse(BaseModel):
    id: int
    request_id: int
    stage_key: str
    stage_name: str
    action_title: str
    actor_name: str
    actor_role: str
    recipient_role: Optional[str] = None
    details: Optional[str] = None
    document_ref: Optional[str] = None
    created_at: datetime
    time_spent_seconds: int
    is_overdue: bool
    is_milestone: bool
    class Config:
        from_attributes = True

class DelaySummaryItem(BaseModel):
    request_id: int
    request_number: str
    site_location: str
    current_stage: str
    responsible_role: str
    responsible_person: Optional[str] = None
    pending_action: str
    entered_stage_at: datetime
    elapsed_hours: float
    is_overdue: bool
    status_label: str # On Track, Pending, Awaiting Response, Delayed, Overdue, Completed

class OwnerMonitoringSummary(BaseModel):
    total_active_requests: int
    delayed_count: int
    awaiting_owner_signature: int
    awaiting_purchase_action: int
    awaiting_vendor_bids: int
    awaiting_delivery: int
    awaiting_site_inspection: int
    delays: List[DelaySummaryItem]

class DeviceTokenRegisterRequest(BaseModel):
    fcm_token: str
    device_type: Optional[str] = "android"

