import 'package:flutter/material.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class QuotationComparisonScreen extends StatefulWidget {
  final int requestId;

  const QuotationComparisonScreen({Key? key, required this.requestId})
    : super(key: key);

  @override
  State<QuotationComparisonScreen> createState() =>
      _QuotationComparisonScreenState();
}

class _QuotationComparisonScreenState extends State<QuotationComparisonScreen> {
  final ApiService _api = ApiService();
  List<SupplierQuotation> _quotations = [];
  List<Supplier> _suppliers = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadQuotations();
  }

  Future<void> _loadQuotations() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final detail = await _api.getRequestDetail(widget.requestId);
      final rawQuotes = detail['quotations'] as List? ?? [];
      final supList = await _api.getSuppliers();

      if (mounted) {
        setState(() {
          _quotations = rawQuotes
              .map((q) => SupplierQuotation.fromJson(q))
              .toList();
          _suppliers = supList;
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

  void _openRecommendationDialog(SupplierQuotation quote) {
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Recommend Supplier to Owner"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Supplier: ${quote.supplier?.companyName ?? 'Supplier'}",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              "Total Quoted Amount: ₹${quote.totalAmount.toStringAsFixed(2)}",
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              "Purchase Team Justification / Reason *:",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText:
                    "e.g. Lowest pricing, guaranteed 2-day delivery, and excellent historical quality rating.",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.all(10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      "Please provide a recommendation justification",
                    ),
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              try {
                await _api.recommendQuotation(
                  quotationId: quote.id,
                  isRecommended: true,
                  reason: reasonController.text.trim(),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      "Supplier recommended and forwarded to Owner for approval!",
                    ),
                    backgroundColor: AppColors.success,
                  ),
                );
                _loadQuotations();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Error: $e"),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            },
            child: const Text("Submit Recommendation"),
          ),
        ],
      ),
    );
  }

  void _openSubmitQuotationModal() {
    int? selectedSupId = _suppliers.isNotEmpty ? _suppliers.first.id : null;
    final subtotalCtrl = TextEditingController();
    final gstCtrl = TextEditingController();
    final transportCtrl = TextEditingController(text: "0");
    final daysCtrl = TextEditingController(text: "3");
    final validityCtrl = TextEditingController(text: "2026-12-31");
    final termsCtrl = TextEditingController(
      text: "Net 30 Days payment against site delivery",
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            top: 20,
            left: 20,
            right: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Submit Supplier Quotation",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  "Select Supplier *",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                DropdownButtonFormField<int>(
                  value: selectedSupId,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items: _suppliers
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(s.companyName),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setModalState(() => selectedSupId = val),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: subtotalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "Subtotal (₹) *",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: gstCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "GST (₹) *",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: transportCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "Freight / Transport (₹)",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: daysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "Delivery (Days) *",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: validityCtrl,
                  decoration: InputDecoration(
                    labelText: "Quotation Validity Date *",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: termsCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: "Terms & Conditions",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      if (selectedSupId == null) return;
                      final sub = double.tryParse(subtotalCtrl.text) ?? 0.0;
                      final gst = double.tryParse(gstCtrl.text) ?? 0.0;
                      final tr = double.tryParse(transportCtrl.text) ?? 0.0;
                      final total = sub + gst + tr;
                      final days = int.tryParse(daysCtrl.text) ?? 3;

                      Navigator.pop(ctx);
                      try {
                        await _api.submitQuotation(
                          requestId: widget.requestId,
                          supplierId: selectedSupId!,
                          subtotal: sub,
                          gstAmount: gst,
                          transportationCost: tr,
                          totalAmount: total,
                          deliveryTimelineDays: days,
                          validityDate: validityCtrl.text.trim(),
                          termsAndConditions: termsCtrl.text.trim(),
                          items: [
                            QuotationItem(
                              materialName: "Procurement Items Bundle",
                              quantity: 1.0,
                              unit: "lot",
                              unitPrice: sub,
                              gstRate: 18.0,
                              totalPrice: total,
                            ),
                          ],
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Quotation added successfully!"),
                            backgroundColor: AppColors.success,
                          ),
                        );
                        _loadQuotations();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("Error: $e"),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
                    child: const Text("Submit Quotation"),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Find lowest total quotation
    double lowestAmount = double.infinity;
    if (_quotations.isNotEmpty) {
      for (final q in _quotations) {
        if (q.totalAmount < lowestAmount) {
          lowestAmount = q.totalAmount;
        }
      }
    }

    final user = _api.currentUser;
    final canRecommend = user?.role == 'admin' || user?.role == 'purchase_team';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          "Stage 3: Quotation Comparison",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: ElevatedButton.icon(
          onPressed: _openSubmitQuotationModal,
          icon: const Icon(Icons.add),
          label: const Text("Add / Receive Supplier Quotation"),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(child: Text(_errorMessage!))
          : _quotations.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.compare_arrows,
                      size: 48,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "No supplier quotations received yet for this request.",
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _openSubmitQuotationModal,
                      icon: const Icon(Icons.add),
                      label: const Text("Enter Quotation"),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _quotations.length,
              itemBuilder: (context, idx) {
                final q = _quotations[idx];
                final isLowest = q.totalAmount <= lowestAmount;

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: q.isRecommended
                          ? AppColors.success
                          : (isLowest ? AppColors.secondary : AppColors.border),
                      width: q.isRecommended || isLowest ? 2 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                q.supplier?.companyName ??
                                    "Supplier #${q.supplierId}",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isLowest)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  "LOWEST BID",
                                  style: TextStyle(
                                    color: Colors.amber.shade900,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            if (q.isRecommended) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  "RECOMMENDED",
                                  style: TextStyle(
                                    color: AppColors.success,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Pricing Grid
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              _buildPriceRow(
                                "Subtotal:",
                                "₹${q.subtotal.toStringAsFixed(2)}",
                              ),
                              _buildPriceRow(
                                "GST Amount:",
                                "₹${q.gstAmount.toStringAsFixed(2)}",
                              ),
                              _buildPriceRow(
                                "Freight & Transport:",
                                "₹${q.transportationCost.toStringAsFixed(2)}",
                              ),
                              const Divider(height: 12),
                              _buildPriceRow(
                                "TOTAL PAYABLE:",
                                "₹${q.totalAmount.toStringAsFixed(2)}",
                                isBold: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                "Delivery Timeline: ${q.deliveryTimelineDays} Days",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                "Valid till: ${q.validityDate}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),

                        if (q.recommendationReason != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              "Justification: ${q.recommendationReason!}",
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF065F46),
                              ),
                            ),
                          ),
                        ],

                        if (canRecommend && !q.isRecommended) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _openRecommendationDialog(q),
                              icon: const Icon(
                                Icons.thumb_up_alt_outlined,
                                size: 16,
                              ),
                              label: const Text(
                                "Recommend This Supplier to Owner",
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildPriceRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              color: isBold ? AppColors.primary : AppColors.textPrimary,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
