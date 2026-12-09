import 'package:flutter/material.dart';
import 'main.dart'; // To access AppColors
import 'vendor_details_screen.dart';

class AllModulesScreen extends StatelessWidget {
  const AllModulesScreen({super.key});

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
                  _buildSectionTitle('Financial Reports'),
                  const SizedBox(height: 12),
                  _buildFinancialReports(),
                  const SizedBox(height: 24),

                  _buildSectionTitle('Accounting & Registers'),
                  const SizedBox(height: 12),
                  _buildAccountingGrid(),
                  const SizedBox(height: 24),

                  _buildSectionTitle('Management & Compliance'),
                  const SizedBox(height: 12),
                  _buildComplianceList(context),
                  const SizedBox(height: 32), // Bottom padding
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
        color: AppColors.headerDark,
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
                  'All Modules',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.limeGreen,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('PRO', style: TextStyle(color: AppColors.headerDark, fontSize: 10, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    const Text('Explore all ERP features', style: TextStyle(color: Colors.white70, fontSize: 12)),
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
            child: const Icon(Icons.grid_view, color: Colors.white, size: 24),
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

  // --- Horizontal Landscape Cards for Core Financials ---
  Widget _buildFinancialReports() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _buildLandscapeCard('Balance Sheet', 'Yearly financial position', Icons.account_balance, isPrimary: true),
          const SizedBox(width: 12),
          _buildLandscapeCard('P & L Accounts', 'Income vs Expenditure', Icons.analytics, isPrimary: false),
          const SizedBox(width: 12),
          _buildLandscapeCard('Trial Balance', 'Ledger balances summary', Icons.balance, isPrimary: false),
        ],
      ),
    );
  }

  Widget _buildLandscapeCard(String title, String subtitle, IconData icon, {required bool isPrimary}) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isPrimary ? AppColors.primaryGreen : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isPrimary ? Colors.transparent : Colors.grey.shade300),
        boxShadow: isPrimary ? [BoxShadow(color: AppColors.primaryGreen.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isPrimary ? Colors.white.withOpacity(0.15) : AppColors.lightGreenSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isPrimary ? AppColors.limeGreen : AppColors.primaryGreen, size: 24),
          ),
          const SizedBox(height: 24),
          Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isPrimary ? Colors.white : AppColors.textDark)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 11, color: isPrimary ? Colors.white70 : AppColors.textMuted)),
        ],
      ),
    );
  }

  // --- Portrait Grid Cards for Registers ---
  Widget _buildAccountingGrid() {
    final registers = [
      {'title': 'Ledger Account', 'icon': Icons.menu_book},
      {'title': 'Share Capital', 'icon': Icons.pie_chart_outline},
      {'title': 'I & J Register', 'icon': Icons.collections_bookmark_outlined},
      {'title': 'Category List', 'icon': Icons.format_list_bulleted},
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.1,
      ),
      itemCount: registers.length,
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.appBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(registers[index]['icon'] as IconData, color: AppColors.primaryGreen, size: 28),
                    ),
                    const Spacer(),
                    Text(
                      registers[index]['title'] as String,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // --- List View for Compliance & People ---
  Widget _buildComplianceList(BuildContext context) {
    return Column(
      children: [
        _buildListTile('Member Outstanding', 'Track overdue society dues', Icons.warning_amber_rounded, isAlert: true),
        const SizedBox(height: 12),
        _buildListTile(
          'Vendor Details', 
          'Manage external vendors and payments', 
          Icons.storefront,
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const VendorDetailsScreen()));
          },
        ),
        const SizedBox(height: 12),
        _buildListTile('Minutes of Meeting', 'Official society meeting records', Icons.groups_outlined),
        const SizedBox(height: 12),
        _buildListTile('Audit Analysis', 'Detailed financial audit summaries', Icons.fact_check_outlined),
      ],
    );
  }

  Widget _buildListTile(String title, String subtitle, IconData icon, {bool isAlert = false, VoidCallback? onTap}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isAlert ? Colors.orange.shade200 : Colors.grey.shade200),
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
                    color: isAlert ? Colors.orange.shade50 : AppColors.lightGreenSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: isAlert ? Colors.orange.shade700 : AppColors.primaryGreen),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
