import 'package:flutter/material.dart';
import '../constants/api_constants.dart';

class PriorityBadge extends StatelessWidget {
  final String priority;
  const PriorityBadge({Key? key, required this.priority}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (priority.toLowerCase()) {
      case 'urgent':
        bg = AppColors.error.withOpacity(0.12);
        fg = AppColors.error;
        break;
      case 'high':
        bg = AppColors.secondary.withOpacity(0.12);
        fg = AppColors.secondary;
        break;
      case 'medium':
        bg = AppColors.info.withOpacity(0.12);
        fg = AppColors.info;
        break;
      default:
        bg = const Color(0xFFE2E8F0);
        fg = const Color(0xFF64748B);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withOpacity(0.3), width: 1),
      ),
      child: Text(
        priority.toUpperCase(),
        style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class StageBadge extends StatelessWidget {
  final String stage;
  const StageBadge({Key? key, required this.stage}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label;

    switch (stage) {
      case WorkflowStages.stage1:
        bg = Colors.blue.withOpacity(0.1);
        fg = Colors.blue.shade700;
        label = "Stage 1: Start";
        break;
      case WorkflowStages.stage2:
        bg = Colors.indigo.withOpacity(0.1);
        fg = Colors.indigo.shade700;
        label = "Stage 2: On-site Team";
        break;
      case WorkflowStages.stage3:
        bg = Colors.orange.withOpacity(0.1);
        fg = Colors.orange.shade800;
        label = "Stage 3: Requirements";
        break;
      case WorkflowStages.stage4:
        bg = Colors.purple.withOpacity(0.1);
        fg = Colors.purple.shade700;
        label = "Stage 4: Material List";
        break;
      case WorkflowStages.stage5:
        bg = Colors.teal.withOpacity(0.1);
        fg = Colors.teal.shade800;
        label = "Stage 5: Send to Purchase";
        break;
      case WorkflowStages.stage6:
        bg = Colors.deepOrange.withOpacity(0.1);
        fg = Colors.deepOrange.shade700;
        label = "Stage 6: Verification";
        break;
      case WorkflowStages.stage7:
        bg = Colors.cyan.withOpacity(0.1);
        fg = Colors.cyan.shade800;
        label = "Stage 7: Send to Sellers";
        break;
      case WorkflowStages.stage8:
        bg = Colors.amber.withOpacity(0.1);
        fg = Colors.amber.shade900;
        label = "Stage 8: Sellers Submit Quotes";
        break;
      case WorkflowStages.stage9:
        bg = Colors.deepOrange.withOpacity(0.1);
        fg = Colors.deepOrange.shade800;
        label = "Stage 9: Quotation Comparison";
        break;
      case WorkflowStages.stage10:
        bg = Colors.purple.withOpacity(0.1);
        fg = Colors.purple.shade800;
        label = "Stage 10: Owner Review";
        break;
      case WorkflowStages.stage11:
        bg = Colors.indigo.withOpacity(0.1);
        fg = Colors.indigo.shade800;
        label = "Stage 11: Finalize Seller";
        break;
      case WorkflowStages.stage12:
        bg = Colors.teal.withOpacity(0.1);
        fg = Colors.teal.shade800;
        label = "Stage 12: Issue PO";
        break;
      case WorkflowStages.stage13:
        bg = Colors.amber.withOpacity(0.1);
        fg = Colors.amber.shade900;
        label = "Stage 13: Supply Materials";
        break;
      case WorkflowStages.stage14:
        bg = Colors.blue.withOpacity(0.1);
        fg = Colors.blue.shade800;
        label = "Stage 14: Check Delivery";
        break;
      case WorkflowStages.stage15:
        bg = Colors.brown.withOpacity(0.1);
        fg = Colors.brown.shade800;
        label = "Stage 15: Discrepancy Matrix";
        break;
      case WorkflowStages.stage16:
        bg = Colors.cyan.withOpacity(0.1);
        fg = Colors.cyan.shade800;
        label = "Stage 16: Send Check Details";
        break;
      case WorkflowStages.stage17:
        bg = Colors.teal.withOpacity(0.1);
        fg = Colors.teal.shade700;
        label = "Stage 17: Confirm Details";
        break;
      case WorkflowStages.stage18:
        bg = AppColors.success.withOpacity(0.1);
        fg = AppColors.success;
        label = "Stage 18: Complete";
        break;
      case WorkflowStages.rejected:
        bg = AppColors.error.withOpacity(0.1);
        fg = AppColors.error;
        label = "Rejected";
        break;
      default:
        bg = Colors.grey.withOpacity(0.1);
        fg = Colors.grey.shade700;
        label = stage;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
