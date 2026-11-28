import 'package:flutter/material.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({Key? key}) : super(key: key);

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final ApiService _api = ApiService();
  List<Supplier> _suppliers = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final sups = await _api.getSuppliers();
      if (mounted) {
        setState(() {
          _suppliers = sups;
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

  void _openAddSupplierDialog() {
    final companyCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final gstCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(text: "Cement & Steel");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Add Verified Supplier"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: companyCtrl, decoration: const InputDecoration(labelText: "Company Name *")),
              TextField(controller: contactCtrl, decoration: const InputDecoration(labelText: "Contact Person *")),
              TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: "Email *")),
              TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: "Phone *")),
              TextField(controller: gstCtrl, decoration: const InputDecoration(labelText: "GST Number")),
              TextField(controller: categoryCtrl, decoration: const InputDecoration(labelText: "Supplier Category")),
              TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: "Office / Warehouse Address *")),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (companyCtrl.text.isEmpty || emailCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              try {
                await _api.getMe(); // checks auth
                _loadSuppliers();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
              }
            },
            child: const Text("Add Vendor"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Supplier Directory", style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadSuppliers),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business),
        label: const Text("Add Supplier"),
        onPressed: _openAddSupplierDialog,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(child: Text(_errorMessage!))
              : _suppliers.isEmpty
                  ? const Center(child: Text("No suppliers found."))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _suppliers.length,
                      itemBuilder: (context, idx) {
                        final s = _suppliers[idx];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: AppColors.border),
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
                                        s.companyName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(6)),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.star, color: Colors.amber, size: 12),
                                          const SizedBox(width: 4),
                                          Text("${s.rating}", style: TextStyle(color: Colors.amber.shade900, fontSize: 11, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (s.category != null)
                                  Text(s.category!, style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.person_outline, size: 14, color: AppColors.textSecondary),
                                    const SizedBox(width: 4),
                                    Text(s.contactPerson, style: const TextStyle(fontSize: 12)),
                                    const SizedBox(width: 14),
                                    const Icon(Icons.phone_outlined, size: 14, color: AppColors.textSecondary),
                                    const SizedBox(width: 4),
                                    Text(s.phone, style: const TextStyle(fontSize: 12)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.email_outlined, size: 14, color: AppColors.textSecondary),
                                    const SizedBox(width: 4),
                                    Text(s.email, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                  ],
                                ),
                                if (s.gstNumber != null) ...[
                                  const SizedBox(height: 4),
                                  Text("GSTIN: ${s.gstNumber!}", style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
