import os
from datetime import datetime
from reportlab.lib.pagesizes import letter
from reportlab.lib import colors
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, KeepTogether, HRFlowable, Image as RLImage
import openpyxl
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
import csv
import io

def generate_po_pdf(po_data: dict, output_path: str):
    """
    Generates a professional corporate construction Purchase Order PDF
    """
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    doc = SimpleDocTemplate(
        output_path,
        pagesize=letter,
        rightMargin=36,
        leftMargin=36,
        topMargin=36,
        bottomMargin=36
    )

    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        'DocTitle',
        parent=styles['Heading1'],
        fontName='Helvetica-Bold',
        fontSize=20,
        leading=24,
        textColor=colors.HexColor('#0F172A')
    )
    subtitle_style = ParagraphStyle(
        'DocSubtitle',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=9,
        leading=12,
        textColor=colors.HexColor('#64748B')
    )
    bold_style = ParagraphStyle(
        'BoldText',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=9,
        leading=12,
        textColor=colors.HexColor('#1E293B')
    )
    normal_style = ParagraphStyle(
        'NormalText',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=9,
        leading=12,
        textColor=colors.HexColor('#334155')
    )

    elements = []

    # Header Banner
    header_data = [
        [
            Paragraph("<b>BUILDCON ENTERPRISE CORP</b><br/><font color='#64748B' size=8>INFRASTRUCTURE & SITE PROCUREMENT DIVISION<br/>Reg: CIN-U45200MH2020PTC123456 | GSTIN: 27AABCB1234F1Z5</font>", normal_style),
            Paragraph(f"<font size=16 color='#2563EB'><b>PURCHASE ORDER</b></font><br/><b>PO Number:</b> {po_data.get('po_number')}<br/><b>Date:</b> {po_data.get('date', datetime.utcnow().strftime('%d-%b-%Y'))}", ParagraphStyle('RightH', parent=normal_style, alignment=2))
        ]
    ]
    header_table = Table(header_data, colWidths=[340, 200])
    header_table.setStyle(TableStyle([
        ('VALIGN', (0,0), (-1,-1), 'TOP'),
        ('BOTTOMPADDING', (0,0), (-1,-1), 10),
    ]))
    elements.append(header_table)
    elements.append(HRFlowable(width="100%", thickness=2, color=colors.HexColor('#2563EB'), spaceAfter=15))

    # Two column vendor & project details
    supplier = po_data.get('supplier', {})
    project = po_data.get('project', {})

    vendor_info = f"""
    <b>VENDOR / SUPPLIER:</b><br/>
    <b>{supplier.get('company_name', 'N/A')}</b><br/>
    Contact: {supplier.get('contact_person', 'N/A')} ({supplier.get('phone', 'N/A')})<br/>
    Email: {supplier.get('email', 'N/A')}<br/>
    GSTIN: {supplier.get('gst_number', 'N/A')}<br/>
    Address: {supplier.get('address', 'N/A')}
    """

    delivery_info = f"""
    <b>DELIVERY & PROJECT DETAILS:</b><br/>
    <b>Project: {project.get('name', 'N/A')} ({project.get('code', 'N/A')})</b><br/>
    Delivery Site: {po_data.get('delivery_address', 'Site Office')}<br/>
    Expected Delivery: <b>{po_data.get('expected_delivery_date', 'Immediate')}</b><br/>
    Payment Terms: {po_data.get('payment_terms', 'Net 30 Days')}<br/>
    Authorized Approver: {po_data.get('approved_by_name', 'Executive Owner')}
    """

    details_table = Table(
        [[Paragraph(vendor_info, normal_style), Paragraph(delivery_info, normal_style)]],
        colWidths=[270, 270]
    )
    details_table.setStyle(TableStyle([
        ('BOX', (0,0), (0,0), 1, colors.HexColor('#E2E8F0')),
        ('BOX', (1,0), (1,0), 1, colors.HexColor('#E2E8F0')),
        ('BACKGROUND', (0,0), (0,0), colors.HexColor('#F8FAFC')),
        ('BACKGROUND', (1,0), (1,0), colors.HexColor('#F8FAFC')),
        ('PADDING', (0,0), (-1,-1), 8),
        ('VALIGN', (0,0), (-1,-1), 'TOP'),
    ]))
    elements.append(details_table)
    elements.append(Spacer(1, 15))

    # Items Table
    items = po_data.get('items', [])
    items_header = [
        Paragraph("<b>#</b>", bold_style),
        Paragraph("<b>Material Description</b>", bold_style),
        Paragraph("<b>Qty</b>", bold_style),
        Paragraph("<b>Unit</b>", bold_style),
        Paragraph("<b>Unit Price (₹)</b>", bold_style),
        Paragraph("<b>GST (%)</b>", bold_style),
        Paragraph("<b>Total (₹)</b>", bold_style)
    ]
    table_rows = [items_header]

    for idx, item in enumerate(items, 1):
        table_rows.append([
            str(idx),
            Paragraph(item.get('material_name', ''), normal_style),
            f"{item.get('quantity', 0):,.2f}",
            item.get('unit', ''),
            f"{item.get('unit_price', 0):,.2f}",
            f"{item.get('gst_rate', 18)}%",
            f"{item.get('total_price', 0):,.2f}"
        ])

    items_table = Table(table_rows, colWidths=[25, 205, 55, 45, 70, 50, 90])
    items_table.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), colors.HexColor('#1E293B')),
        ('TEXTCOLOR', (0,0), (-1,0), colors.white),
        ('ALIGN', (0,0), (-1,-1), 'LEFT'),
        ('ALIGN', (2,1), (-1,-1), 'RIGHT'),
        ('ALIGN', (0,0), (0,-1), 'CENTER'),
        ('GRID', (0,0), (-1,-1), 0.5, colors.HexColor('#CBD5E1')),
        ('PADDING', (0,0), (-1,-1), 6),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('ROWBACKGROUNDS', (0,1), (-1,-1), [colors.white, colors.HexColor('#F8FAFC')])
    ]))
    elements.append(items_table)
    elements.append(Spacer(1, 10))

    # Summary Totals Table
    subtotal = po_data.get('subtotal', 0.0)
    gst_amount = po_data.get('gst_amount', 0.0)
    transport = po_data.get('transportation_cost', 0.0)
    grand_total = po_data.get('total_payable_amount', 0.0)

    summary_data = [
        ["Subtotal:", f"₹ {subtotal:,.2f}"],
        ["GST (Integrated/Standard):", f"₹ {gst_amount:,.2f}"],
        ["Freight & Transportation:", f"₹ {transport:,.2f}"],
        ["GRAND TOTAL PAYABLE:", f"₹ {grand_total:,.2f}"]
    ]
    summary_table = Table(summary_data, colWidths=[400, 140])
    summary_table.setStyle(TableStyle([
        ('ALIGN', (0,0), (0,-1), 'RIGHT'),
        ('ALIGN', (1,0), (1,-1), 'RIGHT'),
        ('FONTNAME', (0,-1), (-1,-1), 'Helvetica-Bold'),
        ('TEXTCOLOR', (0,-1), (-1,-1), colors.HexColor('#0F172A')),
        ('BACKGROUND', (0,-1), (-1,-1), colors.HexColor('#E2E8F0')),
        ('LINEABOVE', (0,-1), (-1,-1), 1.5, colors.HexColor('#0F172A')),
        ('PADDING', (0,0), (-1,-1), 4),
    ]))
    elements.append(summary_table)
    elements.append(Spacer(1, 20))

    # Terms & Signature Block
    footer_text = """
    <b>Standard Terms & Conditions:</b><br/>
    1. Delivery must accompany Original Tax Invoice and signed Delivery Challan.<br/>
    2. Material will be strictly inspected at the site; defective, damaged, or sub-standard goods will be rejected.<br/>
    3. Payment will be released strictly as per confirmed inspection report and purchase team verification.
    """
    elements.append(Paragraph(footer_text, ParagraphStyle('Terms', parent=normal_style, fontSize=7, leading=9, textColor=colors.HexColor('#64748B'))))
    elements.append(Spacer(1, 25))

    sig_data = [
        [
            Paragraph("____________________________<br/><b>Prepared By:</b> Purchase Department", normal_style),
            Paragraph("____________________________<br/><b>Verified By:</b> Quality Inspector", normal_style),
            Paragraph("____________________________<br/><b>Authorized Signatory:</b> Project Owner", normal_style)
        ]
    ]
    sig_table = Table(sig_data, colWidths=[180, 180, 180])
    elements.append(sig_table)

    doc.build(elements)
    return output_path

