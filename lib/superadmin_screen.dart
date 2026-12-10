import 'package:flutter/material.dart';
import 'main.dart'; // For AppColors
import 'initial_balance_screen.dart';
import 'superadmin_dashboard_screen.dart';

class SuperAdminScreen extends StatelessWidget {
  const SuperAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle('Manage'),
                  const SizedBox(height: 12),
                  _buildManageSection(context),
                  const SizedBox(height: 24),

                  _buildSectionTitle('Accounts'),
                  const SizedBox(height: 12),
                  _buildAccountsSection(context),
                  const SizedBox(height: 24),

                  _buildSectionTitle('Permissions'),
                  const SizedBox(height: 12),
                  _buildPermissionsSection(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 60, left: 16, right: 16, bottom: 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerDark, AppColors.primaryGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Super Admin',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('ROOT', style: TextStyle(color: AppColors.headerDark, fontSize: 10, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    const Text('System & Data Controls', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.admin_panel_settings, color: Colors.orange, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark),
    );
  }

  Widget _buildManageSection(BuildContext context) {
    return Column(
      children: [
        _buildListTile('Staff Directory', 'Manage internal ERP staff', Icons.badge_outlined),
        const SizedBox(height: 12),
        _buildListTile('Entry Book Logs', 'System-wide transaction history', Icons.history_edu),
        const SizedBox(height: 12),
        _buildListTile(
          'Societies Directory', 
          'Manage onboarded housing societies', 
          Icons.location_city,
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperadminDashboardScreen()));
          },
        ),
      ],
    );
  }

  Widget _buildAccountsSection(BuildContext context) {
    return Column(
      children: [
        _buildListTile(
          'Initial Balance',
          'Map Account Heads, Categories & Hierarchy',
          Icons.account_tree_outlined,
          isHighlight: true,
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const InitialBalanceScreen()));
          },
        ),
        const SizedBox(height: 12),
        _buildListTile('Account Heads List', 'Master list of all ledger heads', Icons.list_alt),
      ],
    );
  }

  Widget _buildPermissionsSection() {
    return Column(
      children: [
        _buildListTile('Branch Access Rights', 'Configure module access per branch', Icons.security),
      ],
    );
  }

  Widget _buildListTile(String title, String subtitle, IconData icon, {bool isHighlight = false, VoidCallback? onTap}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isHighlight ? AppColors.primaryGreen.withOpacity(0.5) : Colors.grey.shade200, width: isHighlight ? 1.5 : 1.0),
        boxShadow: isHighlight ? [BoxShadow(color: AppColors.primaryGreen.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))] : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap ?? () {},
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isHighlight ? AppColors.primaryGreen : AppColors.lightGreenSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: isHighlight ? Colors.white : AppColors.primaryGreen),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: isHighlight ? AppColors.primaryGreen : Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
