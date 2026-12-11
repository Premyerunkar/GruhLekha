import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class CashBookScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperAdmin;
  final bool isAdmin;
  final String? userRole;

  const CashBookScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperAdmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<CashBookScreen> createState() => _CashBookScreenState();
}

class _CashBookScreenState extends State<CashBookScreen> {
  String? _societyCode;
  String? _societyName;
  bool _isLoading = true;
  RealtimeChannel? _realtimeChannel;

  List<dynamic> _receiptsList = [];
  List<dynamic> _paymentsList = [];

  double _totalReceipts = 0.0;
  double _totalPayments = 0.0;
  double _openingCashBalance = 0.0;
  double _totalBankOpening = 0.0;

  double _cashRemaining = 0.0;
  double _bankBalance = 0.0;

  List<Map<String, dynamic>> _bankBreakdownList = [];

  bool _sessionIsSuperAdmin = false;
  bool _sessionIsAdmin = false;
  String? _sessionRole;

  bool get _isOnlySuperAdmin {
    if (widget.userRole != null) {
      return widget.userRole!.toLowerCase() == 'superadmin';
    }
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'superadmin';
    }
    return widget.isSuperAdmin || _sessionIsSuperAdmin;
  }

  double get _openingBalance => _openingCashBalance + _totalBankOpening;
  double get _closingBalance => _openingBalance + _totalReceipts - _totalPayments;

  @override
  void initState() {
    super.initState();
    _societyCode = widget.initialSocietyCode;
    _societyName = widget.initialSocietyName;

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
          _sessionIsAdmin = role?.toLowerCase() == 'admin';
          if (_societyCode == null || _societyCode!.isEmpty) {
            _societyCode = code;
          }
        });

        if (_isOnlySuperAdmin && widget.initialSocietyCode == null) {
          _promptSocietySelection();
        } else if (_societyCode != null && _societyCode!.isNotEmpty) {
          _fetchCashBookData();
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
          .channel('public:cashbook_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) => _fetchCashBookData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) => _fetchCashBookData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'self_transfers',
            callback: (payload) => _fetchCashBookData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_interests',
            callback: (payload) => _fetchCashBookData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'account_heads',
            callback: (payload) => _fetchCashBookData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_accounts',
            callback: (payload) => _fetchCashBookData(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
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
          _fetchCashBookData();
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
                            Icon(Icons.account_balance_wallet, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Cashbook', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View financial cashbook records for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchCashBookData();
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

  Future<void> _fetchCashBookData() async {
    if (_societyCode == null) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Fetch Cash Initial Balance from account_heads
      double opCash = 0.0;
      try {
        final ahRes = await Supabase.instance.client
            .from('account_heads')
            .select('*')
            .eq('society_code', _societyCode!)
            .ilike('head_name', '%cash%');

        if (ahRes is List && ahRes.isNotEmpty) {
          for (var ah in ahRes) {
            opCash += (ah['initial_balance'] ?? 0.0).toDouble();
          }
        }
      } catch (_) {}

      // 2. Fetch Receipts, Payments, Self Transfers, Bank Interests
      final rRes = await Supabase.instance.client
          .from('receipts')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('receipt_date', ascending: false);

      final pRes = await Supabase.instance.client
          .from('payments')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('payment_date', ascending: false);

      final stRes = await Supabase.instance.client
          .from('self_transfers')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('transfer_date', ascending: false);

      final biRes = await Supabase.instance.client
          .from('bank_interests')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('interest_date', ascending: false);

      final receipts = rRes is List ? List<dynamic>.from(rRes) : [];
      final payments = pRes is List ? List<dynamic>.from(pRes) : [];
      final selfTransfers = stRes is List ? List<dynamic>.from(stRes) : [];
      final bankInterests = biRes is List ? List<dynamic>.from(biRes) : [];

      // Receipts List
      final List<dynamic> cashbookReceipts = [
        ...receipts.map((r) => {
              'invoice_no': r['invoice_no'],
              'date': r['receipt_date'],
              'name': '${r['member_name']} (Flat: ${r['flat_no']})',
              'accountHead': r['account_details'] != null && (r['account_details'] as List).isNotEmpty ? r['account_details'][0]['head_name'] : 'Receipt',
              'method': r['payment_method'],
              'amount': (r['total_amount'] ?? 0.0).toDouble(),
              'source': 'Receipt',
              'raw': r,
            }),
        ...bankInterests.map((bi) => {
              'invoice_no': bi['invoice_no'],
              'date': bi['interest_date'],
              'name': 'Bank Interest (${bi['bank_account']})',
              'accountHead': 'Bank Interest Income',
              'method': bi['bank_account'],
              'amount': (bi['total_amount'] ?? 0.0).toDouble(),
              'source': 'Bank Interest',
              'raw': bi,
            }),
        ...selfTransfers.map((st) => {
              'invoice_no': st['invoice_no'],
              'date': st['transfer_date'],
              'name': 'Self Transfer In (${st['from_account']} → ${st['to_account']})',
              'accountHead': 'Self Transfer Received',
              'method': st['to_account'],
              'amount': (st['total_amount'] ?? 0.0).toDouble(),
              'source': 'Self Transfer',
              'raw': st,
            }),
      ];

      // Payments List
      final List<dynamic> cashbookPayments = [
        ...payments.map((p) => {
              'invoice_no': p['invoice_no'],
              'date': p['payment_date'],
              'name': '${p['vendor_name']} (${p['vendor_code']})',
              'accountHead': p['account_details'] != null && (p['account_details'] as List).isNotEmpty ? p['account_details'][0]['head_name'] : 'Payment',
              'method': p['payment_method'],
              'amount': (p['total_amount'] ?? 0.0).toDouble(),
              'source': 'Payment',
              'raw': p,
            }),
        ...selfTransfers.map((st) => {
              'invoice_no': st['invoice_no'],
              'date': st['transfer_date'],
              'name': 'Self Transfer Out (${st['from_account']} → ${st['to_account']})',
              'accountHead': 'Self Transfer Paid',
              'method': st['from_account'],
              'amount': (st['total_amount'] ?? 0.0).toDouble(),
              'source': 'Self Transfer',
              'raw': st,
            }),
      ];

      cashbookReceipts.sort((a, b) => b['date'].toString().compareTo(a['date'].toString()));
      cashbookPayments.sort((a, b) => b['date'].toString().compareTo(a['date'].toString()));

      double rSum = 0.0;
      double cashReceipts = 0.0;

      for (var item in cashbookReceipts) {
        final amt = (item['amount'] as double);
        rSum += amt;
        final method = (item['method'] ?? '').toString().toLowerCase();
        if (method.contains('cash')) {
          cashReceipts += amt;
        }
      }

      double pSum = 0.0;
      double cashPayments = 0.0;

      for (var item in cashbookPayments) {
        final amt = (item['amount'] as double);
        pSum += amt;
        final method = (item['method'] ?? '').toString().toLowerCase();
        if (method.contains('cash')) {
          cashPayments += amt;
        }
      }

      // Fetch Bank Initial Balances directly from account_heads
      Map<String, double> bankAhInitialMap = {};
      try {
        final bankAhRes = await Supabase.instance.client
            .from('account_heads')
            .select('*')
            .eq('society_code', _societyCode!)
            .or('category_name.ilike.%bank%,head_name.ilike.%bank%');

        if (bankAhRes is List && bankAhRes.isNotEmpty) {
          for (var ah in bankAhRes) {
            final hName = (ah['head_name'] ?? '').toString();
            final initBal = (ah['initial_balance'] ?? 0.0).toDouble();
            bankAhInitialMap[hName.toLowerCase()] = initBal;
          }
        }
      } catch (_) {}

      // Fetch Banks & Compute Multi-Bank Breakdown (Bank 1, Bank 2 ... Bank N)
      List<Map<String, dynamic>> bankBreakdown = [];
      double totBankOpening = 0.0;
      double totBankCurrent = 0.0;

      try {
        final bankRes = await Supabase.instance.client
            .from('bank_accounts')
            .select('*')
            .eq('society_code', _societyCode!);

        if (bankRes is List && bankRes.isNotEmpty) {
          for (var b in bankRes) {
            final bName = b['bank_name'] ?? 'Bank';
            final acc = b['account_number'] ?? '';
            final accEnd = acc.length > 4 ? acc.substring(acc.length - 4) : acc;
            final String bLabel = '$bName (A/c $accEnd)';

            double opBal = 0.0;
            final String lookupKey = bLabel.toLowerCase();
            if (bankAhInitialMap.containsKey(lookupKey)) {
              opBal = bankAhInitialMap[lookupKey]!;
            } else {
              final matchedKey = bankAhInitialMap.keys.firstWhere(
                (k) => k.contains(bName.toLowerCase()) || (accEnd.isNotEmpty && k.contains(accEnd)),
                orElse: () => '',
              );
              if (matchedKey.isNotEmpty) {
                opBal = bankAhInitialMap[matchedKey]!;
              } else {
                opBal = (b['opening_balance'] ?? 0.0).toDouble();
              }
            }

            double bRec = 0.0;
            double bPay = 0.0;

            for (var r in cashbookReceipts) {
              final String m = (r['method'] ?? '').toString();
              if (m == bLabel || m.contains(bName) || (accEnd.isNotEmpty && m.contains(accEnd))) {
                bRec += (r['amount'] as double);
              }
            }

            for (var p in cashbookPayments) {
              final String m = (p['method'] ?? '').toString();
              if (m == bLabel || m.contains(bName) || (accEnd.isNotEmpty && m.contains(accEnd))) {
                bPay += (p['amount'] as double);
              }
            }

            final double curBal = opBal + bRec - bPay;
            totBankOpening += opBal;
            totBankCurrent += curBal;

            bankBreakdown.add({
              'bank_name': bName,
              'account_number': acc,
              'label': bLabel,
              'opening_balance': opBal,
              'current_balance': curBal,
            });
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _receiptsList = cashbookReceipts;
          _paymentsList = cashbookPayments;
          _totalReceipts = rSum;
          _totalPayments = pSum;

          _openingCashBalance = opCash;
          _totalBankOpening = totBankOpening;
          _cashRemaining = opCash + cashReceipts - cashPayments;
          _bankBalance = totBankCurrent;
          _bankBreakdownList = bankBreakdown;

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- CASH BREAKDOWN INTERACTIVE MODAL ---
  void _showCashBreakdownModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.55,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(height: 4, width: 40, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.money, color: Colors.teal, size: 28),
                      SizedBox(width: 10),
                      Text('Cash in Hand Breakdown', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildBreakdownRow('Opening Cash Balance', '₹ ${_openingCashBalance.toStringAsFixed(2)}', icon: Icons.login, color: Colors.blue.shade700),
                    const SizedBox(height: 12),
                    _buildBreakdownRow('Cash Receipts & Inflow', '₹ +${(_cashRemaining - _openingCashBalance > 0 ? _cashRemaining - _openingCashBalance : 0.0).toStringAsFixed(2)}', icon: Icons.arrow_downward, color: AppColors.primaryGreen),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 12),
                    _buildBreakdownRow('Current Cash Remaining', '₹ ${_cashRemaining.toStringAsFixed(2)}', icon: Icons.account_balance_wallet, color: Colors.teal.shade800, isBold: true),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- MULTI-BANK BREAKDOWN INTERACTIVE MODAL ---
  void _showBankBreakdownModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(height: 4, width: 40, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: const [
                        Icon(Icons.account_balance, color: Colors.indigo, size: 26),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Bank Accounts Breakdown',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textDark),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: _bankBreakdownList.isEmpty
                  ? const Center(child: Text('No linked bank accounts for this society.', style: TextStyle(color: AppColors.textMuted)))
                  : ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: _bankBreakdownList.length,
                      separatorBuilder: (c, i) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        final b = _bankBreakdownList[index];
                        final String label = b['label'] ?? 'Bank Account';
                        final double opBal = (b['opening_balance'] as double);
                        final double curBal = (b['current_balance'] as double);

                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: Colors.indigo.shade50,
                                    child: Icon(Icons.account_balance, color: Colors.indigo.shade700, size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark), overflow: TextOverflow.ellipsis),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 12),
                              _buildBreakdownRow('Opening Amount (Bank ${index + 1})', '₹ ${opBal.toStringAsFixed(2)}', icon: Icons.login, color: Colors.blue.shade700),
                              const SizedBox(height: 8),
                              _buildBreakdownRow('Current Balance (Bank ${index + 1})', '₹ ${curBal.toStringAsFixed(2)}', icon: Icons.account_balance_wallet, color: AppColors.primaryGreen, isBold: true),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppColors.headerDark,
                borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Opening Bank Amount', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      Text('₹ ${_totalBankOpening.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Current Bank Balance', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                      Text('₹ ${_bankBalance.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.w900, fontSize: 18)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(String label, String amount, {required IconData icon, required Color color, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, color: isBold ? AppColors.textDark : AppColors.textMuted, fontWeight: isBold ? FontWeight.bold : FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(amount, style: TextStyle(fontSize: 14, color: isBold ? color : AppColors.textDark, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold)),
      ],
    );
  }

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
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBreadcrumbs(context),
                  const SizedBox(height: 24),
                  _buildAccountsHighlight(),
                  const SizedBox(height: 24),
                  _buildReceiptsSection(context),
                  const SizedBox(height: 24),
                  _buildPaymentsSection(context),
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
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.pop(context),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cashbook',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.limeGreen.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Society: ${_societyCode ?? "General"} • Live Financial Ledger',
                    style: const TextStyle(color: AppColors.limeGreen, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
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
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _fetchCashBookData,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.refresh, color: AppColors.limeGreen, size: 24),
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
            const Text('Cashbook', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        Row(
          children: const [
            Icon(Icons.circle, color: AppColors.primaryGreen, size: 8),
            SizedBox(width: 6),
            Text('Live sync', style: TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        )
      ],
    );
  }

  Widget _buildAccountsHighlight() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.headerDark.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: const [
                Icon(Icons.account_balance_wallet_outlined, color: AppColors.limeGreen, size: 24),
                SizedBox(width: 8),
                Text('Accounts Overview', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildAccountStat('Opening Balance', '₹ ${_openingBalance.toStringAsFixed(0)}', Icons.login, Colors.blue.shade700, Colors.blue.shade50)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildAccountStat('Closing Balance', '₹ ${_closingBalance.toStringAsFixed(0)}', Icons.logout, Colors.purple.shade700, Colors.purple.shade50)),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildAccountStat('Total Receipts', '₹ +${_totalReceipts.toStringAsFixed(0)}', Icons.arrow_downward, AppColors.primaryGreen, AppColors.lightGreenSurface)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildAccountStat('Total Payments', '₹ -${_totalPayments.toStringAsFixed(0)}', Icons.arrow_upward, Colors.red.shade700, Colors.red.shade50)),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _showCashBreakdownModal,
                        borderRadius: BorderRadius.circular(12),
                        child: _buildAccountStat('Cash Remaining', '₹ ${_cashRemaining.toStringAsFixed(0)}', Icons.money, Colors.teal.shade700, Colors.teal.shade50),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _showBankBreakdownModal,
                        borderRadius: BorderRadius.circular(12),
                        child: _buildAccountStat('Bank Balance', '₹ ${_bankBalance.toStringAsFixed(0)}', Icons.account_balance, Colors.indigo.shade700, Colors.indigo.shade50),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountStat(String title, String amount, IconData icon, Color iconColor, Color bgColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(amount, style: TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildReceiptsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: AppColors.headerDark, borderRadius: BorderRadius.circular(6)),
                  child: const Icon(Icons.arrow_downward, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 8),
                Text('Recent Receipts (${_receiptsList.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.headerDark)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (_isLoading)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)))
        else if (_receiptsList.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const Center(child: Text('No receipt transactions recorded yet.', style: TextStyle(color: AppColors.textMuted))),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _receiptsList.length > 5 ? 5 : _receiptsList.length,
            separatorBuilder: (c, i) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final r = _receiptsList[index];
              return _buildTransactionCard(
                isReceipt: true,
                invoiceNo: r['invoice_no'] ?? 'N/A',
                date: r['date'] ?? 'N/A',
                name: r['name'] ?? 'N/A',
                accountHead: '${r['accountHead']} • ${r['source']}',
                method: r['method'] ?? 'Cash',
                amount: '₹ ${(r['amount'] as double).toStringAsFixed(2)}',
                themeColor: AppColors.headerDark,
                raw: Map<String, dynamic>.from(r['raw'] ?? {}),
              );
            },
          ),
      ],
    );
  }

  Widget _buildPaymentsSection(BuildContext context) {
    final Color dangerRedDark = Colors.red.shade900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: dangerRedDark, borderRadius: BorderRadius.circular(6)),
                  child: const Icon(Icons.arrow_upward, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 8),
                Text('Recent Payments (${_paymentsList.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: dangerRedDark)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (_isLoading)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)))
        else if (_paymentsList.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const Center(child: Text('No payment transactions recorded yet.', style: TextStyle(color: AppColors.textMuted))),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _paymentsList.length > 5 ? 5 : _paymentsList.length,
            separatorBuilder: (c, i) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final p = _paymentsList[index];
              return _buildTransactionCard(
                isReceipt: false,
                invoiceNo: p['invoice_no'] ?? 'N/A',
                date: p['date'] ?? 'N/A',
                name: p['name'] ?? 'N/A',
                accountHead: '${p['accountHead']} • ${p['source']}',
                method: p['method'] ?? 'Cash',
                amount: '₹ ${(p['amount'] as double).toStringAsFixed(2)}',
                themeColor: dangerRedDark,
                raw: Map<String, dynamic>.from(p['raw'] ?? {}),
              );
            },
          ),
      ],
    );
  }

  void _showItemizedTransactionModal(Map<String, dynamic> raw, bool isReceipt) {
    final String inv = (raw['invoice_no'] ?? 'N/A').toString();
    final String date = (raw['receipt_date'] ?? raw['payment_date'] ?? raw['transfer_date'] ?? raw['interest_date'] ?? raw['date'] ?? 'Today').toString();
    final String party = (raw['member_name'] ?? raw['vendor_name'] ?? raw['bank_account'] ?? raw['name'] ?? 'N/A').toString();
    final String refCode = raw['flat_no'] != null
        ? 'Flat: ${raw['flat_no']}'
        : (raw['vendor_code'] != null ? 'Vendor: ${raw['vendor_code']}' : (raw['bank_account'] != null ? 'Bank Interest' : 'Self Transfer'));
    final double total = (raw['total_amount'] ?? raw['amount'] ?? 0.0).toDouble();
    final String method = (raw['payment_method'] ?? raw['method'] ?? raw['bank_account'] ?? 'Direct Transfer').toString();
    final List<dynamic> details = raw['account_details'] as List? ?? [];
    final double fineAmt = double.tryParse((raw['fine_amount'] ?? 0).toString()) ?? 0.0;
    final String note = (raw['note'] ?? '').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.70,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(height: 4, width: 40, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: isReceipt ? AppColors.lightGreenSurface : Colors.orange.shade50,
                        child: Icon(isReceipt ? Icons.call_received : Icons.call_made, color: isReceipt ? AppColors.primaryGreen : Colors.orange.shade700, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Text('Inv: $inv', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailRow('Date', date),
                    _buildDetailRow('Party / Reference', '$party ($refCode)'),
                    _buildDetailRow('Clearing Method', method),
                    if (note.isNotEmpty) _buildDetailRow('Note / Remarks', note),
                    const SizedBox(height: 16),

                    const Text('ITEMIZED ACCOUNT HEADS BREAKDOWN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted, letterSpacing: 0.8)),
                    const SizedBox(height: 10),

                    if (details.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(10)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(raw['accountHead'] ?? (isReceipt ? 'Receipt' : 'Payment'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                            Text('₹ ${total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: details.length,
                        separatorBuilder: (c, i) => const SizedBox(height: 8),
                        itemBuilder: (context, dIdx) {
                          final item = details[dIdx];
                          final String headName = (item['head_name'] ?? 'Account Head').toString();
                          final double itemAmt = double.tryParse((item['amount'] ?? 0).toString()) ?? 0.0;

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.appBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.subdirectory_arrow_right, size: 16, color: AppColors.primaryGreen),
                                    const SizedBox(width: 8),
                                    Text(headName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                                  ],
                                ),
                                Text('₹ ${itemAmt.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                              ],
                            ),
                          );
                        },
                      ),

                    if (fineAmt > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Fine / Penalty Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.orange)),
                            Text('₹ ${fineAmt.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.orange)),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Voucher Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                        Text('₹ ${total.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: isReceipt ? AppColors.primaryGreen : Colors.red.shade700)),
                      ],
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Downloading PDF Voucher for $inv...'), backgroundColor: AppColors.primaryGreen),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.download_outlined, size: 20),
                        label: const Text('Download Official PDF Voucher', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
          Text(value, style: const TextStyle(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildTransactionCard({
    required bool isReceipt,
    required String invoiceNo,
    required String date,
    required String name,
    required String accountHead,
    required String method,
    required String amount,
    required Color themeColor,
    required Map<String, dynamic> raw,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showItemizedTransactionModal(raw, isReceipt),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(6)),
                          child: Text('Inv: $invoiceNo', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textDark)),
                        ),
                        const SizedBox(width: 8),
                        Text(date, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                    Text(amount, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: isReceipt ? AppColors.primaryGreen : Colors.red.shade700)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: isReceipt ? AppColors.lightGreenSurface : Colors.orange.shade50, shape: BoxShape.circle),
                      child: Icon(isReceipt ? Icons.call_received : Icons.call_made, color: isReceipt ? AppColors.primaryGreen : Colors.orange.shade700, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                          const SizedBox(height: 2),
                          Text('$accountHead • Via $method', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}
