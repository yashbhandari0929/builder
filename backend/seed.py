from datetime import datetime
from sqlalchemy.orm import Session
try:
    from .models import (
        User, UserRole, Project, MaterialCategory, Material,
        Supplier, ProcurementRequest, RequestItem, WorkflowStage,
        RequestPriority
    )
    from .auth import hash_password
except ImportError:
    from models import (
        User, UserRole, Project, MaterialCategory, Material,
        Supplier, ProcurementRequest, RequestItem, WorkflowStage,
        RequestPriority
    )
    from auth import hash_password

def seed_database(db: Session):
    # Check if admin already exists
    if db.query(User).filter(User.email == "admin@procure.local").first():
        return

    print("Initializing Database with default users, projects, categories, and suppliers...")

    # 1. Default Users for all 5 roles
    users = [
        User(
            email="admin@procure.local",
            full_name="Alexander Vance (Admin)",
            hashed_password=hash_password("Admin@123"),
            role=UserRole.ADMIN,
            phone="+91 98201 11001"
        ),
        User(
            email="site@procure.local",
            full_name="Rajesh Sharma (Site Engineer)",
            hashed_password=hash_password("Site@123"),
            role=UserRole.ONSITE_TEAM,
            phone="+91 98201 22002"
        ),
        User(
            email="purchase@procure.local",
            full_name="Priya Patel (Purchase Head)",
            hashed_password=hash_password("Purchase@123"),
            role=UserRole.PURCHASE_TEAM,
            phone="+91 98201 33003"
        ),
        User(
            email="owner@procure.local",
            full_name="Vikramaditya Singhania (Managing Director / Owner)",
            hashed_password=hash_password("Owner@123"),
            role=UserRole.OWNER_SUPERVISOR,
            phone="+91 98201 44004"
        ),
        User(
            email="supplier@buildmat.local",
            full_name="Harish Mehta (Apex Building Materials)",
            hashed_password=hash_password("Supplier@123"),
            role=UserRole.SELLER,
            phone="+91 98201 55005"
        )
    ]
    db.add_all(users)
    db.commit()

    site_user = db.query(User).filter(User.email == "site@procure.local").first()

    # 2. Material Categories
    categories = [
        MaterialCategory(name="Cement & Binders", description="OPC 53, PPC, White Cement, Micro-silica"),
        MaterialCategory(name="Structural Steel & Rebar", description="Fe 550D TMT Rebar, MS Angles, Channels, Beams"),
        MaterialCategory(name="Aggregates & Sand", description="10mm, 20mm Blue Metal, Crushed M-Sand, Plaster Sand"),
        MaterialCategory(name="Masonry & Bricks", description="AAC Lightweight Blocks, Red Clay Bricks, Solid Blocks"),
        MaterialCategory(name="Plumbing & Sanitary", description="CPVC, UPVC Pipes, Drainage Fittings, Valves"),
        MaterialCategory(name="Electrical & Wiring", description="Copper Armoured Cables, Conduits, Distribution Boards"),
        MaterialCategory(name="Paints & Chemicals", description="Waterproofing Admixtures, Epoxy Primers, Exterior Emulsions"),
    ]
    db.add_all(categories)
    db.commit()

    cat_cement = db.query(MaterialCategory).filter(MaterialCategory.name == "Cement & Binders").first()
    cat_steel = db.query(MaterialCategory).filter(MaterialCategory.name == "Structural Steel & Rebar").first()
    cat_sand = db.query(MaterialCategory).filter(MaterialCategory.name == "Aggregates & Sand").first()

    # 3. Standard Materials Catalog
    materials = [
        Material(category_id=cat_cement.id, name="UltraTech OPC 53 Grade Cement", unit="bags", standard_specs="IS 269:2015 compliant, 50kg per bag"),
        Material(category_id=cat_cement.id, name="Ambuja PPC Cement", unit="bags", standard_specs="Fly-ash based Portland Pozzolana Cement"),
        Material(category_id=cat_steel.id, name="Tata Tiscon Fe 550D TMT 12mm", unit="metric tons", standard_specs="High ductility seismic resistant grade rebar"),
        Material(category_id=cat_steel.id, name="Tata Tiscon Fe 550D TMT 16mm", unit="metric tons", standard_specs="IS 1786:2008 high yield strength"),
        Material(category_id=cat_steel.id, name="JSW Neosteel Fe 550D 20mm", unit="metric tons", standard_specs="Thermo-mechanically treated bars"),
        Material(category_id=cat_sand.id, name="20mm Blue Granite Aggregate", unit="metric tons", standard_specs="Graded coarse aggregate for concrete M25/M30"),
        Material(category_id=cat_sand.id, name="Manufactured Sand (M-Sand)", unit="metric tons", standard_specs="Zone II river sand substitute for structural RCC"),
    ]
    db.add_all(materials)

    # 4. Construction Projects
    projects = [
        Project(
            name="Skyline Horizon Luxury Towers",
            code="PRJ-SKYL-01",
            location="Sector 62, Golf Course Ext Road, Gurgaon",
            client_name="Skyline Realty Developers LLP",
            budget=45000000.0,
            status="active"
        ),
        Project(
            name="Metro Commercial Complex Phase 2",
            code="PRJ-MTR-02",
            location="Plot 14, Whitefield Tech Corridor, Bangalore",
            client_name="Nexus IT Infrastructures",
            budget=85000000.0,
            status="active"
        ),
        Project(
            name="Palm Grove Villa Enclave",
            code="PRJ-PLM-03",
            location="Bandra-Kurla Reclamation, Mumbai",
            client_name="Oberoi Habitat Partners",
            budget=28000000.0,
            status="active"
        )
    ]
    db.add_all(projects)
    db.commit()

    prj1 = db.query(Project).filter(Project.code == "PRJ-SKYL-01").first()

    # 5. Verified Suppliers
    suppliers = [
        Supplier(
            company_name="Apex Building Materials Pvt Ltd",
            contact_person="Harish Mehta",
            email="sales@apexbuildmat.com",
            phone="+91 98201 55005",
            address="Plot 45, Industrial Area Phase 1, Gurgaon, HR",
            gst_number="06AAACA1122B1Z1",
            category="Cement & Steel",
            rating=4.8
        ),
        Supplier(
            company_name="Shree Ram Steel & Hardware Traders",
            contact_person="Rameshwar Agrawal",
            email="orders@shreeramsteel.in",
            phone="+91 98110 33445",
            address="Loha Mandi, Naraina, New Delhi",
            gst_number="07AAACB2233C1Z2",
            category="Structural Steel",
            rating=4.5
        ),
        Supplier(
            company_name="Ultra Infra Supplies Corporation",
            contact_person="Kunal Singhal",
            email="contact@ultrainfra.com",
            phone="+91 97118 88990",
            address="Sohna Road Logistics Park, Gurgaon",
            gst_number="06AAACU3344D1Z3",
            category="Aggregates & Cement",
            rating=4.2
        )
    ]
    db.add_all(suppliers)
    db.commit()

    # 6. Sample Initial Procurement Request (to illustrate initial active pipeline)
    sample_req = ProcurementRequest(
        request_number="REQ-2026-0001",
        project_id=prj1.id,
        site_location="Tower A - 8th Floor Slab RCC Pour",
        priority=RequestPriority.HIGH,
        intended_usage="High-grade concrete pour for 8th floor cantilever beam and slab casting.",
        required_delivery_date="2026-12-05",
        description="Delivery requested before 8:00 AM on scheduled casting day. Must include mill test certificates.",
        current_stage=WorkflowStage.STAGE_1,
        status="Submitted",
        is_draft=False,
        created_by_id=site_user.id
    )
    db.add(sample_req)
    db.commit()

    req_items = [
        RequestItem(
            request_id=sample_req.id,
            material_name="UltraTech OPC 53 Grade Cement",
            category="Cement & Binders",
            quantity=500.0,
            unit="bags",
            specifications="Fresh stock within 30 days of manufacturing, tamper-proof HDPE packaging.",
            remarks="Direct site unloading at Tower A mixing hopper."
        ),
        RequestItem(
            request_id=sample_req.id,
            material_name="Tata Tiscon Fe 550D TMT 16mm",
            category="Structural Steel & Rebar",
            quantity=15.0,
            unit="metric tons",
            specifications="12-meter straight length standard bundles with manufacturer test tag.",
            remarks="Stack on wooden sleepers above ground."
        )
    ]
    db.add_all(req_items)
    db.commit()
    print("Database seeding completed successfully.")
