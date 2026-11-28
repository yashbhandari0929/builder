import os
import sys

# Ensure backend directory is in path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from database import engine, Base, SessionLocal
import models
import seed
import reports
from auth import hash_password, verify_password, create_access_token, decode_token

# Initialize tables
Base.metadata.create_all(bind=engine)
db = SessionLocal()

# Test Seed
seed.seed_database(db)

user_count = db.query(models.User).count()
project_count = db.query(models.Project).count()
req_count = db.query(models.ProcurementRequest).count()
supplier_count = db.query(models.Supplier).count()

print(f"DATABASE INITIALIZATION SUCCESSFUL:")
print(f" - Users: {user_count}")
print(f" - Projects: {project_count}")
print(f" - Suppliers: {supplier_count}")
print(f" - Initial Requests: {req_count}")

# Test Auth
pwd = "Admin@123"
h = hash_password(pwd)
assert verify_password(pwd, h), "Password verification failed"
assert not verify_password("WrongPassword", h), "Wrong password accepted"

token = create_access_token({"sub": "1", "role": "admin"})
payload = decode_token(token)
assert payload["sub"] == "1"
print("AUTHENTICATION & JWT: SUCCESSFUL")

# Test PDF PO Generation
sample_po = {
    "po_number": "PO-2026-TEST",
    "supplier": {
        "company_name": "Apex Building Materials",
        "contact_person": "Harish Mehta",
        "phone": "+91 98201 55005",
        "email": "sales@apexbuildmat.com",
        "gst_number": "06AAACA1122B1Z1",
        "address": "Plot 45, Industrial Area, Gurgaon"
    },
    "project": {
        "name": "Skyline Horizon Luxury Towers",
        "code": "PRJ-SKYL-01"
    },
    "delivery_address": "Sector 62, Golf Course Ext Road, Gurgaon",
    "expected_delivery_date": "2026-12-05",
    "payment_terms": "Net 30 Days after verified site inspection",
    "approved_by_name": "Vikramaditya Singhania",
    "subtotal": 175000.0,
    "gst_amount": 31500.0,
    "transportation_cost": 5000.0,
    "total_payable_amount": 211500.0,
    "items": [
        {
            "material_name": "UltraTech OPC 53 Grade Cement",
            "quantity": 500.0,
            "unit": "bags",
            "unit_price": 350.0,
            "gst_rate": 18.0,
            "total_price": 206500.0
        }
    ]
}

os.makedirs("generated_pos", exist_ok=True)
pdf_path = reports.generate_po_pdf(sample_po, "generated_pos/test_sample_po.pdf")
assert os.path.exists(pdf_path), "PDF file not generated"
print(f"PURCHASE ORDER PDF GENERATION: SUCCESSFUL ({pdf_path})")

print("ALL BACKEND COMPONENT TESTS PASSED!")
