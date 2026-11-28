import enum
from datetime import datetime
from sqlalchemy import (
    Column, Integer, String, Float, Boolean, DateTime,
    ForeignKey, Text, Enum
)
from sqlalchemy.orm import relationship
try:
    from .database import Base
except ImportError:
    from database import Base

class UserRole(str, enum.Enum):
    ADMIN = "admin" # System Admin / Organization Setup
    ONSITE_TEAM = "onsite_team" # On-site Team / Site Engineer
    PURCHASE_TEAM = "purchase_team" # Purchase Team
    OWNER_SUPERVISOR = "owner_supervisor" # Owner / Supervisor
    SELLER = "seller" # Seller / Supplier

class WorkflowStage(str, enum.Enum):
    STAGE_1 = "1_START"
    STAGE_2 = "2_ONSITE_TEAM"
    STAGE_3 = "3_COLLECT_REQUIREMENTS"
    STAGE_4 = "4_PREPARE_MATERIAL_LIST"
    STAGE_5 = "5_SEND_REQUEST_TO_PURCHASE"
    STAGE_6 = "6_PURCHASE_VERIFIES_REQUEST"
    STAGE_7 = "7_SEND_LIST_TO_SELLERS"
    STAGE_8 = "8_SELLERS_SUBMIT_QUOTATIONS"
    STAGE_9 = "9_PURCHASE_COMPARES_QUOTATIONS"
    STAGE_10 = "10_OWNER_REVIEWS_QUOTATION"
    STAGE_11 = "11_FINALIZE_SELECTED_SELLER"
    STAGE_12 = "12_PURCHASE_ISSUES_PO"
    STAGE_13 = "13_SELLER_SUPPLIES_MATERIALS"
    STAGE_14 = "14_ONSITE_CHECKS_DELIVERY"
    STAGE_15 = "15_COMPARE_WITH_ORIGINAL"
    STAGE_16 = "16_ENGINEER_SENDS_CHECK_DETAILS"
    STAGE_17 = "17_PURCHASE_CONFIRMS_DETAILS"
    STAGE_18 = "18_PROCESS_COMPLETE"
    REJECTED = "REJECTED"

class RequestPriority(str, enum.Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    URGENT = "urgent"

class VerificationDecision(str, enum.Enum):
    APPROVED = "approved"
    REJECTED = "rejected"
    MODIFICATIONS_REQUESTED = "modifications_requested"

class ApprovalDecision(str, enum.Enum):
    APPROVED = "approved"
    REJECTED = "rejected"
    REVISION_REQUESTED = "revision_requested"

class InspectionStatus(str, enum.Enum):
    ACCEPTED = "accepted"
    PARTIALLY_ACCEPTED = "partially_accepted"
    REJECTED = "rejected"

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String(255), unique=True, index=True, nullable=False)
    full_name = Column(String(255), nullable=False)
    hashed_password = Column(String(255), nullable=False)
    role = Column(Enum(UserRole), nullable=False, default=UserRole.ONSITE_TEAM)
    phone = Column(String(50), nullable=True)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.utcnow)

class Project(Base):
    __tablename__ = "projects"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(255), nullable=False)
    code = Column(String(50), unique=True, nullable=False)
    location = Column(String(255), nullable=False)
    client_name = Column(String(255), nullable=True)
    budget = Column(Float, default=0.0)
    status = Column(String(50), default="active")
    created_at = Column(DateTime, default=datetime.utcnow)

    requests = relationship("ProcurementRequest", back_populates="project")

class MaterialCategory(Base):
    __tablename__ = "material_categories"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(100), unique=True, nullable=False)
    description = Column(Text, nullable=True)

class Material(Base):
    __tablename__ = "materials"

    id = Column(Integer, primary_key=True, index=True)
    category_id = Column(Integer, ForeignKey("material_categories.id"), nullable=True)
    name = Column(String(255), nullable=False)
    unit = Column(String(50), nullable=False) # kg, bags, pcs, meters, litres
    standard_specs = Column(Text, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)

