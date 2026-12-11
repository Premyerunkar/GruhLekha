import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'activity_history_screen.dart';
import 'activity_logger.dart';
import 'all_modules_screen.dart';
import 'all_news_feeds_screen.dart';
import 'bank_details_screen.dart';
import 'cash_book_screen.dart';
import 'entry_book_screen.dart';
import 'ledger_account_screen.dart';
import 'login_screen.dart';
import 'member_details_screen.dart';
import 'news_article_screen.dart';
import 'news_service.dart';
import 'profile_screen.dart';
import 'society_overview_screen.dart';
import 'trial_balance_screen.dart';
import 'vendor_details_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: 'https://afugsrhxpdcbqcsksnli.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFmdWdzcmh4cGRjYnFjc2tzbmxpIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY3ODUyNjQsImV4cCI6MjExMjM2MTI2NH0.lbFW77xVVlJjVTbZP_ZdPs5MojTnUrWZGpbp445o1-E',
  );

  final prefs = await SharedPreferences.getInstance();
  final bool isLoggedIn = prefs.getBool('is_logged_in') ?? false;
  final String? societyCode = prefs.getString('society_code');
  final String? flatNo = prefs.getString('flat_no');
  final String? username = prefs.getString('username');
  final String? role = prefs.getString('role');
  final bool isSuperadmin = prefs.getBool('is_superadmin') ?? false;

  runApp(GruhLekhaApp(
    isLoggedIn: isLoggedIn,
    societyCode: societyCode,
    flatNo: flatNo,
    username: username,
    role: role,
    isSuperadmin: isSuperadmin,
  ));
}

class AppColors {
  static const Color headerDark = Color(0xFF13322B);
  static const Color primaryGreen = Color(0xFF186049);
  static const Color appBackground = Color(0xFFF8FAF9);
  static const Color limeGreen = Color(0xFFD5F067);
  static const Color lightGreenSurface = Color(0xFFE8F1EC);
  static const Color textDark = Color(0xFF1A1A1A);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color dangerRed = Color(0xFFDC2626);
}

class GruhLekhaApp extends StatelessWidget {
  final bool isLoggedIn;
  final String? societyCode;
  final String? flatNo;
  final String? username;
  final String? role;
  final bool isSuperadmin;

  const GruhLekhaApp({
    super.key,
    this.isLoggedIn = false,
    this.societyCode,
    this.flatNo,
    this.username,
    this.role,
    this.isSuperadmin = false,
  });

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
      home: isLoggedIn
          ? ResidentDashboard(
              isSuperadmin: isSuperadmin,
              societyCode: societyCode,
              flatNo: flatNo,
              username: username,
              role: role,
            )
          : const LoginScreen(),
    );
  }
}

class SkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(Colors.grey.shade200, Colors.grey.shade300, _controller.value),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}

class ResidentDashboard extends StatefulWidget {
  final bool isSuperadmin;
  final String? societyCode;
  final String? flatNo;
  final String? username;
  final String? role;

  const ResidentDashboard({
    super.key,
    this.isSuperadmin = false,
    this.societyCode,
    this.flatNo,
    this.username,
    this.role,
  });

  @override
  State<ResidentDashboard> createState() => _ResidentDashboardState();
}

class _ResidentDashboardState extends State<ResidentDashboard> {
  int _currentIndex = 0;
  double _maintenanceDue = 0;
  String _displayName = 'Resident User';
  String _displayFlat = 'N/A';
  String _userRole = 'RESIDENT';
  bool _isLoadingMember = false;
  bool _isContributionAmountVisible = false;

  List<NewsArticleItem> _newsFeeds = [];
  bool _isLoadingNews = true;

  @override
  void initState() {
    super.initState();
    _displayName = widget.username ?? 'Resident User';
    _displayFlat = widget.flatNo ?? 'N/A';
    _userRole = (widget.role ?? 'RESIDENT').toUpperCase();
    _fetchLoggedInMemberData();
    _loadNewsFeeds();
  }

