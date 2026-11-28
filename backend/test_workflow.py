import os
import sys
import shutil

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

# Setup isolated test database to protect production data
TEST_DB_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "test_procurement_isolated.db")
if os.path.exists(TEST_DB_PATH):
    try:
        os.remove(TEST_DB_PATH)
    except Exception:
        pass

TEST_DATABASE_URL = f"sqlite:///{TEST_DB_PATH}"
test_engine = create_engine(TEST_DATABASE_URL, connect_args={"check_same_thread": False})
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=test_engine)

import models
from database import get_db, Base
from main import app

# Create tables in isolated test database
Base.metadata.create_all(bind=test_engine)

# Dependency override
def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db
client = TestClient(app)

def test_complete_18_stage_procurement_lifecycle():
    print("\n--- RUNNING COMPLETE ISOLATED 18-STAGE PROCUREMENT WORKFLOW TEST ---")

    # 1. Step 1: First-Run Administrator Creation on Empty Database
    status_res = client.get("/api/auth/system-status")
    assert status_res.status_code == 200
    assert status_res.json()["is_initialized"] == False
    print("[FIRST-RUN] Confirmed empty database state.")

    admin_setup = client.post("/api/auth/setup-admin", json={
        "email": "admin@builder.local",
        "full_name": "Executive Administrator",
        "password": "SecureAdmin123!",
        "company_name": "Apex Construction Corp",
        "phone": "+91 98201 00000"
    })
    assert admin_setup.status_code == 200, f"Admin setup failed: {admin_setup.text}"
    admin_token = admin_setup.json()["access_token"]
    admin_headers = {"Authorization": f"Bearer {admin_token}"}
    print("[AUTH] Initial administrator registered successfully.")

    # 2. Register required workflow team roles
    roles = [
        ("site@builder.local", "Rajesh Sharma", "onsite_team", "Site123!"),
        ("purchase@builder.local", "Priya Patel", "purchase_team", "Purchase123!"),
        ("owner@builder.local", "Vikram Singhania", "owner_supervisor", "Owner123!"),
        ("seller@builder.local", "Apex Steel Traders", "seller", "Seller123!"),
    ]
    for email, name, role, pwd in roles:
        reg = client.post("/api/auth/register", json={
            "email": email,
            "full_name": name,
            "role": role,
            "password": pwd,
            "phone": "+91 98000 00000"
        }, headers=admin_headers)
        assert reg.status_code == 200, f"Failed to register {email}: {reg.text}"
    print("[ROLES] All 4 required workflow roles registered.")

    # 3. Create Project and Material Category
    proj_res = client.post("/api/projects", json={
        "name": "Tower A Superstructure",
        "code": "PROJ-TWR-A",
        "location": "Bandra Kurla BKC, Mumbai",
        "budget": 50000000
    }, headers=admin_headers)
    assert proj_res.status_code == 200
    project_id = proj_res.json()["id"]

    cat_res = client.post("/api/materials/categories", json={
        "name": "Structural Steel & Cement",
        "description": "High yield TMT rebar and 53 Grade OPC cement"
    }, headers=admin_headers)
    assert cat_res.status_code == 200
    cat_id = cat_res.json()["id"]

    # Register Seller in Supplier Directory
    sup_res = client.post("/api/suppliers", json={
        "company_name": "Apex Steel & Cement Traders Pvt Ltd",
        "contact_person": "Harish Mehta",
        "email": "seller@builder.local",
        "phone": "+91 98201 55005",
        "address": "Plot 42, Steel Yard, Kalamboli, Navi Mumbai",
        "gst_number": "27AABCA1234F1Z8",
        "payment_terms": "30 Days Net"
    }, headers=admin_headers)
    assert sup_res.status_code == 200
    supplier_id = sup_res.json()["id"]
    print(f"[SETUP] Project ID: {project_id}, Supplier ID: {supplier_id}")

    # Log in as Site Engineer
    site_login = client.post("/api/auth/login", json={"email": "site@builder.local", "password": "Site123!"})
    assert site_login.status_code == 200
    site_headers = {"Authorization": f"Bearer {site_login.json()['access_token']}"}

    # Log in as Purchase Team
    pur_login = client.post("/api/auth/login", json={"email": "purchase@builder.local", "password": "Purchase123!"})
    assert pur_login.status_code == 200
    pur_headers = {"Authorization": f"Bearer {pur_login.json()['access_token']}"}

    # Log in as Owner
    own_login = client.post("/api/auth/login", json={"email": "owner@builder.local", "password": "Owner123!"})
    assert own_login.status_code == 200
    own_headers = {"Authorization": f"Bearer {own_login.json()['access_token']}"}

    # Log in as Seller
    sel_login = client.post("/api/auth/login", json={"email": "seller@builder.local", "password": "Seller123!"})
    assert sel_login.status_code == 200
    sel_headers = {"Authorization": f"Bearer {sel_login.json()['access_token']}"}

    # Stage 1 - 5: On-site Team creates and submits material requirement request
    req_res = client.post("/api/requests", json={
        "project_id": project_id,
        "site_location": "Core Wall Zone - Level 12",
        "priority": "urgent",
        "intended_usage": "Core shear wall casting and heavy column reinforcement",
        "required_delivery_date": "2026-12-15",
        "description": "Fe 550D TMT Rebar 20mm and 25mm required for structural casting.",
        "is_draft": False,
        "items": [
            {
                "material_name": "Tata Tiscon Fe 550D 20mm",
                "category": "Structural Steel & Cement",
                "quantity": 100.0,
                "unit": "metric tons",
                "usage_description": "Column and beam reinforcement",
                "specifications": "IS 1786:2008 high ductility"
            }
        ]
    }, headers=site_headers)
    assert req_res.status_code == 200, f"Request creation failed: {req_res.text}"
    request_data = req_res.json()
    request_id = request_data["id"]
    print(f"[STAGE 1-5] Material Request created: {request_data['request_number']} (Stage: {request_data['current_stage']})")

    # Stage 6: Purchase Team Verifies Material Request
    verif_res = client.post(f"/api/requests/{request_id}/verify", json={
        "decision": "approved",
        "comments": "Quantities verified against structural drawings; specifications approved."
    }, headers=pur_headers)
    assert verif_res.status_code == 200, f"Verification failed: {verif_res.text}"
    print("[STAGE 6] Purchase Team verified material request.")

    # Role Separation Security Check: Verify Site Engineer CANNOT invite vendors or send to sellers
    site_forbidden_inv = client.post(f"/api/requests/{request_id}/invite-vendors", json={
        "supplier_ids": [supplier_id]
    }, headers=site_headers)
    assert site_forbidden_inv.status_code == 403, f"Expected 403 for Site Engineer inviting vendors, got: {site_forbidden_inv.status_code}"

    site_forbidden_send = client.post(f"/api/requests/{request_id}/send-to-sellers", json={
        "seller_ids": [supplier_id]
    }, headers=site_headers)
    assert site_forbidden_send.status_code == 403, f"Expected 403 for Site Engineer sending to sellers, got: {site_forbidden_send.status_code}"
    print("[SECURITY] Confirmed backend strictly returns 403 Forbidden when Site Engineer attempts vendor dispatch.")

    # Stage 7: Purchase Team Selectively Invites Seller (RFQ)
    inv_res = client.post(f"/api/requests/{request_id}/invite-vendors", json={
        "supplier_ids": [supplier_id]
    }, headers=pur_headers)
    assert inv_res.status_code == 200
    print(f"[STAGE 7] Purchase Team selectively invited vendor {supplier_id}.")

    # Stage 8: Seller Submits Quotation
    subtotal = 100.0 * 58000.0
    gst = subtotal * 0.18
    transport = 25000.0
    add_charges = 5000.0
    total = subtotal + gst + transport + add_charges

    quote_res = client.post(f"/api/requests/{request_id}/quotations", json={
        "request_id": request_id,
        "supplier_id": supplier_id,
        "subtotal": subtotal,
        "gst_amount": gst,
        "transportation_cost": transport,
        "additional_charges": add_charges,
        "total_amount": total,
        "delivery_timeline_days": 4,
        "validity_date": "2026-12-30",
        "terms_and_conditions": "Price inclusive of loading; unloading at site by buyer.",
        "items": [
            {
                "request_item_id": request_data["items"][0]["id"],
                "material_name": "Tata Tiscon Fe 550D 20mm",
                "quantity": 100.0,
                "unit": "metric tons",
                "unit_price": 58000.0,
                "gst_rate": 18.0
            }
        ]
    }, headers=sel_headers)
    assert quote_res.status_code == 200, f"Quote failed: {quote_res.text}"
    quote_id = quote_res.json()["id"]
    print(f"[STAGE 8] Seller submitted Quotation ID {quote_id} (Total: ₹{total:,.2f}).")

    # Stage 9: Purchase Team Compares & Recommends Quotation
    rec_res = client.post(f"/api/quotations/{quote_id}/recommend", json={
        "is_recommended": True,
        "recommendation_reason": "Lowest compliant bid with 4-day delivery timeline."
    }, headers=pur_headers)
    assert rec_res.status_code == 200
    print("[STAGE 9] Purchase Team compared quotes and recorded recommendation.")

    # Stage 10: Owner / Supervisor Reviews & Touch-Signs Quotation Document
    dummy_signature_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
    sign_res = client.post(f"/api/requests/{request_id}/owner-sign-quotation", json={
        "quotation_id": quote_id,
        "signature_data": dummy_signature_b64,
        "decision": "approved",
        "comments": "Approved. Excellent rates negotiated by purchase team."
    }, headers=own_headers)
    assert sign_res.status_code == 200, f"Owner sign failed: {sign_res.text}"
    signed_doc = sign_res.json()
    print(f"[STAGE 10] Owner touch-signed quotation (SHA-256 Seal: {signed_doc['doc_hash'][:16]}...).")

    # Stage 11: Selected Vendor Formally Acknowledges Agreement
    ack_res = client.post(f"/api/requests/{request_id}/vendor-acknowledge-signature", headers=sel_headers)
    assert ack_res.status_code == 200
    print("[STAGE 11] Finalized seller acknowledged agreement.")

    # Stage 12: Purchase Team Issues Formal Purchase Order
    po_res = client.post(f"/api/requests/{request_id}/generate-po", headers=pur_headers)
    assert po_res.status_code == 200, f"Generate PO failed: {po_res.text}"
    po_data = po_res.json()
    po_id = po_data["id"]
    print(f"[STAGE 12] Formal Purchase Order Issued: {po_data['po_number']}.")

    # Stage 13: Seller Supplies Materials (Dispatches with Delivery Challan)
    challan_res = client.post(f"/api/requests/{request_id}/delivery-challan", json={
        "purchase_order_id": po_id,
        "challan_number": "CHL-2026-9081",
        "expected_delivery_date": "2026-12-13",
        "vehicle_number": "MH-04-AZ-8812",
        "driver_contact": "+91 98200 11223",
        "dispatch_notes": "First consignment of 100 MT dispatched on 4 heavy multi-axle trailers."
    }, headers=sel_headers)
    assert challan_res.status_code == 200
    print("[STAGE 13] Seller dispatched materials with vehicle and driver contact.")

    # Stage 14 & 15: On-site Team Checks Delivered Materials & Discrepancies
    insp_res = client.post(f"/api/purchase-orders/{po_id}/inspect", json={
        "purchase_order_id": po_id,
        "delivery_challan_number": "CHL-2026-9081",
        "inspection_status": "accepted",
        "discrepancy_details": "Zero discrepancy. Full 100 MT received in good structural condition.",
        "remarks": "Mill test certificates verified. Heat number stamped on all bars.",
        "items": [
            {
                "material_name": "Tata Tiscon Fe 550D 20mm",
                "requested_qty": 100.0,
                "po_qty": 100.0,
                "delivered_qty": 100.0,
                "accepted_qty": 100.0,
                "missing_qty": 0.0,
                "damaged_qty": 0.0,
                "unit": "metric tons",
                "condition_status": "good"
            }
        ]
    }, headers=site_headers)
    assert insp_res.status_code == 200, f"Inspection failed: {insp_res.text}"
    insp_id = insp_res.json()["id"]
    print("[STAGE 14 & 15] On-site inspection and discrepancy verification passed.")

    # Stage 16: Site Engineer Submits Selection / Check Details to Purchase Team
    conf_res = client.post(f"/api/inspections/{insp_id}/submit-check-details", json={
        "purchase_order_id": po_id,
        "inspection_id": insp_id,
        "remarks": "All reinforcement steel received, stacked and passed physical inspection.",
        "site_engineer_signature": "Rajesh Sharma, Lead Site Engineer"
    }, headers=site_headers)
    assert conf_res.status_code == 200, f"Submit check details failed: {conf_res.text}"
    conf_id = conf_res.json()["id"]

    # Stage 17: Purchase Team Confirms Material Details & Closes Stage 18
    ack_conf = client.post(f"/api/confirmations/{conf_id}/confirm-details", headers=pur_headers)
    assert ack_conf.status_code == 200, f"Confirm details failed: {ack_conf.text}"
    print("[STAGE 16 & 17] Purchase Team confirmed material delivery and finalized Stage 18.")

    # Stage 18: Process Complete & Verification
    final_req = client.get(f"/api/requests/{request_id}", headers=site_headers)
    assert final_req.status_code == 200
    final_stage = final_req.json()["request"]["current_stage"]
    assert "18_PROCESS_COMPLETE" in final_stage
    print(f"[STAGE 18] Final Request Stage Verified: {final_stage}.")

    # Verify Owner Timeline Audit Trail
    timeline_res = client.get(f"/api/requests/{request_id}/timeline", headers=own_headers)
    assert timeline_res.status_code == 200
    events = timeline_res.json()
    assert len(events) >= 5
    print(f"[AUDIT TIMELINE] Verified {len(events)} chronological events recorded.")

    # Verify Dashboard Metrics
    dash_res = client.get("/api/dashboard/stats", headers=pur_headers)
    assert dash_res.status_code == 200
    dash_stats = dash_res.json()
    print(f"[DASHBOARD] Total Requests: {dash_stats['total_requests']}, Completed: {dash_stats['completed_requests']}, Total Spend: ₹{dash_stats['total_expenditure']:,.2f}")
    assert dash_stats["completed_requests"] == 1
    assert dash_stats["total_expenditure"] > 0

    print("\n=======================================================")
    print(">>> 18-STAGE PROCUREMENT WORKFLOW FULLY VERIFIED! <<<")
    print("=======================================================\n")

    # Clean up test database
    app.dependency_overrides.clear()
    if os.path.exists(TEST_DB_PATH):
        try:
            os.remove(TEST_DB_PATH)
        except Exception:
            pass

if __name__ == "__main__":
    test_complete_18_stage_procurement_lifecycle()