class ProcurementRequest(Base):
    __tablename__ = "procurement_requests"

    id = Column(Integer, primary_key=True, index=True)
    request_number = Column(String(50), unique=True, index=True, nullable=False)
    project_id = Column(Integer, ForeignKey("projects.id"), nullable=False)
    site_location = Column(String(255), nullable=False)
    priority = Column(Enum(RequestPriority), default=RequestPriority.MEDIUM)
    intended_usage = Column(Text, nullable=False)
    required_delivery_date = Column(String(50), nullable=False)
    description = Column(Text, nullable=True)
    current_stage = Column(Enum(WorkflowStage), default=WorkflowStage.STAGE_1)
    status = Column(String(50), default="Submitted")
    is_draft = Column(Boolean, default=False)
    created_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    project = relationship("Project", back_populates="requests")
    created_by = relationship("User", foreign_keys=[created_by_id])
    items = relationship("RequestItem", back_populates="request", cascade="all, delete-orphan")
    verifications = relationship("RequestVerification", back_populates="request", cascade="all, delete-orphan")
    quotations = relationship("SupplierQuotation", back_populates="request", cascade="all, delete-orphan")
    approvals = relationship("OwnerApproval", back_populates="request", cascade="all, delete-orphan")
    purchase_orders = relationship("PurchaseOrder", back_populates="request", cascade="all, delete-orphan")

class RequestItem(Base):
    __tablename__ = "request_items"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    material_id = Column(Integer, ForeignKey("materials.id"), nullable=True)
    material_name = Column(String(255), nullable=False)
    category = Column(String(100), nullable=True)
    quantity = Column(Float, nullable=False)
    unit = Column(String(50), nullable=False)
    specifications = Column(Text, nullable=True)
    remarks = Column(Text, nullable=True)

    request = relationship("ProcurementRequest", back_populates="items")

class RequestVerification(Base):
    __tablename__ = "request_verifications"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    verified_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    decision = Column(Enum(VerificationDecision), nullable=False)
    comments = Column(Text, nullable=True)
    verified_at = Column(DateTime, default=datetime.utcnow)

    request = relationship("ProcurementRequest", back_populates="verifications")
    verified_by = relationship("User")

class Supplier(Base):
    __tablename__ = "suppliers"

    id = Column(Integer, primary_key=True, index=True)
    company_name = Column(String(255), nullable=False)
    contact_person = Column(String(255), nullable=False)
    email = Column(String(255), nullable=False)
    phone = Column(String(50), nullable=False)
    address = Column(Text, nullable=False)
    gst_number = Column(String(50), nullable=True)
    category = Column(String(100), nullable=True)
    rating = Column(Float, default=4.5)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.utcnow)

    quotations = relationship("SupplierQuotation", back_populates="supplier")

class RequestVendorSelection(Base):
    """
    Site Engineer specifies selected vendors for a material request during creation.
    Purchase Team reviews and confirms dispatch to these selected vendors.
    """
    __tablename__ = "request_vendor_selections"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    supplier_id = Column(Integer, ForeignKey("suppliers.id"), nullable=False)
    selected_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow)

    request = relationship("ProcurementRequest")
    supplier = relationship("Supplier")
    selected_by = relationship("User")

class SupplierQuotation(Base):
    __tablename__ = "supplier_quotations"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    supplier_id = Column(Integer, ForeignKey("suppliers.id"), nullable=False)
    subtotal = Column(Float, default=0.0)
    gst_amount = Column(Float, default=0.0)
    transportation_cost = Column(Float, default=0.0)
    additional_charges = Column(Float, default=0.0)
    total_amount = Column(Float, nullable=False)
    delivery_timeline_days = Column(Integer, nullable=False)
    validity_date = Column(String(50), nullable=False)
    terms_and_conditions = Column(Text, nullable=True)
    is_recommended = Column(Boolean, default=False)
    recommendation_reason = Column(Text, nullable=True)
    submitted_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)

    request = relationship("ProcurementRequest", back_populates="quotations")
    supplier = relationship("Supplier", back_populates="quotations")
    items = relationship("QuotationItem", back_populates="quotation", cascade="all, delete-orphan")