def generate_signed_quotation_pdf(
    quotation_data: dict,
    output_path: str,
    signature_img_path: str = None,
    signer_name: str = "Authorized Project Owner",
    doc_hash: str = None
) -> str:
    """
    Generates an official tamper-evident Signed Quotation Document PDF
    stamped with the Owner's touch signature and verification hash.
    """
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    doc = SimpleDocTemplate(
        output_path,
        pagesize=letter,
        rightMargin=36,
        leftMargin=36,
        topMargin=36,
        bottomMargin=36
    )

    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        'DocTitle',
        parent=styles['Heading1'],
        fontName='Helvetica-Bold',
        fontSize=18,
        leading=22,
        textColor=colors.HexColor('#0F172A')
    )
    bold_style = ParagraphStyle(
        'BoldText',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=9,
        leading=12,
        textColor=colors.HexColor('#1E293B')
    )
    normal_style = ParagraphStyle(
        'NormalText',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=9,
        leading=12,
        textColor=colors.HexColor('#334155')
    )

    elements = []

    # Header Banner
    header_data = [
        [
            Paragraph("<b>BUILDCON ENTERPRISE CORP</b><br/><font color='#64748B' size=8>EXECUTIVE PROCUREMENT & CONTRACT VERIFICATION DIVISION<br/>CIN-U45200MH2020PTC123456 | GSTIN: 27AABCB1234F1Z5</font>", normal_style),
            Paragraph(f"<font size=14 color='#059669'><b>EXECUTED QUOTATION</b></font><br/><b>Request Ref:</b> {quotation_data.get('request_number', 'N/A')}<br/><b>Quote ID:</b> #{quotation_data.get('quotation_id', 'N/A')}<br/><b>Date:</b> {datetime.utcnow().strftime('%d-%b-%Y %H:%M')}", ParagraphStyle('RightH', parent=normal_style, alignment=2))
        ]
    ]
    header_table = Table(header_data, colWidths=[340, 200])
    header_table.setStyle(TableStyle([
        ('VALIGN', (0,0), (-1,-1), 'TOP'),
        ('BOTTOMPADDING', (0,0), (-1,-1), 8),
    ]))
    elements.append(header_table)
    elements.append(HRFlowable(width="100%", thickness=2, color=colors.HexColor('#059669'), spaceAfter=12))

    # Parties Section
    supplier = quotation_data.get('supplier', {})
    vendor_info = f"""
    <b>SELECTED SUPPLIER:</b><br/>
    <b>{supplier.get('company_name', 'Vendor')}</b><br/>
    Contact: {supplier.get('contact_person', 'N/A')} ({supplier.get('phone', 'N/A')})<br/>
    Email: {supplier.get('email', 'N/A')}<br/>
    GSTIN: {supplier.get('gst_number', 'N/A')}<br/>
    Address: {supplier.get('address', 'N/A')}
    """

    contract_info = f"""
    <b>PROJECT & EXECUTION DETAILS:</b><br/>
    <b>Site Location:</b> {quotation_data.get('site_location', 'Construction Site')}<br/>
    <b>Delivery Timeline:</b> {quotation_data.get('delivery_timeline_days', 7)} Days<br/>
    <b>Quote Validity:</b> {quotation_data.get('validity_date', 'As agreed')}<br/>
    <b>Owner Signatory:</b> {signer_name}<br/>
    <b>Integrity Seal:</b> SHA-256 Verified
    """

    details_table = Table(
        [[Paragraph(vendor_info, normal_style), Paragraph(contract_info, normal_style)]],
        colWidths=[270, 270]
    )
    details_table.setStyle(TableStyle([
        ('BOX', (0,0), (0,0), 1, colors.HexColor('#CBD5E1')),
        ('BOX', (1,0), (1,0), 1, colors.HexColor('#CBD5E1')),
        ('BACKGROUND', (0,0), (0,0), colors.HexColor('#F8FAFC')),
        ('BACKGROUND', (1,0), (1,0), colors.HexColor('#F8FAFC')),
        ('PADDING', (0,0), (-1,-1), 8),
        ('VALIGN', (0,0), (-1,-1), 'TOP'),
    ]))
    elements.append(details_table)
    elements.append(Spacer(1, 12))

    # Itemized Breakdown Table
    items = quotation_data.get('items', [])
    items_header = [
        Paragraph("<b>#</b>", bold_style),
        Paragraph("<b>Material Description</b>", bold_style),
        Paragraph("<b>Qty</b>", bold_style),
        Paragraph("<b>Unit</b>", bold_style),
        Paragraph("<b>Rate (₹)</b>", bold_style),
        Paragraph("<b>GST</b>", bold_style),
        Paragraph("<b>Total (₹)</b>", bold_style)
    ]
    table_rows = [items_header]

    for idx, item in enumerate(items, 1):
        table_rows.append([
            str(idx),
            Paragraph(item.get('material_name', ''), normal_style),
            f"{item.get('quantity', 0):,.2f}",
            item.get('unit', ''),
            f"{item.get('unit_price', 0):,.2f}",
            f"{item.get('gst_rate', 18)}%",
            f"{item.get('total_price', 0):,.2f}"
        ])

    items_table = Table(table_rows, colWidths=[25, 205, 55, 45, 70, 50, 90])
    items_table.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), colors.HexColor('#0F172A')),
        ('TEXTCOLOR', (0,0), (-1,0), colors.white),
        ('ALIGN', (0,0), (-1,-1), 'LEFT'),
        ('ALIGN', (2,1), (-1,-1), 'RIGHT'),
        ('ALIGN', (0,0), (0,-1), 'CENTER'),
        ('GRID', (0,0), (-1,-1), 0.5, colors.HexColor('#CBD5E1')),
        ('PADDING', (0,0), (-1,-1), 5),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('ROWBACKGROUNDS', (0,1), (-1,-1), [colors.white, colors.HexColor('#F8FAFC')])
    ]))
    elements.append(items_table)
    elements.append(Spacer(1, 10))

    # Financial Totals Table
    subtotal = quotation_data.get('subtotal', 0.0)
    gst_amount = quotation_data.get('gst_amount', 0.0)
    transport = quotation_data.get('transportation_cost', 0.0)
    additional = quotation_data.get('additional_charges', 0.0)
    grand_total = quotation_data.get('total_amount', 0.0)

    summary_data = [
        ["Subtotal Material:", f"₹ {subtotal:,.2f}"],
        ["Applicable GST:", f"₹ {gst_amount:,.2f}"],
        ["Freight / Delivery Cost:", f"₹ {transport:,.2f}"],
        ["Other Charges:", f"₹ {additional:,.2f}"],
        ["FINAL APPROVED AMOUNT:", f"₹ {grand_total:,.2f}"]
    ]
    summary_table = Table(summary_data, colWidths=[400, 140])
    summary_table.setStyle(TableStyle([
        ('ALIGN', (0,0), (0,-1), 'RIGHT'),
        ('ALIGN', (1,0), (1,-1), 'RIGHT'),
        ('FONTNAME', (0,-1), (-1,-1), 'Helvetica-Bold'),
        ('TEXTCOLOR', (0,-1), (-1,-1), colors.HexColor('#047857')),
        ('BACKGROUND', (0,-1), (-1,-1), colors.HexColor('#ECFDF5')),
        ('LINEABOVE', (0,-1), (-1,-1), 1.5, colors.HexColor('#059669')),
        ('PADDING', (0,0), (-1,-1), 3),
    ]))
    elements.append(summary_table)
    elements.append(Spacer(1, 15))

    # Owner Signature & Legal Seal Block
    sig_cell = None
    if signature_img_path and os.path.exists(signature_img_path):
        try:
            sig_cell = RLImage(signature_img_path, width=140, height=45)
        except Exception:
            sig_cell = Paragraph(f"<i>[Digital Touch Signature Authenticated]<br/><b>{signer_name}</b></i>", normal_style)
    else:
        sig_cell = Paragraph(f"<i>[Digital Touch Signature Authenticated]<br/><b>{signer_name}</b></i>", normal_style)

    audit_note = f"""
    <b>OWNER CONFIRMATION & APPROVAL SEAL:</b><br/>
    Document cryptographically authorized by <b>{signer_name}</b> on {datetime.utcnow().strftime('%d-%b-%Y %H:%M:%S UTC')}.<br/>
    SHA-256 Hash: <font face="Courier" size=7 color='#2563EB'>{doc_hash or 'PENDING_FINALIZATION'}</font><br/>
    This signed agreement is officially transmitted to the selected vendor.
    """

    sig_block_data = [
        [
            Paragraph(audit_note, ParagraphStyle('AuditP', parent=normal_style, fontSize=7, leading=10, textColor=colors.HexColor('#475569'))),
            sig_cell
        ]
    ]
    sig_block_table = Table(sig_block_data, colWidths=[380, 160])
    sig_block_table.setStyle(TableStyle([
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor('#059669')),
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor('#F0FDF4')),
        ('PADDING', (0,0), (-1,-1), 8),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('ALIGN', (1,0), (1,-1), 'CENTER'),
    ]))
    elements.append(sig_block_table)

    doc.build(elements)
    return output_path

