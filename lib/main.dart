import 'package:flutter/material.dart';
import 'society_overview_screen.dart';
import 'member_details_screen.dart';
import 'entry_book_screen.dart';
import 'all_modules_screen.dart';
import 'bank_details_screen.dart';
import 'vendor_details_screen.dart';
import 'cash_book_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

void main() {
  runApp(const GruhLekhaApp());
}

class AppColors {
  static const Color headerDark = Color(0xFF13322B);
  static const Color primaryGreen = Color(0xFF186049);
  static const Color appBackground = Color(0xFFF2F6F3);
  static const Color limeGreen = Color(0xFFD5F067);
  static const Color lightGreenSurface = Color(0xFFE8F1EC);
  static const Color textDark = Color(0xFF1A1A1A);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color dangerRed = Color(0xFFDC2626);
}

class GruhLekhaApp extends StatelessWidget {
  const GruhLekhaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GruhLekha',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.appBackground,
        primaryColor: AppColors.primaryGreen,
        splashColor: AppColors.primaryGreen.withOpacity(0.2), // Global Ripple Color
        highlightColor: AppColors.primaryGreen.withOpacity(0.1), // Global Highlight Color
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryGreen,
          surface: Colors.white,
          primary: AppColors.primaryGreen,
        ),
        fontFamily: 'Roboto', // Using default font, can be updated later
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}

class ResidentDashboard extends StatefulWidget {
  const ResidentDashboard({super.key});

  @override
  State<ResidentDashboard> createState() => _ResidentDashboardState();
}