class QuotationItem(Base):
    __tablename__ = "quotation_items"

    id = Column(Integer, primary_key=True, index=True)
    quotation_id = Column(Integer, ForeignKey("supplier_quotations.id"), nullable=False)
    material_name = Column(String(255), nullable=False)
    quantity = Column(Float, nullable=False)
    unit = Column(String(50), nullable=False)
    unit_price = Column(Float, nullable=False)
    gst_rate = Column(Float, default=18.0) # Percentage e.g. 18%
    total_price = Column(Float, nullable=False)

    quotation = relationship("SupplierQuotation", back_populates="items")

class OwnerApproval(Base):
    __tablename__ = "owner_approvals"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    quotation_id = Column(Integer, ForeignKey("supplier_quotations.id"), nullable=False)
    approved_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    decision = Column(Enum(ApprovalDecision), nullable=False)
    approved_amount = Column(Float, nullable=False)
    comments = Column(Text, nullable=True)
    decided_at = Column(DateTime, default=datetime.utcnow)

    request = relationship("ProcurementRequest", back_populates="approvals")
    quotation = relationship("SupplierQuotation")
    approved_by = relationship("User")

class PurchaseOrder(Base):
    __tablename__ = "purchase_orders"

    id = Column(Integer, primary_key=True, index=True)
    po_number = Column(String(50), unique=True, index=True, nullable=False)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    quotation_id = Column(Integer, ForeignKey("supplier_quotations.id"), nullable=False)
    supplier_id = Column(Integer, ForeignKey("suppliers.id"), nullable=False)
    project_id = Column(Integer, ForeignKey("projects.id"), nullable=False)
    total_payable_amount = Column(Float, nullable=False)
    delivery_address = Column(Text, nullable=False)
    expected_delivery_date = Column(String(50), nullable=False)
    payment_terms = Column(Text, nullable=False)
    status = Column(String(50), default="Issued") # Issued, Delivered, Completed
    issued_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    pdf_path = Column(String(255), nullable=True)
    issued_at = Column(DateTime, default=datetime.utcnow)

    request = relationship("ProcurementRequest", back_populates="purchase_orders")
    quotation = relationship("SupplierQuotation")
    supplier = relationship("Supplier")
    project = relationship("Project")
    issued_by = relationship("User")
    items = relationship("PurchaseOrderItem", back_populates="purchase_order", cascade="all, delete-orphan")
    inspections = relationship("MaterialInspection", back_populates="purchase_order", cascade="all, delete-orphan")

class PurchaseOrderItem(Base):
    __tablename__ = "purchase_order_items"

    id = Column(Integer, primary_key=True, index=True)
    purchase_order_id = Column(Integer, ForeignKey("purchase_orders.id"), nullable=False)
    material_name = Column(String(255), nullable=False)
    quantity = Column(Float, nullable=False)
    unit = Column(String(50), nullable=False)
    unit_price = Column(Float, nullable=False)
    gst_rate = Column(Float, default=18.0)
    total_price = Column(Float, nullable=False)

    purchase_order = relationship("PurchaseOrder", back_populates="items")

class MaterialInspection(Base):
    __tablename__ = "material_inspections"

    id = Column(Integer, primary_key=True, index=True)
    purchase_order_id = Column(Integer, ForeignKey("purchase_orders.id"), nullable=False)
    inspected_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    delivery_challan_number = Column(String(100), nullable=False)
    inspection_status = Column(Enum(InspectionStatus), nullable=False)
    total_ordered_qty = Column(Float, default=0.0)
    total_received_qty = Column(Float, default=0.0)
    total_accepted_qty = Column(Float, default=0.0)
    total_rejected_qty = Column(Float, default=0.0)
    discrepancy_details = Column(Text, nullable=True)
    remarks = Column(Text, nullable=True)
    inspected_at = Column(DateTime, default=datetime.utcnow)

    purchase_order = relationship("PurchaseOrder", back_populates="inspections")
    inspected_by = relationship("User")
    items = relationship("InspectionItem", back_populates="inspection", cascade="all, delete-orphan")
    confirmations = relationship("FinalConfirmation", back_populates="inspection", cascade="all, delete-orphan")

