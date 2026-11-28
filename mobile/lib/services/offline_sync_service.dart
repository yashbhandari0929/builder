import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import 'api_service.dart';

class QueuedOfflineRequest {
  final String localId; // Client UUID
  final int projectId;
  final String siteLocation;
  final String priority;
  final String intendedUsage;
  final String requiredDeliveryDate;
  final String description;
  final bool isDraft;
  final List<Map<String, dynamic>> items;
  final List<String> localFilePaths;
  final DateTime createdAt;
  String syncStatus; // 'PENDING_SYNC', 'SYNCING', 'SYNCED', 'FAILED'
  String? error;

  QueuedOfflineRequest({
    required this.localId,
    required this.projectId,
    required this.siteLocation,
    required this.priority,
    required this.intendedUsage,
    required this.requiredDeliveryDate,
    required this.description,
    required this.isDraft,
    required this.items,
    required this.localFilePaths,
    required this.createdAt,
    this.syncStatus = 'PENDING_SYNC',
    this.error,
  });

  Map<String, dynamic> toJson() => {
    'local_id': localId,
    'project_id': projectId,
    'site_location': siteLocation,
    'priority': priority,
    'intended_usage': intendedUsage,
    'required_delivery_date': requiredDeliveryDate,
    'description': description,
    'is_draft': isDraft,
    'items': items,
    'local_file_paths': localFilePaths,
    'created_at': createdAt.toIso8601String(),
    'sync_status': syncStatus,
    'error': error,
  };

  factory QueuedOfflineRequest.fromJson(Map<String, dynamic> json) => QueuedOfflineRequest(
    localId: json['local_id'] ?? '',
    projectId: json['project_id'] ?? 1,
    siteLocation: json['site_location'] ?? '',
    priority: json['priority'] ?? 'medium',
    intendedUsage: json['intended_usage'] ?? '',
    requiredDeliveryDate: json['required_delivery_date'] ?? '',
    description: json['description'] ?? '',
    isDraft: json['is_draft'] ?? false,
    items: List<Map<String, dynamic>>.from(json['items'] ?? []),
    localFilePaths: List<String>.from(json['local_file_paths'] ?? []),
    createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    syncStatus: json['sync_status'] ?? 'PENDING_SYNC',
    error: json['error'],
  );
}

class OfflineSyncService {
  static final OfflineSyncService _instance = OfflineSyncService._internal();
  factory OfflineSyncService() => _instance;
  OfflineSyncService._internal();

  static const String _queueKey = 'offline_pending_requests_queue';
  static const String _cachedRequestsKey = 'offline_cached_requests';
  static const String _cachedProjectsKey = 'offline_cached_projects';
  static const String _cachedCategoriesKey = 'offline_cached_categories';
  static const String _cachedMaterialsKey = 'offline_cached_materials';

  final ValueNotifier<int> pendingSyncCount = ValueNotifier<int>(0);
  final ValueNotifier<bool> isSyncing = ValueNotifier<bool>(false);
  Timer? _autoSyncTimer;

  Future<void> init() async {
    await _updatePendingCount();
    // Background auto-sync worker every 20 seconds
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      syncPendingQueue();
    });
  }

  Future<void> _updatePendingCount() async {
    final list = await getPendingQueue();
    pendingSyncCount.value = list.where((r) => r.syncStatus == 'PENDING_SYNC' || r.syncStatus == 'FAILED').length;
  }

  // Save an offline request
  Future<QueuedOfflineRequest> saveOfflineRequest({
    required int projectId,
    required String siteLocation,
    required String priority,
    required String intendedUsage,
    required String requiredDeliveryDate,
    required String description,
    required bool isDraft,
    required List<RequestItem> items,
    List<String> localFilePaths = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final queue = await getPendingQueue();

    final localId = "OFFLINE-${DateTime.now().millisecondsSinceEpoch}";
    final req = QueuedOfflineRequest(
      localId: localId,
      projectId: projectId,
      siteLocation: siteLocation,
      priority: priority,
      intendedUsage: intendedUsage,
      requiredDeliveryDate: requiredDeliveryDate,
      description: description,
      isDraft: isDraft,
      items: items.map((i) => {
        'material_name': i.materialName,
        'category': i.category,
        'quantity': i.quantity,
        'unit': i.unit,
        'specifications': i.specifications,
        'remarks': i.remarks,
      }).toList(),
      localFilePaths: localFilePaths,
      createdAt: DateTime.now(),
      syncStatus: isDraft ? 'DRAFT_LOCAL' : 'PENDING_SYNC',
    );

    queue.add(req);
    final jsonList = queue.map((q) => q.toJson()).toList();
    await prefs.setString(_queueKey, jsonEncode(jsonList));
    await _updatePendingCount();

    // Try background sync immediately if online
    syncPendingQueue();

    return req;
  }

  Future<List<QueuedOfflineRequest>> getPendingQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List list = jsonDecode(raw);
      return list.map((item) => QueuedOfflineRequest.fromJson(item)).toList();
    } catch (_) {
      return [];
    }
  }

  // Trigger sync of all pending requests to backend
  Future<int> syncPendingQueue() async {
    if (isSyncing.value) return 0;

    final api = ApiService();
    if (!api.isOnline.value) return 0;

    final queue = await getPendingQueue();
    final pending = queue.where((r) => r.syncStatus == 'PENDING_SYNC' || r.syncStatus == 'FAILED').toList();
    if (pending.isEmpty) return 0;

    isSyncing.value = true;
    int syncedCount = 0;

    for (final item in pending) {
      try {
        item.syncStatus = 'SYNCING';

        final itemsList = item.items.map((i) => RequestItem(
          materialName: i['material_name'] ?? '',
          category: i['category'],
          quantity: (i['quantity'] as num?)?.toDouble() ?? 1.0,
          unit: i['unit'] ?? 'units',
          specifications: i['specifications'],
          remarks: i['remarks'],
        )).toList();

        final created = await api.createRequest(
          projectId: item.projectId,
          siteLocation: item.siteLocation,
          priority: item.priority,
          intendedUsage: item.intendedUsage,
          requiredDeliveryDate: item.requiredDeliveryDate,
          description: "[Offline Auto-Synced] ${item.description}",
          isDraft: item.isDraft,
          items: itemsList,
        );

        if (created.id > 0) {
          item.syncStatus = 'SYNCED';
          item.error = null;
          syncedCount++;
        }
      } catch (e) {
        item.syncStatus = 'FAILED';
        item.error = e.toString();
      }
    }

    // Filter out synced items or retain them marked as synced
    final prefs = await SharedPreferences.getInstance();
    final remaining = queue.where((r) => r.syncStatus != 'SYNCED').toList();
    await prefs.setString(_queueKey, jsonEncode(remaining.map((q) => q.toJson()).toList()));

    isSyncing.value = false;
    await _updatePendingCount();
    return syncedCount;
  }

  // Cache requests for offline reading
  Future<void> cacheRequests(List<ProcurementRequest> requests) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = requests.map((r) => r.toJson()).toList();
      await prefs.setString(_cachedRequestsKey, jsonEncode(jsonList));
    } catch (_) {}
  }

  Future<List<ProcurementRequest>> getCachedRequests() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedRequestsKey);
      if (raw == null || raw.isEmpty) return [];
      final List list = jsonDecode(raw);
      return list.map((item) => ProcurementRequest.fromJson(item)).toList();
    } catch (_) {
      return [];
    }
  }
}
