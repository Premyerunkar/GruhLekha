import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors
import 'test_date_config.dart';

class BalanceSheetScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const BalanceSheetScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<BalanceSheetScreen> createState() => _BalanceSheetScreenState();
}

class _BalanceSheetScreenState extends State<BalanceSheetScreen> with TickerProviderStateMixin {
  String? _societyCode;
  String? _societyName;
  bool _isLoading = true;

  late TabController _tabController;
  RealtimeChannel? _realtimeChannel;

  // Dynamic Financial Year Calculation using FinancialYearConfig
  static String getDynamicCurrentFy([DateTime? date]) => FinancialYearConfig.getCurrentFyString(date);
  static String getDynamicPreviousFy([DateTime? date]) => FinancialYearConfig.getPreviousFyString(date);

  late final List<String> _financialYears = [
    getDynamicPreviousFy(),
    getDynamicCurrentFy(),
  ];

  late String _selectedFy = getDynamicCurrentFy();

  List<dynamic> _accountHeads = [];
  List<dynamic> _receipts = [];
  List<dynamic> _payments = [];
  List<dynamic> _selfTransfers = [];
  List<dynamic> _bankInterests = [];

  bool _sessionIsSuperAdmin = false;
  String? _sessionRole;

  bool get _isOnlySuperAdmin {
    if (widget.userRole != null) {
      return widget.userRole!.toLowerCase() == 'superadmin';
    }
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'superadmin';
    }
    return widget.isSuperadmin || _sessionIsSuperAdmin;
  }

  @override
  void initState() {
    super.initState();
    _societyCode = widget.initialSocietyCode;
    _societyName = widget.initialSocietyName;
    _tabController = TabController(length: 2, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadSessionFromPrefs();
    });
  }

  Future<void> _loadSessionFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? role = prefs.getString('role');
      final bool isSuper = prefs.getBool('is_superadmin') ?? false;
      final String? code = prefs.getString('society_code');

      if (mounted) {
        setState(() {
          _sessionRole = role;
          _sessionIsSuperAdmin = isSuper || (role?.toLowerCase() == 'superadmin');
          if (_societyCode == null || _societyCode!.isEmpty) {
            _societyCode = code;
          }
        });

        if (_isOnlySuperAdmin && widget.initialSocietyCode == null) {
          _promptSocietySelection();
        } else if (_societyCode != null && _societyCode!.isNotEmpty) {
          _fetchBalanceSheetData();
          _setupRealtimeSubscription();
        } else {
          _fetchDefaultSocietyForResident();
        }
      }
    } catch (_) {
      if (_isOnlySuperAdmin) {
        _promptSocietySelection();
      } else {
        _fetchDefaultSocietyForResident();
      }
    }
  }

  void _setupRealtimeSubscription() {
    if (_societyCode == null) return;
    try {
      if (_realtimeChannel != null) {
        Supabase.instance.client.removeChannel(_realtimeChannel!);
      }
      _realtimeChannel = Supabase.instance.client
          .channel('public:balance_sheet_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'account_heads',
            callback: (payload) => _fetchBalanceSheetData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) => _fetchBalanceSheetData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) => _fetchBalanceSheetData(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  Future<void> _fetchDefaultSocietyForResident() async {
    try {
      final response = await Supabase.instance.client
          .from('societies')
          .select('*')
          .limit(1);
      if (response is List && response.isNotEmpty) {
        final soc = response.first;
        if (mounted) {
          setState(() {
            _societyCode = soc['society_code'];
            _societyName = soc['society_name'];
          });
          _fetchBalanceSheetData();
          _setupRealtimeSubscription();
        }
      }
    } catch (_) {}
  }

  Future<void> _promptSocietySelection() async {
    try {
      final response = await Supabase.instance.client
          .from('societies')
          .select('*');

      if (!mounted) return;

      final List<dynamic> societies = response is List ? response : [];

      if (societies.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No societies found. Please onboard a society first.')),
        );
        return;
      }

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) {
          String searchQuery = '';
          return StatefulBuilder(
            builder: (context, setModalState) {
              final filtered = societies.where((soc) {
                final String name = (soc['society_name'] ?? '').toString().toLowerCase();
                final String code = (soc['society_code'] ?? '').toString().toLowerCase();
                final String state = (soc['state'] ?? '').toString().toLowerCase();
                final String district = (soc['district'] ?? '').toString().toLowerCase();
                final String q = searchQuery.trim().toLowerCase();
                return name.contains(q) || code.contains(q) || state.contains(q) || district.contains(q);
              }).toList();

              return Container(
                height: MediaQuery.of(context).size.height * 0.75,
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.account_balance, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Balance Sheet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View balance sheet report for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (val) => setModalState(() => searchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Search society by name or code...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        filled: true,
                        fillColor: AppColors.appBackground,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(child: Text('No matching societies found.'))
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              separatorBuilder: (c, i) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final soc = filtered[index];
                                final name = soc['society_name'] ?? 'Unknown';
                                final code = soc['society_code'] ?? 'N/A';
                                final location = [soc['state'] ?? '', soc['district'] ?? ''].where((e) => e.toString().isNotEmpty).join(', ');

                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.lightGreenSurface,
                                    child: const Icon(Icons.domain, color: AppColors.primaryGreen),
                                  ),
                                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  subtitle: Text('Code: $code ${location.isNotEmpty ? "• $location" : ""}', style: const TextStyle(fontSize: 12)),
                                  onTap: () {
                                    Navigator.pop(context);
                                    setState(() {
                                      _societyCode = code;
                                      _societyName = name;
                                    });
                                    _fetchBalanceSheetData();
                                    _setupRealtimeSubscription();
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error fetching societies: $e')));
    }
  }

  Future<void> _fetchBalanceSheetData() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final ahRes = await Supabase.instance.client
          .from('account_heads')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('head_name', ascending: true);

      final rRes = await Supabase.instance.client.from('receipts').select('*').eq('society_code', _societyCode!);
      final pRes = await Supabase.instance.client.from('payments').select('*').eq('society_code', _societyCode!);
      final stRes = await Supabase.instance.client.from('self_transfers').select('*').eq('society_code', _societyCode!);
      final biRes = await Supabase.instance.client.from('bank_interests').select('*').eq('society_code', _societyCode!);

      if (mounted) {
        setState(() {
          _accountHeads = ahRes is List ? ahRes : [];
          _receipts = rRes is List ? rRes : [];
          _payments = pRes is List ? pRes : [];
          _selfTransfers = stRes is List ? stRes : [];
          _bankInterests = biRes is List ? biRes : [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- COMPUTE BALANCE SHEET VALUES ---
  bool get _isCurrentFy => _selectedFy.contains('Current');

  double _getAccountHeadAmount(Map<String, dynamic> head) {
    final double initBal = (head['initial_balance'] ?? 0.0).toDouble();
    if (!_isCurrentFy) {
      // PREVIOUS FY: Strictly Carried Forward Initial Balance
      return initBal;
    }

    final String hName = (head['head_name'] ?? '').toString().toLowerCase();
    final bool isCash = hName.contains('cash');
    final bool isBank = hName.contains('bank') || (head['category_name'] ?? '').toString().toLowerCase().contains('bank');
    final bool isMemberOutstanding = hName.contains('member outstanding') || hName.contains('member_outstanding');

    double netChanges = 0.0;

    if (isMemberOutstanding) {
      // MEMBER OUTSTANDING DYNAMICS: Initial Carried Forward - Receipts Paid
      double totalMemberReceipts = 0.0;
      for (var r in _receipts) {
        totalMemberReceipts += (r['total_amount'] ?? 0.0).toDouble();
      }
      final double net = initBal - totalMemberReceipts;
      return net < 0 ? 0.0 : net;
    } else if (isCash || isBank) {
      // Receipts Inflows
      for (var r in _receipts) {
        final String m = (r['payment_method'] ?? '').toString().toLowerCase();
        final double amt = (r['total_amount'] ?? 0.0).toDouble();
        if (isCash && m.contains('cash')) {
          netChanges += amt;
        } else if (isBank && (m.contains(hName) || hName.contains(m) || (m.length > 3 && hName.contains(m.substring(0, 4))))) {
          netChanges += amt;
        }
      }

      // Bank Interests Inflows
      if (isBank) {
        for (var bi in _bankInterests) {
          final String ba = (bi['bank_account'] ?? '').toString().toLowerCase();
          final double amt = (bi['total_amount'] ?? 0.0).toDouble();
          if (ba.contains(hName) || hName.contains(ba) || (ba.length > 3 && hName.contains(ba.substring(0, 4)))) {
            netChanges += amt;
          }
        }
      }

      // Self Transfers Inflows & Outflows
      for (var st in _selfTransfers) {
        final String toAcc = (st['to_account'] ?? '').toString().toLowerCase();
        final String fromAcc = (st['from_account'] ?? '').toString().toLowerCase();
        final double amt = (st['total_amount'] ?? 0.0).toDouble();

        if (isCash) {
          if (toAcc.contains('cash')) netChanges += amt;
          if (fromAcc.contains('cash')) netChanges -= amt;
        } else if (isBank) {
          if (toAcc.contains(hName) || hName.contains(toAcc)) netChanges += amt;
          if (fromAcc.contains(hName) || hName.contains(fromAcc)) netChanges -= amt;
        }
      }

      // Payments Outflows
      for (var p in _payments) {
        final String m = (p['payment_method'] ?? '').toString().toLowerCase();
        final double amt = (p['total_amount'] ?? 0.0).toDouble();
        if (isCash && m.contains('cash')) {
          netChanges -= amt;
        } else if (isBank && (m.contains(hName) || hName.contains(m) || (m.length > 3 && hName.contains(m.substring(0, 4))))) {
          netChanges -= amt;
        }
      }
    } else {
      for (var r in _receipts) {
        final details = r['account_details'] as List? ?? [];
        for (var d in details) {
          if ((d['head_name'] ?? '').toString().toLowerCase() == hName) {
            netChanges += (d['amount'] ?? 0.0).toDouble();
          }
        }
      }

      for (var p in _payments) {
        final details = p['account_details'] as List? ?? [];
        for (var d in details) {
          if ((d['head_name'] ?? '').toString().toLowerCase() == hName) {
            netChanges -= (d['amount'] ?? 0.0).toDouble();
          }
        }
      }
    }

    return initBal + netChanges;
  }

  Map<String, List<Map<String, dynamic>>> _getGroupedHeads(String groupType) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};

    for (var h in _accountHeads) {
      final Map<String, dynamic> item = Map<String, dynamic>.from(h);
      final String gName = (item['group_name'] ?? 'None').toString();
      final String cat = (item['category_name'] ?? 'None').toString();

      final bool vReceipts = item['visible_receipts'] == true;
      final bool vPayments = item['visible_payments'] == true;
      final bool vSelfTransfer = item['visible_self_transfer'] == true;
      final bool vJournal = item['visible_journal'] == true;
      final bool isHideAll = !vReceipts && !vPayments && !vSelfTransfer && !vJournal;

      // STRICT EXCLUSION FILTERS:
      // Exclude if Group is 'None', Category is 'None', or Visibility is 'None (Hide All)'
      if (gName.toLowerCase() == groupType.toLowerCase() &&
          cat.toLowerCase() != 'none' &&
          cat.trim().isNotEmpty &&
          !isHideAll) {
        final double amt = _getAccountHeadAmount(item);
        item['computed_amount'] = amt;

        if (!grouped.containsKey(cat)) {
          grouped[cat] = [];
        }
        grouped[cat]!.add(item);
      }
    }

    return grouped;
  }

  double _calculateTotalForGroup(String groupType) {
    final grouped = _getGroupedHeads(groupType);
    double sum = 0.0;
    grouped.forEach((cat, items) {
      for (var item in items) {
        sum += (item['computed_amount'] as double);
      }
    });
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    final double totalLiabilities = _calculateTotalForGroup('Liabilities');
    final double totalAssets = _calculateTotalForGroup('Assets');
    final double difference = (totalAssets - totalLiabilities).abs();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      body: Column(
        children: [
          _buildHeader(context),
          _buildFySelectorBar(),
          _buildSummaryOverviewCard(totalAssets, totalLiabilities, difference),
          Container(
            color: Colors.white,
            width: double.infinity,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primaryGreen,
              unselectedLabelColor: AppColors.textMuted,
              indicatorColor: AppColors.primaryGreen,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              tabs: const [
                Tab(text: 'Liabilities'),
                Tab(text: 'Assets'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildHierarchicalCategoryView('Liabilities', totalLiabilities),
                      _buildHierarchicalCategoryView('Assets', totalAssets),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 60, left: 16, right: 16, bottom: 20),
      decoration: const BoxDecoration(
        color: AppColors.headerDark,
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
                  'Balance Sheet',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  _societyName ?? _societyCode ?? 'Select a society',
                  style: const TextStyle(color: AppColors.limeGreen, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          if (_isOnlySuperAdmin)
            TextButton.icon(
              onPressed: _promptSocietySelection,
              style: TextButton.styleFrom(foregroundColor: AppColors.limeGreen),
              icon: const Icon(Icons.swap_horiz, size: 16),
              label: const Text('Change', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildFySelectorBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: const [
              Icon(Icons.calendar_month, color: AppColors.primaryGreen, size: 20),
              SizedBox(width: 8),
              Text('Financial Year:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.appBackground,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedFy,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                items: _financialYears.map((fy) => DropdownMenuItem(value: fy, child: Text(fy))).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedFy = val;
                    });
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryOverviewCard(double totalAssets, double totalLiabilities, double diff) {
    final bool isBalanced = diff < 1.0;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Liabilities', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('₹ ${totalLiabilities.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              Container(height: 30, width: 1, color: Colors.white24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Total Assets', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('₹ ${totalAssets.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isBalanced ? AppColors.limeGreen.withOpacity(0.2) : Colors.orange.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(isBalanced ? Icons.check_circle : Icons.warning_amber, size: 16, color: isBalanced ? AppColors.limeGreen : Colors.orange.shade900),
                const SizedBox(width: 6),
                Text(
                  isBalanced ? 'Balanced Sheet • Carried Forward' : 'Unbalanced Difference: ₹ ${diff.toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isBalanced ? AppColors.limeGreen : Colors.orange.shade900),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildHierarchicalCategoryView(String groupType, double totalGroupAmount) {
    final grouped = _getGroupedHeads(groupType);

    if (grouped.isEmpty) {
      return Center(
        child: Text('No $groupType account heads mapped for this society.', style: const TextStyle(color: AppColors.textMuted)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16).copyWith(bottom: 40),
      itemCount: grouped.keys.length + 1,
      itemBuilder: (context, index) {
        if (index == grouped.keys.length) {
          return Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primaryGreen,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('TOTAL $groupType'.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                Text('₹ ${totalGroupAmount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
              ],
            ),
          );
        }

        final String categoryName = grouped.keys.elementAt(index);
        final List<Map<String, dynamic>> items = grouped[categoryName]!;

        double catSubtotal = 0.0;
        for (var item in items) {
          catSubtotal += (item['computed_amount'] as double);
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
          ),
          child: ExpansionTile(
            initiallyExpanded: true,
            shape: const Border(),
            leading: const Icon(Icons.folder_open, color: AppColors.primaryGreen),
            title: Text(categoryName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
            subtitle: Text('${items.length} Account Heads • Subtotal: ₹ ${catSubtotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            children: [
              const Divider(height: 1),
              ...items.map((item) {
                final String headName = (item['head_name'] ?? 'Head').toString();
                final double amt = (item['computed_amount'] as double);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Color(0xFFF0F0F0))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.subdirectory_arrow_right, size: 16, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Text(headName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textDark)),
                        ],
                      ),
                      Text('₹ ${amt.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