class InspectionItem(Base):
    __tablename__ = "inspection_items"

    id = Column(Integer, primary_key=True, index=True)
    inspection_id = Column(Integer, ForeignKey("material_inspections.id"), nullable=False)
    material_name = Column(String(255), nullable=False)
    requested_qty = Column(Float, default=0.0) # Original requirement
    po_qty = Column(Float, default=0.0) # PO authorized quantity
    delivered_qty = Column(Float, default=0.0) # Actual delivery count
    accepted_qty = Column(Float, default=0.0) # Quality passed
    missing_qty = Column(Float, default=0.0) # Shortage
    damaged_qty = Column(Float, default=0.0) # Damaged on arrival
    spec_differences = Column(Text, nullable=True) # Specification discrepancies
    unit = Column(String(50), nullable=False)
    condition_status = Column(String(50), default="good") # good, damaged, missing, wrong_spec
    remarks = Column(Text, nullable=True)

    inspection = relationship("MaterialInspection", back_populates="items")

class FinalConfirmation(Base):
    __tablename__ = "final_confirmations"

    id = Column(Integer, primary_key=True, index=True)
    purchase_order_id = Column(Integer, ForeignKey("purchase_orders.id"), nullable=False)
    inspection_id = Column(Integer, ForeignKey("material_inspections.id"), nullable=False)
    confirmed_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    remarks = Column(Text, nullable=True)
    site_engineer_signature = Column(String(255), nullable=True)
    confirmed_at = Column(DateTime, default=datetime.utcnow)
    acknowledged_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    acknowledged_at = Column(DateTime, nullable=True)

    purchase_order = relationship("PurchaseOrder")
    inspection = relationship("MaterialInspection", back_populates="confirmations")
    confirmed_by = relationship("User", foreign_keys=[confirmed_by_id])
    acknowledged_by = relationship("User", foreign_keys=[acknowledged_by_id])

class UploadedFile(Base):
    __tablename__ = "uploaded_files"

    id = Column(Integer, primary_key=True, index=True)
    file_name = Column(String(255), nullable=False)
    original_name = Column(String(255), nullable=False)
    file_path = Column(String(500), nullable=False)
    file_size = Column(Integer, nullable=False)
    mime_type = Column(String(100), nullable=False)
    entity_type = Column(String(50), nullable=False) # request, quotation, po, inspection, confirmation
    entity_id = Column(Integer, nullable=False)
    uploaded_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow)

class Notification(Base):
    __tablename__ = "notifications"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=True) # Null for role broadcast
    target_role = Column(Enum(UserRole), nullable=True)
    title = Column(String(255), nullable=False)
    message = Column(Text, nullable=False)
    stage = Column(String(50), nullable=True)
    request_id = Column(Integer, nullable=True)
    is_read = Column(Boolean, default=False)
    created_at = Column(DateTime, default=datetime.utcnow)

class ActivityLog(Base):
    __tablename__ = "activity_logs"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    action = Column(String(100), nullable=False)
    stage = Column(String(50), nullable=False)
    details = Column(Text, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)

    user = relationship("User")

# ========================================================
# SPECIFIC ENTERPRISE AUDIT & PROCUREMENT EXTENSIONS
# ========================================================

class VendorInvitation(Base):
    """
    Step 4 & 5: Purchase Team explicitly selects which vendors receive the quotation request.
    Restricts visibility so only invited vendors receive the RFQ.
    """
    __tablename__ = "vendor_invitations"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    supplier_id = Column(Integer, ForeignKey("suppliers.id"), nullable=False)
    invited_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    invited_at = Column(DateTime, default=datetime.utcnow)
    status = Column(String(50), default="INVITED") # INVITED, QUOTED, DECLINED, EXPIRED
    deadline_date = Column(String(50), nullable=True)
    instructions = Column(Text, nullable=True)

    request = relationship("ProcurementRequest")
    supplier = relationship("Supplier")
    invited_by = relationship("User")

