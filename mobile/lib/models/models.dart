class User {
  final int id;
  final String email;
  final String fullName;
  final String role;
  final String? phone;
  final bool isActive;

  User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.phone,
    required this.isActive,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      email: json['email'],
      fullName: json['full_name'],
      role: json['role'],
      phone: json['phone'],
      isActive: json['is_active'] ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'full_name': fullName,
    'role': role,
    'phone': phone,
    'is_active': isActive,
  };
}

class Project {
  final int id;
  final String name;
  final String code;
  final String location;
  final String? clientName;
  final double budget;
  final String status;

  Project({
    required this.id,
    required this.name,
    required this.code,
    required this.location,
    this.clientName,
    required this.budget,
    required this.status,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'],
      name: json['name'],
      code: json['code'],
      location: json['location'],
      clientName: json['client_name'],
      budget: (json['budget'] as num?)?.toDouble() ?? 0.0,
      status: json['status'] ?? 'active',
    );
  }
}

class MaterialCategory {
  final int id;
  final String name;
  final String? description;

  MaterialCategory({required this.id, required this.name, this.description});

  factory MaterialCategory.fromJson(Map<String, dynamic> json) {
    return MaterialCategory(
      id: json['id'],
      name: json['name'],
      description: json['description'],
    );
  }
}

class MaterialItem {
  final int id;
  final int? categoryId;
  final String name;
  final String unit;
  final String? standardSpecs;

  MaterialItem({
    required this.id,
    this.categoryId,
    required this.name,
    required this.unit,
    this.standardSpecs,
  });

  factory MaterialItem.fromJson(Map<String, dynamic> json) {
    return MaterialItem(
      id: json['id'],
      categoryId: json['category_id'],
      name: json['name'],
      unit: json['unit'],
      standardSpecs: json['standard_specs'],
    );
  }
}

class RequestItem {
  final int? id;
  final int? materialId;
  final String materialName;
  final String? category;
  final double quantity;
  final String unit;
  final String? specifications;
  final String? remarks;

  RequestItem({
    this.id,
    this.materialId,
    required this.materialName,
    this.category,
    required this.quantity,
    required this.unit,
    this.specifications,
    this.remarks,
  });

  factory RequestItem.fromJson(Map<String, dynamic> json) {
    return RequestItem(
      id: json['id'],
      materialId: json['material_id'],
      materialName: json['material_name'],
      category: json['category'],
      quantity: (json['quantity'] as num).toDouble(),
      unit: json['unit'],
      specifications: json['specifications'],
      remarks: json['remarks'],
    );
  }

  Map<String, dynamic> toJson() => {
    'material_id': materialId,
    'material_name': materialName,
    'category': category,
    'quantity': quantity,
    'unit': unit,
    'specifications': specifications,
    'remarks': remarks,
  };
}

class UploadedFile {
  final int id;
  final String fileName;
  final String originalName;
  final String filePath;
  final int fileSize;
  final String mimeType;
  final String entityType;
  final int entityId;
  final DateTime createdAt;

  UploadedFile({
    required this.id,
    required this.fileName,
    required this.originalName,
    required this.filePath,
    required this.fileSize,
    required this.mimeType,
    required this.entityType,
    required this.entityId,
    required this.createdAt,
  });