class _ResidentDashboardState extends State<ResidentDashboard> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _currentIndex == 3
          ? const ProfileView()
          : _currentIndex == 0
              ? _buildHomeView()
              : const Center(child: Text('Module under construction', style: TextStyle(color: AppColors.textMuted, fontSize: 16))),
      floatingActionButton: Container(
        height: 64,
        width: 64,
        margin: const EdgeInsets.only(top: 30),
        child: FloatingActionButton(
          backgroundColor: AppColors.primaryGreen,
          elevation: 4,
          shape: CircleBorder(
            side: BorderSide(color: AppColors.lightGreenSurface, width: 4),
          ),
          onPressed: () {},
          child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 28),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        color: Colors.white,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_filled, 'Home', 0),
              _buildNavItem(Icons.account_balance_wallet_outlined, 'Pay', 1),
              const SizedBox(width: 40), // Space for FAB
              _buildNavItem(Icons.chat_bubble_outline, 'Chats', 2),
              _buildNavItem(Icons.person_outline, 'Profile', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeView() {
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildHeaderSection(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                _buildQuickActions(),
                const SizedBox(height: 24),
                _buildExpectedToday(),
                const SizedBox(height: 16),
                _buildInviteButton(),
                const SizedBox(height: 24),
                _buildSocietyBuzz(),
                const SizedBox(height: 24),
                _buildPromoCard(),
                const SizedBox(height: 16),
                _buildTicketStatus(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;
    return InkWell(
      onTap: () => setState(() => _currentIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isSelected ? AppColors.primaryGreen : AppColors.textMuted,
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? AppColors.primaryGreen : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          // Adjust height so it nicely encompasses the profile info and the top half of the card
          height: 260,
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppColors.headerDark,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(30),
              bottomRight: Radius.circular(30),
            ),
          ),
          padding: const EdgeInsets.only(top: 60, left: 20, right: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 52,
                width: 52,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(6.0), // Adds internal padding so the logo doesn't clip the edges
                child: Image.asset(
                  'assets/images/logo.png',
                  fit: BoxFit.contain, // Ensures the entire logo is visible without cropping
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Namaste,', style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const Text('Prem Yerunkar', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Colors.white70, size: 14),
                        const SizedBox(width: 4),
                        const Text('Tower G + Flat 1204', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.limeGreen,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text('OWNER', style: TextStyle(color: AppColors.headerDark, fontSize: 10, fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.qr_code, color: Colors.white),
              )
            ],
          ),
        ),
        // By wrapping the card in a column and adding a spacer to the top, it avoids explicit Stack positioning constraints
        // which can cause height clipping in scroll views.
        Padding(
          padding: const EdgeInsets.only(top: 140, left: 16, right: 16),
          child: _buildMaintenanceCard(),
        ),
      ],
    );
  }

  Widget _buildMaintenanceCard() {
    return Card(
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          // Removed intrinsic constraints, letting it dictate its own natural height
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(height: 8, width: 8, decoration: const BoxDecoration(color: AppColors.primaryGreen, shape: BoxShape.circle)),
                    const SizedBox(width: 4),
                    Container(height: 8, width: 8, decoration: const BoxDecoration(color: AppColors.textMuted, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    const Text('Maintenance due', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: const [
                      Icon(Icons.schedule, color: Color(0xFFD97706), size: 14),
                      SizedBox(width: 4),
                      Text('2 days left', style: TextStyle(color: Color(0xFFD97706), fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )
              ],
            ),
            const SizedBox(height: 8),
            const Text('₹8,450', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const Text('Due by 10 Dec + Nov 2026', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const LinearProgressIndicator(
                value: 0.75,
                backgroundColor: AppColors.lightGreenSurface,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text('Paid ₹22,000 this year', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                Text('Receipts', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.payment, size: 18),
                    label: const Text('Pay now', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.lightGreenSurface,
                      foregroundColor: AppColors.primaryGreen,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: const Text('History', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      {'icon': Icons.domain, 'label': 'Society\nOverview', 'active': true},
      {'icon': Icons.group_outlined, 'label': 'Member\nDetails', 'active': false},
      {'icon': Icons.menu_book_outlined, 'label': 'Entry\nBook', 'active': false},
      {'icon': Icons.bar_chart_outlined, 'label': 'Reports', 'active': false},
      {'icon': Icons.account_balance_wallet_outlined, 'label': 'Cash\nBook', 'active': false},
      {'icon': Icons.import_contacts_outlined, 'label': 'Ledger\nAccount', 'active': false},
      {'icon': Icons.balance_outlined, 'label': 'Trial\nBalance', 'active': false},
      {'icon': Icons.account_balance_outlined, 'label': 'Bank\nDetails', 'active': false},
    ];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Quick actions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
            GestureDetector(
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AllModulesScreen()));
              },
              child: const Text('More', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Use wrap instead of GridView to avoid height constraint issues inside a ScrollView
        Wrap(
          spacing: 16,
          runSpacing: 16,
          alignment: WrapAlignment.start,
          children: actions.map((action) {
            final bool isActive = action['active'] as bool;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (action['label'] == 'Society\nOverview') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const SocietyOverviewScreen()));
                  } else if (action['label'] == 'Member\nDetails') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberDetailsScreen()));
                  } else if (action['label'] == 'Entry\nBook') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const EntryBookScreen()));
                  } else if (action['label'] == 'Bank\nDetails') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const BankDetailsScreen()));
                  } else if (action['label'] == 'Cash\nBook') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const CashBookScreen()));
                  }
                },
                child: SizedBox(
                  width: (MediaQuery.of(context).size.width - 80) / 4, // Calculate width for 4 items per row
                  child: Column(
                    children: [
                      Container(
                        height: 60,
                        width: 60,
                        decoration: BoxDecoration(
                          color: isActive ? AppColors.primaryGreen : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: isActive ? [] : [
                            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))
                          ],
                        ),
                        child: Icon(
                          action['icon'] as IconData,
                          color: isActive ? Colors.white : AppColors.textDark,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        action['label'] as String,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, height: 1.2),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildExpectedToday() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('Expected today', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
            Text('Gate log >', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.grey[200],
                      backgroundImage: const NetworkImage('https://i.pravatar.cc/150?img=11'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('Swiggy delivery', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(width: 8),
                              const Text('AT GATE', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          const Text('OTP 4821 • Gate 2 • 2 min ago', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Approve', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF3F4F6),
                          foregroundColor: AppColors.textDark,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Deny', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.call_outlined, color: AppColors.textDark),
                        onPressed: () {},
                      ),
                    )
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(),
                ),
                Row(
                  children: [
                    SizedBox(
                      width: 60,
                      child: Stack(
                        children: [
                          const CircleAvatar(radius: 12, backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=1')),
                          Positioned(left: 15, child: CircleAvatar(radius: 12, backgroundColor: Colors.white, child: CircleAvatar(radius: 11, backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=2')))),
                          Positioned(left: 30, child: CircleAvatar(radius: 12, backgroundColor: Colors.white, child: CircleAvatar(radius: 11, backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=3')))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('5 more visitors pre-approved for today', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.textMuted),
                  ],
                )
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInviteButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () {},
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.limeGreen,
          foregroundColor: AppColors.headerDark,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Invite guest/maid / cab', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ),
    );
  }

  Widget _buildSocietyBuzz() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Row(
                  children: [
                    Icon(Icons.campaign_outlined, color: AppColors.primaryGreen),
                    SizedBox(width: 8),
                    Text('Society buzz', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                  ],
                ),
                Text('View all', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
            const SizedBox(height: 20),
            _buildNoticeItem(
              '06\nDEC',
              'Water tank cleaning: Tower C & D 10am-2pm',
              'From Facility Manager + 128 likes',
              Colors.orange.shade100,
              Colors.orange.shade800,
            ),
            const Divider(height: 32),
            _buildNoticeItem(
              '08\nDEC',
              'Winter carnival voting open — pick your theme',
              '',
              AppColors.lightGreenSurface,
              AppColors.primaryGreen,
              hasAction: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticeItem(String date, String title, String subtitle, Color badgeBg, Color badgeText, {bool hasAction = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(12)),
          child: Text(
            date,
            textAlign: TextAlign.center,
            style: TextStyle(color: badgeText, fontWeight: FontWeight.bold, fontSize: 12, height: 1.2),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ],
              if (hasAction) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      child: const Text('Vote now'),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(20)),
                      child: const Text('42 votes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    )
                  ],
                )
              ]
            ],
          ),
        )
      ],
    );
  }

  Widget _buildPromoCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              'https://images.unsplash.com/photo-1545324418-cc1a3fa10c00?w=150&h=150&fit=crop',
              height: 80,
              width: 80,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.local_activity, color: AppColors.limeGreen, size: 14),
                    SizedBox(width: 4),
                    Text('2 SLOTS LEFT THIS WEEKEND', style: TextStyle(color: AppColors.limeGreen, fontSize: 10, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('Book clubhouse & turf', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 2),
                const Text('Badminton + Pool + Hall\nfrom ₹200/hr', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: AppColors.limeGreen, shape: BoxShape.circle),
            child: const Icon(Icons.arrow_forward, color: AppColors.headerDark, size: 20),
          )
        ],
      ),
    );
  }

  Widget _buildTicketStatus() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.build_outlined, color: AppColors.primaryGreen),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Lift C2 noise — #2841', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(4)),
                        child: Text('IN PROGRESS', style: TextStyle(color: Colors.blue.shade700, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      const Text('ETA today 6pm', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