  Future<void> _loadNewsFeeds() async {
    final articles = await NewsService.fetchHousingFeeds();
    if (mounted) {
      setState(() {
        _newsFeeds = articles;
        _isLoadingNews = false;
      });
    }
  }

  Future<void> _fetchLoggedInMemberData() async {
    if (widget.societyCode == null && widget.flatNo == null) return;
    setState(() => _isLoadingMember = true);

    try {
      dynamic query = Supabase.instance.client.from('members').select('*');
      if (widget.societyCode != null) {
        query = query.eq('society_code', widget.societyCode!);
      }
      if (widget.flatNo != null && widget.flatNo!.isNotEmpty) {
        query = query.eq('flat_no', widget.flatNo!);
      }

      final response = await query;
      if (response is List && response.isNotEmpty) {
        final data = response.first as Map<String, dynamic>;
        final String fNo = (data['flat_no'] ?? widget.flatNo ?? '').toString();

        final double prevOut = double.tryParse((data['previous_outstanding'] ?? 0).toString()) ?? 0.0;
        final double monthly = double.tryParse((data['monthly_contribution'] ?? 0).toString()) ?? 0.0;
        final double annual = double.tryParse((data['annual_contribution'] ?? (monthly * 12)).toString()) ?? (monthly * 12);
        final double totalAllowed = prevOut + annual;

        double totalPaidSoFar = 0.0;
        if (widget.societyCode != null && fNo.isNotEmpty) {
          final rRes = await Supabase.instance.client
              .from('receipts')
              .select('*')
              .eq('society_code', widget.societyCode!)
              .eq('flat_no', fNo);

          if (rRes is List && rRes.isNotEmpty) {
            for (var r in rRes) {
              final List<dynamic> details = r['account_details'] as List? ?? [];
              if (details.isNotEmpty) {
                for (var d in details) {
                  final String hName = (d['head_name'] ?? '').toString().toLowerCase();
                  if (hName.contains('contribution') || hName.contains('maintenance')) {
                    totalPaidSoFar += (d['amount'] ?? 0.0).toDouble();
                  }
                }
              } else {
                totalPaidSoFar += (r['total_amount'] ?? 0.0).toDouble();
              }
            }
          }
        }

        final double netDue = totalAllowed - totalPaidSoFar;

        if (mounted) {
          setState(() {
            _displayName = data['member_name'] ?? _displayName;
            _displayFlat = fNo;
            _maintenanceDue = netDue < 0 ? 0.0 : netDue;
            _isLoadingMember = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingMember = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMember = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _currentIndex == 3
          ? ProfileView(
              isSuperadmin: widget.isSuperadmin,
              societyCode: widget.societyCode,
              flatNo: widget.flatNo,
              username: widget.username,
              userRole: widget.role,
            )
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
    return RefreshIndicator(
      onRefresh: () async {
        await _fetchLoggedInMemberData();
        await _loadNewsFeeds();
      },
      color: AppColors.primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                  _buildFeedsSection(),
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
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;
    return InkWell(
      onTap: () {
        if (index == 1) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EntryBookScreen(
                initialSocietyCode: widget.societyCode,
                initialAccountHead: 'Member contribution',
                initialAmount: _maintenanceDue,
              ),
            ),
          );
        } else {
          setState(() => _currentIndex = index);
        }
      },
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
                padding: const EdgeInsets.all(6.0),
                child: Image.asset(
                  'assets/images/logo.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Namaste,', style: TextStyle(color: Colors.white70, fontSize: 14)),
                    _isLoadingMember
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4.0),
                            child: SkeletonBox(width: 130, height: 22, borderRadius: 6),
                          )
                        : Text(_displayName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Colors.white70, size: 14),
                        const SizedBox(width: 4),
                        _isLoadingMember
                            ? const SkeletonBox(width: 80, height: 16, borderRadius: 4)
                            : Text('Flat $_displayFlat', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.limeGreen,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(_userRole, style: const TextStyle(color: AppColors.headerDark, fontSize: 10, fontWeight: FontWeight.w900)),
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
        Padding(
          padding: const EdgeInsets.only(top: 140, left: 16, right: 16),
          child: _buildMaintenanceCard(),
        ),
      ],
    );
  }

  Widget _buildMaintenanceCard() {
    final bool isOverdue = _maintenanceDue > 0;

    return Card(
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(height: 8, width: 8, decoration: BoxDecoration(color: isOverdue ? Colors.orange : AppColors.primaryGreen, shape: BoxShape.circle)),
                    const SizedBox(width: 4),
                    Container(height: 8, width: 8, decoration: const BoxDecoration(color: AppColors.textMuted, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    const Text('Contribution due', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                  ],
                ),
                _isLoadingMember
                    ? const SkeletonBox(width: 100, height: 24, borderRadius: 8)
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isOverdue ? const Color(0xFFFFF4E5) : AppColors.lightGreenSurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(isOverdue ? Icons.schedule : Icons.check_circle, color: isOverdue ? const Color(0xFFD97706) : AppColors.primaryGreen, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              isOverdue ? 'Pending Dues' : 'No Dues Pending',
                              style: TextStyle(
                                color: isOverdue ? const Color(0xFFD97706) : AppColors.primaryGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
              ],
            ),
            const SizedBox(height: 12),
            _isLoadingMember
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4.0),
                    child: SkeletonBox(width: 150, height: 36, borderRadius: 8),
                  )
                : Row(
                    children: [
                      Text(
                        _isContributionAmountVisible ? '₹${_maintenanceDue.toStringAsFixed(0)}' : '₹ ••••••',
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: AppColors.textDark),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _isContributionAmountVisible = !_isContributionAmountVisible;
                          });
                        },
                        icon: Icon(
                          _isContributionAmountVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          color: AppColors.primaryGreen,
                          size: 22,
                        ),
                        tooltip: _isContributionAmountVisible ? 'Hide Amount' : 'Show Amount',
                      ),
                    ],
                  ),
            const SizedBox(height: 4),
            Text(isOverdue ? 'Due amount from member account' : 'All Contribution bills cleared', style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: isOverdue ? 0.35 : 1.0,
                backgroundColor: AppColors.lightGreenSurface,
                valueColor: AlwaysStoppedAnimation<Color>(isOverdue ? Colors.orange : AppColors.primaryGreen),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text('Account Status', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                Text('Receipts', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EntryBookScreen(
                            initialSocietyCode: widget.societyCode,
                            initialAccountHead: 'Member contribution',
                            initialAmount: _maintenanceDue,
                          ),
                        ),
                      );
                    },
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
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ActivityHistoryScreen()),
                      );
                    },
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
                    final bool isSuper = widget.isSuperadmin || widget.role?.toLowerCase() == 'superadmin';
                    final bool isAdm = widget.role?.toLowerCase() == 'admin';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SocietyOverviewScreen(
                          societyCode: widget.societyCode,
                          isSuperadmin: isSuper,
                          isAdmin: isAdm,
                          userRole: widget.role,
                        ),
                      ),
                    );
                  } else if (action['label'] == 'Member\nDetails') {
                    final bool isSuper = widget.isSuperadmin || widget.role?.toLowerCase() == 'superadmin';
                    final bool isAdm = widget.role?.toLowerCase() == 'admin';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MemberDetailsScreen(
                          initialSocietyCode: widget.societyCode,
                          initialSocietyName: widget.societyCode != null ? "Society (${widget.societyCode})" : null,
                          isSuperAdmin: isSuper,
                          isAdmin: isAdm,
                          userRole: widget.role,
                        ),
                      ),
                    );
                  } else if (action['label'] == 'Entry\nBook') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const EntryBookScreen()));
                  } else if (action['label'] == 'Bank\nDetails') {
                    final bool isSuper = widget.isSuperadmin || widget.role?.toLowerCase() == 'superadmin';
                    final bool isAdm = widget.role?.toLowerCase() == 'admin';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BankDetailsScreen(
                          initialSocietyCode: widget.societyCode,
                          initialSocietyName: widget.societyCode != null ? "Society (${widget.societyCode})" : null,
                          isSuperAdmin: isSuper,
                          isAdmin: isAdm,
                          userRole: widget.role,
                        ),
                      ),
                    );
                  } else if (action['label'] == 'Cash\nBook') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CashBookScreen(
                          initialSocietyCode: widget.societyCode,
                        ),
                      ),
                    );
                  } else if (action['label'] == 'Ledger\nAccount') {
                    final bool isSuper = widget.isSuperadmin || widget.role?.toLowerCase() == 'superadmin';
                    final bool isAdm = widget.role?.toLowerCase() == 'admin';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LedgerAccountScreen(
                          initialSocietyCode: widget.societyCode,
                          initialSocietyName: widget.societyCode != null ? "Society (${widget.societyCode})" : null,
                          isSuperadmin: isSuper,
                          isAdmin: isAdm,
                          userRole: widget.role,
                        ),
                      ),
                    );
                  } else if (action['label'] == 'Trial\nBalance') {
                    final bool isSuper = widget.isSuperadmin || widget.role?.toLowerCase() == 'superadmin';
                    final bool isAdm = widget.role?.toLowerCase() == 'admin';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TrialBalanceScreen(
                          initialSocietyCode: widget.societyCode,
                          initialSocietyName: widget.societyCode != null ? "Society (${widget.societyCode})" : null,
                          isSuperadmin: isSuper,
                          isAdmin: isAdm,
                          userRole: widget.role,
                        ),
                      ),
                    );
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

  Widget _buildFeedsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Feeds', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AllNewsFeedsScreen()),
                );
              },
              child: const Text('More Feeds >', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (_isLoadingNews)
          const SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
          )
        else if (_newsFeeds.isEmpty)
          Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const Center(child: Text('No news feeds available currently.', style: TextStyle(color: AppColors.textMuted))),
          )
        else
          SizedBox(
            height: 220,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: _newsFeeds.length,
              separatorBuilder: (c, i) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                final item = _newsFeeds[index];
                final bool hasImg = item.imageUrl.isNotEmpty && item.imageUrl.startsWith('http');

                return InkWell(
                  onTap: () async {
                    final nav = Navigator.of(context);
                    if (item.link.startsWith('http')) {
                      try {
                        final uri = Uri.parse(item.link);
                        if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                          await launchUrl(uri, mode: LaunchMode.platformDefault);
                        }
                      } catch (_) {
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => NewsArticleScreen(article: item),
                          ),
                        );
                      }
                    } else {
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) => NewsArticleScreen(article: item),
                        ),
                      );
                    }
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 280,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 4))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                          child: Stack(
                            children: [
                              Container(
                                height: 110,
                                width: double.infinity,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [AppColors.headerDark, AppColors.primaryGreen],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: hasImg
                                    ? Image.network(
                                        item.imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (c, e, s) => const Center(child: Icon(Icons.newspaper, color: Colors.white, size: 36)),
                                      )
                                    : const Center(child: Icon(Icons.newspaper, color: Colors.white, size: 36)),
                              ),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: AppColors.limeGreen, borderRadius: BorderRadius.circular(6)),
                                  child: Text(
                                    item.category,
                                    style: const TextStyle(color: AppColors.headerDark, fontSize: 9, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark, height: 1.3),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.sourceName,
                                      style: const TextStyle(color: AppColors.primaryGreen, fontSize: 11, fontWeight: FontWeight.bold),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    item.pubDate,
                                    style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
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
