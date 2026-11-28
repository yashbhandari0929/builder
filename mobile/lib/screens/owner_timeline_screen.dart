import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/offline_status_bar.dart';

class OwnerTimelineScreen extends StatefulWidget {
  final int? initialRequestId;
  final String? initialRequestNumber;

  const OwnerTimelineScreen({
    super.key,
    this.initialRequestId,
    this.initialRequestNumber,
  });

  @override
  State<OwnerTimelineScreen> createState() => _OwnerTimelineScreenState();
}

class _OwnerTimelineScreenState extends State<OwnerTimelineScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _apiService = ApiService();
  StreamSubscription? _eventSub;

  // Timeline State
  bool _isLoadingTimeline = false;
  String? _timelineError;
  List<TimelineEvent> _timelineEvents = [];
  bool _milestonesOnly = false;

  // Monitoring State
  bool _isLoadingMonitoring = false;
  String? _monitoringError;
  OwnerMonitoringSummary? _monitoringSummary;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    if (widget.initialRequestId != null) {
      _loadTimeline(widget.initialRequestId!);
    } else {
      _tabController.index = 1; // Default to overview if no specific request passed
    }
    _loadMonitoring();
    _eventSub = _apiService.realTimeEvents.stream.listen((_) {
      if (mounted) {
        if (widget.initialRequestId != null) {
          _loadTimeline(widget.initialRequestId!);
        }
        _loadMonitoring();
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTimeline(int requestId) async {
    setState(() {
      _isLoadingTimeline = true;
      _timelineError = null;
    });

    try {
      final events = await _apiService.getTimeline(requestId);
      if (mounted) {
        setState(() {
          _timelineEvents = events;
          _isLoadingTimeline = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _timelineError = e.toString().replaceAll("Exception:", "").trim();
          _isLoadingTimeline = false;
        });
      }
    }
  }

  Future<void> _loadMonitoring() async {
    setState(() {
      _isLoadingMonitoring = true;
      _monitoringError = null;
    });

    try {
      final summary = await _apiService.getOwnerDelayMonitoring();
      if (mounted) {
        setState(() {
          _monitoringSummary = summary;
          _isLoadingMonitoring = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _monitoringError = e.toString().replaceAll("Exception:", "").trim();
          _isLoadingMonitoring = false;
        });
      }
    }
  }

  String _formatElapsed(int seconds) {
    if (seconds <= 0) return "< 1 min";
    final minutes = seconds ~/ 60;
    if (minutes < 60) return "$minutes min";
    final hours = minutes ~/ 60;
    final remMin = minutes % 60;
    if (hours < 24) return "${hours}h ${remMin}m";
    final days = hours ~/ 24;
    final remHours = hours % 24;
    return "${days}d ${remHours}h";
  }

  Color _getRoleColor(String role) {
    final lower = role.toLowerCase();
    if (lower.contains("owner") || lower.contains("supervisor")) return const Color(0xFF059669); // Emerald
    if (lower.contains("purchase")) return const Color(0xFF2563EB); // Royal Blue
    if (lower.contains("site") || lower.contains("engineer")) return const Color(0xFFD97706); // Amber
    if (lower.contains("vendor") || lower.contains("seller")) return const Color(0xFF7C3AED); // Purple
    return const Color(0xFF475569); // Slate
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Owner Audit & Delay Monitor",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            if (widget.initialRequestNumber != null)
              Text(
                widget.initialRequestNumber!,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
        backgroundColor: AppColors.primaryDark,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () {
              if (widget.initialRequestId != null) _loadTimeline(widget.initialRequestId!);
              _loadMonitoring();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.secondary,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(icon: Icon(Icons.history_toggle_off, size: 20), text: "Request Timeline"),
            Tab(icon: Icon(Icons.hourglass_top, size: 20), text: "Bottlenecks & Delays"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTimelineTab(),
          _buildMonitoringTab(),
        ],
      ),
    );
  }

  Widget _buildTimelineTab() {
    if (widget.initialRequestId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.folder_open, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              const Text(
                "Select a request to view its complete audit timeline.",
                style: TextStyle(color: Colors.grey, fontSize: 15),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => _tabController.animateTo(1),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                child: const Text("View Active Bottlenecks", style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoadingTimeline) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_timelineError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 40),
              const SizedBox(height: 10),
              Text(_timelineError!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => _loadTimeline(widget.initialRequestId!),
                child: const Text("Retry"),
              ),
            ],
          ),
        ),
      );
    }

    final filteredEvents = _milestonesOnly
        ? _timelineEvents.where((e) => e.isMilestone).toList()
        : _timelineEvents;

    return RefreshIndicator(
      onRefresh: () => _loadTimeline(widget.initialRequestId!),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Filter toggle
          Row(
            children: [
              FilterChip(
                label: const Text("All Actions"),
                selected: !_milestonesOnly,
                onSelected: (val) => setState(() => _milestonesOnly = false),
                selectedColor: AppColors.primaryLight.withOpacity(0.2),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text("Key Milestones Only"),
                selected: _milestonesOnly,
                onSelected: (val) => setState(() => _milestonesOnly = true),
                selectedColor: AppColors.primaryLight.withOpacity(0.2),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (filteredEvents.isEmpty)
            Container(
              padding: const EdgeInsets.all(30),
              alignment: Alignment.center,
              child: const Text(
                "No timeline events recorded yet.",
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ...List.generate(filteredEvents.length, (index) {
              final event = filteredEvents[index];
              final isLast = index == filteredEvents.length - 1;
              return _buildTimelineItem(event, isLast);
            }),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(TimelineEvent event, bool isLast) {
    final roleColor = _getRoleColor(event.actorRole);
    final formattedTime = DateFormat('dd MMM yyyy, hh:mm a').format(event.createdAt.toLocal());

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Line with Node
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: event.isMilestone ? roleColor : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: roleColor, width: 2.5),
                  ),
                  child: event.isMilestone
                      ? const Icon(Icons.check, size: 12, color: Colors.white)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: Colors.grey.shade300,
                    ),
                  ),
              ],
            ),
          ),

          // Right Card
          Expanded(
            child: Card(
              margin: const EdgeInsets.only(bottom: 16),
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top: Action Title & Role Badge
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            event.actionTitle,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: roleColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            event.actorRole,
                            style: TextStyle(
                              color: roleColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Stage Name & Actor
                    Row(
                      children: [
                        Icon(Icons.person, size: 14, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            "${event.actorName}${event.recipientRole != null ? ' → ${event.recipientRole}' : ''}",
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Details
                    if (event.details != null && event.details!.isNotEmpty) ...[
                      Text(
                        event.details!,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                      ),
                      const SizedBox(height: 6),
                    ],

                    // Document Reference Pill
                    if (event.documentRef != null && event.documentRef!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.picture_as_pdf, size: 14, color: Colors.blue),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                event.documentRef!.split('/').last,
                                style: const TextStyle(fontSize: 11, color: Colors.blue, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],

                    // Timestamp & Time In Stage
                    Divider(height: 12, color: Colors.grey.shade200),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formattedTime,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                        if (event.timeSpentSeconds > 0)
                          Text(
                            "Stage Time: ${_formatElapsed(event.timeSpentSeconds)}",
                            style: TextStyle(
                              fontSize: 11,
                              color: event.isOverdue ? Colors.red : Colors.grey.shade600,
                              fontWeight: event.isOverdue ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonitoringTab() {
    if (_isLoadingMonitoring) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_monitoringError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 40),
              const SizedBox(height: 10),
              Text(_monitoringError!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _loadMonitoring,
                child: const Text("Retry"),
              ),
            ],
          ),
        ),
      );
    }

    final summary = _monitoringSummary;
    if (summary == null) {
      return const Center(child: Text("No data available"));
    }

    return RefreshIndicator(
      onRefresh: _loadMonitoring,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Executive KPI Grid
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "ACTIVE PROCUREMENT PIPELINE",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildKpiCard("Active Requests", "${summary.totalActiveRequests}", Colors.blue.shade800),
                    const SizedBox(width: 8),
                    _buildKpiCard("Delayed / Overdue", "${summary.delayedCount}", Colors.red.shade700),
                    const SizedBox(width: 8),
                    _buildKpiCard("Awaiting Owner", "${summary.awaitingOwnerSignature}", Colors.amber.shade800),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildKpiCard("Purchase Team", "${summary.awaitingPurchaseAction}", Colors.indigo.shade700),
                    const SizedBox(width: 8),
                    _buildKpiCard("Vendor Bids", "${summary.awaitingVendorBids}", Colors.purple.shade700),
                    const SizedBox(width: 8),
                    _buildKpiCard("In-Transit / Site", "${summary.awaitingDelivery + summary.awaitingSiteInspection}", Colors.teal.shade700),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Section Title
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "BOTTLENECK & STAGE DELAYS",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              Text(
                "${summary.delays.length} tracked",
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (summary.delays.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: Text(
                  "All procurement requests are moving on schedule!",
                  style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                ),
              ),
            )
          else
            ...summary.delays.map((item) => _buildDelayCard(item)),
        ],
      ),
    );
  }

  Widget _buildKpiCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDelayCard(DelaySummaryItem item) {
    final isDelayed = item.isOverdue;
    final statusColor = isDelayed ? Colors.red : (item.elapsedHours > 20 ? Colors.amber.shade800 : Colors.green);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isDelayed ? Colors.red.shade300 : Colors.grey.shade200,
          width: isDelayed ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Request Number & Status Badge
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.requestNumber,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Location
            Row(
              children: [
                Icon(Icons.location_on, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.siteLocation,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Responsible Party & Action
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        "Responsible: ",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      Expanded(
                        child: Text(
                          item.responsibleRole,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _getRoleColor(item.responsibleRole),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Pending Action: ",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
                      ),
                      Expanded(
                        child: Text(
                          item.pendingAction,
                          style: const TextStyle(fontSize: 11, color: Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Time in Stage & Action Link
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 14, color: statusColor),
                    const SizedBox(width: 4),
                    Text(
                      "Time in stage: ${item.elapsedHours} hrs",
                      style: TextStyle(
                        fontSize: 12,
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () {
                    _loadTimeline(item.requestId);
                    _tabController.animateTo(0);
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text("View Audit Trail →", style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
