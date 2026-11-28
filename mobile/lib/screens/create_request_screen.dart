import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/offline_sync_service.dart';
import '../widgets/image_gallery_view.dart';

class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({Key? key}) : super(key: key);

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final ApiService _api = ApiService();

  List<Project> _projects = [];
  List<MaterialCategory> _categories = [];
  List<MaterialItem> _catalogMaterials = [];

  bool _isLoading = true;
  bool _isSubmitting = false;

  int? _selectedProjectId;
  String _priority = "medium";
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _usageController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  // Multi-item rows
  final List<RequestItemInput> _items = [];
  final List<UploadedFile> _tempUploadedFiles = [];

  @override
  void initState() {
    super.initState();
    _dateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 7)));
    _addItemRow();
    _loadInitialData();
  }

  List<String> get _categoryOptions {
    final List<String> defaultCategories = [
      "Cement & Concrete",
      "Structural Steel",
      "Cement & Steel",
      "Masonry & Aggregates",
      "Plumbing & Sanitary",
      "Electrical & Lighting",
      "Electrical & Plumbing",
      "Paints & Finishes",
    ];
    final Set<String> allCats = {};
    if (_categories.isNotEmpty) {
      for (final c in _categories) {
        if (c.name.trim().isNotEmpty) {
          allCats.add(c.name.trim());
        }
      }
    }
    allCats.addAll(defaultCategories);
    return allCats.toList();
  }

  void _addItemRow() {
    setState(() {
      final input = RequestItemInput();
      final options = _categoryOptions;
      if (options.isNotEmpty) {
        input.category = options.first;
      }
      _items.add(input);
    });
  }

  void _removeItemRow(int index) {
    if (_items.length > 1) {
      setState(() {
        _items.removeAt(index);
      });
    }
  }

  Future<void> _loadInitialData() async {
    try {
      final prjs = await _api.getProjects();
      final cats = await _api.getCategories();
      final mats = await _api.getMaterials();
      if (mounted) {
        setState(() {
          _projects = prjs;
          _categories = cats;
          _catalogMaterials = mats;
          if (_projects.isNotEmpty) {
            _selectedProjectId = _projects.first.id;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error loading data: $e")));
      }
    }
  }

  Future<void> _submitRequest(bool isDraft) async {
    if (_selectedProjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please select a construction project")));
      return;
    }
    if (_locationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please enter site location (e.g. Tower B Floor 4)")));
      return;
    }
    if (_usageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please specify intended structural usage")));
      return;
    }

    // Validate items
    final List<RequestItem> validItems = [];
    for (int i = 0; i < _items.length; i++) {
      final input = _items[i];
      if (input.nameController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Material #${i + 1} name cannot be empty")));
        return;
      }
      final qty = double.tryParse(input.qtyController.text.trim());
      if (qty == null || qty <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Enter a valid quantity for Material #${i + 1}")));
        return;
      }
      validItems.add(RequestItem(
        materialName: input.nameController.text.trim(),
        category: input.category,
        quantity: qty,
        unit: input.unit,
        specifications: input.specsController.text.trim(),
        remarks: input.remarksController.text.trim(),
      ));
    }

    setState(() => _isSubmitting = true);

    // Attempt direct online submission first
    try {
      final created = await _api.createRequest(
        projectId: _selectedProjectId!,
        siteLocation: _locationController.text.trim(),
        priority: _priority,
        intendedUsage: _usageController.text.trim(),
        requiredDeliveryDate: _dateController.text.trim(),
        description: _descController.text.trim(),
        isDraft: isDraft,
        items: validItems,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Material Request ${created.requestNumber} submitted to Purchase Team!"),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
      return;
    } catch (networkError) {
      // If direct request failed due to no internet/connection, save offline as Pending Sync
      try {
        await OfflineSyncService().saveOfflineRequest(
          projectId: _selectedProjectId!,
          siteLocation: _locationController.text.trim(),
          priority: _priority,
          intendedUsage: _usageController.text.trim(),
          requiredDeliveryDate: _dateController.text.trim(),
          description: _descController.text.trim(),
          isDraft: isDraft,
          items: validItems,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isDraft ? "Draft saved locally." : "Network unavailable: Saved as Pending Sync; will auto-sync when connected."),
              backgroundColor: Colors.amber.shade800,
            ),
          );
          Navigator.pop(context, true);
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error submitting request: $networkError"), backgroundColor: AppColors.error),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Raise Material Requirement", style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            OutlinedButton(
              onPressed: _showPreviewDialog,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text("Preview"),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: _isSubmitting ? null : () => _submitRequest(true),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text("Save Draft"),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : () => _submitRequest(false),
                icon: _isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.send, size: 18),
                label: Text(_isSubmitting ? "Submitting..." : "SUBMIT REQUEST TO PURCHASE TEAM"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Auto-generated Request ID & Timestamp Header Card
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.secondary.withValues(alpha: 0.15),
                          child: const Icon(Icons.receipt_long, color: AppColors.secondary, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    "Request ID: REQ-${DateTime.now().year}-AUTO",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: Colors.green.shade200),
                                    ),
                                    child: Text(
                                      "Assigned on submit",
                                      style: TextStyle(fontSize: 9, color: Colors.green.shade800, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())}",
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Step 1 Guide card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.primary,
                          child: Text("1", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Stage 1: Requirement Collection\nSpecify material grade, quantity and intended usage for site verification.",
                            style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Project & Site Details Card
                  _buildSectionCard(
                    title: "Site & Project Details",
                    children: [
                      // Project Dropdown
                      const Text("Construction Project *", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        value: _projects.any((p) => p.id == _selectedProjectId)
                            ? _selectedProjectId
                            : (_projects.isNotEmpty ? _projects.first.id : null),
                        decoration: InputDecoration(
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: _projects.map((p) => DropdownMenuItem(value: p.id, child: Text("${p.name} (${p.code})"))).toList(),
                        onChanged: (val) => setState(() => _selectedProjectId = val),
                      ),
                      const SizedBox(height: 12),

                      // Site Location
                      const Text("Exact Site Location *", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _locationController,
                        decoration: InputDecoration(
                          hintText: "e.g. Tower B - 8th Floor RCC Slab Casting",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Priority & Required Date
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Priority *", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  value: _priority,
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: "low", child: Text("Low")),
                                    DropdownMenuItem(value: "medium", child: Text("Medium")),
                                    DropdownMenuItem(value: "high", child: Text("High")),
                                    DropdownMenuItem(value: "urgent", child: Text("Urgent")),
                                  ],
                                  onChanged: (val) => setState(() => _priority = val!),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Required Delivery *", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: _dateController,
                                  decoration: InputDecoration(
                                    hintText: "YYYY-MM-DD",
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Intended Structural Usage
                      const Text("Intended Structural Usage *", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _usageController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: "e.g. Heavy-duty foundation beam casting and cantilever slab reinforcement.",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Material Items List Card (Multiple materials supported)
                  _buildSectionCard(
                    title: "Required Materials List (${_items.length})",
                    trailing: TextButton.icon(
                      onPressed: _addItemRow,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text("Add Material"),
                    ),
                    children: [
                      ..._items.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final input = entry.value;
                        return _buildItemRow(idx, input);
                      }).toList(),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Photographs & Attachments Card
                  _buildSectionCard(
                    title: "Material Photographs & Specs Attachments",
                    children: [
                      ImageGalleryView(
                        files: _tempUploadedFiles,
                        entityType: "request_temp",
                        entityId: 0,
                        canUpload: true,
                        canDelete: true,
                        onFileUploaded: (f) => setState(() => _tempUploadedFiles.add(f)),
                        onFileDeleted: (id) => setState(() => _tempUploadedFiles.removeWhere((f) => f.id == id)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _buildItemRow(int index, RequestItemInput input) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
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
              Text("Item #${index + 1}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary)),
              if (_items.length > 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                  onPressed: () => _removeItemRow(index),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Catalog Autocomplete / Material Name
          Autocomplete<String>(
            optionsBuilder: (TextEditingValue textEditingValue) {
              if (textEditingValue.text.isEmpty) {
                return _catalogMaterials.map((m) => m.name).take(5);
              }
              return _catalogMaterials
                  .where((m) => m.name.toLowerCase().contains(textEditingValue.text.toLowerCase()))
                  .map((m) => m.name);
            },
            onSelected: (String selection) {
              input.nameController.text = selection;
              final match = _catalogMaterials.firstWhere((m) => m.name == selection);
              setState(() {
                input.unit = match.unit;
                input.specsController.text = match.standardSpecs ?? '';
              });
            },
            fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
              controller.text = input.nameController.text;
              return TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: (val) => input.nameController.text = val,
                decoration: InputDecoration(
                  labelText: "Material Name *",
                  hintText: "e.g. UltraTech OPC 53 Grade Cement",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          // Category selector
          DropdownButtonFormField<String>(
            value: _categoryOptions.contains(input.category)
                ? input.category
                : (_categoryOptions.isNotEmpty ? _categoryOptions.first : null),
            decoration: InputDecoration(
              labelText: "Category",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            items: _categoryOptions
                .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => input.category = val);
              }
            },
          ),
          const SizedBox(height: 10),

          // Qty & Unit
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: input.qtyController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: "Quantity *",
                    hintText: "e.g. 500",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: const [
                    "bags", "metric tons", "kg", "meters", "pieces", "litres", "sqft", "nos", "trips", "brass", "cft"
                  ].contains(input.unit.toLowerCase().trim())
                      ? input.unit.toLowerCase().trim()
                      : "bags",
                  decoration: InputDecoration(
                    labelText: "Unit *",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(value: "bags", child: Text("Bags")),
                    DropdownMenuItem(value: "metric tons", child: Text("Metric Tons (MT)")),
                    DropdownMenuItem(value: "kg", child: Text("Kg")),
                    DropdownMenuItem(value: "meters", child: Text("Meters")),
                    DropdownMenuItem(value: "pieces", child: Text("Pieces")),
                    DropdownMenuItem(value: "litres", child: Text("Litres")),
                    DropdownMenuItem(value: "sqft", child: Text("Sq Ft")),
                    DropdownMenuItem(value: "nos", child: Text("Nos")),
                    DropdownMenuItem(value: "trips", child: Text("Trips")),
                    DropdownMenuItem(value: "brass", child: Text("Brass")),
                    DropdownMenuItem(value: "cft", child: Text("CFT")),
                  ],
                  onChanged: (val) => setState(() => input.unit = val!),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Specifications
          TextField(
            controller: input.specsController,
            decoration: InputDecoration(
              labelText: "Specifications / Grade / Brand",
              hintText: "e.g. IS 269:2015 compliant, within 30 days of mfg",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
          ),
          const SizedBox(height: 10),

          // Site Remarks for Item
          TextField(
            controller: input.remarksController,
            decoration: InputDecoration(
              labelText: "Item Remarks / Notes (Optional)",
              hintText: "e.g. Test certificates mandatory at site unloader",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  void _showPreviewDialog() {
    final prjMatch = _projects.where((p) => p.id == _selectedProjectId).toList();
    final prjName = prjMatch.isNotEmpty ? prjMatch.first.name : "Not selected";

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Material Request Summary Preview",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPreviewRow("Project:", prjName),
                    _buildPreviewRow("Site Location:", _locationController.text.isEmpty ? "(Not specified)" : _locationController.text),
                    _buildPreviewRow("Priority:", _priority.toUpperCase()),
                    _buildPreviewRow("Required By:", _dateController.text),
                    _buildPreviewRow("Intended Usage:", _usageController.text.isEmpty ? "(Not specified)" : _usageController.text),
                    if (_descController.text.isNotEmpty)
                      _buildPreviewRow("Description:", _descController.text),
                    const SizedBox(height: 14),
                    Text(
                      "Materials Requested (${_items.length} items):",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    ..._items.asMap().entries.map((entry) {
                      final i = entry.key;
                      final item = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${i + 1}. ${item.nameController.text.isEmpty ? 'Unnamed' : item.nameController.text}",
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary),
                            ),
                            const SizedBox(height: 4),
                            Text("Category: ${item.category} • Qty: ${item.qtyController.text} ${item.unit}"),
                            if (item.specsController.text.isNotEmpty)
                              Text("Specs: ${item.specsController.text}", style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            if (item.remarksController.text.isNotEmpty)
                              Text("Remarks: ${item.remarksController.text}", style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Edit Form"),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _submitRequest(false);
                    },
                    icon: const Icon(Icons.send),
                    label: const Text("Confirm & Submit"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({required String title, Widget? trailing, required List<Widget> children}) {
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class RequestItemInput {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController qtyController = TextEditingController();
  final TextEditingController specsController = TextEditingController();
  final TextEditingController remarksController = TextEditingController();
  String category = "Cement & Steel";
  String unit = "bags";
}
