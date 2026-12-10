import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class LedgerAccountScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const LedgerAccountScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<LedgerAccountScreen> createState() => _LedgerAccountScreenState();
}

class _LedgerAccountScreenState extends State<LedgerAccountScreen> {
  String? _societyCode;
  String? _societyName;
  bool _isLoading = true;
  RealtimeChannel? _realtimeChannel;

  List<dynamic> _accountHeads = [];
  List<dynamic> _allTransactions = [];
  List<dynamic> _filteredTransactions = [];

  // Filter State
  String _selectedType = 'All';
  String _selectedAccountHead = 'All Account Heads';
  final TextEditingController _searchController = TextEditingController();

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

  bool get _isResident {
    if (widget.userRole != null) {
      return widget.userRole!.toLowerCase() == 'resident';
    }
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'resident';
    }
    return false;
  }

  List<String> get _typeOptions {
    if (_isResident) {
      return ['Receipts'];
    }
    return ['All', 'Receipts', 'Payments', 'Self Transfer', 'Bank Interest'];
  }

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
          if (_isResident) {
            _selectedType = 'Receipts';
          }
          if (_societyCode == null || _societyCode!.isEmpty) {
            _societyCode = code;
          }
        });

        if (_isOnlySuperAdmin && widget.initialSocietyCode == null) {
          _promptSocietySelection();
        } else if (_societyCode != null && _societyCode!.isNotEmpty) {
          _fetchLedgerData();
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
          .channel('public:ledger_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) => _fetchLedgerData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (payload) => _fetchLedgerData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'self_transfers',
            callback: (payload) => _fetchLedgerData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_interests',
            callback: (payload) => _fetchLedgerData(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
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
          _fetchLedgerData();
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
                            Icon(Icons.menu_book, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Ledger Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View itemized ledger transactions for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchLedgerData();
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

  Future<void> _fetchLedgerData() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final ahRes = await Supabase.instance.client
          .from('account_heads')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('head_name', ascending: true);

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

      final List<dynamic> combined = [
        ...receipts.map((r) => {
              'type': 'Receipts',
              'invoice_no': r['invoice_no'],
              'date': r['receipt_date'],
              'party': '${r['member_name']} (Flat: ${r['flat_no']})',
              'account_head': r['account_details'] != null && (r['account_details'] as List).isNotEmpty ? r['account_details'][0]['head_name'] : 'Receipt',
              'all_heads': r['account_details'] != null ? (r['account_details'] as List).map((d) => (d['head_name'] ?? '').toString()).toList() : [],
              'method': r['payment_method'],
              'total_amount': (r['total_amount'] ?? 0.0).toDouble(),
              'raw': r,
            }),
        ...payments.map((p) => {
              'type': 'Payments',
              'invoice_no': p['invoice_no'],
              'date': p['payment_date'],
              'party': '${p['vendor_name']} (${p['vendor_code']})',
              'account_head': p['account_details'] != null && (p['account_details'] as List).isNotEmpty ? p['account_details'][0]['head_name'] : 'Payment',
              'all_heads': p['account_details'] != null ? (p['account_details'] as List).map((d) => (d['head_name'] ?? '').toString()).toList() : [],
              'method': p['payment_method'],
              'total_amount': (p['total_amount'] ?? 0.0).toDouble(),
              'raw': p,
            }),
        ...selfTransfers.map((st) => {
              'type': 'Self Transfer',
              'invoice_no': st['invoice_no'],
              'date': st['transfer_date'],
              'party': 'Self Transfer (${st['from_account']} → ${st['to_account']})',
              'account_head': 'Self Transfer',
              'all_heads': ['Self Transfer', st['from_account'], st['to_account']],
              'method': '${st['from_account']} → ${st['to_account']}',
              'total_amount': (st['total_amount'] ?? 0.0).toDouble(),
              'raw': st,
            }),
        ...bankInterests.map((bi) => {
              'type': 'Bank Interest',
              'invoice_no': bi['invoice_no'],
              'date': bi['interest_date'],
              'party': 'Bank Interest Income (${bi['bank_account']})',
              'account_head': 'Bank Interest Income',
              'all_heads': ['Bank Interest Income', bi['bank_account']],
              'method': bi['bank_account'],
              'total_amount': (bi['total_amount'] ?? 0.0).toDouble(),
              'raw': bi,
            }),
      ];

      combined.sort((a, b) => b['date'].toString().compareTo(a['date'].toString()));

      if (mounted) {
        setState(() {
          _accountHeads = ahRes is List ? ahRes : [];
          _allTransactions = combined;
          _isLoading = false;
        });
        _applyFilters();
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<String> _getDynamicAccountHeads() {
    List<String> list = ['All Account Heads'];

    for (var h in _accountHeads) {
      final String hName = (h['head_name'] ?? '').toString();
      bool include = false;

      if (_selectedType == 'All') {
        include = true;
      } else if (_selectedType == 'Receipts' && h['visible_receipts'] == true) {
        include = true;
      } else if (_selectedType == 'Payments' && h['visible_payments'] == true) {
        include = true;
      } else if (_selectedType == 'Self Transfer' && (h['visible_self_transfer'] == true || hName.toLowerCase().contains('cash') || hName.toLowerCase().contains('bank'))) {
        include = true;
      } else if (_selectedType == 'Bank Interest' && (hName.toLowerCase().contains('interest') || hName.toLowerCase().contains('bank'))) {
        include = true;
      }

      if (include && hName.isNotEmpty && !list.contains(hName)) {
        list.add(hName);
      }
    }

    return list;
  }

  void _applyFilters() {
    final String q = _searchController.text.trim().toLowerCase();

    setState(() {
      _filteredTransactions = _allTransactions.where((t) {
        final String type = t['type'].toString();
        final String inv = (t['invoice_no'] ?? '').toString().toLowerCase();
        final String party = (t['party'] ?? '').toString().toLowerCase();
        final String primaryHead = (t['account_head'] ?? '').toString().toLowerCase();
        final List<dynamic> allHeads = (t['all_heads'] as List? ?? []).map((e) => e.toString().toLowerCase()).toList();

        // 1. Filter by Selected Type
        bool matchesType = true;
        if (_selectedType != 'All') {
          matchesType = type.toLowerCase() == _selectedType.toLowerCase();
        }

        // 2. Filter by Selected Account Head
        bool matchesHead = true;
        if (_selectedAccountHead != 'All Account Heads') {
          final String selHeadLower = _selectedAccountHead.toLowerCase();
          matchesHead = primaryHead == selHeadLower || allHeads.contains(selHeadLower) || party.contains(selHeadLower);
        }

        // 3. Search Bar Query
        bool matchesSearch = true;
        if (q.isNotEmpty) {
          matchesSearch = inv.contains(q) || party.contains(q) || primaryHead.contains(q);
        }

        return matchesType && matchesHead && matchesSearch;
      }).toList();
    });
  }

  double get _computedFilterTotalAmount {
    double sum = 0.0;
    for (var t in _filteredTransactions) {
      sum += (t['total_amount'] as double);
    }
    return sum;
  }

  void _showSuccessPdfVoucherModal(String title, Map<String, dynamic> data) {
    final String inv = data['invoice_no'] ?? 'N/A';
    final String date = data['receipt_date'] ?? data['payment_date'] ?? data['transfer_date'] ?? data['interest_date'] ?? 'Today';
    final String partyName = data['member_name'] ?? data['vendor_name'] ?? data['bank_account'] ?? '${data['from_account']} → ${data['to_account']}';
    final double total = (data['total_amount'] ?? 0.0).toDouble();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: AppColors.lightGreenSurface, shape: BoxShape.circle),
              child: const Icon(Icons.receipt_long, color: AppColors.primaryGreen, size: 44),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textDark)),
            Text('Invoice No: $inv', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primaryGreen)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(),
            _buildVoucherRow('Date', date),
            _buildVoucherRow('Party / Reference', partyName),
            _buildVoucherRow('Total Amount', '₹ ${total.toStringAsFixed(2)}', isBold: true),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Downloading Voucher ($inv)...'), backgroundColor: AppColors.primaryGreen),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
              icon: const Icon(Icons.download_outlined, color: Colors.white, size: 18),
              label: const Text('Download PDF Voucher', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildVoucherRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: isBold ? AppColors.textDark : AppColors.textMuted, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(value, style: TextStyle(fontSize: 13, color: isBold ? AppColors.primaryGreen : AppColors.textDark, fontWeight: isBold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableHeads = _getDynamicAccountHeads();
    final double filterTotal = _computedFilterTotalAmount;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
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
                  const SizedBox(height: 16),

                  // Search Field
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => _applyFilters(),
                    decoration: InputDecoration(
                      hintText: 'Search by invoice no, member, vendor, or remark...',
                      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                      prefixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Dropdowns Filter Row
                  Row(
                    children: [
                      // Type Dropdown
                      Expanded(
                        flex: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _typeOptions.contains(_selectedType) ? _selectedType : _typeOptions.first,
                              isExpanded: true,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                              items: _typeOptions.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedType = val;
                                    _selectedAccountHead = 'All Account Heads';
                                  });
                                  _applyFilters();
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Account Head Dropdown
                      Expanded(
                        flex: 3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: availableHeads.contains(_selectedAccountHead) ? _selectedAccountHead : availableHeads.first,
                              isExpanded: true,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textDark),
                              items: availableHeads.map((h) => DropdownMenuItem(value: h, child: Text(h, overflow: TextOverflow.ellipsis))).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedAccountHead = val;
                                  });
                                  _applyFilters();
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Account Head Aggregation Summary Banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.headerDark,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedAccountHead == 'All Account Heads' ? 'Total Filtered Transactions' : 'Total for ${_selectedAccountHead}',
                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_filteredTransactions.length} Entries • ${_selectedType} Filter',
                                style: const TextStyle(color: AppColors.limeGreen, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Text('₹ ${filterTotal.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.w900, fontSize: 18)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Itemized Transactions List
                  _buildTransactionsListView(),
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
                  'Ledger Account',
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
                const SnackBar(content: Text('Exporting Ledger Account Report (PDF/Excel)...'), backgroundColor: AppColors.primaryGreen),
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
            const Text('Ledger Account', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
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

  Widget _buildTransactionsListView() {
    if (_isLoading) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)));
    }

    if (_filteredTransactions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: const Center(child: Text('No ledger transactions match selected filters.', style: TextStyle(color: AppColors.textMuted))),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filteredTransactions.length,
      separatorBuilder: (c, i) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final t = _filteredTransactions[index];
        final String type = t['type'] ?? 'Receipts';
        final bool isReceipt = type == 'Receipts' || type == 'Bank Interest';
        final bool isPayment = type == 'Payments';
        final String inv = t['invoice_no'] ?? 'N/A';
        final String party = t['party'] ?? 'N/A';
        final String date = t['date'] ?? 'N/A';
        final String head = t['account_head'] ?? 'Head';
        final String method = t['method'] ?? 'Cash';
        final double amt = (t['total_amount'] as double);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
          ),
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
                        child: Text(inv, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textDark)),
                      ),
                      const SizedBox(width: 8),
                      Text(date, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                  Text('₹ ${amt.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: isReceipt ? AppColors.primaryGreen : (isPayment ? Colors.red.shade700 : Colors.blue.shade800))),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: isReceipt ? AppColors.lightGreenSurface : (isPayment ? Colors.orange.shade50 : Colors.blue.shade50),
                    child: Icon(
                      isReceipt ? Icons.call_received : (isPayment ? Icons.call_made : Icons.swap_horiz),
                      color: isReceipt ? AppColors.primaryGreen : (isPayment ? Colors.orange.shade700 : Colors.blue.shade700),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(party, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                        const SizedBox(height: 2),
                        Text('$head • Via $method', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.receipt, color: AppColors.primaryGreen, size: 20),
                    onPressed: () => _showSuccessPdfVoucherModal('$type Voucher', Map<String, dynamic>.from(t['raw'] ?? {})),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
