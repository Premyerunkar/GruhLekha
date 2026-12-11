import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors
import 'test_date_config.dart';

class PnlAccountsScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const PnlAccountsScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<PnlAccountsScreen> createState() => _PnlAccountsScreenState();
}

class _PnlAccountsScreenState extends State<PnlAccountsScreen> with TickerProviderStateMixin {
  String? _societyCode;
  String? _societyName;
  bool _isLoading = true;

  late TabController _tabController;
  RealtimeChannel? _realtimeChannel;

  static String getDynamicCurrentFy([DateTime? date]) {
    final startYear = FinancialYearConfig.getFyStartYear(date);
    return '$startYear - ${startYear + 1}';
  }

  List<dynamic> _accountHeads = [];
  List<dynamic> _receipts = [];
  List<dynamic> _payments = [];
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
          _fetchPnlData();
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
          .channel('public:pnl_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) => _fetchPnlData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) => _fetchPnlData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_interests',
            callback: (payload) => _fetchPnlData(),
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
          _fetchPnlData();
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
                            Icon(Icons.analytics, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for P & L Accounts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View profit & loss statement for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchPnlData();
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

  Future<void> _fetchPnlData() async {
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
      final biRes = await Supabase.instance.client.from('bank_interests').select('*').eq('society_code', _societyCode!);

      final DateTime fyStartDate = FinancialYearConfig.getFyStartDate();

      final currentFyReceipts = (rRes is List ? rRes : []).where((r) {
        final dStr = (r['receipt_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      final currentFyPayments = (pRes is List ? pRes : []).where((p) {
        final dStr = (p['payment_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      final currentFyBankInterests = (biRes is List ? biRes : []).where((bi) {
        final dStr = (bi['interest_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      if (mounted) {
        setState(() {
          _accountHeads = ahRes is List ? ahRes : [];
          _receipts = currentFyReceipts;
          _payments = currentFyPayments;
          _bankInterests = currentFyBankInterests;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- AUTOMATED P&L AUTO-ADJUSTMENT LOOP ---
  Map<String, double> _computeAdjustedPnlTotals() {
    double prevIncome = 0.0;
    double prevExpense = 0.0;

    for (var h in _accountHeads) {
      final String gName = (h['group_name'] ?? '').toString().toLowerCase();
      final double initBal = (h['initial_balance'] ?? 0.0).toDouble();
      if (gName == 'income') {
        prevIncome += initBal;
      } else if (gName == 'expense') {
        prevExpense += initBal;
      }
    }

    double rawCurrIncome = 0.0;
    for (var r in _receipts) {
      final details = r['account_details'] as List? ?? [];
      for (var d in details) {
        rawCurrIncome += (d['amount'] ?? 0.0).toDouble();
      }
    }
    for (var bi in _bankInterests) {
      rawCurrIncome += (bi['total_amount'] ?? 0.0).toDouble();
    }

    double rawCurrExpense = 0.0;
    for (var p in _payments) {
      final details = p['account_details'] as List? ?? [];
      for (var d in details) {
        rawCurrExpense += (d['amount'] ?? 0.0).toDouble();
      }
    }

    double adjIncome = rawCurrIncome;
    double adjExpense = rawCurrExpense;

    // RULE 1: If prevExpense < rawCurrIncome -> adjIncome = rawCurrIncome
    if (prevExpense < rawCurrIncome && prevExpense > 0) {
      adjIncome = rawCurrIncome;
    }

    // RULE 2: If prevIncome < rawCurrExpense -> adjExpense = rawCurrExpense - prevIncome
    if (prevIncome < rawCurrExpense && prevIncome > 0) {
      adjExpense = rawCurrExpense - prevIncome;
    }

    // RULE 3: If prevExpense > rawCurrIncome (LOSS) -> adjExpense = prevExpense - rawCurrIncome
    if (prevExpense > rawCurrIncome) {
      adjExpense = prevExpense - rawCurrIncome;
    }

    // RULE 4: If prevIncome > rawCurrExpense (PROFIT) -> adjIncome = prevIncome - rawCurrExpense
    if (prevIncome > rawCurrExpense) {
      adjIncome = prevIncome - rawCurrExpense;
    }

    return {
      'prev_income': prevIncome,
      'prev_expense': prevExpense,
      'curr_income': rawCurrIncome,
      'curr_expense': rawCurrExpense,
      'adj_income': adjIncome < 0 ? 0.0 : adjIncome,
      'adj_expense': adjExpense < 0 ? 0.0 : adjExpense,
      'net_surplus': (adjIncome - adjExpense),
    };
  }

  List<Map<String, dynamic>> _getPnlHeadsForGroup(String groupType) {
    final List<Map<String, dynamic>> result = [];

    for (var h in _accountHeads) {
      final String gName = (h['group_name'] ?? '').toString();
      final String cat = (h['category_name'] ?? 'None').toString();

      final bool vReceipts = h['visible_receipts'] == true;
      final bool vPayments = h['visible_payments'] == true;
      final bool vSelfTransfer = h['visible_self_transfer'] == true;
      final bool vJournal = h['visible_journal'] == true;
      final bool isHideAll = !vReceipts && !vPayments && !vSelfTransfer && !vJournal;

      if (gName.toLowerCase() == groupType.toLowerCase() &&
          cat.toLowerCase() != 'none' &&
          cat.trim().isNotEmpty &&
          !isHideAll) {
        final String headName = (h['head_name'] ?? 'Head').toString();
        final String hLower = headName.toLowerCase();
        double sum = 0.0;

        if (groupType.toLowerCase() == 'income') {
          for (var r in _receipts) {
            final details = r['account_details'] as List? ?? [];
            for (var d in details) {
              if ((d['head_name'] ?? '').toString().toLowerCase() == hLower) {
                sum += (d['amount'] ?? 0.0).toDouble();
              }
            }
          }
          if (hLower.contains('interest')) {
            for (var bi in _bankInterests) {
              sum += (bi['total_amount'] ?? 0.0).toDouble();
            }
          }
        } else if (groupType.toLowerCase() == 'expense') {
          for (var p in _payments) {
            final details = p['account_details'] as List? ?? [];
            for (var d in details) {
              if ((d['head_name'] ?? '').toString().toLowerCase() == hLower) {
                sum += (d['amount'] ?? 0.0).toDouble();
              }
            }
          }
        }

        result.add({
          'head_name': headName,
          'amount': sum,
        });
      }
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final adjPnl = _computeAdjustedPnlTotals();
    final double totalIncome = adjPnl['adj_income']!;
    final double totalExpense = adjPnl['adj_expense']!;
    final double netSurplus = adjPnl['net_surplus']!;
    final bool isSurplus = netSurplus >= 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      body: Column(
        children: [
          _buildHeader(context),
          _buildCurrentFyBanner(),
          _buildNetSurplusCard(totalIncome, totalExpense, netSurplus, isSurplus),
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
                Tab(text: 'Income (Receipts)'),
                Tab(text: 'Expenses (Payments)'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildPnlHeadsListView('Income', totalIncome),
                      _buildPnlHeadsListView('Expense', totalExpense),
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
                  'Profit & Loss Accounts',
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

  Widget _buildCurrentFyBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.white,
      child: Row(
        children: [
          const Icon(Icons.event_available, color: AppColors.primaryGreen, size: 20),
          const SizedBox(width: 8),
          Text('Current FY ${getDynamicCurrentFy()} Statement', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
          const Spacer(),
          const Text('Auto-Adjusted Ledger', style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildNetSurplusCard(double totalIncome, double totalExpense, double netSurplus, bool isSurplus) {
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
                  const Text('Adjusted Income', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('₹ ${totalIncome.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              Container(height: 30, width: 1, color: Colors.white24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Adjusted Expenses', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('₹ ${totalExpense.toStringAsFixed(2)}', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSurplus ? AppColors.limeGreen.withOpacity(0.2) : Colors.red.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(isSurplus ? Icons.trending_up : Icons.trending_down, size: 18, color: isSurplus ? AppColors.limeGreen : Colors.red),
                const SizedBox(width: 8),
                Text(
                  isSurplus ? 'Net Surplus (Profit): ₹ ${netSurplus.toStringAsFixed(2)}' : 'Net Deficit (Loss): ₹ ${netSurplus.abs().toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isSurplus ? AppColors.limeGreen : Colors.red.shade900),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPnlHeadsListView(String groupType, double totalAmount) {
    final list = _getPnlHeadsForGroup(groupType);

    if (list.isEmpty) {
      return Center(
        child: Text('No $groupType transaction entries in current FY.', style: const TextStyle(color: AppColors.textMuted)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16).copyWith(bottom: 40),
      itemCount: list.length + 1,
      separatorBuilder: (c, i) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == list.length) {
          return Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: groupType.toLowerCase() == 'income' ? AppColors.primaryGreen : Colors.red.shade800,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('TOTAL $groupType'.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                Text('₹ ${totalAmount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
              ],
            ),
          );
        }

        final item = list[index];
        final String headName = (item['head_name'] ?? 'Head').toString();
        final double amt = (item['amount'] as double);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: groupType.toLowerCase() == 'income' ? AppColors.lightGreenSurface : Colors.red.shade50,
                    child: Icon(
                      groupType.toLowerCase() == 'income' ? Icons.call_received : Icons.call_made,
                      size: 18,
                      color: groupType.toLowerCase() == 'income' ? AppColors.primaryGreen : Colors.red.shade700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(headName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                ],
              ),
              Text('₹ ${amt.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: groupType.toLowerCase() == 'income' ? AppColors.primaryGreen : Colors.red.shade700)),
            ],
          ),
        );
      },
    );
  }
}
