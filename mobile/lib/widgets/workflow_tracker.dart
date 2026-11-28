import 'package:flutter/material.dart';
import '../constants/api_constants.dart';

class WorkflowTracker extends StatelessWidget {
  final String currentStage;
  final bool isCompleted;
  final bool isRejected;

  const WorkflowTracker({
    Key? key,
    required this.currentStage,
    this.isCompleted = false,
    this.isRejected = false,
  }) : super(key: key);

  static const List<Map<String, String>> workflowSteps = [
    {
      "step": "1",
      "stageKey": WorkflowStages.stage1,
      "title": "Start",
      "subtitle": "Procurement requirement lifecycle initiated.",
      "role": "On-site Team",
    },
    {
      "step": "2",
      "stageKey": WorkflowStages.stage2,
      "title": "On-site Team (2–3 Members)",
      "subtitle": "On-site team identifies materials required at site.",
      "role": "On-site Team",
    },
    {
      "step": "3",
      "stageKey": WorkflowStages.stage3,
      "title": "Collect On-site Material Requirements",
      "subtitle": "Collect all required material information and intended usage.",
      "role": "On-site Team",
    },
    {
      "step": "4",
      "stageKey": WorkflowStages.stage4,
      "title": "Prepare Material List",
      "subtitle": "Material list prepared with name, qty, unit, usage, specs & photos.",
      "role": "On-site Team",
    },
    {
      "step": "5",
      "stageKey": WorkflowStages.stage5,
      "title": "Send Material Request to Purchase Team",
      "subtitle": "On-site team formally submits material request to purchase team.",
      "role": "On-site Team",
    },
    {
      "step": "6",
      "stageKey": WorkflowStages.stage6,
      "title": "Purchase Team Verifies Material Request",
      "subtitle": "Purchase team reviews quantities, specifications and approves request.",
      "role": "Purchase Team",
    },
    {
      "step": "7",
      "stageKey": WorkflowStages.stage7,
      "title": "Send Material List to Sellers",
      "subtitle": "Purchase team shares verified material list with sellers for bidding.",
      "role": "Purchase Team",
    },
    {
      "step": "8",
      "stageKey": WorkflowStages.stage8,
      "title": "Sellers Submit Quotations",
      "subtitle": "Sellers submit itemized quotations with GST, transportation & timeline.",
      "role": "Seller",
    },
    {
      "step": "9",
      "stageKey": WorkflowStages.stage9,
      "title": "Purchase Team Compares Quotations",
      "subtitle": "Side-by-side comparison matrix and purchase recommendation.",
      "role": "Purchase Team",
    },
    {
      "step": "10",
      "stageKey": WorkflowStages.stage10,
      "title": "Owner / Supervisor Reviews Quotation",
      "subtitle": "Owner / Supervisor reviews quotation comparison and provides supervision.",
      "role": "Owner / Supervisor",
    },
    {
      "step": "11",
      "stageKey": WorkflowStages.stage11,
      "title": "Finalize Selected Seller",
      "subtitle": "Record the selected seller finalized after quotation supervision.",
      "role": "Purchase Team",
    },
    {
      "step": "12",
      "stageKey": WorkflowStages.stage12,
      "title": "Purchase Team Issues Purchase Order",
      "subtitle": "Formal Purchase Order generated and issued with PDF document.",
      "role": "Purchase Team",
    },
    {
      "step": "13",
      "stageKey": WorkflowStages.stage13,
      "title": "Seller Supplies Materials",
      "subtitle": "Seller dispatches materials with delivery challan and transport details.",
      "role": "Seller",
    },
    {
      "step": "14",
      "stageKey": WorkflowStages.stage14,
      "title": "On-site Team Checks Delivered Materials",
      "subtitle": "On-site team checks delivered materials, condition, received & missing counts.",
      "role": "On-site Team",
    },
    {
      "step": "15",
      "stageKey": WorkflowStages.stage15,
      "title": "Compare Materials with Original Requirements",
      "subtitle": "Compare requested vs PO vs delivered vs accepted vs damaged with discrepancies.",
      "role": "On-site Team & Purchase",
    },
    {
      "step": "16",
      "stageKey": WorkflowStages.stage16,
      "title": "Site Engineer Sends Check Details",
      "subtitle": "Site engineer submits inspection check details and photos to purchase team.",
      "role": "Site Engineer / On-Site",
    },
    {
      "step": "17",
      "stageKey": WorkflowStages.stage17,
      "title": "Purchase Team Confirms Material Details",
      "subtitle": "Purchase team reviews and confirms the submitted material details.",
      "role": "Purchase Team",
    },
    {
      "step": "18",
      "stageKey": WorkflowStages.stage18,
      "title": "Process Complete",
      "subtitle": "Procurement process successfully completed and full history archived.",
      "role": "Process Complete",
    },
  ];

  @override
  Widget build(BuildContext context) {
    final currentStepNumber = WorkflowStages.getStageStep(currentStage);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A), // Dark elegant background like the reference image
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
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
              const Text(
                "Procurement workflow at a glance",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.2,
                ),
              ),
              if (isCompleted)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.success, width: 1),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle, color: AppColors.success, size: 12),
                      SizedBox(width: 4),
                      Text("COMPLETED", style: TextStyle(color: AppColors.success, fontSize: 10, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )
              else if (isRejected)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.error, width: 1),
                  ),
                  child: const Text("REJECTED", style: TextStyle(color: AppColors.error, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: workflowSteps.length,
            itemBuilder: (context, index) {
              final item = workflowSteps[index];
              final stepNum = index + 1;
              final isDone = isCompleted || currentStepNumber > stepNum;
              final isCurrent = !isCompleted && !isRejected && currentStepNumber == stepNum;
              final isLast = index == workflowSteps.length - 1;

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Step number & vertical connecting line
                    SizedBox(
                      width: 32,
                      child: Column(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDone
                                  ? AppColors.success
                                  : (isCurrent
                                      ? AppColors.primaryLight
                                      : const Color(0xFF1E293B)),
                              border: Border.all(
                                color: isCurrent
                                    ? Colors.white
                                    : (isDone ? AppColors.success : const Color(0xFF475569)),
                                width: isCurrent ? 2 : 1,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: isDone
                                ? const Icon(Icons.check, size: 13, color: Colors.white)
                                : Text(
                                    item["step"]!,
                                    style: TextStyle(
                                      color: isCurrent ? Colors.white : const Color(0xFF94A3B8),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                color: isDone
                                    ? AppColors.success.withOpacity(0.6)
                                    : const Color(0xFF334155),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Content details
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: isLast ? 0 : 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item["title"]!,
                                    style: TextStyle(
                                      color: isCurrent
                                          ? Colors.white
                                          : (isDone ? const Color(0xFFE2E8F0) : const Color(0xFF94A3B8)),
                                      fontSize: 13.5,
                                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (isCurrent) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryLight.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      "IN PROGRESS",
                                      style: TextStyle(
                                        color: AppColors.primaryLight,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item["subtitle"]!,
                              style: TextStyle(
                                color: isCurrent
                                    ? const Color(0xFFCBD5E1)
                                    : const Color(0xFF64748B),
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