class SignedQuotationDocument(Base):
    """
    Step 9: Owner reviews and personally signs the final quotation document.
    Preserves original unsigned document and generates an immutable signed PDF with integrity hash.
    """
    __tablename__ = "signed_quotation_documents"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    quotation_id = Column(Integer, ForeignKey("supplier_quotations.id"), nullable=False)
    supplier_id = Column(Integer, ForeignKey("suppliers.id"), nullable=False)
    owner_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    original_doc_path = Column(String(500), nullable=True)
    signed_doc_path = Column(String(500), nullable=False)
    doc_hash = Column(String(64), nullable=True) # SHA-256 integrity hash
    signature_svg_or_png = Column(Text, nullable=True)
    signed_at = Column(DateTime, default=datetime.utcnow)
    vendor_acknowledged_at = Column(DateTime, nullable=True)
    vendor_acknowledged_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    status = Column(String(50), default="SIGNED") # SIGNED, TRANSMITTED, ACKNOWLEDGED
    notes = Column(Text, nullable=True)

    request = relationship("ProcurementRequest")
    quotation = relationship("SupplierQuotation")
    supplier = relationship("Supplier")
    owner = relationship("User", foreign_keys=[owner_id])

class DeliveryChallanRequest(Base):
    """
    Step 13: Vendor submits delivery request & challan with vehicle details.
    """
    __tablename__ = "delivery_challan_requests"

    id = Column(Integer, primary_key=True, index=True)
    purchase_order_id = Column(Integer, ForeignKey("purchase_orders.id"), nullable=False)
    supplier_id = Column(Integer, ForeignKey("suppliers.id"), nullable=False)
    challan_number = Column(String(100), nullable=False)
    expected_delivery_date = Column(String(50), nullable=False)
    vehicle_number = Column(String(50), nullable=True)
    driver_contact = Column(String(50), nullable=True)
    dispatch_notes = Column(Text, nullable=True)
    challan_file_path = Column(String(500), nullable=True)
    invoice_file_path = Column(String(500), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    status = Column(String(50), default="DISPATCHED") # DISPATCHED, DELIVERED, INSPECTED

    purchase_order = relationship("PurchaseOrder")
    supplier = relationship("Supplier")

class SiteDeliveryChallanUpload(Base):
    """
    Site / On-site Team Photo-Only Delivery Confirmation.
    Simplified workflow: Only photo + optional remarks.
    Automatically links to purchase order, delivery, and procurement request.
    """
    __tablename__ = "site_delivery_challan_uploads"

    id = Column(Integer, primary_key=True, index=True)
    purchase_order_id = Column(Integer, ForeignKey("purchase_orders.id"), nullable=False)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    uploaded_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    photo_file_path = Column(String(500), nullable=False)
    optional_remarks = Column(Text, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    status = Column(String(50), default="CONFIRMED") # CONFIRMED, VERIFIED

    purchase_order = relationship("PurchaseOrder")
    request = relationship("ProcurementRequest")
    uploaded_by = relationship("User")

class ProcurementTimelineEvent(Base):
    """
    Owner-Only Chronological Monitoring Timeline with exact timestamps and delay detection.
    """
    __tablename__ = "procurement_timeline_events"

    id = Column(Integer, primary_key=True, index=True)
    request_id = Column(Integer, ForeignKey("procurement_requests.id"), nullable=False)
    stage_key = Column(String(50), nullable=False)
    stage_name = Column(String(150), nullable=False)
    action_title = Column(String(200), nullable=False)
    actor_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    actor_name = Column(String(150), nullable=False)
    actor_role = Column(String(50), nullable=False)
    recipient_role = Column(String(50), nullable=True)
    details = Column(Text, nullable=True)
    document_ref = Column(String(500), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    time_spent_seconds = Column(Integer, default=0)
    is_overdue = Column(Boolean, default=False)
    is_milestone = Column(Boolean, default=True)

    request = relationship("ProcurementRequest")
    actor = relationship("User")

class DeviceToken(Base):
    """
    Stores FCM registration tokens for remote push notifications across mobile/Wi-Fi.
    """
    __tablename__ = "device_tokens"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    fcm_token = Column(String(512), unique=True, index=True, nullable=False)
    device_type = Column(String(50), default="android") # android, ios, web
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    user = relationship("User")

