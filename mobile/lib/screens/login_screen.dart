import 'package:flutter/material.dart';
import '../constants/api_constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;

  const LoginScreen({Key? key, required this.onLoginSuccess}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final ApiService _api = ApiService();
  String? _loggingInRole;
  final TextEditingController _serverController = TextEditingController();
  bool _showServerConfig = false;

  bool _isCheckingSystem = true;
  bool _isInitialized = true;
  int _userCount = 0;

  // First-run admin setup controllers
  final _adminOrgController = TextEditingController(
    text: "Apex Infrastructure Group",
  );
  final _adminNameController = TextEditingController();
  final _adminEmailController = TextEditingController();
  final _adminPasswordController = TextEditingController();
  final _adminPhoneController = TextEditingController();
  bool _isSettingUpAdmin = false;

  @override
  void initState() {
    super.initState();
    _serverController.text = ApiConstants.baseUrl;
    _checkSystemStatus();
  }

  Future<void> _checkSystemStatus() async {
    setState(() => _isCheckingSystem = true);
    try {
      final status = await _api.getSystemStatus();
      if (mounted) {
        setState(() {
          _isInitialized = status['is_initialized'] == true;
          _userCount = status['user_count'] ?? 0;
          _isCheckingSystem = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isCheckingSystem = false);
    }
  }

  Future<void> _handleFirstRunSetup() async {
    if (_adminEmailController.text.trim().isEmpty ||
        _adminNameController.text.trim().isEmpty ||
        _adminPasswordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please fill in Organization Name, Full Name, Work Email, and Password",
          ),
        ),
      );
      return;
    }

    setState(() => _isSettingUpAdmin = true);
    try {
      await _api.setupAdmin(
        email: _adminEmailController.text.trim(),
        fullName: _adminNameController.text.trim(),
        password: _adminPasswordController.text.trim(),
        phone: _adminPhoneController.text.trim().isNotEmpty
            ? _adminPhoneController.text.trim()
            : null,
        companyName: _adminOrgController.text.trim().isNotEmpty
            ? _adminOrgController.text.trim()
            : null,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Administrator Account Configured Successfully! System Initialized.",
            ),
            backgroundColor: AppColors.success,
          ),
        );
        widget.onLoginSuccess();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Setup Failed: $e"),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSettingUpAdmin = false);
    }
  }

  Future<void> _quickLogin(
    String roleKey,
    String email,
    String password,
  ) async {
    setState(() => _loggingInRole = roleKey);
    try {
      await _api.login(email, password, expectedRole: roleKey);
      widget.onLoginSuccess();
    } catch (e) {
      if (mounted) {
        _showConnectionFailureDialog(
          e.toString(),
          retryEmail: email,
          retryPass: password,
          retryRole: roleKey,
        );
      }
    } finally {
      if (mounted) setState(() => _loggingInRole = null);
    }
  }

  void _showConnectionFailureDialog(
    String errorMsg, {
    String? retryEmail,
    String? retryPass,
    String? retryRole,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(
              Icons.error_outline,
              color: Colors.deepOrange,
              size: 24,
            ),
            SizedBox(width: 8),
            Text(
              "Connection Alert",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          "Could not establish a connection to the server. Working in resilient offline mode.",
          style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Continue"),
          ),
        ],
      ),
    );
  }

  void _showServerConfigDialog() {
    // Disabled - zero technical backend info exposed to users
  }

  void _showRegisterMemberDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String selectedRole = "onsite_team";
    bool dialogLoading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.person_add_alt_1, color: AppColors.primary),
              SizedBox(width: 10),
              Text(
                "Add Team Member / Role",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: InputDecoration(
                    labelText: "Workflow Role",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: "onsite_team",
                      child: Text("On-site Team / Site Engineer"),
                    ),
                    DropdownMenuItem(
                      value: "purchase_team",
                      child: Text("Purchase Team / SCM"),
                    ),
                    DropdownMenuItem(
                      value: "owner_supervisor",
                      child: Text("Owner / Supervisor"),
                    ),
                    DropdownMenuItem(
                      value: "seller",
                      child: Text("Seller / Vendor Partner"),
                    ),
                  ],
                  onChanged: (val) => setDialogState(() => selectedRole = val!),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: "Full Name",
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: "Email Address",
                    prefixIcon: const Icon(Icons.email_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: "Password",
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: "Phone Number (Optional)",
                    prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: dialogLoading
                  ? null
                  : () async {
                      if (emailCtrl.text.isEmpty ||
                          passCtrl.text.isEmpty ||
                          nameCtrl.text.isEmpty)
                        return;
                      setDialogState(() => dialogLoading = true);
                      try {
                        await _api.registerUser(
                          email: emailCtrl.text.trim(),
                          fullName: nameCtrl.text.trim(),
                          password: passCtrl.text.trim(),
                          role: selectedRole,
                          phone: phoneCtrl.text.trim().isNotEmpty
                              ? phoneCtrl.text.trim()
                              : null,
                        );
                        Navigator.pop(ctx);
                        _checkSystemStatus();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              "Member ${nameCtrl.text} added! They can now sign in.",
                            ),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } catch (e) {
                        setDialogState(() => dialogLoading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("Error: $e"),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              child: dialogLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text("Create Account"),
            ),
          ],
        ),
      ),
    );
  }

  void _showCustomLoginDialog({
    String? prefillEmail,
    String? defaultRoleTitle,
    String? expectedRole,
  }) {
    final emailCtrl = TextEditingController(text: prefillEmail ?? "");
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool dialogLoading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(Icons.lock_person, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  defaultRoleTitle != null
                      ? "Sign in: $defaultRoleTitle"
                      : "Account Sign In",
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: "Work Email",
                  prefixIcon: const Icon(Icons.email_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: "Password",
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure ? Icons.visibility_off : Icons.visibility,
                      size: 20,
                    ),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: dialogLoading
                  ? null
                  : () async {
                      if (emailCtrl.text.isEmpty || passCtrl.text.isEmpty)
                        return;
                      setDialogState(() => dialogLoading = true);
                      try {
                        await _api.login(
                          emailCtrl.text.trim(),
                          passCtrl.text.trim(),
                          expectedRole: expectedRole,
                        );
                        Navigator.pop(ctx);
                        widget.onLoginSuccess();
                      } catch (e) {
                        setDialogState(() => dialogLoading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("$e"),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              child: dialogLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text("Authenticate"),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Builder Enterprise Corporate Header
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF1E3A8A,
                            ).withValues(alpha: 0.15),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "BUILDER",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Construction Material Procurement & Lifecycle Management",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // IF EMPTY DATABASE: DISPLAY FIRST-RUN SETUP FORM
                  if (!_isInitialized) ...[
                    _buildFirstRunSetupCard(),
                  ] else ...[
                    // SYSTEM IS INITIALIZED: DISPLAY STANDARD LOGIN & PORTALS
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.touch_app,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              "Select your department portal to sign in",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // 1. SITE ENGINEER
                    _buildRoleCard(
                      roleKey: "onsite_team",
                      title: "Site Engineer",
                      icon: Icons.engineering_rounded,
                      primaryColor: const Color(0xFF0284C7),
                      accentBg: const Color(0xFFF0F9FF),
                      borderHighlight: const Color(0xFFBAE6FD),
                    ),
                    const SizedBox(height: 12),

                    // 2. PURCHASE TEAM
                    _buildRoleCard(
                      roleKey: "purchase_team",
                      title: "Purchase Team",
                      icon: Icons.assignment_turned_in_rounded,
                      primaryColor: const Color(0xFF4F46E5),
                      accentBg: const Color(0xFFEEF2FF),
                      borderHighlight: const Color(0xFFC7D2FE),
                    ),
                    const SizedBox(height: 12),

                    // 3. OWNER / SUPERVISOR
                    _buildRoleCard(
                      roleKey: "owner_supervisor",
                      title: "Owner / Supervisor",
                      icon: Icons.verified_user_rounded,
                      primaryColor: const Color(0xFF7C3AED),
                      accentBg: const Color(0xFFF5F3FF),
                      borderHighlight: const Color(0xFFDDD6FE),
                    ),
                    const SizedBox(height: 12),

                    // 4. SELLER / SUPPLIER
                    _buildRoleCard(
                      roleKey: "seller",
                      title: "Seller / Supplier",
                      icon: Icons.storefront_rounded,
                      primaryColor: const Color(0xFFD97706),
                      accentBg: const Color(0xFFFFFBEB),
                      borderHighlight: const Color(0xFFFDE68A),
                    ),

                    const SizedBox(height: 20),

                    // Add Team Member / Registration
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _showRegisterMemberDialog,
                          icon: const Icon(Icons.person_add_outlined, size: 16),
                          label: const Text(
                            "Register New Team Member / Seller",
                            style: TextStyle(fontSize: 12),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: BorderSide(color: Colors.blue.shade200),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 24),

                  // SUBTLE FOOTER: ADMIN ACCESS & SERVER URL
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => _showCustomLoginDialog(
                          defaultRoleTitle: "Administrator / Existing User",
                        ),
                        icon: const Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 15,
                          color: Color(0xFF64748B),
                        ),
                        label: const Text(
                          "Direct Sign-In with Email & Password",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFirstRunSetupCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withValues(alpha: 0.08),
            blurRadius: 15,
            offset: const Offset(0, 5),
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
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.admin_panel_settings,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "First-Run System Setup",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      "Create your real Organization & Administrator Account",
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _adminOrgController,
            decoration: InputDecoration(
              labelText: "Organization / Company Name *",
              hintText: "e.g. Apex Infrastructure Group",
              prefixIcon: const Icon(Icons.business_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _adminNameController,
            decoration: InputDecoration(
              labelText: "Administrator Full Name *",
              hintText: "e.g. Rajesh Singhania",
              prefixIcon: const Icon(Icons.person_outline, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _adminEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: "Administrator Work Email *",
              hintText: "admin@company.com",
              prefixIcon: const Icon(Icons.email_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _adminPasswordController,
            obscureText: true,
            decoration: InputDecoration(
              labelText: "Secure Admin Password *",
              hintText: "Min 6 characters",
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _adminPhoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: "Phone Number (Optional)",
              prefixIcon: const Icon(Icons.phone_outlined, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _isSettingUpAdmin ? null : _handleFirstRunSetup,
              icon: _isSettingUpAdmin
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: Text(
                _isSettingUpAdmin
                    ? "Initializing Organization..."
                    : "Initialize System & Admin Account",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required String roleKey,
    required String title,
    required IconData icon,
    required Color primaryColor,
    required Color accentBg,
    required Color borderHighlight,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderHighlight, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showCustomLoginDialog(
            defaultRoleTitle: title,
            expectedRole: roleKey,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Avatar / Icon Box
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderHighlight),
                  ),
                  child: Icon(icon, color: primaryColor, size: 24),
                ),
                const SizedBox(width: 14),

                // Clean Role Title Only
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Clean Action Button
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Enter",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward, size: 13, color: Colors.white),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
