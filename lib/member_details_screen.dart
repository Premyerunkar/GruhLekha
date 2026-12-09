import 'package:flutter/material.dart';
import 'main.dart'; // To access AppColors

class MemberDetailsScreen extends StatelessWidget {
  const MemberDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      bottomNavigationBar: _buildBottomBar(),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBreadcrumbs(context),
                  const SizedBox(height: 24),
                  const Text('Society & Member Stats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                  const SizedBox(height: 12),
                  _buildHorizontalStats(),
                  const SizedBox(height: 24),
                  _buildActionsSection(),
                  const SizedBox(height: 24),
                  _buildMembersList(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return SizedBox(
      height: 220,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 160,
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 16, right: 16),
            decoration: const BoxDecoration(
              color: AppColors.headerDark,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Member Details',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'From Quick actions • Admin access',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.limeGreen,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.notifications_none, color: AppColors.headerDark, size: 20),
                ),
              ],
            ),
          ),
          Positioned(
            top: 110,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1B4E38), Color(0xFF123425)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.limeGreen,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.domain, color: AppColors.headerDark, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Greenview Heights CHS Ltd.',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '512 flats • Kharghar • Since 2018',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: const [
                            Text(
                              'Society Code: GVH-4821 ',
                              style: TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                            Icon(Icons.copy, color: Colors.white70, size: 12),
                          ],
                        )
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: const [
                      Text(
                        '84%',
                        style: TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        'Complete',
                        style: TextStyle(color: Colors.white70, fontSize: 10),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbs(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Row(
                children: const [
                  Text('Home', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold)),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: Colors.grey, size: 16),
                  SizedBox(width: 4),
                ],
              ),
            ),
            const Text('Member Details', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        Row(
          children: const [
            Icon(Icons.circle, color: AppColors.primaryGreen, size: 8),
            SizedBox(width: 6),
            Text('Updated just now', style: TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        )
      ],
    );
  }

  Widget _buildHorizontalStats() {
    // Horizontal layout requested by user
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _buildStatCard('Total Members', '524', '512 primary • 12 joint', Icons.people_outline, false),
          const SizedBox(width: 12),
          _buildStatCard('Member Outstanding', '₹3,42,800', '14 members overdue', Icons.warning_amber_rounded, true),
          const SizedBox(width: 12),
          _buildStatCard('Society Code', 'GVH-4821-MUM', 'Registered CHS code', Icons.copy, false),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, String subtitle, IconData icon, bool isAlert) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isAlert ? Colors.orange.shade200 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textDark)),
              Icon(icon, size: 18, color: isAlert ? Colors.orange.shade700 : AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textDark)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildActionsSection() {
    return Column(
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: 'Search by name, flat no., or phone...',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            prefixIcon: const Icon(Icons.search, color: Colors.grey),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _buildActionBtn(Icons.tune, 'Sort & Filter', isOutlined: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: _buildActionBtn(Icons.upload, 'Import', isOutlined: true),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _buildActionBtn(Icons.download, 'Export', isOutlined: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: _buildActionBtn(Icons.add, 'Add Member', isOutlined: false),
            ),
          ],
        )
      ],
    );
  }

  Widget _buildActionBtn(IconData icon, String label, {required bool isOutlined}) {
    if (isOutlined) {
      return OutlinedButton.icon(
        onPressed: () {},
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textDark,
          side: BorderSide(color: Colors.grey.shade300),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      );
    } else {
      return ElevatedButton.icon(
        onPressed: () {},
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      );
    }
  }

  Widget _buildMembersList() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Text('All Members', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                  child: const Text('524', style: TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
                )
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _buildMemberItem(
            name: 'Ramesh Kulkarni',
            flat: 'A-1204',
            type: 'Owner',
            phone: '+91 98200 41123',
            roleBadge: 'CHAIRMAN',
            badgeBg: AppColors.headerDark,
            badgeText: Colors.white,
            paymentStatus: '₹0 (Paid)',
            isOverdue: false,
            avatarUrl: 'https://i.pravatar.cc/150?img=11',
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _buildMemberItem(
            name: 'Sunita Deshmukh',
            flat: 'B-702',
            type: 'Owner',
            phone: '+91 99301 77845',
            roleBadge: 'SECRETARY',
            badgeBg: AppColors.primaryGreen,
            badgeText: Colors.white,
            paymentStatus: '₹0 (Paid)',
            isOverdue: false,
            avatarUrl: 'https://i.pravatar.cc/150?img=5',
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _buildMemberItem(
            name: 'Aarav Mehta',
            flat: 'C-301',
            type: 'Owner',
            phone: '+91 98111 20934',
            roleBadge: 'TREASURER',
            badgeBg: AppColors.primaryGreen,
            badgeText: Colors.white,
            paymentStatus: '₹8,500 Overdue',
            isOverdue: true,
            avatarUrl: 'https://i.pravatar.cc/150?img=8',
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _buildMemberItem(
            name: 'Priya Nair',
            flat: 'A-405',
            type: 'Tenant',
            phone: '+91 98450 12345',
            roleBadge: 'RESIDENT',
            badgeBg: AppColors.lightGreenSurface,
            badgeText: AppColors.primaryGreen,
            paymentStatus: '₹0 (Paid)',
            isOverdue: false,
            avatarUrl: 'https://i.pravatar.cc/150?img=9',
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _buildMemberItem(
            name: 'Rajesh Sharma',
            flat: 'D-1102',
            type: 'Owner',
            phone: '+91 97123 45678',
            roleBadge: 'COMMITTEE',
            badgeBg: Colors.orange.shade700,
            badgeText: Colors.white,
            paymentStatus: '₹12,400 Overdue',
            isOverdue: true,
            avatarUrl: 'https://i.pravatar.cc/150?img=12',
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          _buildMemberItem(
            name: 'Vikram Joshi',
            flat: 'B-1506',
            type: 'Owner',
            phone: '+91 98211 98765',
            roleBadge: 'RESIDENT',
            badgeBg: AppColors.lightGreenSurface,
            badgeText: AppColors.primaryGreen,
            paymentStatus: '₹0 (Paid)',
            isOverdue: false,
            avatarUrl: 'https://i.pravatar.cc/150?img=14',
          ),
        ],
      ),
    );
  }

  Widget _buildMemberItem({
    required String name,
    required String flat,
    required String type,
    required String phone,
    required String roleBadge,
    required Color badgeBg,
    required Color badgeText,
    required String paymentStatus,
    required bool isOverdue,
    required String avatarUrl,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 22, backgroundImage: NetworkImage(avatarUrl)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                const SizedBox(height: 2),
                Text('$flat • $type', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.phone, color: AppColors.textMuted, size: 12),
                    const SizedBox(width: 4),
                    Text(phone, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(4)),
                  child: Text(roleBadge, style: TextStyle(color: badgeText, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOverdue ? Colors.red.shade50 : AppColors.lightGreenSurface,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    paymentStatus,
                    style: TextStyle(
                      color: isOverdue ? Colors.red.shade700 : AppColors.primaryGreen,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                )
              ],
            ),
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), shape: BoxShape.circle),
                child: const Icon(Icons.edit_outlined, color: AppColors.primaryGreen, size: 16),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), shape: BoxShape.circle),
                child: const Icon(Icons.phone_outlined, color: AppColors.textDark, size: 16),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      color: AppColors.headerDark,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Showing 1-6 of 524 members', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.add, size: 20),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text('Add new member', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    SizedBox(width: 8),
                    Icon(Icons.auto_awesome, size: 16, color: Colors.white70),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
