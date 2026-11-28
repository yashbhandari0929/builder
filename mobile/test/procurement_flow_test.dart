import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/constants/api_constants.dart';
import 'package:mobile/models/models.dart';
import 'package:mobile/widgets/workflow_tracker.dart';
import 'package:mobile/widgets/stage_badge.dart';
import 'package:mobile/services/offline_sync_service.dart';

void main() {
  group('18-Stage Workflow Step Logic Tests', () {
    test('WorkflowStages maps correct steps 1 to 18', () {
      expect(WorkflowStages.getStageStep(WorkflowStages.stage1), 1);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage2), 2);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage3), 3);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage4), 4);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage5), 5);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage6), 6);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage7), 7);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage8), 8);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage9), 9);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage10), 10);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage11), 11);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage12), 12);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage13), 13);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage14), 14);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage15), 15);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage16), 16);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage17), 17);
      expect(WorkflowStages.getStageStep(WorkflowStages.stage18), 18);
    });

    test('Responsible roles correctly mapped to 18-stage flowchart', () {
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage1), contains("On-site Team"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage6), contains("Purchase Team"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage8), contains("Seller"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage10), contains("Owner"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage12), contains("Purchase Team"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage13), contains("Seller"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage14), contains("On-site Team"));
      expect(WorkflowStages.getResponsibleRole(WorkflowStages.stage17), contains("Purchase Team"));
    });
  });

  group('Data Model Parsing Tests', () {
    test('ProcurementRequest json serialization and parsing', () {
      final json = {
        'id': 101,
        'request_number': 'REQ-2026-9999',
        'project_id': 1,
        'site_location': 'Tower A Piling',
        'priority': 'urgent',
        'intended_usage': 'Deep pile casting',
        'required_delivery_date': '2026-12-25',
        'description': 'Urgent batch',
        'current_stage': '9_PURCHASE_COMPARES_QUOTATIONS',
        'status': 'Comparing Quotations',
        'is_draft': false,
        'created_by_id': 2,
        'project_name': 'Skyline Towers',
        'items': [
          {
            'material_name': 'OPC 53 Cement',
            'quantity': 200,
            'unit': 'bags',
            'specifications': 'IS 269',
          }
        ],
        'files': [],
      };

      final req = ProcurementRequest.fromJson(json);
      expect(req.id, 101);
      expect(req.requestNumber, 'REQ-2026-9999');
      expect(req.priority, 'urgent');
      expect(req.items.length, 1);
      expect(req.items.first.materialName, 'OPC 53 Cement');
      expect(req.items.first.quantity, 200.0);
    });

    test('InspectionItem with Stage 15 discrepancy fields', () {
      final item = InspectionItem(
        materialName: 'TMT Steel Fe 550D',
        acceptedQty: 8,
        unit: 'tons',
        conditionStatus: 'damaged',
        requestedQty: 10,
        poQty: 10,
        deliveredQty: 9,
        missingQty: 1,
        damagedQty: 1,
        specDifferences: 'Minor surface rust',
      );

      expect(item.missingQty, 1);
      expect(item.damagedQty, 1);
      expect(item.specDifferences, 'Minor surface rust');
      final map = item.toJson();
      expect(map['missing_qty'], 1);
      expect(map['damaged_qty'], 1);
    });
  });

  group('Visual Workflow Widgets Tests', () {
    testWidgets('WorkflowTracker renders 18 stages from reference diagram', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkflowTracker(
                currentStage: WorkflowStages.stage9,
              ),
            ),
          ),
        ),
      );

      expect(find.text("Procurement workflow at a glance"), findsOneWidget);
      expect(find.text("Start"), findsOneWidget);
      expect(find.text("Purchase Team Compares Quotations"), findsOneWidget);
      expect(find.text("Process Complete"), findsOneWidget);
      expect(find.text("IN PROGRESS"), findsOneWidget);
    });

    testWidgets('PriorityBadge and StageBadge render proper styling', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PriorityBadge(priority: 'urgent'),
                StageBadge(stage: WorkflowStages.stage12),
              ],
            ),
          ),
        ),
      );

      expect(find.text("URGENT"), findsOneWidget);
      expect(find.text("Stage 12: Issue PO"), findsOneWidget);
    });
  });

  group('Offline Storage & Local Queue Tests', () {
    test('QueuedOfflineRequest serialization and deserialization', () {
      final req = QueuedOfflineRequest(
        localId: 'OFFLINE-123456789',
        projectId: 1,
        siteLocation: 'Tower C Casting',
        priority: 'urgent',
        intendedUsage: 'High-grade columns',
        requiredDeliveryDate: '2026-12-05',
        description: 'Offline created request',
        isDraft: false,
        items: [
          {
            'material_name': 'OPC 53 Cement',
            'category': 'Cement & Steel',
            'quantity': 250.0,
            'unit': 'bags',
            'specifications': 'IS 269:2015',
            'remarks': 'Store in dry place',
          }
        ],
        localFilePaths: [],
        createdAt: DateTime(2026, 11, 28, 14, 0),
        syncStatus: 'PENDING_SYNC',
      );

      final json = req.toJson();
      expect(json['local_id'], 'OFFLINE-123456789');
      expect(json['priority'], 'urgent');
      expect(json['sync_status'], 'PENDING_SYNC');
      expect((json['items'] as List).length, 1);

      final parsed = QueuedOfflineRequest.fromJson(json);
      expect(parsed.localId, req.localId);
      expect(parsed.siteLocation, req.siteLocation);
      expect(parsed.priority, req.priority);
      expect(parsed.syncStatus, 'PENDING_SYNC');
      expect(parsed.items.first['material_name'], 'OPC 53 Cement');
      expect(parsed.items.first['quantity'], 250.0);
    });
  });
}
