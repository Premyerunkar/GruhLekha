import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors
import 'test_date_config.dart';

class TrialBalanceScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const TrialBalanceScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<TrialBalanceScreen> createState() => _TrialBalanceScreenState();
}

class _TrialBalanceScreenState extends State<TrialBalanceScreen> with TickerProviderStateMixin {
  String? _societyCode;
  String? _societyName;
  bool _isLoading = true;

  late TabController _tabController;
  RealtimeChannel? _realtimeChannel;

  List<dynamic> _accountHeads = [];
  List<dynamic> _receipts = [];
  List<dynamic> _payments = [];
  List<dynamic> _selfTransfers = [];
  List<dynamic> _bankInterests = [];
  List<dynamic> _bankAccounts = [];

  // Balances
  double _openingCashBalance = 0.0;
  double _totalBankOpening = 0.0;
  double _totalReceiptsGenerated = 0.0;

  double _cashRemaining = 0.0;
  double _totalBankCurrent = 0.0;
  double _totalPaymentsGenerated = 0.0;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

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

  // FORMULA 1: Trial Receipts Balance = Cash in hand opening balance + All Banks opening Balance + total receipts generated amount
  double get _trialReceiptsBalance => _openingCashBalance + _totalBankOpening + _totalReceiptsGenerated;