  factory UploadedFile.fromJson(Map<String, dynamic> json) {
    final path = json['file_path'] ?? json['file_url'] ?? '';
    return UploadedFile(
      id: json['id'] ?? 0,
      fileName: json['file_name'] ?? json['filename'] ?? 'attachment',
      originalName: json['original_name'] ?? json['file_name'] ?? json['filename'] ?? 'attachment',
      filePath: path,
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      mimeType: json['mime_type'] ?? json['file_type'] ?? 'image/jpeg',
      entityType: json['entity_type'] ?? '',
      entityId: (json['entity_id'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? json['uploaded_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  bool get isImage =>
      mimeType.startsWith('image/') ||
      fileName.endsWith('.jpg') ||
      fileName.endsWith('.jpeg') ||
      fileName.endsWith('.png') ||
      fileName.endsWith('.webp');

  bool get isPdf =>
      mimeType.contains('pdf') || fileName.endsWith('.pdf');
}

class ProcurementRequest {
  final int id;
  final String requestNumber;
  final int projectId;
  final String siteLocation;
  final String priority;
  final String intendedUsage;
  final String requiredDeliveryDate;
  final String? description;
  final String currentStage;
  final String status;
  final bool isDraft;
  final int createdById;
  final String? createdByName;
  final String? projectName;
  final String? projectCode;
  final DateTime createdAt;
  final List<RequestItem> items;
  final List<UploadedFile> files;
  final List<int> selectedVendorIds;
  final List<Supplier> selectedVendors;

  ProcurementRequest({
    required this.id,
    required this.requestNumber,
    required this.projectId,
    required this.siteLocation,
    required this.priority,
    required this.intendedUsage,
    required this.requiredDeliveryDate,
    this.description,
    required this.currentStage,
    required this.status,
    required this.isDraft,
    required this.createdById,
    this.createdByName,
    this.projectName,
    this.projectCode,
    required this.createdAt,
    this.items = const [],
    this.files = const [],
    this.selectedVendorIds = const [],
    this.selectedVendors = const [],
  });

  factory ProcurementRequest.fromJson(Map<String, dynamic> json) {
    var rawItems = json['items'] as List? ?? [];
    var rawFiles = json['files'] as List? ?? [];
    var rawVendorIds = json['selected_vendor_ids'] as List? ?? [];
    var rawVendors = json['selected_vendors'] as List? ?? [];

    return ProcurementRequest(
      id: json['id'],
      requestNumber: json['request_number'],
      projectId: json['project_id'],
      siteLocation: json['site_location'],
      priority: json['priority'] ?? 'medium',
      intendedUsage: json['intended_usage'] ?? '',
      requiredDeliveryDate: json['required_delivery_date'] ?? '',
      description: json['description'],
      currentStage: json['current_stage'] ?? '1_REQUIREMENT_COLLECTION',
      status: json['status'] ?? 'Submitted',
      isDraft: json['is_draft'] ?? false,
      createdById: json['created_by_id'] ?? 0,
      createdByName: json['created_by_name'] ?? json['project']?['client_name'],
      projectName: json['project_name'] ?? json['project']?['name'],
      projectCode: json['project_code'] ?? json['project']?['code'],
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      items: rawItems.map((i) => RequestItem.fromJson(i)).toList(),
      files: rawFiles.map((f) => UploadedFile.fromJson(f)).toList(),
      selectedVendorIds: rawVendorIds.map((v) => (v as num).toInt()).toList(),
      selectedVendors: rawVendors.map((v) => Supplier.fromJson(v)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'request_number': requestNumber,
    'project_id': projectId,
    'site_location': siteLocation,
    'priority': priority,
    'intended_usage': intendedUsage,
    'required_delivery_date': requiredDeliveryDate,
    'description': description,
    'current_stage': currentStage,
    'status': status,
    'is_draft': isDraft,
    'created_by_id': createdById,
    'created_by_name': createdByName,
    'project_name': projectName,
    'project_code': projectCode,
    'created_at': createdAt.toIso8601String(),
    'selected_vendor_ids': selectedVendorIds,
    'items': items.map((i) => i.toJson()).toList(),
    'files': files.map((f) => {
      'id': f.id,
      'file_name': f.fileName,
      'original_name': f.originalName,
      'file_path': f.filePath,
      'file_size': f.fileSize,
      'mime_type': f.mimeType,
      'entity_type': f.entityType,
      'entity_id': f.entityId,
      'created_at': f.createdAt.toIso8601String(),
    }).toList(),
  };
}

class Supplier {
  final int id;
  final String companyName;
  final String contactPerson;
  final String email;
  final String phone;
  final String address;
  final String? gstNumber;
  final String? category;
  final double rating;

  Supplier({
    required this.id,
    required this.companyName,
    required this.contactPerson,
    required this.email,
    required this.phone,
    required this.address,
    this.gstNumber,
    this.category,
    required this.rating,
  });

  factory Supplier.fromJson(Map<String, dynamic> json) {
    return Supplier(
      id: json['id'],
      companyName: json['company_name'],
      contactPerson: json['contact_person'],
      email: json['email'],
      phone: json['phone'],
      address: json['address'],
      gstNumber: json['gst_number'],
      category: json['category'],
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
    );
  }
}

class QuotationItem {
  final int? id;
  final String materialName;
  final double quantity;
  final String unit;
  final double unitPrice;
  final double gstRate;
  final double totalPrice;

  QuotationItem({
    this.id,
    required this.materialName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.gstRate,
    required this.totalPrice,
  });

  factory QuotationItem.fromJson(Map<String, dynamic> json) {
    return QuotationItem(
      id: json['id'],
      materialName: json['material_name'],
      quantity: (json['quantity'] as num).toDouble(),
      unit: json['unit'],
      unitPrice: (json['unit_price'] as num).toDouble(),
      gstRate: (json['gst_rate'] as num?)?.toDouble() ?? 18.0,
      totalPrice: (json['total_price'] as num).toDouble(),
    );
  }
}

class SupplierQuotation {
  final int id;
  final int requestId;
  final int supplierId;
  final Supplier? supplier;
  final double subtotal;
  final double gstAmount;
  final double transportationCost;
  final double additionalCharges;
  final double totalAmount;
  final int deliveryTimelineDays;
  final String validityDate;
  final String? termsAndConditions;
  final bool isRecommended;
  final String? recommendationReason;
  final List<QuotationItem> items;
  final List<UploadedFile> files;

  SupplierQuotation({
    required this.id,
    required this.requestId,
    required this.supplierId,
    this.supplier,
    required this.subtotal,
    required this.gstAmount,
    required this.transportationCost,
    required this.additionalCharges,
    required this.totalAmount,
    required this.deliveryTimelineDays,
    required this.validityDate,
    this.termsAndConditions,
    required this.isRecommended,
    this.recommendationReason,
    this.items = const [],
    this.files = const [],
  });

  factory SupplierQuotation.fromJson(Map<String, dynamic> json) {
    var rawItems = json['items'] as List? ?? [];
    var rawFiles = json['files'] as List? ?? [];
    return SupplierQuotation(
      id: json['id'],
      requestId: json['request_id'] ?? 0,
      supplierId: json['supplier_id'] ?? (json['supplier']?['id'] ?? 0),
      supplier: json['supplier'] != null ? Supplier.fromJson(json['supplier']) : null,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      gstAmount: (json['gst_amount'] as num?)?.toDouble() ?? 0.0,
      transportationCost: (json['transportation_cost'] as num?)?.toDouble() ?? 0.0,
      additionalCharges: (json['additional_charges'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num).toDouble(),
      deliveryTimelineDays: json['delivery_timeline_days'] ?? 0,
      validityDate: json['validity_date'] ?? '',
      termsAndConditions: json['terms_and_conditions'],
      isRecommended: json['is_recommended'] ?? false,
      recommendationReason: json['recommendation_reason'],
      items: rawItems.map((i) => QuotationItem.fromJson(i)).toList(),
      files: rawFiles.map((f) => UploadedFile.fromJson(f)).toList(),
    );
  }
}

class PurchaseOrder {
  final int id;
  final String poNumber;
  final int requestId;
  final int quotationId;
  final int supplierId;
  final int projectId;
  final double totalPayableAmount;
  final String deliveryAddress;
  final String expectedDeliveryDate;
  final String paymentTerms;
  final String status;
  final String? pdfPath;
  final DateTime issuedAt;
  final Supplier? supplier;
  final Project? project;

  PurchaseOrder({
    required this.id,
    required this.poNumber,
    required this.requestId,
    required this.quotationId,
    required this.supplierId,
    required this.projectId,
    required this.totalPayableAmount,
    required this.deliveryAddress,
    required this.expectedDeliveryDate,
    required this.paymentTerms,
    required this.status,
    this.pdfPath,
    required this.issuedAt,
    this.supplier,
    this.project,
  });

  factory PurchaseOrder.fromJson(Map<String, dynamic> json) {
    return PurchaseOrder(
      id: json['id'],
      poNumber: json['po_number'],
      requestId: json['request_id'],
      quotationId: json['quotation_id'],
      supplierId: json['supplier_id'],
      projectId: json['project_id'],
      totalPayableAmount: (json['total_payable_amount'] as num).toDouble(),
      deliveryAddress: json['delivery_address'],
      expectedDeliveryDate: json['expected_delivery_date'],
      paymentTerms: json['payment_terms'],
      status: json['status'],
      pdfPath: json['pdf_path'],
      issuedAt: DateTime.tryParse(json['issued_at'] ?? '') ?? DateTime.now(),
      supplier: json['supplier'] != null ? Supplier.fromJson(json['supplier']) : null,
      project: json['project'] != null ? Project.fromJson(json['project']) : null,
    );
  }
}

class InspectionItem {
  final String materialName;
  final double requestedQty;
  final double poQty;
  final double deliveredQty;
  final double acceptedQty;
  final double missingQty;
  final double damagedQty;
  final String? specDifferences;
  final String unit;
  final String conditionStatus;
  final String? remarks;

  InspectionItem({
    required this.materialName,
    this.requestedQty = 0.0,
    this.poQty = 0.0,
    this.deliveredQty = 0.0,
    this.acceptedQty = 0.0,
    this.missingQty = 0.0,
    this.damagedQty = 0.0,
    this.specDifferences,
    required this.unit,
    required this.conditionStatus,
    this.remarks,
  });

  factory InspectionItem.fromJson(Map<String, dynamic> json) {
    return InspectionItem(
      materialName: json['material_name'] ?? '',
      requestedQty: (json['requested_qty'] as num?)?.toDouble() ?? (json['ordered_qty'] as num?)?.toDouble() ?? 0.0,
      poQty: (json['po_qty'] as num?)?.toDouble() ?? (json['ordered_qty'] as num?)?.toDouble() ?? 0.0,
      deliveredQty: (json['delivered_qty'] as num?)?.toDouble() ?? (json['received_qty'] as num?)?.toDouble() ?? 0.0,
      acceptedQty: (json['accepted_qty'] as num?)?.toDouble() ?? 0.0,
      missingQty: (json['missing_qty'] as num?)?.toDouble() ?? 0.0,
      damagedQty: (json['damaged_qty'] as num?)?.toDouble() ?? (json['rejected_qty'] as num?)?.toDouble() ?? 0.0,
      specDifferences: json['spec_differences'],
      unit: json['unit'] ?? 'units',
      conditionStatus: json['condition_status'] ?? 'good',
      remarks: json['remarks'],
    );
  }

  Map<String, dynamic> toJson() => {
    'material_name': materialName,
    'requested_qty': requestedQty,
    'po_qty': poQty,
    'delivered_qty': deliveredQty,
    'accepted_qty': acceptedQty,
    'missing_qty': missingQty,
    'damaged_qty': damagedQty,
    'spec_differences': specDifferences,
    'unit': unit,
    'condition_status': conditionStatus,
    'remarks': remarks,
  };
}

class MaterialInspection {
  final int id;
  final int purchaseOrderId;
  final String challanNumber;
  final String status;
  final double totalOrdered;
  final double totalReceived;
  final double totalAccepted;
  final double totalRejected;
  final String? discrepancies;
  final String? remarks;
  final String? inspectorName;
  final DateTime inspectedAt;
  final List<InspectionItem> items;
  final List<UploadedFile> files;

  MaterialInspection({
    required this.id,
    required this.purchaseOrderId,
    required this.challanNumber,
    required this.status,
    required this.totalOrdered,
    required this.totalReceived,
    required this.totalAccepted,
    required this.totalRejected,
    this.discrepancies,
    this.remarks,
    this.inspectorName,
    required this.inspectedAt,
    this.items = const [],
    this.files = const [],
  });

  factory MaterialInspection.fromJson(Map<String, dynamic> json) {
    var rawItems = json['items'] as List? ?? [];
    var rawFiles = json['files'] as List? ?? [];
    return MaterialInspection(
      id: json['id'],
      purchaseOrderId: json['purchase_order_id'] ?? 0,
      challanNumber: json['challan_number'] ?? json['delivery_challan_number'] ?? '',
      status: json['status'] ?? json['inspection_status'] ?? 'accepted',
      totalOrdered: (json['total_ordered'] ?? json['total_ordered_qty'] as num?)?.toDouble() ?? 0.0,
      totalReceived: (json['total_received'] ?? json['total_received_qty'] as num?)?.toDouble() ?? 0.0,
      totalAccepted: (json['total_accepted'] ?? json['total_accepted_qty'] as num?)?.toDouble() ?? 0.0,
      totalRejected: (json['total_rejected'] ?? json['total_rejected_qty'] as num?)?.toDouble() ?? 0.0,
      discrepancies: json['discrepancies'] ?? json['discrepancy_details'],
      remarks: json['remarks'],
      inspectorName: json['inspector_name'] ?? json['inspected_by_name'],
      inspectedAt: DateTime.tryParse(json['inspected_at'] ?? '') ?? DateTime.now(),
      items: rawItems.map((i) => InspectionItem.fromJson(i)).toList(),
      files: rawFiles.map((f) => UploadedFile.fromJson(f)).toList(),
    );
  }
}

class FinalConfirmation {
  final int id;
  final String? confirmedByName;
  final DateTime confirmedAt;
  final String? remarks;
  final String? acknowledgedByName;
  final DateTime? acknowledgedAt;
  final List<UploadedFile> files;

  FinalConfirmation({
    required this.id,
    this.confirmedByName,
    required this.confirmedAt,
    this.remarks,
    this.acknowledgedByName,
    this.acknowledgedAt,
    this.files = const [],
  });

  factory FinalConfirmation.fromJson(Map<String, dynamic> json) {
    var rawFiles = json['files'] as List? ?? [];
    return FinalConfirmation(
      id: json['id'],
      confirmedByName: json['confirmed_by'] ?? json['confirmed_by_name'],
      confirmedAt: DateTime.tryParse(json['confirmed_at'] ?? '') ?? DateTime.now(),
      remarks: json['remarks'],
      acknowledgedByName: json['acknowledged_by'] ?? json['acknowledged_by_name'],
      acknowledgedAt: json['acknowledged_at'] != null ? DateTime.tryParse(json['acknowledged_at']) : null,
      files: rawFiles.map((f) => UploadedFile.fromJson(f)).toList(),
    );
  }
}

class NotificationItem {
  final int id;
  final String title;
  final String message;
  final String? stage;
  final int? requestId;
  final bool isRead;
  final DateTime createdAt;

  NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    this.stage,
    this.requestId,
    required this.isRead,
    required this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id'],
      title: json['title'],
      message: json['message'],
      stage: json['stage'],
      requestId: json['request_id'],
      isRead: json['is_read'] ?? false,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    );
  }
}

class DashboardStats {
  final int totalRequests;
  final int pendingRequests;
  final int awaitingVerification;
  final int quotationsReceived;
  final int awaitingOwnerApproval;
  final int purchaseOrdersIssued;
  final int awaitingInspection;
  final int completedRequests;
  final int rejectedRequests;
  final double totalExpenditure;
  final List<Map<String, dynamic>> monthlyExpenditure;
  final List<Map<String, dynamic>> projectExpenditure;
  final List<Map<String, dynamic>> supplierExpenditure;
  final List<Map<String, dynamic>> stageDistribution;

  DashboardStats({
    required this.totalRequests,
    required this.pendingRequests,
    required this.awaitingVerification,
    required this.quotationsReceived,
    required this.awaitingOwnerApproval,
    required this.purchaseOrdersIssued,
    required this.awaitingInspection,
    required this.completedRequests,
    required this.rejectedRequests,
    required this.totalExpenditure,
    required this.monthlyExpenditure,
    required this.projectExpenditure,
    required this.supplierExpenditure,
    required this.stageDistribution,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      totalRequests: json['total_requests'] ?? 0,
      pendingRequests: json['pending_requests'] ?? 0,
      awaitingVerification: json['awaiting_verification'] ?? 0,
      quotationsReceived: json['quotations_received'] ?? 0,
      awaitingOwnerApproval: json['awaiting_owner_approval'] ?? 0,
      purchaseOrdersIssued: json['purchase_orders_issued'] ?? 0,
      awaitingInspection: json['awaiting_inspection'] ?? 0,
      completedRequests: json['completed_requests'] ?? 0,
      rejectedRequests: json['rejected_requests'] ?? 0,
      totalExpenditure: (json['total_expenditure'] as num?)?.toDouble() ?? 0.0,
      monthlyExpenditure: List<Map<String, dynamic>>.from(json['monthly_expenditure'] ?? []),
      projectExpenditure: List<Map<String, dynamic>>.from(json['project_expenditure'] ?? []),
      supplierExpenditure: List<Map<String, dynamic>>.from(json['supplier_expenditure'] ?? []),
      stageDistribution: List<Map<String, dynamic>>.from(json['stage_distribution'] ?? []),
    );
  }
}

class VendorInvitation {
  final int id;
  final int requestId;
  final int supplierId;
  final String supplierName;
  final DateTime invitedAt;
  final String status;
  final String? deadlineDate;
  final String? instructions;

  VendorInvitation({
    required this.id,
    required this.requestId,
    required this.supplierId,
    required this.supplierName,
    required this.invitedAt,
    required this.status,
    this.deadlineDate,
    this.instructions,
  });

  factory VendorInvitation.fromJson(Map<String, dynamic> json) {
    return VendorInvitation(
      id: json['id'],
      requestId: json['request_id'],
      supplierId: json['supplier_id'],
      supplierName: json['supplier_name'] ?? 'Vendor',
      invitedAt: DateTime.tryParse(json['invited_at'] ?? '') ?? DateTime.now(),
      status: json['status'] ?? 'INVITED',
      deadlineDate: json['deadline_date'],
      instructions: json['instructions'],
    );
  }
}

class SignedDocument {
  final int id;
  final int requestId;
  final int quotationId;
  final int supplierId;
  final String? originalDocPath;
  final String signedDocPath;
  final String? docHash;
  final DateTime signedAt;
  final DateTime? vendorAcknowledgedAt;
  final String status;
  final String? notes;

  SignedDocument({
    required this.id,
    required this.requestId,
    required this.quotationId,
    required this.supplierId,
    this.originalDocPath,
    required this.signedDocPath,
    this.docHash,
    required this.signedAt,
    this.vendorAcknowledgedAt,
    required this.status,
    this.notes,
  });

  factory SignedDocument.fromJson(Map<String, dynamic> json) {
    return SignedDocument(
      id: json['id'],
      requestId: json['request_id'],
      quotationId: json['quotation_id'],
      supplierId: json['supplier_id'],
      originalDocPath: json['original_doc_path'],
      signedDocPath: json['signed_doc_path'] ?? '',
      docHash: json['doc_hash'],
      signedAt: DateTime.tryParse(json['signed_at'] ?? '') ?? DateTime.now(),
      vendorAcknowledgedAt: json['vendor_acknowledged_at'] != null ? DateTime.tryParse(json['vendor_acknowledged_at']) : null,
      status: json['status'] ?? 'TRANSMITTED',
      notes: json['notes'],
    );
  }
}

class DeliveryChallan {
  final int id;
  final int purchaseOrderId;
  final String challanNumber;
  final String expectedDeliveryDate;
  final String? vehicleNumber;
  final String? driverContact;
  final String? dispatchNotes;
  final String? challanFilePath;
  final DateTime createdAt;
  final String status;

  DeliveryChallan({
    required this.id,
    required this.purchaseOrderId,
    required this.challanNumber,
    required this.expectedDeliveryDate,
    this.vehicleNumber,
    this.driverContact,
    this.dispatchNotes,
    this.challanFilePath,
    required this.createdAt,
    required this.status,
  });

  factory DeliveryChallan.fromJson(Map<String, dynamic> json) {
    return DeliveryChallan(
      id: json['id'],
      purchaseOrderId: json['purchase_order_id'],
      challanNumber: json['challan_number'] ?? '',
      expectedDeliveryDate: json['expected_delivery_date'] ?? '',
      vehicleNumber: json['vehicle_number'],
      driverContact: json['driver_contact'],
      dispatchNotes: json['dispatch_notes'],
      challanFilePath: json['challan_file_path'],
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      status: json['status'] ?? 'DISPATCHED',
    );
  }
}

class TimelineEvent {
  final int id;
  final int requestId;
  final String stageKey;
  final String stageName;
  final String actionTitle;
  final String actorName;
  final String actorRole;
  final String? recipientRole;
  final String? details;
  final String? documentRef;
  final DateTime createdAt;
  final int timeSpentSeconds;
  final bool isOverdue;
  final bool isMilestone;

  TimelineEvent({
    required this.id,
    required this.requestId,
    required this.stageKey,
    required this.stageName,
    required this.actionTitle,
    required this.actorName,
    required this.actorRole,
    this.recipientRole,
    this.details,
    this.documentRef,
    required this.createdAt,
    required this.timeSpentSeconds,
    required this.isOverdue,
    required this.isMilestone,
  });

  factory TimelineEvent.fromJson(Map<String, dynamic> json) {
    return TimelineEvent(
      id: json['id'],
      requestId: json['request_id'],
      stageKey: json['stage_key'] ?? '',
      stageName: json['stage_name'] ?? '',
      actionTitle: json['action_title'] ?? '',
      actorName: json['actor_name'] ?? 'System',
      actorRole: json['actor_role'] ?? 'Actor',
      recipientRole: json['recipient_role'],
      details: json['details'],
      documentRef: json['document_ref'],
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      timeSpentSeconds: json['time_spent_seconds'] ?? 0,
      isOverdue: json['is_overdue'] ?? false,
      isMilestone: json['is_milestone'] ?? true,
    );
  }
}

class DelaySummaryItem {
  final int requestId;
  final String requestNumber;
  final String siteLocation;
  final String currentStage;
  final String responsibleRole;
  final String? responsiblePerson;
  final String pendingAction;
  final DateTime enteredStageAt;
  final double elapsedHours;
  final bool isOverdue;
  final String statusLabel;

  DelaySummaryItem({
    required this.requestId,
    required this.requestNumber,
    required this.siteLocation,
    required this.currentStage,
    required this.responsibleRole,
    this.responsiblePerson,
    required this.pendingAction,
    required this.enteredStageAt,
    required this.elapsedHours,
    required this.isOverdue,
    required this.statusLabel,
  });

  factory DelaySummaryItem.fromJson(Map<String, dynamic> json) {
    return DelaySummaryItem(
      requestId: json['request_id'],
      requestNumber: json['request_number'] ?? '',
      siteLocation: json['site_location'] ?? '',
      currentStage: json['current_stage'] ?? '',
      responsibleRole: json['responsible_role'] ?? '',
      responsiblePerson: json['responsible_person'],
      pendingAction: json['pending_action'] ?? '',
      enteredStageAt: DateTime.tryParse(json['entered_stage_at'] ?? '') ?? DateTime.now(),
      elapsedHours: (json['elapsed_hours'] as num?)?.toDouble() ?? 0.0,
      isOverdue: json['is_overdue'] ?? false,
      statusLabel: json['status_label'] ?? 'Pending',
    );
  }
}

class OwnerMonitoringSummary {
  final int totalActiveRequests;
  final int delayedCount;
  final int awaitingOwnerSignature;
  final int awaitingPurchaseAction;
  final int awaitingVendorBids;
  final int awaitingDelivery;
  final int awaitingSiteInspection;
  final List<DelaySummaryItem> delays;

  OwnerMonitoringSummary({
    required this.totalActiveRequests,
    required this.delayedCount,
    required this.awaitingOwnerSignature,
    required this.awaitingPurchaseAction,
    required this.awaitingVendorBids,
    required this.awaitingDelivery,
    required this.awaitingSiteInspection,
    required this.delays,
  });

  factory OwnerMonitoringSummary.fromJson(Map<String, dynamic> json) {
    var rawDelays = json['delays'] as List? ?? [];
    return OwnerMonitoringSummary(
      totalActiveRequests: json['total_active_requests'] ?? 0,
      delayedCount: json['delayed_count'] ?? 0,
      awaitingOwnerSignature: json['awaiting_owner_signature'] ?? 0,
      awaitingPurchaseAction: json['awaiting_purchase_action'] ?? 0,
      awaitingVendorBids: json['awaiting_vendor_bids'] ?? 0,
      awaitingDelivery: json['awaiting_delivery'] ?? 0,
      awaitingSiteInspection: json['awaiting_site_inspection'] ?? 0,
      delays: rawDelays.map((d) => DelaySummaryItem.fromJson(d)).toList(),
    );
  }
}
