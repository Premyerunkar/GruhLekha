import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'activity_logger.dart';
import 'main.dart'; // To access AppColors

class ReceiptLineItem {
  String selectedHead;
  TextEditingController amountCtrl;
  ReceiptLineItem({required this.selectedHead, required this.amountCtrl});
}

class EntryBookScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialAccountHead;
  final double? initialAmount;

  const EntryBookScreen({
    super.key,
    this.initialSocietyCode,
    this.initialAccountHead,
    this.initialAmount,
  });

  @override
  State<EntryBookScreen> createState() => _EntryBookScreenState();
}

class _EntryBookScreenState extends State<EntryBookScreen> {
  String? _societyCode;
  List<Map<String, dynamic>> _allAccountHeads = [];
  bool _isLoadingHeads = true;
  RealtimeChannel? _realtimeChannel;

  // --- RECEIPTS TAB STATE & CONTROLLERS ---
  DateTime _receiptDate = DateTime.now();
  String _receiptInvoiceNo = 'REC-2025-0001';
  final TextEditingController _receiptFlatCtrl = TextEditingController();
  final TextEditingController _receiptMemberNameCtrl = TextEditingController();
  final TextEditingController _receiptFineCtrl = TextEditingController();
  final TextEditingController _receiptNoteCtrl = TextEditingController();

  List<ReceiptLineItem> _receiptLineItems = [
    ReceiptLineItem(selectedHead: 'Select Head', amountCtrl: TextEditingController()),
  ];

  List<String> _paymentClearingOptions = ['Cash in Hand'];
  String _selectedPaymentMethod = 'Cash in Hand';
  bool _isFetchingMember = false;
  String? _memberFetchError;
  bool _isSavingReceipt = false;

  double _memberNetRemainingDues = 999999.0;
  bool _isCheckingDues = false;

  // --- PAYMENTS TAB STATE & CONTROLLERS ---
  DateTime _paymentDate = DateTime.now();
  String _paymentInvoiceNo = 'PAY-2025-0001';
  final TextEditingController _paymentVendorCodeCtrl = TextEditingController();
  final TextEditingController _paymentVendorNameCtrl = TextEditingController();
  final TextEditingController _paymentFineCtrl = TextEditingController();
  final TextEditingController _paymentNoteCtrl = TextEditingController();

  List<ReceiptLineItem> _paymentLineItems = [
    ReceiptLineItem(selectedHead: 'Select Head', amountCtrl: TextEditingController()),
  ];

  String _selectedPaymentMethodForPayments = 'Cash in Hand';
  bool _isFetchingVendor = false;
  String? _vendorFetchError;
  bool _isSavingPayment = false;

  // --- SELF TRANSFER TAB STATE & CONTROLLERS ---
  DateTime _selfTransferDate = DateTime.now();
  String _selfTransferInvoiceNo = 'ST-2025-0001';
  String _selectedFromAccount = 'Cash in Hand';
  String _selectedToAccount = 'Cash in Hand';
  final TextEditingController _selfTransferAmountCtrl = TextEditingController();
  final TextEditingController _selfTransferNoteCtrl = TextEditingController();
  bool _isSavingSelfTransfer = false;

  // --- BANK INTEREST TAB STATE & CONTROLLERS ---
  DateTime _bankInterestDate = DateTime.now();
  String _bankInterestInvoiceNo = 'BI-2025-0001';
  String _selectedInterestBank = 'Select Bank';
  final TextEditingController _bankInterestAmountCtrl = TextEditingController();
  final TextEditingController _bankInterestNoteCtrl = TextEditingController();
  bool _isSavingBankInterest = false;

  // Selected values for static account head rows in Journal tab
  String _selectedJournalHead1 = 'Select Head';
  String _selectedJournalHead2 = 'Select Head';

  bool _sessionIsSuperAdmin = false;
  String? _sessionRole;
  String? _sessionFlatNo;
  String? _sessionUsername;

