import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ApiConstants {
  // Remote Cloud Production URL configured via --dart-define=API_BASE_URL=https://...
  static const String remoteCloudUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String port = "8000";

  // Automatic base URL detection
  static String get defaultBaseUrl {
    if (remoteCloudUrl.isNotEmpty) {
      return remoteCloudUrl;
    }
    // Standard loopback for local dev and emulators
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux) {
      return "http://127.0.0.1:$port";
    }
    return "http://10.0.2.2:$port";
  }

  // Active base URL (persisted in SharedPreferences)
  static String baseUrl = defaultBaseUrl;

  static String get apiUrl => "$baseUrl/api";
  static String get uploadsUrl => "$baseUrl/static/uploads";
  static String get posUrl => "$baseUrl/static/pos";

  static String get wsUrl {
    final clean = baseUrl.replaceFirst("https://", "wss://").replaceFirst("http://", "ws://");
    return "$clean/api/ws";
  }

  // Endpoints
  static const String health = "/health";
  static const String login = "/auth/login";
  static const String me = "/auth/me";
  static const String users = "/auth/users";
  static const String projects = "/projects";
  static const String categories = "/materials/categories";
  static const String materials = "/materials";
  static const String suppliers = "/suppliers";
  static const String requests = "/requests";
  static const String purchaseOrders = "/purchase-orders";
  static const String uploads = "/uploads";
  static const String notifications = "/notifications";
  static const String registerDevice = "/notifications/register-device";
  static const String dashboard = "/dashboard/stats";
  static const String activityLogs = "/activity-logs";
  static const String backup = "/system/backup";
  static const String exportExcel = "/reports/excel";
  static const String exportCsv = "/reports/csv";
}

class AppColors {
  static const Color primary = Color(0xFF1E3A8A); // Deep Royal Slate Blue
  static const Color primaryDark = Color(0xFF0F172A); // Dark Slate
  static const Color primaryLight = Color(0xFF3B82F6); // Vibrant Blue
  static const Color secondary = Color(0xFFD97706); // Amber / Construction Accent
  static const Color secondaryLight = Color(0xFFFBBF24);
  static const Color background = Color(0xFFF8FAFC); // Light cool gray
  static const Color cardBg = Colors.white;
  static const Color surface = Color(0xFFF1F5F9);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);

  // Stage & Status Colors
  static const Color success = Color(0xFF10B981); // Emerald Green
  static const Color warning = Color(0xFFF59E0B); // Amber
  static const Color error = Color(0xFFEF4444); // Red
  static const Color info = Color(0xFF0284C7); // Sky Blue
  static const Color purple = Color(0xFF8B5CF6);
}

class WorkflowStages {
  static const String stage1 = "1_START";
  static const String stage2 = "2_ONSITE_TEAM";
  static const String stage3 = "3_COLLECT_REQUIREMENTS";
  static const String stage4 = "4_PREPARE_MATERIAL_LIST";
  static const String stage5 = "5_SEND_REQUEST_TO_PURCHASE";
  static const String stage6 = "6_PURCHASE_VERIFIES_REQUEST";
  static const String stage7 = "7_SEND_LIST_TO_SELLERS";
  static const String stage8 = "8_SELLERS_SUBMIT_QUOTATIONS";
  static const String stage9 = "9_PURCHASE_COMPARES_QUOTATIONS";
  static const String stage10 = "10_OWNER_REVIEWS_QUOTATION";
  static const String stage11 = "11_FINALIZE_SELECTED_SELLER";
  static const String stage12 = "12_PURCHASE_ISSUES_PO";
  static const String stage13 = "13_SELLER_SUPPLIES_MATERIALS";
  static const String stage14 = "14_ONSITE_CHECKS_DELIVERY";
  static const String stage15 = "15_COMPARE_WITH_ORIGINAL";
  static const String stage16 = "16_ENGINEER_SENDS_CHECK_DETAILS";
  static const String stage17 = "17_PURCHASE_CONFIRMS_DETAILS";
  static const String stage18 = "18_PROCESS_COMPLETE";
  static const String completed = "18_PROCESS_COMPLETE";
  static const String rejected = "REJECTED";

  static const List<String> allStages = [
    stage1,
    stage2,
    stage3,
    stage4,
    stage5,
    stage6,
    stage7,
    stage8,
    stage9,
    stage10,
    stage11,
    stage12,
    stage13,
    stage14,
    stage15,
    stage16,
    stage17,
    stage18,
  ];

  static String getStageTitle(String stage) {
    switch (stage) {
      case stage1:
        return "1. Start";
      case stage2:
        return "2. On-site Team (2–3 Members)";
      case stage3:
        return "3. Collect On-site Requirements";
      case stage4:
        return "4. Prepare Material List";
      case stage5:
        return "5. Send Request to Purchase Team";
      case stage6:
        return "6. Purchase Team Verifies Request";
      case stage7:
        return "7. Send Material List to Sellers";
      case stage8:
        return "8. Sellers Submit Quotations";
      case stage9:
        return "9. Purchase Team Compares Quotations";
      case stage10:
        return "10. Owner / Supervisor Reviews Quotation";
      case stage11:
        return "11. Finalize Selected Seller";
      case stage12:
        return "12. Purchase Team Issues Purchase Order";
      case stage13:
        return "13. Seller Supplies Materials";
      case stage14:
        return "14. On-site Team Checks Delivered Materials";
      case stage15:
        return "15. Compare Materials with Original Requirements";
      case stage16:
        return "16. Site Engineer Sends Check Details";
      case stage17:
        return "17. Purchase Team Confirms Material Details";
      case stage18:
        return "18. Process Complete";
      case rejected:
        return "Rejected";
      default:
        return stage;
    }
  }

  static String getResponsibleRole(String stage) {
    switch (stage) {
      case stage1:
      case stage2:
      case stage3:
      case stage4:
      case stage5:
        return "On-site Team / Site Engineer";
      case stage6:
      case stage7:
        return "Purchase Team";
      case stage8:
        return "Seller";
      case stage9:
        return "Purchase Team";
      case stage10:
        return "Owner / Supervisor";
      case stage11:
      case stage12:
        return "Purchase Team";
      case stage13:
        return "Seller";
      case stage14:
      case stage15:
      case stage16:
        return "On-site Team / Site Engineer";
      case stage17:
        return "Purchase Team";
      case stage18:
        return "Process Complete";
      default:
        return "All Stakeholders";
    }
  }

  static int getStageStep(String stage) {
    switch (stage) {
      case stage1:
        return 1;
      case stage2:
        return 2;
      case stage3:
        return 3;
      case stage4:
        return 4;
      case stage5:
        return 5;
      case stage6:
        return 6;
      case stage7:
        return 7;
      case stage8:
        return 8;
      case stage9:
        return 9;
      case stage10:
        return 10;
      case stage11:
        return 11;
      case stage12:
        return 12;
      case stage13:
        return 13;
      case stage14:
        return 14;
      case stage15:
        return 15;
      case stage16:
        return 16;
      case stage17:
        return 17;
      case stage18:
        return 18;
      default:
        return 1;
    }
  }
}