  // FORMULA 2: Trial Payments Balance = Cash remaining + All banks current balance + total payments generated amount
  double get _trialPaymentsBalance => _cashRemaining + _totalBankCurrent + _totalPaymentsGenerated;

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
          _fetchTrialBalanceData();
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
          .channel('public:trial_balance_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'account_heads',
            callback: (payload) => _fetchTrialBalanceData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_accounts',
            callback: (payload) => _fetchTrialBalanceData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) => _fetchTrialBalanceData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) => _fetchTrialBalanceData(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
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
          _fetchTrialBalanceData();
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
                            Icon(Icons.balance, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Trial Balance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View trial balance statement for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchTrialBalanceData();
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

  Future<void> _fetchTrialBalanceData() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      // 1. Fetch Account Heads
      final ahRes = await Supabase.instance.client
          .from('account_heads')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('head_name', ascending: true);

      // 2. Fetch Bank Accounts
      final bankRes = await Supabase.instance.client
          .from('bank_accounts')
          .select('*')
          .eq('society_code', _societyCode!);

      // 3. Fetch Receipts, Payments, Self Transfers, Bank Interests
      final rRes = await Supabase.instance.client.from('receipts').select('*').eq('society_code', _societyCode!);
      final pRes = await Supabase.instance.client.from('payments').select('*').eq('society_code', _societyCode!);
      final stRes = await Supabase.instance.client.from('self_transfers').select('*').eq('society_code', _societyCode!);
      final biRes = await Supabase.instance.client.from('bank_interests').select('*').eq('society_code', _societyCode!);

      final DateTime fyStartDate = FinancialYearConfig.getFyStartDate();

      final receiptsList = (rRes is List ? rRes : []).where((r) {
        final dStr = (r['receipt_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      final paymentsList = (pRes is List ? pRes : []).where((p) {
        final dStr = (p['payment_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      final selfTransfersList = (stRes is List ? stRes : []).where((st) {
        final dStr = (st['transfer_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      final bankInterestsList = (biRes is List ? biRes : []).where((bi) {
        final dStr = (bi['interest_date'] ?? '').toString();
        if (dStr.isEmpty) return true;
        final dt = DateTime.tryParse(dStr);
        return dt == null || !dt.isBefore(fyStartDate);
      }).toList();

      final accountHeadsList = ahRes is List ? ahRes : [];
      final bankAccountsList = bankRes is List ? bankRes : [];

      // --- CALCULATE BALANCES FOR TRIAL BALANCE FORMULAS ---
      // A. Cash in hand opening balance
      double opCash = 0.0;
      for (var ah in accountHeadsList) {
        final String hName = (ah['head_name'] ?? '').toString().toLowerCase();
        if (hName.contains('cash')) {
          opCash += (ah['initial_balance'] ?? 0.0).toDouble();
        }
      }

      // B. All Banks opening balance
      double totBankOpening = 0.0;
      for (var b in bankAccountsList) {
        totBankOpening += (b['opening_balance'] ?? 0.0).toDouble();
      }

      // C. Total Receipts Generated Amount
      double totReceiptsGen = 0.0;
      double cashReceiptsInflow = 0.0;
      double bankReceiptsInflow = 0.0;

      for (var r in receiptsList) {
        final double amt = (r['total_amount'] ?? 0.0).toDouble();
        totReceiptsGen += amt;
        final String m = (r['payment_method'] ?? '').toString().toLowerCase();
        if (m.contains('cash')) {
          cashReceiptsInflow += amt;
        } else {
          bankReceiptsInflow += amt;
        }
      }

      for (var bi in bankInterestsList) {
        final double amt = (bi['total_amount'] ?? 0.0).toDouble();
        totReceiptsGen += amt;
        bankReceiptsInflow += amt;
      }

      for (var st in selfTransfersList) {
        final double amt = (st['total_amount'] ?? 0.0).toDouble();
        totReceiptsGen += amt;
        final String toAcc = (st['to_account'] ?? '').toString().toLowerCase();
        if (toAcc.contains('cash')) {
          cashReceiptsInflow += amt;
        } else {
          bankReceiptsInflow += amt;
        }
      }

      // D. Total Payments Generated Amount
      double totPaymentsGen = 0.0;
      double cashPaymentsOutflow = 0.0;
      double bankPaymentsOutflow = 0.0;

      for (var p in paymentsList) {
        final double amt = (p['total_amount'] ?? 0.0).toDouble();
        totPaymentsGen += amt;
        final String m = (p['payment_method'] ?? '').toString().toLowerCase();
        if (m.contains('cash')) {
          cashPaymentsOutflow += amt;
        } else {
          bankPaymentsOutflow += amt;
        }
      }

      for (var st in selfTransfersList) {
        final double amt = (st['total_amount'] ?? 0.0).toDouble();
        totPaymentsGen += amt;
        final String fromAcc = (st['from_account'] ?? '').toString().toLowerCase();
        if (fromAcc.contains('cash')) {
          cashPaymentsOutflow += amt;
        } else {
          bankPaymentsOutflow += amt;
        }
      }

      // E. Cash Remaining & All Banks Current Balance
      final double cashRemaining = opCash + cashReceiptsInflow - cashPaymentsOutflow;
      final double bankCurrent = totBankOpening + bankReceiptsInflow - bankPaymentsOutflow;

      if (mounted) {
        setState(() {
          _accountHeads = accountHeadsList;
          _bankAccounts = bankAccountsList;
          _receipts = receiptsList;
          _payments = paymentsList;
          _selfTransfers = selfTransfersList;
          _bankInterests = bankInterestsList;

          _openingCashBalance = opCash;
          _totalBankOpening = totBankOpening;
          _totalReceiptsGenerated = totReceiptsGen;

          _cashRemaining = cashRemaining;
          _totalBankCurrent = bankCurrent;
          _totalPaymentsGenerated = totPaymentsGen;

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- ITEMIZE ACCOUNT HEAD AMOUNTS FOR TRIAL BALANCE LISTS ---
  List<Map<String, dynamic>> _getTrialAccountHeadsList(bool isReceiptsTab) {
    final List<Map<String, dynamic>> result = [];
    final String q = _searchQuery.trim().toLowerCase();

    for (var h in _accountHeads) {
      final Map<String, dynamic> item = Map<String, dynamic>.from(h);
      final String hName = (item['head_name'] ?? '').toString();
      final String cat = (item['category_name'] ?? 'None').toString();

      final bool vReceipts = item['visible_receipts'] == true;
      final bool vPayments = item['visible_payments'] == true;
      final bool vSelfTransfer = item['visible_self_transfer'] == true;
      final bool vJournal = item['visible_journal'] == true;
      final bool isHideAll = !vReceipts && !vPayments && !vSelfTransfer && !vJournal;

      // Filter out 'None' categories and 'None (Hide All)' heads
      if (cat.toLowerCase() == 'none' || isHideAll) continue;

      bool include = false;
      if (isReceiptsTab && vReceipts) {
        include = true;
      } else if (!isReceiptsTab && vPayments) {
        include = true;
      }

      if (include) {
        if (q.isNotEmpty && !hName.toLowerCase().contains(q) && !cat.toLowerCase().contains(q)) {
          continue; // Search query filter
        }

        // Calculate itemized amount for this account head
        final double initBal = (item['initial_balance'] ?? 0.0).toDouble();
        final String hLower = hName.toLowerCase();
        double sum = 0.0;

        if (isReceiptsTab) {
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
        } else {
          for (var p in _payments) {
            final details = p['account_details'] as List? ?? [];
            for (var d in details) {
              if ((d['head_name'] ?? '').toString().toLowerCase() == hLower) {
                sum += (d['amount'] ?? 0.0).toDouble();
              }
            }
          }
        }

        item['trial_amount'] = initBal + sum;
        result.add(item);
      }
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final double diff = (_trialReceiptsBalance - _trialPaymentsBalance).abs();
    final bool isBalanced = diff < 1.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      body: Column(
        children: [
          _buildHeader(context),
          _buildReconciliationOverviewCard(isBalanced, diff),
          _buildSearchField(),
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
                Tab(text: 'Trial Receipts'),
                Tab(text: 'Trial Payments'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildTrialTabContent(isReceiptsTab: true),
                      _buildTrialTabContent(isReceiptsTab: false),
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
                  'Trial Balance',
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

          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Exporting Trial Balance Statement (PDF/Excel)...'), backgroundColor: AppColors.primaryGreen),
              );
            },
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.download_outlined, color: AppColors.limeGreen, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReconciliationOverviewCard(bool isBalanced, double diff) {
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Trial Receipts Balance', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text('₹ ${_trialReceiptsBalance.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
              ),
              Container(height: 32, width: 1, color: Colors.white24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Trial Payments Balance', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text('₹ ${_trialPaymentsBalance.toStringAsFixed(2)}', style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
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
                  isBalanced ? 'Trial Balance Reconciled & Matched ✓' : 'Difference: ₹ ${diff.toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isBalanced ? AppColors.limeGreen : Colors.orange.shade900),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0).copyWith(bottom: 12),
      child: TextField(
        controller: _searchController,
        onChanged: (val) {
          setState(() {
            _searchQuery = val;
          });
        },
        decoration: InputDecoration(
          hintText: 'Search account head or category in trial balance...',
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
        ),
      ),
    );
  }

  Widget _buildTrialTabContent({required bool isReceiptsTab}) {
    final items = _getTrialAccountHeadsList(isReceiptsTab);

    return Column(
      children: [
        // ITEMIZED ACCOUNT HEADS LIST
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('No matching trial balance account heads found.', style: TextStyle(color: AppColors.textMuted)))
              : ListView.separated(
                  padding: const EdgeInsets.all(16).copyWith(bottom: 40),
                  itemCount: items.length,
                  separatorBuilder: (c, i) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final String headName = (item['head_name'] ?? 'Head').toString();
                    final String catName = (item['category_name'] ?? 'General').toString();
                    final double amt = (item['trial_amount'] as double);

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
                          Expanded(
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: isReceiptsTab ? AppColors.lightGreenSurface : Colors.orange.shade50,
                                  child: Icon(
                                    isReceiptsTab ? Icons.call_received : Icons.call_made,
                                    size: 18,
                                    color: isReceiptsTab ? AppColors.primaryGreen : Colors.orange.shade700,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(headName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark), overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 2),
                                      Text('Category: $catName', style: const TextStyle(fontSize: 11, color: AppColors.textMuted), overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('₹ ${amt.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: isReceiptsTab ? AppColors.primaryGreen : Colors.orange.shade900)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
