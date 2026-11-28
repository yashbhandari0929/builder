import 'package:flutter/material.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/image_gallery_view.dart';

class MaterialInspectionScreen extends StatefulWidget {
  final int purchaseOrderId;
  final String requestNumber;

  const MaterialInspectionScreen({
    Key? key,
    required this.purchaseOrderId,
    required this.requestNumber,
  }) : super(key: key);

  @override
  State<MaterialInspectionScreen> createState() => _MaterialInspectionScreenState();
}

class _MaterialInspectionScreenState extends State<MaterialInspectionScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _challanController = TextEditingController(text: "CHL-${DateTime.now().year}-1001");
  final TextEditingController _discrepancyController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();

  String _inspectionStatus = "accepted"; // accepted, partially_accepted, rejected
  bool _isSubmitting = false;

  final List<InspectionItemInput> _items = [
    InspectionItemInput(
      materialName: "Primary Structural Material",
      orderedQty: 100,
      receivedQty: 100,
      acceptedQty: 100,
      rejectedQty: 0,
      unit: "units",
      conditionStatus: "good",
      requestedQty: 100,
      poQty: 100,
      deliveredQty: 100,
      missingQty: 0,
      damagedQty: 0,
      specDifferences: "Matches specifications",
    )
  ];
  final List<UploadedFile> _inspectionPhotos = [];

  Future<void> _submitInspection() async {
    if (_challanController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Delivery Challan Number is required")));
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final List<InspectionItem> inspItems = _items.map((i) => InspectionItem(
        materialName: i.materialName,
        requestedQty: i.requestedQty,
        poQty: i.poQty,
        deliveredQty: i.deliveredQty,
        acceptedQty: i.acceptedQty,
        missingQty: i.missingQty,
        damagedQty: i.damagedQty,
        specDifferences: i.specDifferences,
        unit: i.unit,
        conditionStatus: i.conditionStatus,
        remarks: i.remarks,
      )).toList();

      await _api.inspectMaterials(
        purchaseOrderId: widget.purchaseOrderId,
        deliveryChallanNumber: _challanController.text.trim(),
        inspectionStatus: _inspectionStatus,
        discrepancyDetails: _discrepancyController.text.trim().isNotEmpty ? _discrepancyController.text.trim() : null,
        remarks: _remarksController.text.trim().isNotEmpty ? _remarksController.text.trim() : null,
        items: inspItems,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Material Delivery Inspected & Discrepancies Recorded! Stage 14 Complete."),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error saving inspection: $e"), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Stage 14: Material Inspection", style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _isSubmitting ? null : _submitInspection,
          icon: _isSubmitting
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.check_circle),
          label: Text(_isSubmitting ? "Submitting..." : "Complete Inspection & Compare Requirements"),
          style: ElevatedButton.styleFrom(
            backgroundColor: _inspectionStatus == "accepted"
                ? AppColors.success
                : (_inspectionStatus == "rejected" ? AppColors.error : AppColors.secondary),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Challan Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Delivery & Challan Verification", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _challanController,
                    decoration: InputDecoration(
                      labelText: "Delivery Challan / Invoice # *",
                      hintText: "e.g. CHL-2026-9901",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text("Overall Inspection Verdict *", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _inspectionStatus,
                    decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                    items: const [
                      DropdownMenuItem(value: "accepted", child: Text("Fully Accepted (All Goods Verified Good)")),
                      DropdownMenuItem(value: "partially_accepted", child: Text("Partially Accepted (Some Shortage / Damage)")),
                      DropdownMenuItem(value: "rejected", child: Text("Rejected (Defective / Wrong Specification)")),
                    ],
                    onChanged: (val) => setState(() => _inspectionStatus = val!),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Material Items Comparison Table (Stage 15 Matrix)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.table_chart, color: AppColors.primary, size: 18),
                      SizedBox(width: 8),
                      Text("Stage 15: Discrepancy Matrix", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Compare received quantities against requested & PO quantities to record discrepancies.",
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  ..._items.map((item) => _buildInspectionItemCard(item)),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Discrepancies and Remarks
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Discrepancy Reporting & Remarks", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _discrepancyController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: "Discrepancy Notes (Damaged / Missing / Wrong Specs)",
                      hintText: "Leave blank if materials match requirements with zero discrepancies.",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _remarksController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: "General Inspection Remarks",
                      hintText: "e.g. Test certificates checked. Steel tags verified against invoice.",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Challan & Delivery Photographs (Camera upload)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Delivery Challan & Site Delivery Photos", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  ImageGalleryView(
                    files: _inspectionPhotos,
                    entityType: "inspection_temp",
                    entityId: widget.purchaseOrderId,
                    canUpload: true,
                    canDelete: true,
                    onFileUploaded: (f) => setState(() => _inspectionPhotos.add(f)),
                    onFileDeleted: (id) => setState(() => _inspectionPhotos.removeWhere((f) => f.id == id)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildInspectionItemCard(InspectionItemInput item) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(item.materialName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text("Unit: ${item.unit}", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary)),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Requested vs PO vs Delivered
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Requested", style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    Text("${item.requestedQty}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("PO Qty", style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    Text("${item.poQty}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
              ),
              Expanded(
                child: TextField(
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: "Delivered", isDense: true),
                  controller: TextEditingController(text: item.deliveredQty.toString()),
                  onChanged: (val) {
                    final d = double.tryParse(val) ?? item.deliveredQty;
                    setState(() {
                      item.deliveredQty = d;
                      item.receivedQty = d;
                      item.missingQty = (item.poQty - d) > 0 ? (item.poQty - d) : 0;
                    });
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: "Accepted", isDense: true),
                  controller: TextEditingController(text: item.acceptedQty.toString()),
                  onChanged: (val) {
                    final a = double.tryParse(val) ?? item.acceptedQty;
                    setState(() {
                      item.acceptedQty = a;
                      item.damagedQty = (item.deliveredQty - a) > 0 ? (item.deliveredQty - a) : 0;
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Missing & Damaged discrepancy outputs
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: item.missingQty > 0 ? Colors.orange.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: item.missingQty > 0 ? Colors.orange.shade300 : Colors.grey.shade300),
                  ),
                  child: Text(
                    "Missing: ${item.missingQty}",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: item.missingQty > 0 ? Colors.orange.shade900 : Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: item.damagedQty > 0 ? Colors.red.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: item.damagedQty > 0 ? Colors.red.shade300 : Colors.grey.shade300),
                  ),
                  child: Text(
                    "Damaged: ${item.damagedQty}",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: item.damagedQty > 0 ? Colors.red.shade900 : Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: item.conditionStatus,
            decoration: const InputDecoration(labelText: "Physical Condition", isDense: true),
            items: const [
              DropdownMenuItem(value: "good", child: Text("Good Condition (No Defect)")),
              DropdownMenuItem(value: "damaged", child: Text("Damaged in Transit")),
              DropdownMenuItem(value: "missing", child: Text("Missing / Short Shipped")),
              DropdownMenuItem(value: "wrong_spec", child: Text("Wrong Material / Specification")),
            ],
            onChanged: (val) => setState(() => item.conditionStatus = val!),
          ),
        ],
      ),
    );
  }
}

class InspectionItemInput {
  String materialName;
  double orderedQty;
  double receivedQty;
  double acceptedQty;
  double rejectedQty;
  String unit;
  String conditionStatus;
  String? remarks;

  double requestedQty;
  double poQty;
  double deliveredQty;
  double missingQty;
  double damagedQty;
  String? specDifferences;

  InspectionItemInput({
    required this.materialName,
    required this.orderedQty,
    required this.receivedQty,
    required this.acceptedQty,
    required this.rejectedQty,
    required this.unit,
    required this.conditionStatus,
    this.remarks,
    this.requestedQty = 0,
    this.poQty = 0,
    this.deliveredQty = 0,
    this.missingQty = 0,
    this.damagedQty = 0,
    this.specDifferences,
  });
}
