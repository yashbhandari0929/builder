import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/stat_card.dart';
import '../widgets/offline_status_bar.dart';
import '../services/offline_sync_service.dart';
import 'owner_timeline_screen.dart';
import 'create_request_screen.dart';

class DashboardScreen extends StatefulWidget {
  final Function(int) onNavigateTab;
  final Function(String?) onOpenRequestsWithFilter;

  const DashboardScreen({
    Key? key,
    required this.onNavigateTab,
    required this.onOpenRequestsWithFilter,
  }) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final ApiService _api = ApiService();
  DashboardStats? _stats;
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription? _eventSub;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _eventSub = _api.realTimeEvents.stream.listen((_) {
      if (mounted) _loadStats();
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }


  Future<void> _loadStats() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final s = await _api.getDashboardStats();
      if (mounted) {
        setState(() {
          _stats = s;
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

  final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  @override
  Widget build(BuildContext context) {
    final user = _api.currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "PROCURETRACK",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
            ),
            Text(
              user != null ? "${user.fullName} (${user.role.toUpperCase()})" : "Executive Portal",
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Refresh Data",
            onPressed: _loadStats,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.cloud_off, size: 48, color: AppColors.error),
                              const SizedBox(height: 12),
                              Text(_errorMessage!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _loadStats,
                                icon: const Icon(Icons.refresh),
                                label: const Text("Retry Connection"),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadStats,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Welcome Banner with Quick Actions
                              _buildWelcomeBanner(user),
                              const SizedBox(height: 18),

                              // Dedicated Site Engineer Material Center & Request Creation
                              if (user?.role == 'onsite_team' || user?.role == 'admin' || user?.role == 'site_engineer') ...[
                                _buildSiteEngineerDashboard(user),
                                const SizedBox(height: 18),
                              ],

                              // Dedicated Vendor Portal Action Banner
                              if (user?.role == 'seller') ...[
                                _buildVendorActionBanner(),
                                const SizedBox(height: 18),
                              ],

                              // Dedicated Purchase Team Action Banner
                              if (user?.role == 'purchase_team' || user?.role == 'admin') ...[
                                _buildPurchaseTeamActionBanner(),
                                const SizedBox(height: 18),
                              ],

                              // Key Financial Spend Card
                              _buildExpenditureCard(),
                              const SizedBox(height: 18),

                              // Owner-Only Delay Monitoring & Bottlenecks Shortcut
                              if (user?.role == 'owner_supervisor' || user?.role == 'admin') ...[
                                _buildOwnerDelayMonitorCard(),
                                const SizedBox(height: 18),
                              ],

                              // 7-Stage Workflow Pipeline Cards
                              const Text(
                                "Procurement Workflow Status",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 12),
                              _buildPipelineGrid(),
                              const SizedBox(height: 22),

                              // Project-wise Expenditure Breakdown
                              const Text(
                                "Project Expenditure Breakdown",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 10),
                              _buildProjectSpendList(),
                              const SizedBox(height: 22),

                              // Verified Suppliers List Shortcut
                              const Text(
                                "Quick System Navigation",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 10),
                              _buildQuickNavigation(),
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeBanner(User? user) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Welcome back, ${user?.fullName.split(' ').first ?? 'User'}",
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      "7-Stage End-to-End Construction Procurement",
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.corporate_fare, color: Colors.white, size: 28),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Action button
          ElevatedButton.icon(
            onPressed: () => widget.onOpenRequestsWithFilter(null),
            icon: const Icon(Icons.view_list, size: 16),
            label: const Text("View All Procurement Requests"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryDark,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenditureCard() {
    final totalSpend = _stats?.totalExpenditure ?? 0.0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.secondary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.account_balance_wallet, color: AppColors.secondary, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Total Procurement Spend",
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  currencyFormat.format(totalSpend),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "From ${_stats?.purchaseOrdersIssued ?? 0} issued purchase orders",
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerDelayMonitorCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.shade700,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.hourglass_top, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Owner Audit & Bottleneck Monitor",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  "Live delay alerts, stage elapsed times & audit timelines",
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OwnerTimelineScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text("Monitor", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildPipelineGrid() {
    return LayoutBuilder(builder: (context, constraints) {
      final crossCount = constraints.maxWidth > 600 ? 4 : 2;
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: crossCount,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.45,
        children: [
          StatCard(
            title: "Total Requests",
            value: "${_stats?.totalRequests ?? 0}",
            icon: Icons.list_alt,
            color: AppColors.primary,
            onTap: () => widget.onOpenRequestsWithFilter(null),
          ),
          StatCard(
            title: "1. Req Collection",
            value: "${_stats?.awaitingVerification ?? 0}",
            icon: Icons.edit_note,
            color: Colors.blue,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage1),
          ),
          StatCard(
            title: "3. Quotations",
            value: "${_stats?.quotationsReceived ?? 0}",
            icon: Icons.compare_arrows,
            color: Colors.orange,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage3),
          ),
          StatCard(
            title: "4. Owner Approvals",
            value: "${_stats?.awaitingOwnerApproval ?? 0}",
            icon: Icons.verified_user,
            color: Colors.purple,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage4),
          ),
          StatCard(
            title: "5. POs Generated",
            value: "${_stats?.purchaseOrdersIssued ?? 0}",
            icon: Icons.receipt_long,
            color: Colors.teal,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage5),
          ),
          StatCard(
            title: "6. Site Inspection",
            value: "${_stats?.awaitingInspection ?? 0}",
            icon: Icons.fact_check,
            color: Colors.deepOrange,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage6),
          ),
          StatCard(
            title: "7. Completed",
            value: "${_stats?.completedRequests ?? 0}",
            icon: Icons.check_circle,
            color: AppColors.success,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.completed),
          ),
          StatCard(
            title: "Rejected",
            value: "${_stats?.rejectedRequests ?? 0}",
            icon: Icons.cancel,
            color: AppColors.error,
            onTap: () => widget.onOpenRequestsWithFilter(WorkflowStages.rejected),
          ),
        ],
      );
    });
  }

  Widget _buildProjectSpendList() {
    final spends = _stats?.projectExpenditure ?? [];
    if (spends.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text("No project expenditure logged yet.", style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: spends.length,
        separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.border),
        itemBuilder: (context, idx) {
          final item = spends[idx];
          final amt = (item['amount'] as num?)?.toDouble() ?? 0.0;
          return ListTile(
            dense: true,
            leading: const CircleAvatar(
              radius: 14,
              backgroundColor: Color(0xFFEFF6FF),
              child: Icon(Icons.location_city, size: 14, color: AppColors.primary),
            ),
            title: Text(item['project'] ?? 'Project', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            trailing: Text(
              currencyFormat.format(amt),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickNavigation() {
    return Row(
      children: [
        Expanded(
          child: _buildNavCard(
            "Suppliers",
            "Directory & Ratings",
            Icons.storefront,
            Colors.indigo,
            () => widget.onNavigateTab(2), // Suppliers tab
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildNavCard(
            "Settings",
            "Server & Profile",
            Icons.settings,
            Colors.teal,
            () => widget.onNavigateTab(3), // Settings tab
          ),
        ),
      ],
    );
  }

  Widget _buildNavCard(String title, String subtitle, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 10)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVendorActionBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.storefront, color: Colors.deepOrange, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Vendor Portal: Quotations & Delivery",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary),
                    ),
                    Text(
                      "View invitations, submit quotations, and dispatch orders",
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => widget.onOpenRequestsWithFilter(null),
              icon: const Icon(Icons.upload_file, size: 20),
              label: const Text(
                "VIEW MATERIAL REQUESTS & SUBMIT QUOTES",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.3),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseTeamActionBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.inventory_2, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Purchase Team Procurement Control",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary),
                    ),
                    Text(
                      "Review site requisitions, invite selected vendors, and issue POs",
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage1),
                  icon: const Icon(Icons.rate_review, size: 16),
                  label: const Text("Review Site Requests", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
                child: OutlinedButton.icon(
                  onPressed: () => widget.onOpenRequestsWithFilter(WorkflowStages.stage3),
                  icon: const Icon(Icons.compare_arrows, size: 16),
                  label: const Text("Compare Quotes", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSiteEngineerDashboard(User? user) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.engineering, color: AppColors.secondary, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Site Engineer Material Center",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary),
                    ),
                    Text(
                      "Raise & track real-time construction site requisitions",
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // High-Visibility Create Request Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateRequestScreen()),
                ).then((_) => _loadStats());
              },
              icon: const Icon(Icons.add_circle, size: 22),
              label: const Text(
                "+ CREATE NEW MATERIAL REQUEST",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 3,
              ),
            ),
          ),

          // Offline Queue Notice (if any items queued)
          ValueListenableBuilder<int>(
            valueListenable: OfflineSyncService().pendingSyncCount,
            builder: (context, count, _) {
              if (count == 0) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.cloud_upload_outlined, color: Colors.amber.shade800, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "$count request(s) queued offline (Pending Sync)",
                        style: TextStyle(color: Colors.amber.shade900, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await OfflineSyncService().syncPendingQueue();
                        _loadStats();
                      },
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                      child: const Text("Sync Now", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 16),
          const Text(
            "My Site Procurement Stages",
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),

          // Site Engineer Pipeline KPI Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.8,
            children: [
              _buildSiteKpiItem(
                title: "My Requests",
                count: _stats?.totalRequests ?? 0,
                icon: Icons.assignment_outlined,
                color: Colors.blue,
                stage: null,
              ),
              _buildSiteKpiItem(
                title: "Drafts",
                count: _stats?.pendingRequests ?? 0,
                icon: Icons.edit_note,
                color: Colors.grey.shade700,
                stage: "1_START",
              ),
              _buildSiteKpiItem(
                title: "Awaiting Verification",
                count: _stats?.awaitingVerification ?? 0,
                icon: Icons.pending_actions,
                color: Colors.amber.shade700,
                stage: "6_PURCHASE_VERIFIES_REQUEST",
              ),
              _buildSiteKpiItem(
                title: "Approved / Sourcing",
                count: _stats?.quotationsReceived ?? 0,
                icon: Icons.check_circle_outline,
                color: Colors.green,
                stage: "7_SEND_LIST_TO_SELLERS",
              ),
              _buildSiteKpiItem(
                title: "PO Issued / Transit",
                count: _stats?.purchaseOrdersIssued ?? 0,
                icon: Icons.local_shipping_outlined,
                color: Colors.purple,
                stage: "13_SELLER_SUPPLIES_MATERIALS",
              ),
              _buildSiteKpiItem(
                title: "Awaiting Inspection",
                count: _stats?.awaitingInspection ?? 0,
                icon: Icons.fact_check_outlined,
                color: Colors.teal,
                stage: "14_ONSITE_CHECKS_DELIVERY",
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSiteKpiItem({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required String? stage,
  }) {
    return InkWell(
      onTap: () => widget.onOpenRequestsWithFilter(stage),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "$count",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
