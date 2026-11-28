# Builder — Construction Procurement Management Mobile Application

A complete, professional, properly functioning Flutter Android application built strictly around the **Exact 18-Stage Procurement Workflow** with real Python FastAPI backend, persistent database architecture, multi-image camera/gallery uploading, quotation comparison, digital touch-signing with SHA-256 seal, purchase order PDF generation, and on-site material discrepancy verification.

---

## 🏗️ The Exact 18-Stage Procurement Workflow

The application executes the exact operational sequence defined in the business flowchart:

```
[Stage 1: Start]
       │
       ▼
[Stage 2: On-site Team (2–3 Members)]
       │
       ▼
[Stage 3: Collect On-site Material Requirements]
       │
       ▼
[Stage 4: Prepare Material List (Name, Qty, Unit, Usage, Description, Specs, Photos)]
       │
       ▼
[Stage 5: Send Material Request to Purchase Team]
       │
       ▼
[Stage 6: Purchase Team Verifies Material Request (Quantities & Specs)]
       │
       ▼
[Stage 7: Send Material List to Sellers (Selective RFQ Vendor Invitation)]
       │
       ▼
[Stage 8: Sellers Submit Quotations (Itemized Rates, GST, Transport, Timeline, Docs)]
       │
       ▼
[Stage 9: Purchase Team Compares Quotations (Matrix, Lowest Bid, Recommendation)]
       │
       ▼
[Stage 10: Owner / Supervisor Reviews Quotation & Touch-Signs Official Document]
       │
       ▼
[Stage 11: Finalize Selected Seller & Formal Vendor Acknowledgment]
       │
       ▼
[Stage 12: Purchase Team Issues Formal Purchase Order PDF]
       │
       ▼
[Stage 13: Seller Supplies Materials (Dispatches with Delivery Challan, Vehicle, Driver)]
       │
       ▼
[Stage 14: On-site Team Checks Delivered Materials (Condition, Received, Shortage)]
       │
       ▼
[Stage 15: Compare Materials with Original Requirements (Discrepancy Matrix: Requested vs PO vs Delivered vs Accepted vs Damaged)]
       │
       ▼
[Stage 16: Site Engineer Sends Selection / Check Details to Purchase Team (Photos & Remarks)]
       │
       ▼
[Stage 17: Purchase Team Confirms Material Details]
       │
       ▼
[Stage 18: Process Complete (Full Historical Audit Sealed)]
```

---

## 👥 Minimal Role Structure & Access Control

Permissions are strictly backend-enforced by role:

| Role | System ID | Description & Responsibilities |
| :--- | :--- | :--- |
| **On-site Team / Site Engineer** | `onsite_team` | Collects material requirements, prepares material lists with specifications & site photos, submits to Purchase Team, conducts on-site delivery inspection, records missing/damaged goods, submits check details with photos. |
| **Purchase Team** | `purchase_team` | Verifies site requests, sends RFQ invitations selectively to registered vendors, compares quotations side-by-side, highlights lowest bids, prepares recommendations, issues formal Purchase Order PDFs, confirms delivery details. |
| **Owner / Supervisor** | `owner_supervisor` | Executive oversight, cross-stage bottleneck and delay monitoring, quotation review, interactive touch-signature document signing with SHA-256 integrity seal, commercial approval. |
| **Seller / Vendor** | `seller` | Receives RFQs, submits itemized price quotations with delivery timelines, acknowledges Owner-signed agreements, supplies materials with delivery challan (vehicle & driver details). |
| **Administrator** | `admin` | First-run setup, project creation, catalog configuration, team member registration, database snapshots, and full audit trail access. |

---

## 📸 Image & Document Uploading

Image and file handling is deeply integrated into the workflow:
- **Camera Capture:** Site engineers and vendors can snap instant photos using the device camera.
- **Gallery Selection:** Pick multiple high-resolution photos from the device storage.
- **Document Attachments:** Upload PDF specifications, test certificates, delivery challans, and invoices.
- **Full-Screen Viewer:** Tap any thumbnail to inspect high-resolution images with zoom and panning.
- **Persistent Storage:** Stored on the server filesystem (`backend/uploads/` and `backend/generated_pos/`) or cloud object storage with database relationships.

---

## 📊 Quotation Comparison & Analysis

- Side-by-side comparison across all received vendor quotes.
- Automatically computes subtotal, GST (18%), transportation, additional charges, and total landed cost.
- **Visual "LOWEST BID" Badge:** Instantly highlights the lowest compliant quotation.
- Formal Purchase Team recommendation with cost/timeline justification.
- Owner touch-signs the document before PO issuance, generating a tamper-evident signed quotation PDF stamped with a SHA-256 cryptographic hash.

---

## 📦 Discrepancy Matrix (Stages 14–15)

During delivery receipt, the site engineer records:
- **Requested Quantity**
- **Purchase Order Quantity**
- **Delivered Quantity**
- **Accepted Quantity**
- **Missing / Short Shipped Quantity** (Automatically calculated: `PO Qty - Delivered Qty`)
- **Damaged in Transit Quantity** (Automatically calculated: `Delivered Qty - Accepted Qty`)
- Discrepancies are highlighted with alert indicators and attached photos before submission to the Purchase Team.

---

## 📱 Mobile-to-Backend Connectivity & Installation

### Option 1: Direct APK Installation (Physical Android Phone)
The latest debug APK is compiled and ready at:
`mobile/build/app/outputs/flutter-apk/app-debug.apk`

1. Transfer `app-debug.apk` to your Android device via USB, WhatsApp, or Google Drive.
2. Tap the APK file to install (allow "Install from Unknown Sources" if prompted).
3. Open **Builder**.
4. On the Login Screen, tap **Configure Backend Host**:
   - For Local Wi-Fi testing: Enter your computer's Wi-Fi IP (e.g. `http://192.168.0.113:8000`).
   - For Remote 24/7 Cloud: Enter your public HTTPS URL (e.g. `https://builder-api.onrender.com`).
   - Tap **Save & Apply**.

### Option 2: Running from Source
#### Backend:
```bash
cd backend
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
python main.py
```
Backend runs on `http://0.0.0.0:8000` (accessible via localhost and LAN IP).

#### Flutter Mobile:
```bash
cd mobile
flutter pub get
flutter run
```

---

## 🧪 Automated Testing

### Backend Workflow Tests:
```bash
cd backend
python test_workflow.py
```
*Executes all 18 stages on an isolated test database, validating empty-state first-run setup, authentication, RFQ, quotation submission, comparison, owner signature, PO issuance, delivery challan, discrepancy inspection, and final confirmation.*

### Flutter Unit & Logic Tests:
```bash
cd mobile
flutter test
```
*Verifies 18-stage flowchart mapping, role isolation, data model parsing, discrepancy calculation, and responsive Material 3 widget rendering.*
