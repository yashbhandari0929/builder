import 'package:flutter/material.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/offline_sync_service.dart';
import '../widgets/stage_badge.dart';
import 'create_request_screen.dart';
import 'request_detail_screen.dart';

class RequestsListScreen extends StatefulWidget {
  final String? initialStageFilter;

  const RequestsListScreen({Key? key, this.initialStageFilter})
    : super(key: key);

  @override
  State<RequestsListScreen> createState() => _RequestsListScreenState();
}

class _RequestsListScreenState extends State<RequestsListScreen> {
  final ApiService _api = ApiService();
  List<ProcurementRequest> _allRequests = [];
  List<ProcurementRequest> _filteredRequests = [];
  List<QueuedOfflineRequest> _offlineQueue = [];
  bool _isLoading = true;
  String? _errorMessage;

  String? _selectedStage;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedStage = widget.initialStageFilter;
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Check offline queue
    try {
      final queue = await OfflineSyncService().getPendingQueue();
      if (mounted) {
        setState(() => _offlineQueue = queue.where((q) => q.syncStatus != 'SYNCED').toList());
      }
    } catch (_) {}

    try {
      final reqs = await _api.getRequests();
      // Cache for offline reading
      await OfflineSyncService().cacheRequests(reqs);

      if (mounted) {
        setState(() {
          _allRequests = reqs;
          _filterRequests();
          _isLoading = false;
        });
      }
    } catch (e) {
      // Offline fallback: load cached requests
      final cached = await OfflineSyncService().getCachedRequests();
      if (mounted) {
        if (cached.isNotEmpty) {
          setState(() {
            _allRequests = cached;
            _filterRequests();
            _isLoading = false;
            _errorMessage = null;
          });
        } else {
          setState(() {
            _errorMessage = e.toString();
            _isLoading = false;
          });
        }
      }
    }
  }

  void _filterRequests() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredRequests = _allRequests.where((r) {
        final matchesStage =
            _selectedStage == null || r.currentStage == _selectedStage;
        final matchesSearch =
            query.isEmpty ||
            r.requestNumber.toLowerCase().contains(query) ||
            r.siteLocation.toLowerCase().contains(query) ||
            r.intendedUsage.toLowerCase().contains(query) ||
            (r.projectName ?? '').toLowerCase().contains(query);
        return matchesStage && matchesSearch;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = _api.currentUser;
    final canCreate = user?.role == 'admin' || user?.role == 'onsite_team' || user?.role == 'site_engineer';
    final isVendor = user?.role == 'seller';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          isVendor ? "My Material Request Invitations" : "Procurement Requests",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Refresh",
            onPressed: _loadRequests,
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_circle, size: 22),
              label: const Text(
                "+ CREATE NEW MATERIAL REQUEST",
                style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              onPressed: () async {
                final created = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CreateRequestScreen(),
                  ),
                );
                if (created == true) {
                  _loadRequests();
                }
              },
            )
          : null,
      body: Column(
        children: [
          // Search & Filter header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: Column(
              children: [
                // Search bar
                TextField(
                  controller: _searchController,
                  onChanged: (_) => _filterRequests(),
                  decoration: InputDecoration(
                    hintText: "Search by REQ#, Project, Site...",
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _filterRequests();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Stage Horizontal Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip("All Stages", null),
                      _buildFilterChip(
                        "1. Req Collection",
                        WorkflowStages.stage1,
                      ),
                      _buildFilterChip(
                        "2. Verification",
                        WorkflowStages.stage2,
                      ),
                      _buildFilterChip("3. Quotations", WorkflowStages.stage3),
                      _buildFilterChip(
                        "4. Owner Approval",
                        WorkflowStages.stage4,
                      ),
                      _buildFilterChip(
                        "5. Purchase Order",
                        WorkflowStages.stage5,
                      ),
                      _buildFilterChip(
                        "6. Site Inspection",
                        WorkflowStages.stage6,
                      ),
                      _buildFilterChip(
                        "7. Final Confirmation",
                        WorkflowStages.stage7,
                      ),
                      _buildFilterChip("Completed", WorkflowStages.completed),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Offline Pending Sync Banner (if any items queued locally)
          if (_offlineQueue.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.cloud_upload_outlined, color: Colors.amber.shade800, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "${_offlineQueue.length} Request(s) Saved Locally (Pending Sync)",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.amber.shade900),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () async {
                          final count = await OfflineSyncService().syncPendingQueue();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text("Auto-synced $count request(s) to server!"), backgroundColor: AppColors.success),
                            );
                            _loadRequests();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade800,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text("Sync Now", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "These requirements were created offline and will automatically upload once online.",
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
          ],

          // Requests List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 40,
                          color: AppColors.error,
                        ),
                        const SizedBox(height: 8),
                        Text(_errorMessage!),
                        ElevatedButton(
                          onPressed: _loadRequests,
                          child: const Text("Retry"),
                        ),
                      ],
                    ),
                  )
                : _filteredRequests.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 64,
                            color: Colors.grey.shade300,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            "No procurement requests match your filter.",
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          if (canCreate) ...[
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const CreateRequestScreen(),
                                ),
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text("Raise First Material Request"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredRequests.length,
                    itemBuilder: (context, index) {
                      final req = _filteredRequests[index];
                      return _buildRequestCard(req);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String? stageKey) {
    final isSelected = _selectedStage == stageKey;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        selected: isSelected,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : AppColors.textPrimary,
        ),
        backgroundColor: const Color(0xFFF1F5F9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
        onSelected: (_) {
          setState(() {
            _selectedStage = stageKey;
            _filterRequests();
          });
        },
      ),
    );
  }

  Widget _buildRequestCard(ProcurementRequest req) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RequestDetailScreen(requestId: req.id),
            ),
          );
          _loadRequests();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: REQ# & Priority & Stage Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryDark,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            req.requestNumber,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        PriorityBadge(priority: req.priority),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: StageBadge(stage: req.currentStage),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Project & Location
              Text(
                req.projectName ?? "Project Site",
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      req.siteLocation,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Intended Usage
              Text(
                req.intendedUsage,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF334155),
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 10),

              // Footer: Items count, Delivery Date & Created Date
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            "Required: ${req.requiredDeliveryDate}",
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
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (req.files.isNotEmpty) ...[
                        const Icon(
                          Icons.attach_file,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        Text(
                          "${req.files.length} ",
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                      const Icon(
                        Icons.arrow_forward_ios,
                        size: 11,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
