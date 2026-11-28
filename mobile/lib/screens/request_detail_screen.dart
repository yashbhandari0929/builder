import 'dart:async';
import 'dart:ui' as ui;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/workflow_tracker.dart';
import '../widgets/stage_badge.dart';
import '../widgets/image_gallery_view.dart';
import '../widgets/touch_signature_pad.dart';
import 'quotation_comparison_screen.dart';
import 'material_inspection_screen.dart';
import 'owner_timeline_screen.dart';
import 'photo_challan_upload_screen.dart';

class RequestDetailScreen extends StatefulWidget {
  final int requestId;

  const RequestDetailScreen({Key? key, required this.requestId}) : super(key: key);

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  final ApiService _api = ApiService();
  Map<String, dynamic>? _detailData;
  SignedDocument? _signedDoc;
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription? _eventSub;

  @override
  void initState() {
    super.initState();
    _loadDetails();
    _eventSub = _api.realTimeEvents.stream.listen((event) {
      if (mounted) {
        final reqId = event['request_id'];
        if (reqId == null || reqId == widget.requestId) {
          _loadDetails();
        }
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await _api.getRequestDetail(widget.requestId);
      SignedDocument? signedDoc;
      try {
        signedDoc = await _api.getSignedDocument(widget.requestId);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _detailData = data;
          _signedDoc = signedDoc;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // STAGE 6: VERIFICATION ACTION
  // ==========================================
  void _openVerificationDialog() {
    final commentsController = TextEditingController();
    String decision = "approved";

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.verified, color: AppColors.primary),
              SizedBox(width: 8),
              Text("Stage 6: Verify Request"),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Purchase Team Review Decision:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: decision,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(value: "approved", child: Text("Approve & Move to Sellers")),
                    DropdownMenuItem(value: "modifications_requested", child: Text("Request Site Modifications")),
                    DropdownMenuItem(value: "rejected", child: Text("Reject Request")),
                  ],
                  onChanged: (val) => setDialogState(() => decision = val!),
                ),
                const SizedBox(height: 12),
                const Text("Verification Comments:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: commentsController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: "Add technical verification remarks, quantity notes, or revision reasons...",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.all(10),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: decision == "approved" ? AppColors.success : (decision == "rejected" ? AppColors.error : AppColors.secondary),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await _api.verifyRequest(
                    requestId: widget.requestId,
                    decision: decision,
                    comments: commentsController.text.trim(),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Stage 6: Verification submitted!"), backgroundColor: AppColors.success),
                  );
                  _loadDetails();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
                }
              },
              child: const Text("Submit Decision"),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STAGE 7 / ADDENDUM STEP 4 & 5: MANUAL VENDOR SELECTION & RFQ
  // ==========================================
  Future<void> _openInviteVendorsDialog() async {
    List<Supplier> suppliers = [];
    try {
      suppliers = await _api.getSuppliers();
    } catch (_) {}

    final selectedIds = <int>{};
    // Pre-populate with vendors selected by Site Engineer if available
    final siteSelected = _detailData?['selected_vendors'] as List? ?? [];
    for (var sv in siteSelected) {
      if (sv['id'] != null) {
        selectedIds.add((sv['id'] as num).toInt());
      }
    }

    final instructionsCtrl = TextEditingController(text: "Please provide itemized rates, applicable GST, delivery period, and quote validity.");
    final deadlineCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 3))));

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.person_add_alt_1, color: AppColors.primary),
              SizedBox(width: 8),
              Flexible(child: Text("Dispatch RFQ to Selected Vendors", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (siteSelected.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.engineering, size: 16, color: Colors.blue),
                              SizedBox(width: 6),
                              Text("Selected by Site Engineer:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            siteSelected.map((s) => s['company_name'] ?? '').join(", "),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Text(
                    "Only the selected vendors below will receive this quotation request. Other vendors are strictly excluded.",
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 10),
                  if (suppliers.isEmpty)
                    const Text("No registered suppliers found. Register suppliers in Suppliers screen.")
                  else
                    ...suppliers.map((s) {
                      final isSelected = selectedIds.contains(s.id);
                      final isEngineerPick = siteSelected.any((sel) => sel['id'] == s.id);
                      return CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Row(
                          children: [
                            Flexible(child: Text(s.companyName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                            if (isEngineerPick) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(4)),
                                child: const Text("Engineer Pick", style: TextStyle(fontSize: 9, color: Colors.blue, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text("${s.contactPerson} • ${s.phone}", style: const TextStyle(fontSize: 11)),
                        value: isSelected,
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              selectedIds.add(s.id);
                            } else {
                              selectedIds.remove(s.id);
                            }
                          });
                        },
                      );
                    }),
                  const SizedBox(height: 10),
                  TextField(
                    controller: deadlineCtrl,
                    decoration: const InputDecoration(labelText: "Submission Deadline (YYYY-MM-DD)", border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: instructionsCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: "Instructions to Vendors", border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () async {
                if (selectedIds.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please select at least one vendor")));
                  return;
                }
                Navigator.pop(ctx);
                try {
                  await _api.inviteVendors(
                    requestId: widget.requestId,
                    supplierIds: selectedIds.toList(),
                    deadlineDate: deadlineCtrl.text.trim(),
                    instructions: instructionsCtrl.text.trim(),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("RFQ transmitted to ${selectedIds.length} selected vendor(s)!"), backgroundColor: AppColors.success),
                  );
                  _loadDetails();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
                }
              },
              child: const Text("Send RFQ to Selected"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendToSellers() async {
    try {
      await _api.sendToSellers(widget.requestId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Stage 7: Material list transmitted to sellers!"), backgroundColor: AppColors.success),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
    }
  }

  // ==========================================
  // STAGE 10 / ADDENDUM STEP 9: OWNER REVIEW & TOUCH SIGNATURE
  // ==========================================
  void _openOwnerTouchSignDialog(int quotationId, double amount, String supplierName) {
    final commentsController = TextEditingController();
    String decision = "approved";
    List<Offset?> signaturePoints = [];
    final GlobalKey<TouchSignaturePadState> sigKey = GlobalKey<TouchSignaturePadState>();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.draw, color: Color(0xFF059669)),
              SizedBox(width: 8),
              Flexible(child: Text("Owner Review & Touch Sign", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Selected Supplier: $supplierName", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text("Approved Amount: ₹${amount.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF059669), fontSize: 14)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text("Approval Decision:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: decision,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    items: const [
                      DropdownMenuItem(value: "approved", child: Text("Approve & Sign Quotation")),
                      DropdownMenuItem(value: "revision_requested", child: Text("Request Re-Quotation")),
                      DropdownMenuItem(value: "rejected", child: Text("Reject Quotation")),
                    ],
                    onChanged: (val) => setDialogState(() => decision = val!),
                  ),
                  const SizedBox(height: 10),
                  const Text("Owner Supervision Comments:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: commentsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: "Enter remarks for the supplier...",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.all(8),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Draw Touch Signature:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      TextButton(
                        onPressed: () {
                          sigKey.currentState?.clear();
                          setDialogState(() {
                            signaturePoints.clear();
                          });
                        },
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        child: const Text("Clear", style: TextStyle(fontSize: 12, color: Colors.red)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TouchSignaturePad(
                    key: sigKey,
                    onPointsChanged: (pts) {
                      signaturePoints = List.from(pts);
                    },
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Signing generates an official signed PDF stamped with your SHA-256 seal for the selected vendor.",
                    style: TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  String sigBase64 = "";
                  if (signaturePoints.isNotEmpty) {
                    sigBase64 = await pointsToBase64Png(signaturePoints);
                  }
                  await _api.ownerSignQuotation(
                    requestId: widget.requestId,
                    quotationId: quotationId,
                    signatureData: sigBase64,
                    decision: decision,
                    comments: commentsController.text.trim(),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Quotation touch-signed & transmitted to vendor!"),
                      backgroundColor: AppColors.success,
                    ),
                  );
                  _loadDetails();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
                }
              },
              child: const Text("Sign & Confirm"),
            ),
          ],
        ),
      ),
    );
  }

  void _openOwnerApprovalDialog(int quotationId, double amount, String supplierName) {
    _openOwnerTouchSignDialog(quotationId, amount, supplierName);
  }

  // ==========================================
  // STAGE 11: FINALIZE SELECTED SELLER
  // ==========================================
  Future<void> _finalizeSeller(int quotationId) async {
    try {
      await _api.finalizeSeller(requestId: widget.requestId, quotationId: quotationId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Stage 11: Seller finalized successfully!"), backgroundColor: AppColors.success),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
    }
  }

  // ==========================================
  // STAGE 12: GENERATE PO ACTION
  // ==========================================
  Future<void> _generatePurchaseOrder() async {
    try {
      final po = await _api.generatePurchaseOrder(widget.requestId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Stage 12: Purchase Order ${po.poNumber} issued! PDF ready."),
          backgroundColor: AppColors.success,
        ),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error generating PO: $e"), backgroundColor: AppColors.error),
      );
    }
  }

  // ==========================================
  // STAGE 13 / ADDENDUM STEP 13: DELIVERY CHALLAN & VEHICLE DETAILS
  // ==========================================
  void _openSellerDispatchDialog(int poId) {
    final challanCtrl = TextEditingController(text: "CHL-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch % 10000}");
    final vehicleCtrl = TextEditingController();
    final driverCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 2))));
    final remarksCtrl = TextEditingController(text: "Goods loaded and dispatched via road freight.");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.local_shipping, color: AppColors.secondary),
            SizedBox(width: 8),
            Flexible(child: Text("Stage 13: Delivery Challan", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: challanCtrl,
                decoration: const InputDecoration(labelText: "Delivery Challan Number *", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dateCtrl,
                decoration: const InputDecoration(labelText: "Expected Delivery Date * (YYYY-MM-DD)", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: vehicleCtrl,
                decoration: const InputDecoration(labelText: "Vehicle Number (e.g. MH-12-AB-1234)", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: driverCtrl,
                decoration: const InputDecoration(labelText: "Driver Contact / Transporter Phone", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: remarksCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: "Dispatch Notes", border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary, foregroundColor: Colors.white),
            onPressed: () async {
              if (challanCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Challan number is required")));
                return;
              }
              Navigator.pop(ctx);
              try {
                await _api.submitDeliveryChallan(
                  requestId: widget.requestId,
                  purchaseOrderId: poId,
                  challanNumber: challanCtrl.text.trim(),
                  expectedDeliveryDate: dateCtrl.text.trim(),
                  vehicleNumber: vehicleCtrl.text.trim().isNotEmpty ? vehicleCtrl.text.trim() : null,
                  driverContact: driverCtrl.text.trim().isNotEmpty ? driverCtrl.text.trim() : null,
                  dispatchNotes: remarksCtrl.text.trim(),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Stage 13: Delivery Challan registered and goods dispatched!"), backgroundColor: AppColors.success),
                );
                _loadDetails();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
              }
            },
            child: const Text("Confirm & Dispatch"),
          ),
        ],
      ),
    );
  }

  Future<void> _acknowledgeSignedQuotation() async {
    try {
      await _api.vendorAcknowledgeSignature(widget.requestId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Signed quotation formally acknowledged! PO will be issued."), backgroundColor: AppColors.success),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
    }
  }

  // ==========================================
  // STAGE 15: COMPARE MATERIALS WITH REQUIREMENTS
  // ==========================================
  Future<void> _compareMaterials() async {
    try {
      await _api.compareMaterials(widget.requestId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Stage 15: Discrepancy comparison matrix confirmed!"), backgroundColor: AppColors.success),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
    }
  }

  // ==========================================
  // STAGE 16: SITE ENGINEER SENDS CHECK DETAILS
  // ==========================================
  void _openSubmitCheckDetailsDialog(int inspectionId) {
    final remarksController = TextEditingController();
    final signController = TextEditingController(text: "Site Engineer Handover");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.send_and_archive, color: AppColors.primary),
            SizedBox(width: 8),
            Text("Stage 16: Send Check Details"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Site engineer transmits inspection & check details to the purchase team.",
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: signController,
              decoration: InputDecoration(
                labelText: "Site Engineer Signature",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: remarksController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: "Handover Remarks",
                hintText: "e.g. All materials verified and checked at site.",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _api.submitCheckDetails(
                  inspectionId: inspectionId,
                  remarks: remarksController.text.trim(),
                  signature: signController.text.trim(),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Stage 16: Check details transmitted to Purchase Team!"), backgroundColor: AppColors.success),
                );
                _loadDetails();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
              }
            },
            child: const Text("Send Details"),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STAGE 17: PURCHASE TEAM CONFIRMS DETAILS
  // ==========================================
  Future<void> _confirmDetails(int confirmationId) async {
    try {
      await _api.confirmDetails(confirmationId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Stage 17: Purchase Team confirmed material details!"), backgroundColor: AppColors.success),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
    }
  }

  // ==========================================
  // STAGE 18: MARK PROCESS COMPLETE
  // ==========================================
  Future<void> _completeProcess() async {
    try {
      await _api.completeProcess(widget.requestId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Stage 18: Procurement Process Officially COMPLETE!"), backgroundColor: AppColors.success),
      );
      _loadDetails();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text("Request Details")),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null || _detailData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Request Details")),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_errorMessage ?? "Error loading request details"),
              ElevatedButton(onPressed: _loadDetails, child: const Text("Retry")),
            ],
          ),
        ),
      );
    }

    final req = _detailData!['request'];
    final items = (_detailData!['items'] as List).map((i) => RequestItem.fromJson(i)).toList();
    final files = (_detailData!['files'] as List).map((f) => UploadedFile.fromJson(f)).toList();
    final quotes = _detailData!['quotations'] as List? ?? [];
    final pos = _detailData!['purchase_orders'] as List? ?? [];
    final insp = _detailData!['inspection'];
    final conf = _detailData!['final_confirmation'];

    final user = _api.currentUser;
    final currentStage = req['current_stage'] ?? WorkflowStages.stage1;
    final isCompleted = currentStage == WorkflowStages.stage18;
    final isRejected = currentStage == WorkflowStages.rejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(req['request_number'] ?? 'Request', style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: "Owner Monitoring & Audit Trail",
            icon: const Icon(Icons.history_edu),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OwnerTimelineScreen(
                    initialRequestId: widget.requestId,
                    initialRequestNumber: req['request_number'],
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDetails,
          ),
        ],
      ),
      bottomNavigationBar: _buildStageActionBottomBar(currentStage, user, quotes, pos, insp, conf),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 18-Stage Procurement Workflow Tracker
            WorkflowTracker(
              currentStage: currentStage,
              isCompleted: isCompleted,
              isRejected: isRejected,
            ),
            const SizedBox(height: 18),

            // Summary Card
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          req['project_name'] ?? 'Project Site',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      PriorityBadge(priority: req['priority'] ?? 'medium'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(req['site_location'] ?? '', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text("Intended Structural Usage:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(req['intended_usage'] ?? '', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.35)),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          "Required by: ${req['required_delivery_date'] ?? ''}",
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.secondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          "Raised by: ${req['created_by_name'] ?? ''}",
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Selected Vendors Card (If selected by Site Engineer)
            if (_detailData?['selected_vendors'] != null && (_detailData!['selected_vendors'] as List).isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.people_alt, size: 18, color: Colors.blue),
                        const SizedBox(width: 8),
                        Text(
                          "Selected Vendors for this Request (${(_detailData!['selected_vendors'] as List).length})",
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "Chosen by Site Engineer during request creation. Only these vendors will receive RFQ upon confirmation.",
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    ...(_detailData!['selected_vendors'] as List).map((v) => Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: Colors.blue.shade100,
                                child: Text(
                                  (v['company_name'] ?? 'V').substring(0, 1).toUpperCase(),
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(v['company_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    Text("${v['contact_person'] ?? ''} • ${v['phone'] ?? ''}", style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(4)),
                                child: const Text("Selected", style: TextStyle(fontSize: 10, color: Colors.blue, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Materials Items List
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
                  Text("Requested Materials (${items.length})", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, idx) {
                      final item = items[idx];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: const Color(0xFFEFF6FF),
                              child: Text("${idx + 1}", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.materialName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                  if (item.specifications != null && item.specifications!.isNotEmpty)
                                    Text("Specs: ${item.specifications}", style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            Text(
                              "${item.quantity} ${item.unit}",
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Photographs & Attachments Gallery
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: ImageGalleryView(
                files: files,
                entityType: "request",
                entityId: widget.requestId,
                canUpload: true,
                canDelete: true,
                onFileUploaded: (f) => _loadDetails(),
                onFileDeleted: (id) => _loadDetails(),
              ),
            ),
            const SizedBox(height: 16),

            // Signed Quotation Document Card (if executed)
            if (_signedDoc != null) ...[
              _buildSignedDocumentCard(_signedDoc!),
              const SizedBox(height: 16),
            ],

            // Site Team Photo Challan Preview Card (if uploaded)
            if (_detailData?['site_challan_uploads'] != null && (_detailData!['site_challan_uploads'] as List).isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF059669)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.check_circle, color: Color(0xFF059669), size: 20),
                        SizedBox(width: 8),
                        Text(
                          "Site Delivery Challan Photo Uploaded",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF065F46)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...(_detailData!['site_challan_uploads'] as List).map((ch) {
                      final photoUrl = ch['photo_file_path'] ?? '';
                      final fullPhotoUrl = photoUrl.startsWith('http') ? photoUrl : "${ApiConstants.baseUrl}$photoUrl";
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Uploaded by: ${ch['uploaded_by_name'] ?? 'Site Engineer'}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                Text(ch['created_at'] ?? '', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                            if (ch['optional_remarks'] != null && ch['optional_remarks'].toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text("Remarks: ${ch['optional_remarks']}", style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
                            ],
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                fullPhotoUrl,
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 120,
                                  color: Colors.grey.shade100,
                                  child: const Center(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.image, color: Colors.grey),
                                        SizedBox(width: 6),
                                        Text("Challan photo attached", style: TextStyle(color: Colors.grey, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Stage 12 Purchase Order Box (if generated)
            if (pos.isNotEmpty) ...[
              _buildPurchaseOrderCard(pos.first),
              const SizedBox(height: 16),
            ],

            // Stage 14/15 Material Inspection Box (if conducted)
            if (insp != null) ...[
              _buildInspectionSummaryCard(insp),
              const SizedBox(height: 16),
            ],

            // Stage 16/17 Final Confirmation Box (if submitted)
            if (conf != null) ...[
              _buildFinalConfirmationCard(conf),
              const SizedBox(height: 16),
            ],

            // Owner Procurement Monitoring & Audit Trail Quick Access
            _buildOwnerMonitoringQuickAccess(req),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget? _buildStageActionBottomBar(
    String currentStage,
    User? user,
    List quotes,
    List pos,
    Map<String, dynamic>? insp,
    Map<String, dynamic>? conf,
  ) {
    // If vendor received signed quotation and hasn't acknowledged yet:
    if (_signedDoc != null && _signedDoc!.vendorAcknowledgedAt == null && user?.role == 'seller') {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _acknowledgeSignedQuotation,
          icon: const Icon(Icons.thumb_up_alt),
          label: const Text("Acknowledge Signed Quotation Agreement"),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF059669),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    // STAGE 6: Purchase Team Verifies Request
    if (currentStage == WorkflowStages.stage6 || currentStage == WorkflowStages.stage5) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _openVerificationDialog,
                icon: const Icon(Icons.verified, size: 16),
                label: const Text("Verify Request", style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _openInviteVendorsDialog,
                icon: const Icon(Icons.person_add_alt_1, size: 16),
                label: const Text("Invite Vendors (RFQ)", style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // STAGE 7 / STAGE 8: If user is Vendor, provide direct "Submit Quotation" button
    if (user?.role == 'seller' && (currentStage == WorkflowStages.stage7 || currentStage == WorkflowStages.stage8)) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => QuotationComparisonScreen(requestId: widget.requestId)),
            );
            _loadDetails();
          },
          icon: const Icon(Icons.upload_file),
          label: const Text("SUBMIT QUOTATION FOR THIS REQUEST"),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.secondary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    // STAGE 7: Send Material List to Sellers / Select Vendors
    if (currentStage == WorkflowStages.stage7) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _openInviteVendorsDialog,
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text("Stage 7: Select & Invite Vendors (RFQ)"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue.shade700,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    // STAGE 8 & 9: Sellers Submit & Purchase Team Compares Quotations
    if (currentStage == WorkflowStages.stage8 || currentStage == WorkflowStages.stage9) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => QuotationComparisonScreen(requestId: widget.requestId)),
            );
            _loadDetails();
          },
          icon: const Icon(Icons.compare_arrows),
          label: Text("Stage 9: Compare Quotations (${quotes.length} Received)"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange.shade800,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    // STAGE 10: Owner / Supervisor Reviews & Touch Signs Quotation
    if (currentStage == WorkflowStages.stage10) {
      final recommendedQuote = quotes.firstWhere((q) => q['is_recommended'] == true, orElse: () => quotes.isNotEmpty ? quotes.first : null);
      if (recommendedQuote != null) {
        return Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: ElevatedButton.icon(
            onPressed: () => _openOwnerTouchSignDialog(
              recommendedQuote['id'],
              (recommendedQuote['total_amount'] as num).toDouble(),
              recommendedQuote['supplier']?['company_name'] ?? 'Supplier',
            ),
            icon: const Icon(Icons.draw),
            label: const Text("Stage 10: Owner Review & Touch Sign Quotation"),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        );
      }
    }

    // STAGE 11: Finalize Selected Seller
    if (currentStage == WorkflowStages.stage11) {
      final selectedQuote = quotes.firstWhere((q) => q['is_recommended'] == true, orElse: () => quotes.isNotEmpty ? quotes.first : null);
      if (selectedQuote != null) {
        return Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: ElevatedButton.icon(
            onPressed: () => _finalizeSeller(selectedQuote['id']),
            icon: const Icon(Icons.handshake),
            label: const Text("Stage 11: Finalize Selected Seller"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        );
      }
    }

    // STAGE 12: Purchase Team Issues Purchase Order
    if (currentStage == WorkflowStages.stage12) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _generatePurchaseOrder,
          icon: const Icon(Icons.receipt_long),
          label: const Text("Stage 12: Purchase Team Issues Purchase Order (PDF)"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal.shade800,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    // STAGE 13 & 14: On-site Team Checks Delivery & Uploads Challan Photo
    if (currentStage == WorkflowStages.stage13 || currentStage == WorkflowStages.stage14) {
      final po = pos.isNotEmpty ? pos.first : null;
      if (po != null) {
        final isOnsiteTeam = user?.role == 'onsite_team' || user?.role == 'site_engineer' || user?.role == 'admin';
        return Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOnsiteTeam) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final done = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PhotoChallanUploadScreen(
                            purchaseOrderId: po['id'],
                            requestId: widget.requestId,
                            requestNumber: reqNumberFromData,
                            poNumber: po['po_number'],
                          ),
                        ),
                      );
                      if (done == true) _loadDetails();
                    },
                    icon: const Icon(Icons.camera_alt),
                    label: const Text("Upload Delivery Challan Photo"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (user?.role == 'seller' && currentStage == WorkflowStages.stage13) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openSellerDispatchDialog(po['id']),
                    icon: const Icon(Icons.local_shipping),
                    label: const Text("Seller: Confirm Goods Dispatched"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      }
    }

    // STAGE 15: Compare Materials with Original Requirements
    if (currentStage == WorkflowStages.stage15) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _compareMaterials,
          icon: const Icon(Icons.table_view),
          label: const Text("Stage 15: Compare with Original Requirements"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.brown.shade700,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    // STAGE 16: Site Engineer Sends Check Details to Purchase Team
    if (currentStage == WorkflowStages.stage16) {
      if (insp != null) {
        return Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: ElevatedButton.icon(
            onPressed: () => _openSubmitCheckDetailsDialog(insp['id']),
            icon: const Icon(Icons.send_and_archive),
            label: const Text("Stage 16: Send Check Details to Purchase Team"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        );
      }
    }

    // STAGE 17: Purchase Team Confirms Material Details
    if (currentStage == WorkflowStages.stage17) {
      if (conf != null) {
        return Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: ElevatedButton.icon(
            onPressed: () => _confirmDetails(conf['id']),
            icon: const Icon(Icons.assignment_turned_in),
            label: const Text("Stage 17: Purchase Team Confirms Details"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        );
      }
    }

    // STAGE 18: Process Complete
    if (currentStage != WorkflowStages.stage18 && conf != null && conf['acknowledged_at'] != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _completeProcess,
          icon: const Icon(Icons.check_circle_outline),
          label: const Text("Stage 18: Mark Process Complete"),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.success,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }

    return null;
  }

  String get reqNumberFromData => _detailData?['request']?['request_number'] ?? '';

  Widget _buildSignedDocumentCard(SignedDocument doc) {
    final isVendor = _api.currentUser?.role == 'seller';
    final needsAck = doc.vendorAcknowledgedAt == null && doc.status != 'ACKNOWLEDGED';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF059669)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified, color: Color(0xFF059669), size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "Digitally Signed Quotation Agreement",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF065F46)),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: doc.vendorAcknowledgedAt != null ? const Color(0xFF059669) : Colors.amber.shade800,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  doc.vendorAcknowledgedAt != null ? "ACKNOWLEDGED" : "PENDING ACK",
                  style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            "Integrity Hash (SHA-256): ${doc.docHash ?? 'Verified'}",
            style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace', color: Color(0xFF047857)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            "Signed on: ${DateFormat('dd MMM yyyy, hh:mm a').format(doc.signedAt.toLocal())}",
            style: const TextStyle(fontSize: 11, color: Color(0xFF065F46)),
          ),
          if (doc.notes != null && doc.notes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text("Owner Notes: ${doc.notes}", style: const TextStyle(fontSize: 11, color: Colors.black87)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  final fullUrl = "${ApiConstants.baseUrl}${doc.signedDocPath}";
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Signed PDF generated at: $fullUrl")),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf, size: 15),
                label: const Text("View Signed PDF", style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              if (isVendor && needsAck) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _acknowledgeSignedQuotation,
                    icon: const Icon(Icons.thumb_up_alt_outlined, size: 15),
                    label: const Text("Acknowledge", style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerMonitoringQuickAccess(dynamic req) {
    final role = _api.currentUser?.role ?? '';
    final isOwnerOrAdmin = role == 'owner_supervisor' || role == 'admin';
    if (!isOwnerOrAdmin) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.history_toggle_off, color: Color(0xFF0F172A), size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Owner Audit & Bottleneck Monitor",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                ),
                Text(
                  "View chronological events, time in stage & delay alerts",
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF0F172A)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OwnerTimelineScreen(
                    initialRequestId: widget.requestId,
                    initialRequestNumber: req['request_number'],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseOrderCard(dynamic po) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt, color: AppColors.success, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Purchase Order: ${po['po_number']}",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(6)),
                child: Text(po['status'] ?? 'Issued', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text("Payable Amount: ₹${(po['total_payable_amount'] as num).toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
          const SizedBox(height: 2),
          Text("Delivery Site: ${po['delivery_address']}", style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          if (po['pdf_path'] != null)
            ElevatedButton.icon(
              onPressed: () {
                final pdfUrl = "${ApiConstants.baseUrl}${po['pdf_path']}";
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("PO PDF ready at: $pdfUrl")));
              },
              icon: const Icon(Icons.picture_as_pdf, size: 16),
              label: const Text("View / Share PDF"),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInspectionSummaryCard(dynamic insp) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "Site Delivery Inspection Report",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: insp['inspection_status'] == 'accepted' ? AppColors.success.withOpacity(0.15) : AppColors.error.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  (insp['inspection_status'] ?? '').toString().toUpperCase(),
                  style: TextStyle(
                    color: insp['inspection_status'] == 'accepted' ? AppColors.success : AppColors.error,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text("Delivery Challan: #${insp['delivery_challan_number'] ?? 'N/A'}", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text("Accepted: ${insp['total_accepted_qty']} units • Rejected: ${insp['total_rejected_qty']} units", style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          if (insp['discrepancy_details'] != null && insp['discrepancy_details'].toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text("Discrepancies: ${insp['discrepancy_details']}", style: const TextStyle(fontSize: 11, color: AppColors.error)),
          ],
        ],
      ),
    );
  }

  Widget _buildFinalConfirmationCard(dynamic conf) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Final Material Confirmation", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),
          Text("Signed by: ${conf['confirmed_by_name'] ?? 'Site Engineer'}", style: const TextStyle(fontSize: 12)),
          if (conf['acknowledged_at'] != null)
            Text("Confirmed by Purchase Head: ${conf['acknowledged_by_name'] ?? 'Purchase Team'}", style: const TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.bold))
          else
            const Text("Status: Awaiting Purchase Team Final Confirmation", style: TextStyle(fontSize: 12, color: AppColors.secondary)),
        ],
      ),
    );
  }
}