  bool get _isOnlySuperAdmin {
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'superadmin';
    }
    return false;
  }

  bool get _isResident {
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'resident';
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _societyCode = widget.initialSocietyCode;

    if (widget.initialAccountHead != null || widget.initialAmount != null) {
      final String head = widget.initialAccountHead ?? 'Member contribution';
      final String amtStr = (widget.initialAmount != null && widget.initialAmount! > 0)
          ? widget.initialAmount!.toStringAsFixed(0)
          : '';
      _receiptLineItems = [
        ReceiptLineItem(selectedHead: head, amountCtrl: TextEditingController(text: amtStr)),
      ];
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadSessionFromPrefs();
      _fetchAccountHeads();
      _fetchSocietyBanks();
      _updateInvoiceNumbersRealtime();
      _setupRealtimeSubscription();
    });
  }

  Future<void> _loadSessionFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? role = prefs.getString('role');
      final bool isSuper = prefs.getBool('is_superadmin') ?? false;
      final String? code = prefs.getString('society_code');
      final String? flat = prefs.getString('flat_no');
      final String? user = prefs.getString('username');

      if (mounted) {
        setState(() {
          _sessionRole = role;
          _sessionIsSuperAdmin = isSuper || (role?.toLowerCase() == 'superadmin');
          _sessionFlatNo = flat;
          _sessionUsername = user;
          if (_societyCode == null || _societyCode!.isEmpty) {
            _societyCode = code;
          }
        });

        if (_isResident && _sessionFlatNo != null && _sessionFlatNo!.isNotEmpty) {
          _receiptFlatCtrl.text = _sessionFlatNo!;
          _fetchMemberByFlat(_sessionFlatNo!);
        }

        if (_isOnlySuperAdmin && widget.initialSocietyCode == null) {
          _promptSocietySelection();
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
                            Icon(Icons.menu_book, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Entry Book', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Create transaction entries for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    });
                                    _fetchAccountHeads();
                                    _fetchSocietyBanks();
                                    _updateInvoiceNumbersRealtime();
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

  void _setupRealtimeSubscription() {
    if (_societyCode == null) return;
    try {
      if (_realtimeChannel != null) {
        Supabase.instance.client.removeChannel(_realtimeChannel!);
      }
      _realtimeChannel = Supabase.instance.client
          .channel('public:entry_book_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'account_heads',
            callback: (payload) => _fetchAccountHeads(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_accounts',
            callback: (payload) => _fetchSocietyBanks(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) {
              _updateInvoiceNumbersRealtime();
              if (_receiptFlatCtrl.text.isNotEmpty) {
                _checkNetRemainingDuesForFlat(_receiptFlatCtrl.text);
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) => _updateInvoiceNumbersRealtime(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'self_transfers',
            callback: (payload) => _updateInvoiceNumbersRealtime(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_interests',
            callback: (payload) => _updateInvoiceNumbersRealtime(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _receiptFlatCtrl.dispose();
    _receiptMemberNameCtrl.dispose();
    _receiptFineCtrl.dispose();
    _receiptNoteCtrl.dispose();
    for (var item in _receiptLineItems) {
      item.amountCtrl.dispose();
    }

    _paymentVendorCodeCtrl.dispose();
    _paymentVendorNameCtrl.dispose();
    _paymentFineCtrl.dispose();
    _paymentNoteCtrl.dispose();
    for (var item in _paymentLineItems) {
      item.amountCtrl.dispose();
    }

    _selfTransferAmountCtrl.dispose();
    _selfTransferNoteCtrl.dispose();

    _bankInterestAmountCtrl.dispose();
    _bankInterestNoteCtrl.dispose();

    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  Future<void> _fetchAccountHeads() async {
    try {
      dynamic query = Supabase.instance.client.from('account_heads').select('*');
      if (_societyCode != null && _societyCode!.isNotEmpty) {
        query = query.eq('society_code', _societyCode!);
      }
      final response = await query.order('head_name', ascending: true);

      if (mounted && response is List && response.isNotEmpty) {
        setState(() {
          _allAccountHeads = List<Map<String, dynamic>>.from(response);
          _isLoadingHeads = false;
        });
      } else {
        _useDefaultHeads();
      }
    } catch (_) {
      _useDefaultHeads();
    }
  }

  Future<void> _fetchSocietyBanks() async {
    if (_societyCode == null) return;
    try {
      final res = await Supabase.instance.client
          .from('bank_accounts')
          .select('*')
          .eq('society_code', _societyCode!);

      if (mounted && res is List && res.isNotEmpty) {
        final List<String> banks = [];
        for (var b in res) {
          final bName = b['bank_name'] ?? 'Bank';
          final acc = b['account_number'] ?? '';
          final accEnd = acc.length > 4 ? acc.substring(acc.length - 4) : acc;
          banks.add('$bName (A/c $accEnd)');
        }
        setState(() {
          _paymentClearingOptions = ['Cash in Hand', ...banks];
          if (!_paymentClearingOptions.contains(_selectedPaymentMethod)) {
            _selectedPaymentMethod = _paymentClearingOptions.first;
          }
          if (!_paymentClearingOptions.contains(_selectedPaymentMethodForPayments)) {
            _selectedPaymentMethodForPayments = _paymentClearingOptions.first;
          }
          if (!_paymentClearingOptions.contains(_selectedFromAccount)) {
            _selectedFromAccount = _paymentClearingOptions.first;
          }
          if (!_paymentClearingOptions.contains(_selectedToAccount)) {
            _selectedToAccount = _paymentClearingOptions.length > 1 ? _paymentClearingOptions[1] : _paymentClearingOptions.first;
          }
          if (banks.isNotEmpty && _selectedInterestBank == 'Select Bank') {
            _selectedInterestBank = banks.first;
          }
        });
      }
    } catch (_) {}
  }

  void _useDefaultHeads() {
    if (mounted) {
      setState(() {
        _allAccountHeads = [
          {'head_name': 'Maintenance Charges', 'visible_receipts': true, 'visible_payments': false, 'visible_journal': true},
          {'head_name': 'Member contribution', 'visible_receipts': true, 'visible_payments': false, 'visible_journal': true},
          {'head_name': 'Water Charges', 'visible_receipts': false, 'visible_payments': true, 'visible_journal': true},
          {'head_name': 'Electricity Bill', 'visible_receipts': false, 'visible_payments': true, 'visible_journal': true},
          {'head_name': 'Lift AMC', 'visible_receipts': false, 'visible_payments': true, 'visible_journal': true},
          {'head_name': 'Cash in hand', 'visible_receipts': true, 'visible_payments': true, 'visible_journal': true},
          {'head_name': 'Sinking funds', 'visible_receipts': true, 'visible_payments': false, 'visible_journal': true},
          {'head_name': 'Audit Fees', 'visible_receipts': false, 'visible_payments': true, 'visible_journal': true},
        ];
        _isLoadingHeads = false;
      });
    }
  }

  List<String> _getHeadsForType(String type) {
    List<String> list = ['Select Head'];
    for (var h in _allAccountHeads) {
      bool isVisible = false;
      if (type == 'Receipts' && (h['visible_receipts'] == true)) isVisible = true;
      if (type == 'Payments' && (h['visible_payments'] == true)) isVisible = true;
      if (type == 'Self Transfer' && (h['visible_self_transfer'] == true)) isVisible = true;
      if (type == 'Journal' && (h['visible_journal'] == true)) isVisible = true;

      final name = h['head_name']?.toString() ?? '';
      if (name.isNotEmpty && !list.contains(name)) {
        if (isVisible || _allAccountHeads.length <= 4) {
          list.add(name);
        }
      }
    }
    return list;
  }

  Future<void> _checkNetRemainingDuesForFlat(String flatNo) async {
    if (_societyCode == null || flatNo.trim().isEmpty) return;
    setState(() => _isCheckingDues = true);

    try {
      final mRes = await Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', _societyCode!)
          .eq('flat_no', flatNo.trim());

      if (mRes is List && mRes.isNotEmpty) {
        final m = mRes.first;
        final double prevOut = double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0.0;
        final double monthly = double.tryParse((m['monthly_contribution'] ?? 0).toString()) ?? 0.0;
        final double annual = double.tryParse((m['annual_contribution'] ?? (monthly * 12)).toString()) ?? (monthly * 12);
        final double totalAllowedDues = prevOut + annual;

        final pastRecs = await Supabase.instance.client
            .from('receipts')
            .select('*')
            .eq('society_code', _societyCode!)
            .eq('flat_no', flatNo.trim());

        double totalPaidSoFar = 0.0;
        if (pastRecs is List && pastRecs.isNotEmpty) {
          for (var pr in pastRecs) {
            final List<dynamic> details = pr['account_details'] as List? ?? [];
            if (details.isNotEmpty) {
              for (var d in details) {
                final String hName = (d['head_name'] ?? '').toString().toLowerCase();
                if (hName.contains('contribution') || hName.contains('maintenance')) {
                  totalPaidSoFar += (d['amount'] ?? 0.0).toDouble();
                }
              }
            } else {
              totalPaidSoFar += (pr['total_amount'] ?? 0.0).toDouble();
            }
          }
        }

        final double netDues = totalAllowedDues - totalPaidSoFar;
        if (mounted) {
          setState(() {
            _memberNetRemainingDues = netDues < 0 ? 0.0 : netDues;
            _isCheckingDues = false;
          });
        }
      } else {
        if (mounted) setState(() => _isCheckingDues = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isCheckingDues = false);
    }
  }

  // --- SUFFICIENT BALANCE CALCULATOR ---
  Future<double> _getAvailableAccountBalance(String accountLabel) async {
    if (_societyCode == null) return 0.0;

    final isCash = accountLabel.toLowerCase().contains('cash');
    double openingBalance = 0.0;
    double totalInflow = 0.0;
    double totalOutflow = 0.0;

    try {
      if (isCash) {
        final ahRes = await Supabase.instance.client
            .from('account_heads')
            .select('*')
            .eq('society_code', _societyCode!)
            .ilike('head_name', '%cash%');
        if (ahRes is List && ahRes.isNotEmpty) {
          for (var ah in ahRes) {
            openingBalance += (ah['initial_balance'] ?? 0.0).toDouble();
          }
        }
      } else {
        final bankRes = await Supabase.instance.client
            .from('bank_accounts')
            .select('*')
            .eq('society_code', _societyCode!);

        if (bankRes is List && bankRes.isNotEmpty) {
          for (var b in bankRes) {
            final bName = (b['bank_name'] ?? '').toString();
            final acc = (b['account_number'] ?? '').toString();
            final accEnd = acc.length > 4 ? acc.substring(acc.length - 4) : acc;
            final String label = '$bName (A/c $accEnd)';

            if (accountLabel == label || accountLabel.contains(bName) || (accEnd.isNotEmpty && accountLabel.contains(accEnd))) {
              openingBalance += (b['opening_balance'] ?? 0.0).toDouble();
            }
          }
        }
      }

      // Fetch Inflows
      final rRes = await Supabase.instance.client
          .from('receipts')
          .select('total_amount, payment_method')
          .eq('society_code', _societyCode!);

      if (rRes is List && rRes.isNotEmpty) {
        for (var r in rRes) {
          final String m = (r['payment_method'] ?? '').toString();
          if (m == accountLabel || (isCash && m.toLowerCase().contains('cash')) || (!isCash && m.contains(accountLabel))) {
            totalInflow += (r['total_amount'] ?? 0.0).toDouble();
          }
        }
      }

      if (!isCash) {
        final biRes = await Supabase.instance.client
            .from('bank_interests')
            .select('total_amount, bank_account')
            .eq('society_code', _societyCode!);

        if (biRes is List && biRes.isNotEmpty) {
          for (var bi in biRes) {
            final String ba = (bi['bank_account'] ?? '').toString();
            if (ba == accountLabel || accountLabel.contains(ba)) {
              totalInflow += (bi['total_amount'] ?? 0.0).toDouble();
            }
          }
        }
      }

      final stInRes = await Supabase.instance.client
          .from('self_transfers')
          .select('total_amount, to_account')
          .eq('society_code', _societyCode!);

      if (stInRes is List && stInRes.isNotEmpty) {
        for (var st in stInRes) {
          final String toAcc = (st['to_account'] ?? '').toString();
          if (toAcc == accountLabel || (isCash && toAcc.toLowerCase().contains('cash')) || (!isCash && toAcc.contains(accountLabel))) {
            totalInflow += (st['total_amount'] ?? 0.0).toDouble();
          }
        }
      }

      // Fetch Outflows
      final pRes = await Supabase.instance.client
          .from('payments')
          .select('total_amount, payment_method')
          .eq('society_code', _societyCode!);

      if (pRes is List && pRes.isNotEmpty) {
        for (var p in pRes) {
          final String m = (p['payment_method'] ?? '').toString();
          if (m == accountLabel || (isCash && m.toLowerCase().contains('cash')) || (!isCash && m.contains(accountLabel))) {
            totalOutflow += (p['total_amount'] ?? 0.0).toDouble();
          }
        }
      }

      final stOutRes = await Supabase.instance.client
          .from('self_transfers')
          .select('total_amount, from_account')
          .eq('society_code', _societyCode!);

      if (stOutRes is List && stOutRes.isNotEmpty) {
        for (var st in stOutRes) {
          final String fromAcc = (st['from_account'] ?? '').toString();
          if (fromAcc == accountLabel || (isCash && fromAcc.toLowerCase().contains('cash')) || (!isCash && fromAcc.contains(accountLabel))) {
            totalOutflow += (st['total_amount'] ?? 0.0).toDouble();
          }
        }
      }
    } catch (_) {}

    final double available = openingBalance + totalInflow - totalOutflow;
    return available < 0 ? 0.0 : available;
  }

  void _showInsufficientBalanceModal({
    required String accountName,
    required double requiredAmount,
    required double availableBalance,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle),
              child: const Icon(Icons.error_outline, color: Colors.red, size: 44),
            ),
            const SizedBox(height: 12),
            const Text('Insufficient Funds!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textDark)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The transaction cannot proceed because the required amount exceeds the available funds in this source account.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.appBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Source Account:', style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                      Expanded(child: Text(accountName, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: AppColors.textDark, fontWeight: FontWeight.bold))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Available Balance:', style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                      Text('₹ ${availableBalance.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Transaction Amount:', style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                      Text('₹ ${requiredAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, color: Colors.red, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Adjust Amount / Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  void _showAllDuesClearedWarningModal({required String flatNo, required String memberName}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: AppColors.lightGreenSurface, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_outline, color: AppColors.primaryGreen, size: 48),
            ),
            const SizedBox(height: 12),
            const Text('All Dues Cleared!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textDark)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'All maintenance & contribution dues for Flat $flatNo ($memberName) have already been fully cleared for the current financial year.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: AppColors.lightGreenSurface, borderRadius: BorderRadius.circular(8)),
              child: const Text('STATUS: ZERO OUTSTANDING DUES ✓', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Acknowledge', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  void _showOverpaymentWarningModal({
    required String flatNo,
    required String memberName,
    required double attemptedAmount,
    required double remainingDues,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.orange.shade50, shape: BoxShape.circle),
              child: Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 44),
            ),
            const SizedBox(height: 12),
            const Text('Excess Payment Not Allowed!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textDark)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The entered receipt amount exceeds the total remaining outstanding dues for Flat $flatNo ($memberName). Overpayment is not permitted.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.appBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Remaining Dues:', style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                      Text('₹ ${remainingDues.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Attempted Receipt Amount:', style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                      Text('₹ ${attemptedAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, color: Colors.red, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Adjust Receipt Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  // --- AUTO FETCHERS ---
  Future<void> _fetchMemberByFlat(String flatNo) async {
    final queryFlat = flatNo.trim();
    if (_societyCode == null || queryFlat.isEmpty) {
      setState(() {
        _receiptMemberNameCtrl.clear();
        _memberFetchError = null;
      });
      return;
    }

    setState(() {
      _isFetchingMember = true;
      _memberFetchError = null;
    });

    try {
      final res = await Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', _societyCode!)
          .eq('flat_no', queryFlat);

      if (mounted) {
        if (res is List && res.isNotEmpty) {
          final m = res.first;
          setState(() {
            _receiptMemberNameCtrl.text = m['member_name'] ?? m['name'] ?? 'Member';
            _isFetchingMember = false;
            _memberFetchError = null;
          });
          _checkNetRemainingDuesForFlat(queryFlat);
        } else {
          setState(() {
            _receiptMemberNameCtrl.clear();
            _isFetchingMember = false;
            _memberFetchError = 'No member associated with flat "$queryFlat" in this society.';
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _receiptMemberNameCtrl.clear();
          _isFetchingMember = false;
          _memberFetchError = 'Error fetching member for flat "$queryFlat"';
        });
      }
    }
  }

  Future<void> _fetchVendorByCode(String code) async {
    final queryCode = code.trim();
    if (_societyCode == null || queryCode.isEmpty) {
      setState(() {
        _paymentVendorNameCtrl.clear();
        _vendorFetchError = null;
      });
      return;
    }

    setState(() {
      _isFetchingVendor = true;
      _vendorFetchError = null;
    });

    try {
      final res = await Supabase.instance.client
          .from('vendors')
          .select('*')
          .eq('society_code', _societyCode!)
          .eq('vendor_code', queryCode);

      if (mounted) {
        if (res is List && res.isNotEmpty) {
          final v = res.first;
          setState(() {
            _paymentVendorNameCtrl.text = v['vendor_name'] ?? 'Vendor';
            _isFetchingVendor = false;
            _vendorFetchError = null;
          });
        } else {
          setState(() {
            _paymentVendorNameCtrl.clear();
            _isFetchingVendor = false;
            _vendorFetchError = 'No vendor associated with code "$queryCode" in this society.';
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _paymentVendorNameCtrl.clear();
          _isFetchingVendor = false;
          _vendorFetchError = 'Error fetching vendor for code "$queryCode"';
        });
      }
    }
  }

  // --- REALTIME CONCURRENCY SAFE INVOICE GENERATORS ---
  Future<void> _updateInvoiceNumbersRealtime() async {
    final rInv = await _generateReceiptInvoiceNo();
    final pInv = await _generatePaymentInvoiceNo();
    final stInv = await _generateSelfTransferInvoiceNo();
    final biInv = await _generateBankInterestInvoiceNo();
    if (mounted) {
      setState(() {
        _receiptInvoiceNo = rInv;
        _paymentInvoiceNo = pInv;
        _selfTransferInvoiceNo = stInv;
        _bankInterestInvoiceNo = biInv;
      });
    }
  }

  Future<String> _generateReceiptInvoiceNo() async {
    final year = DateTime.now().year;
    final prefix = 'REC-$year-';
    try {
      if (_societyCode != null) {
        final res = await Supabase.instance.client
            .from('receipts')
            .select('invoice_no')
            .eq('society_code', _societyCode!)
            .like('invoice_no', '$prefix%')
            .order('invoice_no', ascending: false)
            .limit(1);

        if (res is List && res.isNotEmpty) {
          final lastInv = res.first['invoice_no'].toString();
          final numStr = lastInv.replaceAll(prefix, '');
          final lastNum = int.tryParse(numStr) ?? 0;
          final nextNum = lastNum + 1;
          return '$prefix${nextNum.toString().padLeft(4, '0')}';
        }
      }
    } catch (_) {}
    return '${prefix}0001';
  }

  Future<String> _generatePaymentInvoiceNo() async {
    final year = DateTime.now().year;
    final prefix = 'PAY-$year-';
    try {
      if (_societyCode != null) {
        final res = await Supabase.instance.client
            .from('payments')
            .select('invoice_no')
            .eq('society_code', _societyCode!)
            .like('invoice_no', '$prefix%')
            .order('invoice_no', ascending: false)
            .limit(1);

        if (res is List && res.isNotEmpty) {
          final lastInv = res.first['invoice_no'].toString();
          final numStr = lastInv.replaceAll(prefix, '');
          final lastNum = int.tryParse(numStr) ?? 0;
          final nextNum = lastNum + 1;
          return '$prefix${nextNum.toString().padLeft(4, '0')}';
        }
      }
    } catch (_) {}
    return '${prefix}0001';
  }

  Future<String> _generateSelfTransferInvoiceNo() async {
    final year = DateTime.now().year;
    final prefix = 'ST-$year-';
    try {
      if (_societyCode != null) {
        final res = await Supabase.instance.client
            .from('self_transfers')
            .select('invoice_no')
            .eq('society_code', _societyCode!)
            .like('invoice_no', '$prefix%')
            .order('invoice_no', ascending: false)
            .limit(1);

        if (res is List && res.isNotEmpty) {
          final lastInv = res.first['invoice_no'].toString();
          final numStr = lastInv.replaceAll(prefix, '');
          final lastNum = int.tryParse(numStr) ?? 0;
          final nextNum = lastNum + 1;
          return '$prefix${nextNum.toString().padLeft(4, '0')}';
        }
      }
    } catch (_) {}
    return '${prefix}0001';
  }

  Future<String> _generateBankInterestInvoiceNo() async {
    final year = DateTime.now().year;
    final prefix = 'BI-$year-';
    try {
      if (_societyCode != null) {
        final res = await Supabase.instance.client
            .from('bank_interests')
            .select('invoice_no')
            .eq('society_code', _societyCode!)
            .like('invoice_no', '$prefix%')
            .order('invoice_no', ascending: false)
            .limit(1);

        if (res is List && res.isNotEmpty) {
          final lastInv = res.first['invoice_no'].toString();
          final numStr = lastInv.replaceAll(prefix, '');
          final lastNum = int.tryParse(numStr) ?? 0;
          final nextNum = lastNum + 1;
          return '$prefix${nextNum.toString().padLeft(4, '0')}';
        }
      }
    } catch (_) {}
    return '${prefix}0001';
  }

  // --- DYNAMIC TOTAL CALCULATIONS ---
  double get _calculatedReceiptTotal {
    double total = 0.0;
    for (var item in _receiptLineItems) {
      final amt = double.tryParse(item.amountCtrl.text.trim()) ?? 0.0;
      total += amt;
    }
    final fine = double.tryParse(_receiptFineCtrl.text.trim()) ?? 0.0;
    total += fine;
    return total;
  }

  double get _calculatedMemberContribTotal {
    double sum = 0.0;
    for (var item in _receiptLineItems) {
      final String hName = item.selectedHead.toLowerCase();
      if (hName.contains('contribution') || hName.contains('maintenance')) {
        final amt = double.tryParse(item.amountCtrl.text.trim()) ?? 0.0;
        sum += amt;
      }
    }
    return sum;
  }

  double get _calculatedPaymentTotal {
    double total = 0.0;
    for (var item in _paymentLineItems) {
      final amt = double.tryParse(item.amountCtrl.text.trim()) ?? 0.0;
      total += amt;
    }
    final fine = double.tryParse(_paymentFineCtrl.text.trim()) ?? 0.0;
    total -= fine;
    return total < 0 ? 0.0 : total;
  }

  // --- SAVE TRANSACTIONS ---
  Future<void> _saveReceiptEntry() async {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    final flatNo = _receiptFlatCtrl.text.trim();
    final memberName = _receiptMemberNameCtrl.text.trim();

    if (flatNo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Flat Number is mandatory')));
      return;
    }

    if (memberName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Valid Member Name is mandatory. Please check Flat Number.')));
      return;
    }

    final validLineItems = <Map<String, dynamic>>[];
    for (var item in _receiptLineItems) {
      final head = item.selectedHead;
      final amt = double.tryParse(item.amountCtrl.text.trim()) ?? 0.0;
      if (head != 'Select Head' && amt > 0) {
        validLineItems.add({'head_name': head, 'amount': amt});
      }
    }

    if (validLineItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('At least one valid Account Head with Amount > 0 is mandatory')));
      return;
    }

    final fineAmt = double.tryParse(_receiptFineCtrl.text.trim()) ?? 0.0;
    final totalAmt = _calculatedReceiptTotal;

    setState(() => _isSavingReceipt = true);

    // --- VERIFY IF DUES FOR THIS FLAT ARE FULLY CLEARED OR OVERPAID ---
    try {
      final mRes = await Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', _societyCode!)
          .eq('flat_no', flatNo);

      if (mRes is List && mRes.isNotEmpty) {
        final m = mRes.first;
        final double prevOut = double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0.0;
        final double monthly = double.tryParse((m['monthly_contribution'] ?? 0).toString()) ?? 0.0;
        final double annual = double.tryParse((m['annual_contribution'] ?? (monthly * 12)).toString()) ?? (monthly * 12);
        final double totalAllowedDues = prevOut + annual;

        final pastRecs = await Supabase.instance.client
            .from('receipts')
            .select('*')
            .eq('society_code', _societyCode!)
            .eq('flat_no', flatNo);

        double totalPaidSoFar = 0.0;
        if (pastRecs is List && pastRecs.isNotEmpty) {
          for (var pr in pastRecs) {
            final List<dynamic> details = pr['account_details'] as List? ?? [];
            if (details.isNotEmpty) {
              for (var d in details) {
                final String hName = (d['head_name'] ?? '').toString().toLowerCase();
                if (hName.contains('contribution') || hName.contains('maintenance')) {
                  totalPaidSoFar += (d['amount'] ?? 0.0).toDouble();
                }
              }
            } else {
              totalPaidSoFar += (pr['total_amount'] ?? 0.0).toDouble();
            }
          }
        }

        final double netDuesRemaining = totalAllowedDues - totalPaidSoFar;

        if (netDuesRemaining <= 0) {
          setState(() => _isSavingReceipt = false);
          _showAllDuesClearedWarningModal(flatNo: flatNo, memberName: memberName);
          return;
        }

        double memberContribTotal = 0.0;
        for (var item in validLineItems) {
          final String hName = (item['head_name'] ?? '').toString().toLowerCase();
          if (hName.contains('contribution') || hName.contains('maintenance')) {
            memberContribTotal += (item['amount'] ?? 0.0).toDouble();
          }
        }

        if (memberContribTotal > netDuesRemaining) {
          setState(() => _isSavingReceipt = false);
          _showOverpaymentWarningModal(
            flatNo: flatNo,
            memberName: memberName,
            attemptedAmount: memberContribTotal,
            remainingDues: netDuesRemaining,
          );
          return;
        }
      }
    } catch (_) {}

    int retries = 0;
    bool saved = false;

    while (retries < 3 && !saved) {
      final invoiceNo = await _generateReceiptInvoiceNo();
      try {
        final payload = {
          'society_code': _societyCode,
          'invoice_no': invoiceNo,
          'receipt_date': _receiptDate.toIso8601String().split('T')[0],
          'flat_no': flatNo,
          'member_name': memberName,
          'account_details': validLineItems,
          'payment_method': _selectedPaymentMethod,
          'note': _receiptNoteCtrl.text.trim(),
          'fine_amount': fineAmt,
          'total_amount': totalAmt,
        };

        await Supabase.instance.client.from('receipts').insert(payload);
        saved = true;

        ActivityLogger.log(
          title: 'Receipt Created',
          details: 'Saved Receipt $invoiceNo for Flat $flatNo ($memberName) of ₹ ${totalAmt.toStringAsFixed(2)}',
          role: _sessionRole ?? 'User',
        );

        if (!mounted) return;
        setState(() => _isSavingReceipt = false);

        _showSuccessPdfVoucherModal('Receipt Voucher', payload);
        _clearReceiptForm();
        _updateInvoiceNumbersRealtime();
      } catch (e) {
        retries++;
        if (retries >= 3) {
          if (!mounted) return;
          setState(() => _isSavingReceipt = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error saving receipt entry: $e'), backgroundColor: AppColors.dangerRed),
          );
        }
      }
    }
  }

  Future<void> _savePaymentEntry() async {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    final vendorCode = _paymentVendorCodeCtrl.text.trim();
    final vendorName = _paymentVendorNameCtrl.text.trim();

    if (vendorCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor Code is mandatory')));
      return;
    }

    if (vendorName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Valid Vendor Name is mandatory. Please check Vendor Code.')));
      return;
    }

    final validLineItems = <Map<String, dynamic>>[];
    for (var item in _paymentLineItems) {
      final head = item.selectedHead;
      final amt = double.tryParse(item.amountCtrl.text.trim()) ?? 0.0;
      if (head != 'Select Head' && amt > 0) {
        validLineItems.add({'head_name': head, 'amount': amt});
      }
    }

    if (validLineItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('At least one valid Account Head with Amount > 0 is mandatory')));
      return;
    }

    final fineAmt = double.tryParse(_paymentFineCtrl.text.trim()) ?? 0.0;
    final totalAmt = _calculatedPaymentTotal;

    setState(() => _isSavingPayment = true);

    // --- SUFFICIENT BALANCE VERIFICATION ---
    final String sourceAcc = _selectedPaymentMethodForPayments;
    final double availBal = await _getAvailableAccountBalance(sourceAcc);

    if (totalAmt > availBal) {
      setState(() => _isSavingPayment = false);
      _showInsufficientBalanceModal(
        accountName: sourceAcc,
        requiredAmount: totalAmt,
        availableBalance: availBal,
      );
      return;
    }

    int retries = 0;
    bool saved = false;

    while (retries < 3 && !saved) {
      final invoiceNo = await _generatePaymentInvoiceNo();
      try {
        final payload = {
          'society_code': _societyCode,
          'invoice_no': invoiceNo,
          'payment_date': _paymentDate.toIso8601String().split('T')[0],
          'vendor_code': vendorCode,
          'vendor_name': vendorName,
          'account_details': validLineItems,
          'payment_method': _selectedPaymentMethodForPayments,
          'note': _paymentNoteCtrl.text.trim(),
          'fine_amount': fineAmt,
          'total_amount': totalAmt,
        };

        await Supabase.instance.client.from('payments').insert(payload);
        saved = true;

        if (!mounted) return;
        setState(() => _isSavingPayment = false);

        _showSuccessPdfVoucherModal('Payment Voucher', payload);
        _clearPaymentForm();
        _updateInvoiceNumbersRealtime();
      } catch (e) {
        retries++;
        if (retries >= 3) {
          if (!mounted) return;
          setState(() => _isSavingPayment = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error saving payment entry: $e'), backgroundColor: AppColors.dangerRed),
          );
        }
      }
    }
  }

  Future<void> _saveSelfTransferEntry() async {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    if (_selectedFromAccount == _selectedToAccount) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('From Account and To Account cannot be the same account')),
      );
      return;
    }

    final amt = double.tryParse(_selfTransferAmountCtrl.text.trim()) ?? 0.0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a valid transfer amount > 0')));
      return;
    }

    setState(() => _isSavingSelfTransfer = true);

    // --- SUFFICIENT BALANCE VERIFICATION ---
    final String sourceAcc = _selectedFromAccount;
    final double availBal = await _getAvailableAccountBalance(sourceAcc);

    if (amt > availBal) {
      setState(() => _isSavingSelfTransfer = false);
      _showInsufficientBalanceModal(
        accountName: sourceAcc,
        requiredAmount: amt,
        availableBalance: availBal,
      );
      return;
    }

    int retries = 0;
    bool saved = false;

    while (retries < 3 && !saved) {
      final invoiceNo = await _generateSelfTransferInvoiceNo();
      try {
        final payload = {
          'society_code': _societyCode,
          'invoice_no': invoiceNo,
          'transfer_date': _selfTransferDate.toIso8601String().split('T')[0],
          'from_account': _selectedFromAccount,
          'to_account': _selectedToAccount,
          'total_amount': amt,
          'note': _selfTransferNoteCtrl.text.trim(),
        };

        await Supabase.instance.client.from('self_transfers').insert(payload);
        saved = true;

        if (!mounted) return;
        setState(() => _isSavingSelfTransfer = false);

        _showSuccessPdfVoucherModal('Self Transfer Voucher', payload);
        _clearSelfTransferForm();
        _updateInvoiceNumbersRealtime();
      } catch (e) {
        retries++;
        if (retries >= 3) {
          if (!mounted) return;
          setState(() => _isSavingSelfTransfer = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error saving self transfer entry: $e'), backgroundColor: AppColors.dangerRed),
          );
        }
      }
    }
  }

  Future<void> _saveBankInterestEntry() async {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    if (_selectedInterestBank == 'Select Bank' || _selectedInterestBank.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select receiving Bank Account')));
      return;
    }

    final amt = double.tryParse(_bankInterestAmountCtrl.text.trim()) ?? 0.0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter valid interest amount > 0')));
      return;
    }

    setState(() => _isSavingBankInterest = true);

    int retries = 0;
    bool saved = false;

    while (retries < 3 && !saved) {
      final invoiceNo = await _generateBankInterestInvoiceNo();
      try {
        final payload = {
          'society_code': _societyCode,
          'invoice_no': invoiceNo,
          'interest_date': _bankInterestDate.toIso8601String().split('T')[0],
          'bank_account': _selectedInterestBank,
          'total_amount': amt,
          'note': _bankInterestNoteCtrl.text.trim(),
        };

        await Supabase.instance.client.from('bank_interests').insert(payload);
        saved = true;

        if (!mounted) return;
        setState(() => _isSavingBankInterest = false);

        _showSuccessPdfVoucherModal('Bank Interest Voucher', payload);
        _clearBankInterestForm();
        _updateInvoiceNumbersRealtime();
      } catch (e) {
        retries++;
        if (retries >= 3) {
          if (!mounted) return;
          setState(() => _isSavingBankInterest = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error saving bank interest entry: $e'), backgroundColor: AppColors.dangerRed),
          );
        }
      }
    }
  }

  void _clearReceiptForm() {
    if (!_isResident) {
      _receiptFlatCtrl.clear();
      _receiptMemberNameCtrl.clear();
    }
    _receiptFineCtrl.clear();
    _receiptNoteCtrl.clear();
    setState(() {
      _receiptLineItems = [
        ReceiptLineItem(selectedHead: 'Select Head', amountCtrl: TextEditingController()),
      ];
      _memberFetchError = null;
    });
  }

  void _clearPaymentForm() {
    _paymentVendorCodeCtrl.clear();
    _paymentVendorNameCtrl.clear();
    _paymentFineCtrl.clear();
    _paymentNoteCtrl.clear();
    setState(() {
      _paymentLineItems = [
        ReceiptLineItem(selectedHead: 'Select Head', amountCtrl: TextEditingController()),
      ];
      _vendorFetchError = null;
    });
  }

  void _clearSelfTransferForm() {
    _selfTransferAmountCtrl.clear();
    _selfTransferNoteCtrl.clear();
    setState(() {
      _selectedFromAccount = _paymentClearingOptions.first;
      _selectedToAccount = _paymentClearingOptions.length > 1 ? _paymentClearingOptions[1] : _paymentClearingOptions.first;
    });
  }

  void _clearBankInterestForm() {
    _bankInterestAmountCtrl.clear();
    _bankInterestNoteCtrl.clear();
  }

  // --- SUCCESS TRANSACTION PDF VOUCHER DOWNLOAD POPUP ---
  void _showSuccessPdfVoucherModal(String title, Map<String, dynamic> data) {
    final String inv = data['invoice_no'] ?? 'N/A';
    final String date = data['receipt_date'] ?? data['payment_date'] ?? data['transfer_date'] ?? data['interest_date'] ?? 'Today';
    final String partyName = data['member_name'] ?? data['vendor_name'] ?? data['bank_account'] ?? '${data['from_account']} → ${data['to_account']}';
    final String partyCode = data['flat_no'] != null
        ? 'Flat: ${data['flat_no']}'
        : (data['vendor_code'] != null ? 'Vendor: ${data['vendor_code']}' : (data['bank_account'] != null ? 'Bank Interest' : 'Self Transfer'));
    final double total = (data['total_amount'] ?? 0.0).toDouble();
    final String method = data['payment_method'] ?? data['bank_account'] ?? 'Direct Transfer';
    final List<dynamic> details = data['account_details'] ?? [];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(color: AppColors.lightGreenSurface, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle, color: AppColors.primaryGreen, size: 48),
            ),
            const SizedBox(height: 12),
            Text('$title Created!', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textDark)),
            const SizedBox(height: 4),
            Text('Invoice No: $inv', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primaryGreen)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            const SizedBox(height: 8),
            _buildVoucherRow('Date', date),
            _buildVoucherRow('Party / Route', partyName),
            _buildVoucherRow('Reference', partyCode),
            if (data['payment_method'] != null) _buildVoucherRow('Clearing Method', method),
            const SizedBox(height: 12),
            if (details.isNotEmpty) ...[
              const Text('ACCOUNT DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted, letterSpacing: 1.0)),
              const SizedBox(height: 6),
              ...details.map((d) => _buildVoucherRow(d['head_name'] ?? 'Head', '₹ ${d['amount']}')),
            ],
            if ((data['fine_amount'] ?? 0) > 0)
              _buildVoucherRow('Fine / Penalty', '₹ ${data['fine_amount']}'),
            const Divider(),
            _buildVoucherRow('Total Amount', '₹ ${total.toStringAsFixed(2)}', isBold: true),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Downloading Official PDF Voucher ($inv)...'),
                    backgroundColor: AppColors.primaryGreen,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.download_outlined, size: 20),
              label: const Text('Download PDF Voucher', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done & New Entry', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textDark, fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoucherRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: isBold ? AppColors.textDark : AppColors.textMuted, fontWeight: isBold ? FontWeight.bold : FontWeight.w500)),
          Text(value, style: TextStyle(fontSize: 13, color: isBold ? AppColors.primaryGreen : AppColors.textDark, fontWeight: isBold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }

  // --- PAST 30 DAYS TRANSACTION HISTORY MODAL ---
  void _showPast30DaysHistoryModal() async {
    if (_societyCode == null) return;

    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30)).toIso8601String().split('T')[0];

    try {
      final rRes = await Supabase.instance.client
          .from('receipts')
          .select('*')
          .eq('society_code', _societyCode!)
          .gte('receipt_date', thirtyDaysAgo)
          .order('receipt_date', ascending: false);

      final pRes = await Supabase.instance.client
          .from('payments')
          .select('*')
          .eq('society_code', _societyCode!)
          .gte('payment_date', thirtyDaysAgo)
          .order('payment_date', ascending: false);

      final stRes = await Supabase.instance.client
          .from('self_transfers')
          .select('*')
          .eq('society_code', _societyCode!)
          .gte('transfer_date', thirtyDaysAgo)
          .order('transfer_date', ascending: false);

      final biRes = await Supabase.instance.client
          .from('bank_interests')
          .select('*')
          .eq('society_code', _societyCode!)
          .gte('interest_date', thirtyDaysAgo)
          .order('interest_date', ascending: false);

      final List<dynamic> receipts = rRes is List ? rRes : [];
      final List<dynamic> payments = pRes is List ? pRes : [];
      final List<dynamic> selfTransfers = stRes is List ? stRes : [];
      final List<dynamic> bankInterests = biRes is List ? biRes : [];

      final List<dynamic> combined = [
        ...receipts.map((e) => {...e, 'type': 'Receipt'}),
        ...payments.map((e) => {...e, 'type': 'Payment'}),
        ...selfTransfers.map((e) => {...e, 'type': 'Self Transfer'}),
        ...bankInterests.map((e) => {...e, 'type': 'Bank Interest'}),
      ];

      combined.sort((a, b) {
        final d1 = a['receipt_date'] ?? a['payment_date'] ?? a['transfer_date'] ?? a['interest_date'] ?? '';
        final d2 = b['receipt_date'] ?? b['payment_date'] ?? b['transfer_date'] ?? b['interest_date'] ?? '';
        return d2.compareTo(d1);
      });

      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) {
          String query = '';
          String filterType = 'All';

          return StatefulBuilder(
            builder: (context, setModalState) {
              final filtered = combined.where((item) {
                final type = item['type'].toString();
                final inv = (item['invoice_no'] ?? '').toString().toLowerCase();
                final party = (item['member_name'] ?? item['vendor_name'] ?? item['bank_account'] ?? '${item['from_account']} → ${item['to_account']}').toString().toLowerCase();
                final ref = (item['flat_no'] ?? item['vendor_code'] ?? '').toString().toLowerCase();
                final q = query.trim().toLowerCase();

                bool matchesType = filterType == 'All' || type == filterType;
                bool matchesQuery = inv.contains(q) || party.contains(q) || ref.contains(q);
                return matchesType && matchesQuery;
              }).toList();

              return Container(
                height: MediaQuery.of(context).size.height * 0.85,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.history, color: AppColors.primaryGreen, size: 26),
                            SizedBox(width: 10),
                            Text('Past 30 Days History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    Text('Transactions for society: ${_societyCode ?? "General"}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    const SizedBox(height: 16),

                    TextField(
                      onChanged: (val) => setModalState(() => query = val),
                      decoration: InputDecoration(
                        hintText: 'Search by invoice, party, or reference...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        filled: true,
                        fillColor: AppColors.appBackground,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),

                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['All', 'Receipt', 'Payment', 'Self Transfer', 'Bank Interest'].map((t) {
                          final isSel = filterType == t;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(t),
                              selected: isSel,
                              selectedColor: AppColors.primaryGreen,
                              labelStyle: TextStyle(color: isSel ? Colors.white : AppColors.textDark, fontWeight: FontWeight.bold),
                              onSelected: (val) {
                                if (val) setModalState(() => filterType = t);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(child: Text('No transactions found in past 30 days.'))
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (c, i) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final item = filtered[index];
                                final type = item['type'];
                                final bool isReceipt = type == 'Receipt' || type == 'Bank Interest';
                                final bool isPayment = type == 'Payment';
                                final inv = item['invoice_no'] ?? 'N/A';
                                final party = item['member_name'] ?? item['vendor_name'] ?? item['bank_account'] ?? '${item['from_account']} → ${item['to_account']}';
                                final date = item['receipt_date'] ?? item['payment_date'] ?? item['transfer_date'] ?? item['interest_date'] ?? 'N/A';
                                final total = (item['total_amount'] ?? 0.0).toDouble();

                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: isReceipt ? AppColors.lightGreenSurface : (isPayment ? Colors.orange.shade50 : Colors.blue.shade50),
                                    child: Icon(
                                      isReceipt ? Icons.call_received : (isPayment ? Icons.call_made : Icons.swap_horiz),
                                      color: isReceipt ? AppColors.primaryGreen : (isPayment ? Colors.orange.shade700 : Colors.blue.shade700),
                                      size: 20,
                                    ),
                                  ),
                                  title: Text('$inv • $party', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  subtitle: Text('Date: $date • $type', style: const TextStyle(fontSize: 12)),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text('₹ ${total.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isReceipt ? AppColors.primaryGreen : (isPayment ? Colors.red : Colors.blue.shade800))),
                                      const Text('Tap for PDF', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _showSuccessPdfVoucherModal('${item['type']} Voucher', Map<String, dynamic>.from(item));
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading history: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isResident) {
      return Scaffold(
        backgroundColor: const Color(0xFFF4F7F5),
        body: Column(
          children: [
            _buildHeader(context),
            Container(
              color: Colors.white,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: const [
                  Icon(Icons.lock_outline, color: AppColors.primaryGreen, size: 18),
                  SizedBox(width: 8),
                  Text('Receipts Module • Resident Access', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primaryGreen)),
                ],
              ),
            ),
            Expanded(
              child: _isLoadingHeads
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                  : _buildReceiptsTab(),
            ),
          ],
        ),
      );
    }

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F7F5),
        body: Column(
          children: [
            _buildHeader(context),
            Container(
              color: Colors.white,
              width: double.infinity,
              child: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: AppColors.primaryGreen,
                unselectedLabelColor: AppColors.textMuted,
                indicatorColor: AppColors.primaryGreen,
                labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                unselectedLabelStyle: TextStyle(fontWeight: FontWeight.normal, fontSize: 14),
                tabs: [
                  Tab(text: 'Receipts'),
                  Tab(text: 'Payments'),
                  Tab(text: 'Self Transfer'),
                  Tab(text: 'Bank Interest'),
                  Tab(text: 'Journal Entry'),
                ],
              ),
            ),
            Expanded(
              child: _isLoadingHeads
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                  : TabBarView(
                      children: [
                        _buildReceiptsTab(),
                        _buildPaymentsTab(),
                        _buildSelfTransferTab(),
                        _buildBankInterestTab(),
                        _buildJournalEntryTab(),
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
                  'Entry Book',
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
                    'Society: ${_societyCode ?? "General"} • Transactions',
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

          IconButton(
            onPressed: _showPast30DaysHistoryModal,
            tooltip: 'Past 30 Days History',
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.history, color: AppColors.limeGreen, size: 22),
            ),
          ),
        ],
      ),
    );
  }

  // --- RECEIPTS TAB IMPLEMENTATION ---
  Widget _buildReceiptsTab() {
    final availableHeads = _getHeadsForType('Receipts');
    final String formattedDate = '${_receiptDate.day.toString().padLeft(2, '0')} ${_monthName(_receiptDate.month)} ${_receiptDate.year}';
    final double totalAmount = _calculatedReceiptTotal;
    final double memberContribTotal = _calculatedMemberContribTotal;
    final bool isExcessMemberContrib = memberContribTotal > _memberNetRemainingDues;
    final bool isDuesCleared = _memberNetRemainingDues <= 0 && !_isCheckingDues;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: $_receiptInvoiceNo'),
          const SizedBox(height: 16),

          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _receiptDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() => _receiptDate = picked);
              }
            },
            child: _buildDatePickerCard('Date *', formattedDate),
          ),
          const SizedBox(height: 16),

          _buildCard('Receipt Information', [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Flat Number *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                TextField(
                  controller: _receiptFlatCtrl,
                  readOnly: _isResident,
                  onChanged: (val) {
                    if (!_isResident) _fetchMemberByFlat(val);
                  },
                  decoration: InputDecoration(
                    hintText: 'e.g., A-101',
                    suffixIcon: _isFetchingMember
                        ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                        : Icon(_isResident ? Icons.lock_outline : Icons.search, size: 20, color: AppColors.primaryGreen),
                    filled: true,
                    fillColor: _isResident ? Colors.grey.shade100 : AppColors.appBackground,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                if (_memberFetchError != null) ...[
                  const SizedBox(height: 6),
                  Text(_memberFetchError!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ],
            ),
            const SizedBox(height: 14),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Text('Member Name * ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                    Text('(Auto Fetched • Non-Editable)', style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _receiptMemberNameCtrl,
                  readOnly: true,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark),
                  decoration: InputDecoration(
                    hintText: 'Autofetched on entering flat number...',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18, color: AppColors.textMuted),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                  ),
                ),
              ],
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Account Details', [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _receiptLineItems.length,
              separatorBuilder: (c, i) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = _receiptLineItems[index];
                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.appBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: availableHeads.contains(item.selectedHead) ? item.selectedHead : availableHeads.first,
                            isExpanded: true,
                            style: const TextStyle(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.bold),
                            items: availableHeads.map((h) => DropdownMenuItem(value: h, child: Text(h))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => item.selectedHead = val);
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: item.amountCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (v) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '₹ Amount *',
                          filled: true,
                          fillColor: AppColors.appBackground,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    if (_receiptLineItems.length > 1)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        onPressed: () {
                          setState(() {
                            _receiptLineItems.removeAt(index);
                          });
                        },
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _receiptLineItems.add(ReceiptLineItem(selectedHead: 'Select Head', amountCtrl: TextEditingController()));
                  });
                },
                icon: const Icon(Icons.add, size: 18, color: AppColors.primaryGreen),
                label: const Text('+ Add Account Head Line Item', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Payment Clearing Method *', [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.appBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _paymentClearingOptions.contains(_selectedPaymentMethod) ? _selectedPaymentMethod : _paymentClearingOptions.first,
                  isExpanded: true,
                  style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.bold),
                  items: _paymentClearingOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedPaymentMethod = val);
                  },
                ),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Member Fine Details (Optional)', [
            TextField(
              controller: _receiptFineCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'e.g. 250 (Late payment fine added to total)',
                prefixText: '₹ ',
                prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textDark),
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Note / Remarks (Optional)', [
            TextField(
              controller: _receiptNoteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Enter any payment notes or remarks...',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ]),
          const SizedBox(height: 24),

          if (isExcessMemberContrib) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Member Contribution amount (₹ ${memberContribTotal.toStringAsFixed(2)}) exceeds remaining dues (₹ ${_memberNetRemainingDues.toStringAsFixed(2)}). Overpayment is not allowed.',
                      style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          _buildTotalAmount('₹ ${totalAmount.toStringAsFixed(2)}'),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (isExcessMemberContrib || isDuesCleared || _isSavingReceipt) ? null : _saveReceiptEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              icon: _isSavingReceipt ? const SizedBox() : const Icon(Icons.check_circle_outline, size: 20),
              label: _isSavingReceipt
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save Receipt ($_receiptInvoiceNo)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // --- PAYMENTS TAB IMPLEMENTATION ---
  Widget _buildPaymentsTab() {
    final availableHeads = _getHeadsForType('Payments');
    final String formattedDate = '${_paymentDate.day.toString().padLeft(2, '0')} ${_monthName(_paymentDate.month)} ${_paymentDate.year}';
    final double totalAmount = _calculatedPaymentTotal;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: $_paymentInvoiceNo'),
          const SizedBox(height: 16),

          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _paymentDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() => _paymentDate = picked);
              }
            },
            child: _buildDatePickerCard('Date *', formattedDate),
          ),
          const SizedBox(height: 16),

          _buildCard('Payment Information', [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Vendor Code *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                TextField(
                  controller: _paymentVendorCodeCtrl,
                  onChanged: (val) => _fetchVendorByCode(val),
                  decoration: InputDecoration(
                    hintText: 'e.g., VEN-101',
                    suffixIcon: _isFetchingVendor
                        ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                        : const Icon(Icons.search, size: 20, color: AppColors.primaryGreen),
                    filled: true,
                    fillColor: AppColors.appBackground,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                if (_vendorFetchError != null) ...[
                  const SizedBox(height: 6),
                  Text(_vendorFetchError!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ],
            ),
            const SizedBox(height: 14),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Text('Vendor Name * ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                    Text('(Auto Fetched • Non-Editable)', style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _paymentVendorNameCtrl,
                  readOnly: true,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark),
                  decoration: InputDecoration(
                    hintText: 'Autofetched on entering vendor code...',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18, color: AppColors.textMuted),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                  ),
                ),
              ],
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Account Details', [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _paymentLineItems.length,
              separatorBuilder: (c, i) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = _paymentLineItems[index];
                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.appBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: availableHeads.contains(item.selectedHead) ? item.selectedHead : availableHeads.first,
                            isExpanded: true,
                            style: const TextStyle(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.bold),
                            items: availableHeads.map((h) => DropdownMenuItem(value: h, child: Text(h))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => item.selectedHead = val);
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: item.amountCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (v) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '₹ Amount *',
                          filled: true,
                          fillColor: AppColors.appBackground,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    if (_paymentLineItems.length > 1)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        onPressed: () {
                          setState(() {
                            _paymentLineItems.removeAt(index);
                          });
                        },
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _paymentLineItems.add(ReceiptLineItem(selectedHead: 'Select Head', amountCtrl: TextEditingController()));
                  });
                },
                icon: const Icon(Icons.add, size: 18, color: AppColors.primaryGreen),
                label: const Text('+ Add Account Head Line Item', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Payment Clearing Method *', [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.appBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _paymentClearingOptions.contains(_selectedPaymentMethodForPayments) ? _selectedPaymentMethodForPayments : _paymentClearingOptions.first,
                  isExpanded: true,
                  style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.bold),
                  items: _paymentClearingOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedPaymentMethodForPayments = val);
                  },
                ),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Vendor Fine Details (Deduction)', [
            TextField(
              controller: _paymentFineCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'e.g. 500 (Deducted / minused from total amount)',
                prefixText: '- ₹ ',
                prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Note / Remarks (Optional)', [
            TextField(
              controller: _paymentNoteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Enter any payment remarks...',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ]),
          const SizedBox(height: 24),

          _buildTotalAmount('₹ ${totalAmount.toStringAsFixed(2)}'),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSavingPayment ? null : _savePaymentEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              icon: _isSavingPayment ? const SizedBox() : const Icon(Icons.check_circle_outline, size: 20),
              label: _isSavingPayment
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save Payment ($_paymentInvoiceNo)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // --- SELF TRANSFER TAB IMPLEMENTATION ---
  Widget _buildSelfTransferTab() {
    final String formattedDate = '${_selfTransferDate.day.toString().padLeft(2, '0')} ${_monthName(_selfTransferDate.month)} ${_selfTransferDate.year}';
    final double amount = double.tryParse(_selfTransferAmountCtrl.text.trim()) ?? 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: $_selfTransferInvoiceNo'),
          const SizedBox(height: 16),

          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selfTransferDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() => _selfTransferDate = picked);
              }
            },
            child: _buildDatePickerCard('Transfer Date *', formattedDate),
          ),
          const SizedBox(height: 16),

          _buildCard('Transfer Account Details *', [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('From Account (Source) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.appBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _paymentClearingOptions.contains(_selectedFromAccount) ? _selectedFromAccount : _paymentClearingOptions.first,
                      isExpanded: true,
                      style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.bold),
                      items: _paymentClearingOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedFromAccount = val);
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.lightGreenSurface, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_downward, color: AppColors.primaryGreen, size: 20),
              ),
            ),
            const SizedBox(height: 14),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('To Account (Destination) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.appBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _paymentClearingOptions.contains(_selectedToAccount) ? _selectedToAccount : _paymentClearingOptions.first,
                      isExpanded: true,
                      style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.bold),
                      items: _paymentClearingOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedToAccount = val);
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (_selectedFromAccount == _selectedToAccount) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.error_outline, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Source and Destination accounts cannot be the same account.',
                        style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Transfer Amount (₹) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                TextField(
                  controller: _selfTransferAmountCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (v) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Enter transfer amount e.g. 5000',
                    prefixText: '₹ ',
                    prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textDark),
                    filled: true,
                    fillColor: AppColors.appBackground,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Note / Reason for Transfer (Optional)', [
            TextField(
              controller: _selfTransferNoteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'e.g. Cash deposit to bank, ATM withdrawal...',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ]),
          const SizedBox(height: 24),

          _buildTotalAmount('₹ ${amount.toStringAsFixed(2)}'),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (_selectedFromAccount == _selectedToAccount || _isSavingSelfTransfer) ? null : _saveSelfTransferEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              icon: _isSavingSelfTransfer ? const SizedBox() : const Icon(Icons.check_circle_outline, size: 20),
              label: _isSavingSelfTransfer
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save Self Transfer ($_selfTransferInvoiceNo)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // --- BANK INTEREST TAB IMPLEMENTATION ---
  Widget _buildBankInterestTab() {
    final String formattedDate = '${_bankInterestDate.day.toString().padLeft(2, '0')} ${_monthName(_bankInterestDate.month)} ${_bankInterestDate.year}';
    final double amount = double.tryParse(_bankInterestAmountCtrl.text.trim()) ?? 0.0;
    final List<String> bankOptions = _paymentClearingOptions.where((opt) => opt != 'Cash in Hand').toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: $_bankInterestInvoiceNo'),
          const SizedBox(height: 16),

          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _bankInterestDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() => _bankInterestDate = picked);
              }
            },
            child: _buildDatePickerCard('Interest Received Date *', formattedDate),
          ),
          const SizedBox(height: 16),

          _buildCard('Bank Account Details *', [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Receiving Bank Account *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.appBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: bankOptions.contains(_selectedInterestBank) ? _selectedInterestBank : (bankOptions.isNotEmpty ? bankOptions.first : null),
                      isExpanded: true,
                      hint: const Text('Select Bank Account'),
                      style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.bold),
                      items: bankOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedInterestBank = val);
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Interest Amount Received (₹) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                const SizedBox(height: 6),
                TextField(
                  controller: _bankInterestAmountCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (v) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Enter interest amount e.g. 1250',
                    prefixText: '₹ ',
                    prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                    filled: true,
                    fillColor: AppColors.appBackground,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ]),
          const SizedBox(height: 16),

          _buildCard('Note / Remarks (Optional)', [
            TextField(
              controller: _bankInterestNoteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'e.g. Q3 Saving account interest credit...',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ]),
          const SizedBox(height: 24),

          _buildTotalAmount('₹ ${amount.toStringAsFixed(2)}'),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSavingBankInterest ? null : _saveBankInterestEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              icon: _isSavingBankInterest ? const SizedBox() : const Icon(Icons.check_circle_outline, size: 20),
              label: _isSavingBankInterest
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save Bank Interest ($_bankInterestInvoiceNo)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildJournalEntryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: J26-01'),
          const SizedBox(height: 16),
          _buildDatePickerCard('Date', '15 Nov 2024'),
          const SizedBox(height: 16),
          _buildCard('Journal Details', [
            _buildAccountHeadRow(
              type: 'Journal',
              currentValue: _selectedJournalHead1,
              onChanged: (val) {
                if (val != null) setState(() => _selectedJournalHead1 = val);
              },
            ),
            const SizedBox(height: 12),
            _buildAccountHeadRow(
              type: 'Journal',
              currentValue: _selectedJournalHead2,
              onChanged: (val) {
                if (val != null) setState(() => _selectedJournalHead2 = val);
              },
            ),
          ]),
          const SizedBox(height: 16),
          _buildTextField('Note', hintText: 'Journal entry details...', maxLines: 2),
          const SizedBox(height: 24),
          _buildTotalAmount('₹ 15,000.00'),
          const SizedBox(height: 24),
          _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildDatePickerCard(String label, String dateStr) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today, color: AppColors.primaryGreen, size: 20),
              const SizedBox(width: 12),
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
            ],
          ),
          Text(dateStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primaryGreen)),
        ],
      ),
    );
  }

  Widget _buildTopRow(String invoiceNo) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(invoiceNo, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: AppColors.lightGreenSurface, borderRadius: BorderRadius.circular(12)),
          child: const Text('New Entry', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
        )
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildAccountHeadRow({required String type, required String currentValue, required ValueChanged<String?> onChanged}) {
    final availableHeads = _getHeadsForType(type);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.appBackground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: availableHeads.contains(currentValue) ? currentValue : availableHeads.first,
                isExpanded: true,
                style: const TextStyle(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.bold),
                items: availableHeads.map((h) => DropdownMenuItem(value: h, child: Text(h))).toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: TextField(
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: '₹ 0.00',
              filled: true,
              fillColor: AppColors.appBackground,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(String label, {String? hintText, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
        const SizedBox(height: 6),
        TextField(
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hintText,
            filled: true,
            fillColor: AppColors.appBackground,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
        ),
      ],
    );
  }

  Widget _buildTotalAmount(String amount) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Total Amount', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
          Text(amount, style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.w900, fontSize: 20)),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textDark)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Save Entry', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  String _monthName(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[month - 1];
  }
}
