import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class BankDetailsScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperAdmin;
  final bool isAdmin;
  final String? userRole;

  const BankDetailsScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperAdmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<BankDetailsScreen> createState() => _BankDetailsScreenState();
}

class _BankDetailsScreenState extends State<BankDetailsScreen> {
  String? _societyCode;
  String? _societyName;

  List<dynamic> _bankAccounts = [];
  Map<String, double> _bankBalancesMap = {};
  bool _isLoading = false;
  RealtimeChannel? _realtimeChannel;

  bool _sessionIsSuperAdmin = false;
  bool _sessionIsAdmin = false;
  String? _sessionRole;

  // Form Controllers
  final TextEditingController _bankNameCtrl = TextEditingController();
  final TextEditingController _holderNameCtrl = TextEditingController();
  final TextEditingController _accNumberCtrl = TextEditingController();
  final TextEditingController _ifscCtrl = TextEditingController();
  final TextEditingController _branchCtrl = TextEditingController();
  final TextEditingController _balanceCtrl = TextEditingController();
  bool _isPrimaryBank = false;
  bool _isSaving = false;

  bool get _isOnlySuperAdmin {
    if (widget.userRole != null) {
      return widget.userRole!.toLowerCase() == 'superadmin';
    }
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'superadmin';
    }
    return widget.isSuperAdmin || _sessionIsSuperAdmin;
  }

  bool get _canEdit {
    if (widget.userRole != null) {
      final r = widget.userRole!.toLowerCase();
      return r == 'superadmin' || r == 'admin';
    }
    if (_sessionRole != null) {
      final r = _sessionRole!.toLowerCase();
      return r == 'superadmin' || r == 'admin';
    }
    return widget.isSuperAdmin || widget.isAdmin || _sessionIsSuperAdmin || _sessionIsAdmin;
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
          _sessionIsAdmin = role?.toLowerCase() == 'admin';
          if (_societyCode == null || _societyCode!.isEmpty) {
            _societyCode = code;
          }
        });

        if (_isOnlySuperAdmin && widget.initialSocietyCode == null) {
          _promptSocietySelection();
        } else if (_societyCode != null && _societyCode!.isNotEmpty) {
          _fetchBankAccounts();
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
          .channel('public:bank_accounts:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bank_accounts',
            callback: (payload) {
              _fetchBankAccounts();
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _bankNameCtrl.dispose();
    _holderNameCtrl.dispose();
    _accNumberCtrl.dispose();
    _ifscCtrl.dispose();
    _branchCtrl.dispose();
    _balanceCtrl.dispose();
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
          _fetchBankAccounts();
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
                            Text('Select Society for Bank Accounts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Manage registered bank accounts for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchBankAccounts();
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

  Future<void> _fetchBankAccounts() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client
          .from('bank_accounts')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('created_at', ascending: false);

      final rRes = await Supabase.instance.client.from('receipts').select('*').eq('society_code', _societyCode!);
      final pRes = await Supabase.instance.client.from('payments').select('*').eq('society_code', _societyCode!);
      final biRes = await Supabase.instance.client.from('bank_interests').select('*').eq('society_code', _societyCode!);
      final stRes = await Supabase.instance.client.from('self_transfers').select('*').eq('society_code', _societyCode!);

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

      final receipts = rRes is List ? rRes : [];
      final payments = pRes is List ? pRes : [];
      final bankInterests = biRes is List ? biRes : [];
      final selfTransfers = stRes is List ? stRes : [];

      final list = response is List ? List<dynamic>.from(response) : <dynamic>[];
      final Map<String, double> balances = {};

      for (var b in list) {
        final bName = (b['bank_name'] ?? '').toString();
        final acc = (b['account_number'] ?? '').toString();
        final accEnd = acc.length > 4 ? acc.substring(acc.length - 4) : acc;
        final String label = '$bName (A/c $accEnd)';

        double opBal = (b['opening_balance'] ?? 0.0).toDouble();
        final String lookupKey = label.toLowerCase();
        if (bankAhInitialMap.containsKey(lookupKey)) {
          opBal = bankAhInitialMap[lookupKey]!;
        } else {
          final matchedKey = bankAhInitialMap.keys.firstWhere(
            (k) => k.contains(bName.toLowerCase()) || (accEnd.isNotEmpty && k.contains(accEnd)),
            orElse: () => '',
          );
          if (matchedKey.isNotEmpty) {
            opBal = bankAhInitialMap[matchedKey]!;
          }
        }

        double curBal = opBal;

        for (var r in receipts) {
          final m = (r['payment_method'] ?? '').toString();
          if (m == label || m.contains(bName) || (accEnd.isNotEmpty && m.contains(accEnd))) {
            curBal += (r['total_amount'] ?? 0.0).toDouble();
          }
        }

        for (var p in payments) {
          final m = (p['payment_method'] ?? '').toString();
          if (m == label || m.contains(bName) || (accEnd.isNotEmpty && m.contains(accEnd))) {
            curBal -= (p['total_amount'] ?? 0.0).toDouble();
          }
        }

        for (var bi in bankInterests) {
          final ba = (bi['bank_account'] ?? '').toString();
          if (ba == label || ba.contains(bName)) {
            curBal += (bi['total_amount'] ?? 0.0).toDouble();
          }
        }

        for (var st in selfTransfers) {
          final toAcc = (st['to_account'] ?? '').toString();
          final fromAcc = (st['from_account'] ?? '').toString();
          if (toAcc == label || toAcc.contains(bName)) {
            curBal += (st['total_amount'] ?? 0.0).toDouble();
          }
          if (fromAcc == label || fromAcc.contains(bName)) {
            curBal -= (st['total_amount'] ?? 0.0).toDouble();
          }
        }

        balances[b['id'].toString()] = curBal;
      }

      if (mounted) {
        setState(() {
          _bankAccounts = list;
          _bankBalancesMap = balances;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveBankAccount({Map<String, dynamic>? bankToEdit}) async {
    if (_societyCode == null) return;

    final String bName = _bankNameCtrl.text.trim();
    final String accNum = _accNumberCtrl.text.trim();

    if (bName.isEmpty || accNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Bank Name and Account Number')));
      return;
    }

    setState(() => _isSaving = true);

    final payload = {
      'society_code': _societyCode,
      'bank_name': bName,
      'account_holder_name': _holderNameCtrl.text.trim(),
      'account_number': accNum,
      'ifsc_code': _ifscCtrl.text.trim().toUpperCase(),
      'branch_name': _branchCtrl.text.trim(),
      'opening_balance': double.tryParse(_balanceCtrl.text.trim()) ?? 0,
      'is_primary': _isPrimaryBank,
    };

    try {
      final bool isEditing = bankToEdit != null;

      if (isEditing) {
        await Supabase.instance.client
            .from('bank_accounts')
            .update(payload)
            .eq('id', bankToEdit['id']);
      } else {
        await Supabase.instance.client
            .from('bank_accounts')
            .insert(payload);
      }

      // --- AUTOMATIC SYNC TO ACCOUNT HEADS (`public.account_heads`) ---
      final String accHeadName = '$bName (A/c ${accNum.length > 4 ? accNum.substring(accNum.length - 4) : accNum})';
      try {
        await Supabase.instance.client.from('account_heads').upsert({
          'society_code': _societyCode,
          'head_name': accHeadName,
          'group_name': 'Assets',
          'category_name': 'Bank Account',
          'initial_balance': double.tryParse(_balanceCtrl.text.trim()) ?? 0,
          'visible_receipts': true,
          'visible_payments': true,
          'visible_self_transfer': true,
          'visible_journal': true,
          'is_reserved': false,
        }, onConflict: 'society_code,head_name');
      } catch (_) {
        try {
          await Supabase.instance.client.from('account_heads').insert({
            'society_code': _societyCode,
            'head_name': accHeadName,
            'group_name': 'Assets',
            'category_name': 'Bank Account',
            'initial_balance': double.tryParse(_balanceCtrl.text.trim()) ?? 0,
            'visible_receipts': true,
            'visible_payments': true,
            'visible_self_transfer': true,
            'visible_journal': true,
            'is_reserved': false,
          });
        } catch (_) {}
      }

      _clearForm();
      if (!mounted) return;
      setState(() => _isSaving = false);
      _fetchBankAccounts();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEditing ? 'Bank account updated & synced to Account Heads!' : 'Bank account saved & synced to Account Heads!'),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving bank account: $e'), backgroundColor: AppColors.dangerRed),
      );
    }
  }

  void _clearForm() {
    _bankNameCtrl.clear();
    _holderNameCtrl.clear();
    _accNumberCtrl.clear();
    _ifscCtrl.clear();
    _branchCtrl.clear();
    _balanceCtrl.clear();
    _isPrimaryBank = false;
  }

  void _populateForm(Map<String, dynamic> b) {
    _bankNameCtrl.text = b['bank_name'] ?? '';
    _holderNameCtrl.text = b['account_holder_name'] ?? '';
    _accNumberCtrl.text = b['account_number'] ?? '';
    _ifscCtrl.text = b['ifsc_code'] ?? '';
    _branchCtrl.text = b['branch_name'] ?? '';
    _balanceCtrl.text = (b['opening_balance'] ?? 0).toString();
    _isPrimaryBank = b['is_primary'] == true;
  }

  void _showViewBankModal(Map<String, dynamic> b) {
    final String name = b['bank_name'] ?? 'Bank Account';
    final String acc = b['account_number'] ?? 'N/A';
    final String ifsc = b['ifsc_code'] ?? 'N/A';
    final String holder = b['account_holder_name'] ?? 'N/A';
    final String branch = b['branch_name'] ?? 'N/A';
    final double curBal = _bankBalancesMap[b['id'].toString()] ?? (b['opening_balance'] ?? 0.0).toDouble();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.7,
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                      Text('Account: $acc • View Details', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('BANK ACCOUNT DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                    const SizedBox(height: 12),
                    _buildDetailRow('Bank Name', name),
                    _buildDetailRow('Account Number', acc),
                    _buildDetailRow('Account Holder', holder),
                    _buildDetailRow('IFSC Code', ifsc),
                    _buildDetailRow('Branch Name', branch),
                    _buildDetailRow('Opening Balance', '₹ ${(b['opening_balance'] ?? 0).toString()}'),
                    _buildDetailRow('Current Balance', '₹ ${curBal.toStringAsFixed(2)}'),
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
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value.isEmpty ? 'N/A' : value, style: const TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Linked Banks', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                      if (_isOnlySuperAdmin)
                        TextButton.icon(
                          onPressed: _promptSocietySelection,
                          icon: const Icon(Icons.swap_horiz, size: 16, color: AppColors.primaryGreen),
                          label: const Text('Change Society', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildLinkedBanks(),
                  if (_canEdit) ...[
                    const SizedBox(height: 24),
                    _buildBankForm(),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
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
            const Text('Bank Details', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        Row(
          children: const [
            Icon(Icons.circle, color: AppColors.primaryGreen, size: 8),
            SizedBox(width: 6),
            Text('Synced with Cloud', style: TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        )
      ],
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bank Details',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _canEdit ? (_isOnlySuperAdmin ? 'Superadmin Mode • All Instances' : 'Admin Mode • Edit Access') : 'Bank Directory • View Mode',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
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
                    child: const Icon(Icons.account_balance, color: AppColors.headerDark, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _societyName ?? 'Select a Society',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_bankAccounts.length} linked bank accounts',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              'Society Code: ${_societyCode ?? "N/A"} ',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                            const Icon(Icons.copy, color: Colors.white70, size: 12),
                          ],
                        )
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkedBanks() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(32.0),
        child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
      );
    }

    if (_bankAccounts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: const Center(
          child: Text(
            'No bank accounts linked to this society.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: _bankAccounts.map((b) {
          final String name = b['bank_name'] ?? 'Bank';
          final String ifsc = b['ifsc_code'] ?? 'N/A';
          final String rawAcc = b['account_number'] ?? 'N/A';
          final String accDisplay = rawAcc.length > 4 ? '**** **** ${rawAcc.substring(rawAcc.length - 4)}' : rawAcc;
          final bool isPrimary = b['is_primary'] == true;
          final double curBal = _bankBalancesMap[b['id'].toString()] ?? (b['opening_balance'] ?? 0.0).toDouble();

          return Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: InkWell(
              onTap: () {
                if (_canEdit) {
                  setState(() {
                    _populateForm(b);
                  });
                } else {
                  _showViewBankModal(b);
                }
              },
              child: Stack(
                children: [
                  _buildBankCard(name, ifsc, accDisplay, curBal, isPrimary),
                  if (_canEdit)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Delete Bank Account'),
                              content: Text('Are you sure you want to delete $name ($accDisplay)?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                  child: const Text('Delete', style: TextStyle(color: Colors.white)),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true) {
                            await Supabase.instance.client.from('bank_accounts').delete().eq('id', b['id']);
                            _fetchBankAccounts();
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBankCard(String name, String ifsc, String acc, double balance, bool isPrimary) {
    return Container(
      width: 250,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isPrimary ? AppColors.primaryGreen : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isPrimary ? Colors.transparent : Colors.grey.shade200),
        boxShadow: isPrimary ? [BoxShadow(color: AppColors.primaryGreen.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isPrimary ? Colors.white.withOpacity(0.15) : AppColors.lightGreenSurface,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.account_balance, color: isPrimary ? AppColors.limeGreen : AppColors.primaryGreen, size: 20),
              ),
              if (isPrimary)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.limeGreen, borderRadius: BorderRadius.circular(8)),
                  child: const Text('PRIMARY', style: TextStyle(color: AppColors.headerDark, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(name, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: isPrimary ? Colors.white : AppColors.textDark)),
          const SizedBox(height: 2),
          Text(acc, style: TextStyle(fontSize: 13, color: isPrimary ? Colors.white70 : AppColors.textMuted, letterSpacing: 1.2)),
          const SizedBox(height: 10),
          Text('Current Bank Balance:', style: TextStyle(fontSize: 11, color: isPrimary ? Colors.white70 : AppColors.textMuted, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text('₹ ${balance.toStringAsFixed(2)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: isPrimary ? AppColors.limeGreen : AppColors.primaryGreen)),
          const SizedBox(height: 6),
          Text('IFSC: $ifsc', style: TextStyle(fontSize: 11, color: isPrimary ? Colors.white70 : AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _buildBankForm() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              color: AppColors.lightGreenSurface,
              borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
            ),
            child: Row(
              children: const [
                Icon(Icons.add_card, color: AppColors.primaryGreen, size: 20),
                SizedBox(width: 8),
                Text('Add / Edit Bank Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildFormField('Bank Name *', hintText: 'e.g., State Bank of India', controller: _bankNameCtrl),
                const SizedBox(height: 16),
                _buildFormField('Account Holder Name', hintText: 'e.g., Greenview Heights CHS', controller: _holderNameCtrl),
                const SizedBox(height: 16),
                _buildFormField('Account Number *', hintText: 'Enter account number', controller: _accNumberCtrl, isNumber: true),
                const SizedBox(height: 16),
                _buildFormField('IFSC Code', hintText: 'e.g., SBIN0001234', controller: _ifscCtrl),
                const SizedBox(height: 16),
                _buildFormField('Branch Name', hintText: 'e.g. Kharghar Branch', controller: _branchCtrl),
                const SizedBox(height: 16),
                _buildFormField('Opening Balance (₹)', hintText: '0.00', controller: _balanceCtrl, isNumber: true),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Checkbox(
                      value: _isPrimaryBank,
                      activeColor: AppColors.primaryGreen,
                      onChanged: (val) {
                        setState(() {
                          _isPrimaryBank = val ?? false;
                        });
                      },
                    ),
                    const Text('Set as Primary Bank Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : () => _saveBankAccount(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    icon: _isSaving ? const SizedBox() : const Icon(Icons.check_circle_outline, size: 20),
                    label: _isSaving
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Save Bank & Sync Account Head', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormField(String label, {required String hintText, required TextEditingController controller, bool isNumber = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6.0, left: 2),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
        ),
        TextField(
          controller: controller,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          style: const TextStyle(fontSize: 14, color: AppColors.textDark),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            filled: true,
            fillColor: AppColors.appBackground.withOpacity(0.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