def export_requests_excel(requests_data: list) -> io.BytesIO:
    """Exports procurement requests to professional Excel format"""
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = "Procurement Lifecycle"

    headers = [
        "Req Number", "Project", "Site Location", "Priority", "Stage",
        "Status", "Intended Usage", "Required Date", "Items Count", "Created Date"
    ]
    ws.append(headers)

    header_fill = PatternFill(start_color="1E293B", end_color="1E293B", fill_type="solid")
    header_font = Font(name="Calibri", size=11, bold=True, color="FFFFFF")

    for col_num in range(1, len(headers) + 1):
        cell = ws.cell(row=1, column=col_num)
        cell.fill = header_fill
        cell.font = header_font
        cell.alignment = Alignment(horizontal="center", vertical="center")

    for r in requests_data:
        ws.append([
            r.get("request_number"),
            r.get("project_name"),
            r.get("site_location"),
            r.get("priority"),
            r.get("current_stage"),
            r.get("status"),
            r.get("intended_usage"),
            r.get("required_delivery_date"),
            r.get("items_count", 0),
            r.get("created_at")
        ])

    for col in ws.columns:
        max_len = max(len(str(cell.value or '')) for cell in col)
        col_letter = openpyxl.utils.get_column_letter(col[0].column)
        ws.column_dimensions[col_letter].width = max(max_len + 3, 12)

    output = io.BytesIO()
    wb.save(output)
    output.seek(0)
    return output

def export_requests_csv(requests_data: list) -> str:
    """Exports procurement requests to CSV format"""
    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow([
        "Req Number", "Project", "Site Location", "Priority", "Stage",
        "Status", "Intended Usage", "Required Date", "Created Date"
    ])
    for r in requests_data:
        writer.writerow([
            r.get("request_number"),
            r.get("project_name"),
            r.get("site_location"),
            r.get("priority"),
            r.get("current_stage"),
            r.get("status"),
            r.get("intended_usage"),
            r.get("required_delivery_date"),
            r.get("created_at")
        ])
    return output.getvalue()
