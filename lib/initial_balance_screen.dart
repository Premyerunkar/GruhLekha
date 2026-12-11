import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // For AppColors

class AccountHeadItem {
  String? id;
  String headName;
  String groupName; // Assets, Liabilities, Income, Expense, None
  String categoryName;
  double initialBalance;
  bool visibleReceipts;
  bool visiblePayments;
  bool visibleSelfTransfer;
  bool visibleJournal;
  bool isReserved;

  AccountHeadItem({
    this.id,
    required this.headName,
    required this.groupName,
    required this.categoryName,
    this.initialBalance = 0.0,
    this.visibleReceipts = true,
    this.visiblePayments = true,
    this.visibleSelfTransfer = false,
    this.visibleJournal = true,
    this.isReserved = false,
  });

  bool get visibleNone => !visibleReceipts && !visiblePayments && !visibleSelfTransfer && !visibleJournal;

  factory AccountHeadItem.fromMap(Map<String, dynamic> map) {
    return AccountHeadItem(
      id: map['id']?.toString(),
      headName: map['head_name'] ?? '',
      groupName: map['group_name'] ?? 'None',
      categoryName: map['category_name'] ?? 'None',
      initialBalance: (map['initial_balance'] ?? 0.0).toDouble(),
      visibleReceipts: map['visible_receipts'] ?? true,
      visiblePayments: map['visible_payments'] ?? true,
      visibleSelfTransfer: map['visible_self_transfer'] ?? false,
      visibleJournal: map['visible_journal'] ?? true,
      isReserved: map['is_reserved'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'head_name': headName,
      'group_name': groupName,
      'category_name': categoryName,
      'initial_balance': initialBalance,
      'visible_receipts': visibleReceipts,
      'visible_payments': visiblePayments,
      'visible_self_transfer': visibleSelfTransfer,
      'visible_journal': visibleJournal,
      'is_reserved': isReserved,
    };
    if (id != null) map['id'] = id;
    return map;
  }
}

class InitialBalanceScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;

  const InitialBalanceScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
  });

  @override
  State<InitialBalanceScreen> createState() => _InitialBalanceScreenState();
}

class _InitialBalanceScreenState extends State<InitialBalanceScreen> with TickerProviderStateMixin {
  String? _societyCode;
  String? _societyName;

  late TabController _tabController;
  final List<String> _tabs = ['Assets', 'Liabilities', 'Income', 'Expense', 'None'];

  List<AccountHeadItem> _accountHeads = [];
  List<String> _customCategories = ['None', 'Current Assets', 'Fixed Assets', 'Current Liabilities', 'Reserves & Surplus', 'Operating Income', 'Utility Expense', 'Maintenance Expense', 'Administrative Expense'];
  bool _isLoading = false;
  RealtimeChannel? _realtimeChannel;

  // System Reserved Account Heads
  final List<String> _reservedHeads = [
    'previous income',
    'previous expense',
    'current income',
    'current expense',
    'cash in hand',
    'member outstanding',
    'member contribution',
    'sundry creditors',
    'sinking funds'
  ];

  @override
  void initState() {
    super.initState();
    _societyCode = widget.initialSocietyCode;
    _societyName = widget.initialSocietyName;
    _tabController = TabController(length: _tabs.length, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_societyCode == null || _societyCode!.isEmpty) {
        _promptSocietySelection();
      } else {
        _fetchAccountHeads();
        _setupRealtimeSubscription();
      }
    });
  }

  void _setupRealtimeSubscription() {
    if (_societyCode == null) return;
    try {
      if (_realtimeChannel != null) {
        Supabase.instance.client.removeChannel(_realtimeChannel!);
      }
      _realtimeChannel = Supabase.instance.client
          .channel('public:account_heads:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'account_heads',
            callback: (payload) {
              _fetchAccountHeads();
            },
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
                            Icon(Icons.domain, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Initial Balance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Configure account heads, categories & mappings for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchAccountHeads();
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

  Future<void> _ensureReservedHeadsExist(List<AccountHeadItem> existing) async {
    if (_societyCode == null) return;

    final List<AccountHeadItem> requiredDefaults = [
      AccountHeadItem(headName: 'Cash in hand', groupName: 'Assets', categoryName: 'Current Assets', initialBalance: 0.0, visibleReceipts: true, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Member outstanding', groupName: 'Assets', categoryName: 'Current Assets', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Sinking funds', groupName: 'Liabilities', categoryName: 'Reserves & Surplus', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Sundry creditors', groupName: 'Liabilities', categoryName: 'Current Liabilities', initialBalance: 0.0, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Member contribution', groupName: 'Liabilities', categoryName: 'Current Liabilities', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Current income', groupName: 'Income', categoryName: 'Operating Income', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Previous income', groupName: 'Income', categoryName: 'Operating Income', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Current expense', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Previous expense', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Maintenance Charges', groupName: 'Income', categoryName: 'Operating Income', initialBalance: 0.0, visibleReceipts: true, visibleJournal: true),
      AccountHeadItem(headName: 'Water Charges', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true),
      AccountHeadItem(headName: 'Electricity Bill', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true),
      AccountHeadItem(headName: 'Lift AMC', groupName: 'Expense', categoryName: 'Maintenance Expense', initialBalance: 0.0, visiblePayments: true),
    ];

    final Set<String> existingLower = existing.map((e) => e.headName.trim().toLowerCase()).toSet();

    for (var req in requiredDefaults) {
      if (!existingLower.contains(req.headName.trim().toLowerCase())) {
        final map = req.toMap();
        map['society_code'] = _societyCode;
        try {
          final res = await Supabase.instance.client.from('account_heads').insert(map).select('*').single();
          req.id = res['id']?.toString();
          existing.add(req);
        } catch (_) {
          existing.add(req);
        }
      }
    }
  }

  Future<void> _fetchAccountHeads() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client
          .from('account_heads')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('head_name', ascending: true);

      final List<AccountHeadItem> fetched = (response as List)
          .map((e) => AccountHeadItem.fromMap(e as Map<String, dynamic>))
          .toList();

      await _ensureReservedHeadsExist(fetched);

      if (mounted) {
        for (var h in fetched) {
          if (h.categoryName.isNotEmpty && !_customCategories.contains(h.categoryName)) {
            _customCategories.add(h.categoryName);
          }
        }

        setState(() {
          _accountHeads = fetched;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        _populateDefaultHeads();
      }
    }
  }

  void _populateDefaultHeads() {
    if (_societyCode == null) return;

    final List<AccountHeadItem> defaults = [
      AccountHeadItem(headName: 'Cash in hand', groupName: 'Assets', categoryName: 'Current Assets', initialBalance: 0.0, visibleReceipts: true, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Member outstanding', groupName: 'Assets', categoryName: 'Current Assets', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Sinking funds', groupName: 'Liabilities', categoryName: 'Reserves & Surplus', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Sundry creditors', groupName: 'Liabilities', categoryName: 'Current Liabilities', initialBalance: 0.0, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Member contribution', groupName: 'Liabilities', categoryName: 'Current Liabilities', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Current income', groupName: 'Income', categoryName: 'Operating Income', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Previous income', groupName: 'Income', categoryName: 'Operating Income', initialBalance: 0.0, visibleReceipts: true, isReserved: true),
      AccountHeadItem(headName: 'Current expense', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Previous expense', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true, isReserved: true),
      AccountHeadItem(headName: 'Maintenance Charges', groupName: 'Income', categoryName: 'Operating Income', initialBalance: 0.0, visibleReceipts: true, visibleJournal: true),
      AccountHeadItem(headName: 'Water Charges', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true),
      AccountHeadItem(headName: 'Electricity Bill', groupName: 'Expense', categoryName: 'Utility Expense', initialBalance: 0.0, visiblePayments: true),
      AccountHeadItem(headName: 'Lift AMC', groupName: 'Expense', categoryName: 'Maintenance Expense', initialBalance: 0.0, visiblePayments: true),
      AccountHeadItem(headName: 'Custom Unmapped Head', groupName: 'None', categoryName: 'None', initialBalance: 0.0, visibleReceipts: false, visiblePayments: false, visibleJournal: false),
    ];

    setState(() {
      _accountHeads = defaults;
      _isLoading = false;
    });

    for (var d in defaults) {
      final map = d.toMap();
      map['society_code'] = _societyCode;
      Supabase.instance.client.from('account_heads').insert(map).catchError((_) {});
    }
  }

  Future<void> _updateAccountHeadInDb(AccountHeadItem head) async {
    if (_societyCode == null) return;
    try {
      final map = head.toMap();
      map['society_code'] = _societyCode;

      if (head.id != null) {
        await Supabase.instance.client
            .from('account_heads')
            .update(map)
            .eq('id', head.id!);
      } else {
        final res = await Supabase.instance.client
            .from('account_heads')
            .insert(map)
            .select('*')
            .single();
        head.id = res['id']?.toString();
      }

      // --- SYNC INITIAL BALANCE TO BANK ACCOUNTS IF CATEGORY IS BANK ACCOUNT ---
      if (head.categoryName.toLowerCase().contains('bank') || head.headName.toLowerCase().contains('bank')) {
        try {
          final bankRes = await Supabase.instance.client
              .from('bank_accounts')
              .select('*')
              .eq('society_code', _societyCode!);

          if (bankRes is List && bankRes.isNotEmpty) {
            for (var b in bankRes) {
              final String bName = (b['bank_name'] ?? '').toString().toLowerCase();
              final String acc = (b['account_number'] ?? '').toString();
              final String accEnd = acc.length > 4 ? acc.substring(acc.length - 4) : acc;

              final String hLower = head.headName.toLowerCase();
              if (hLower.contains(bName) || (accEnd.isNotEmpty && hLower.contains(accEnd))) {
                await Supabase.instance.client
                    .from('bank_accounts')
                    .update({'opening_balance': head.initialBalance})
                    .eq('id', b['id']);
              }
            }
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  bool _isDuplicateAccountHead(String name) {
    final q = name.trim().toLowerCase();
    return _accountHeads.any((h) => h.headName.trim().toLowerCase() == q);
  }

  bool _isDuplicateCategory(String catName) {
    final q = catName.trim().toLowerCase();
    return _customCategories.any((c) => c.trim().toLowerCase() == q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: Column(
        children: [
          _buildHeader(context),
          Container(
            color: Colors.white,
            width: double.infinity,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppColors.primaryGreen,
              unselectedLabelColor: AppColors.textMuted,
              indicatorColor: AppColors.primaryGreen,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 14),
              tabs: _tabs.map((t) => Tab(text: t)).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                : TabBarView(
                    controller: _tabController,
                    children: _tabs.map((t) => _buildMappingList(t)).toList(),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddAccountHeadModal(context),
        backgroundColor: AppColors.primaryGreen,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Custom Account Head', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                      'Initial Balance Mapping',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _societyName ?? 'Select a society',
                      style: const TextStyle(color: AppColors.limeGreen, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _promptSocietySelection,
                style: TextButton.styleFrom(foregroundColor: AppColors.limeGreen),
                icon: const Icon(Icons.swap_horiz, size: 16),
                label: const Text('Change', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMappingList(String groupName) {
    final heads = _accountHeads.where((h) => h.groupName == groupName).toList();

    if (heads.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.account_tree_outlined, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No account heads mapped to $groupName.', style: const TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16).copyWith(bottom: 80),
      itemCount: heads.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        return _buildMappingCard(heads[index]);
      },
    );
  }

  Widget _buildMappingCard(AccountHeadItem head) {
    bool isReserved = head.isReserved || _reservedHeads.contains(head.headName.toLowerCase());

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        children: [
          // Card Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.lightGreenSurface.withOpacity(0.5),
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 4.0),
                  child: Icon(Icons.account_balance_wallet, color: AppColors.primaryGreen, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(head.headName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                      if (isReserved)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.blue.shade200),
                          ),
                          child: Text('SYSTEM RESERVED', style: TextStyle(color: Colors.blue.shade700, fontSize: 9, fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryGreen,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [BoxShadow(color: AppColors.primaryGreen.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: head.groupName,
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white, size: 18),
                      dropdownColor: AppColors.primaryGreen,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      items: _tabs.map((String item) {
                        return DropdownMenuItem<String>(
                          value: item,
                          child: Text(item),
                        );
                      }).toList(),
                      onChanged: (newGroup) {
                        if (newGroup != null && newGroup != head.groupName) {
                          setState(() {
                            head.groupName = newGroup;
                          });
                          _updateAccountHeadInDb(head);

                          int newIndex = _tabs.indexOf(newGroup);
                          if (newIndex != -1) {
                            _tabController.animateTo(newIndex);
                          }

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${head.headName} group mapped to $newGroup'),
                              backgroundColor: AppColors.primaryGreen,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Mapping Form
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Initial Balance Amount Input Field
                const Text('Initial Amount Balance (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                const SizedBox(height: 6),
                TextFormField(
                  initialValue: head.initialBalance == 0.0 ? '' : head.initialBalance.toString(),
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                  decoration: InputDecoration(
                    hintText: 'Enter initial balance e.g. 15000',
                    prefixText: '₹ ',
                    prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                    filled: true,
                    fillColor: AppColors.appBackground,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                  onChanged: (val) {
                    head.initialBalance = double.tryParse(val.trim()) ?? 0.0;
                    _updateAccountHeadInDb(head);
                  },
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Account Head Category', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                    TextButton.icon(
                      onPressed: () => _showAddCustomCategoryDialog(context),
                      icon: const Icon(Icons.add, size: 14, color: AppColors.primaryGreen),
                      label: const Text('+ New Category', style: TextStyle(color: AppColors.primaryGreen, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _customCategories.contains(head.categoryName) ? head.categoryName : 'None',
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                      style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w600),
                      items: _customCategories.map((String cat) {
                        return DropdownMenuItem<String>(
                          value: cat,
                          child: Text(cat),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            head.categoryName = val;
                          });
                          _updateAccountHeadInDb(head);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  children: const [
                    Icon(Icons.visibility_outlined, size: 16, color: AppColors.primaryGreen),
                    SizedBox(width: 6),
                    Text('Entry Book Visibility Mapping', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildVisibilityCheckbox('Receipts', head.visibleReceipts, (val) {
                        setState(() {
                          head.visibleReceipts = val ?? false;
                        });
                        _updateAccountHeadInDb(head);
                      }),
                    ),
                    Expanded(
                      child: _buildVisibilityCheckbox('Payments', head.visiblePayments, (val) {
                        setState(() {
                          head.visiblePayments = val ?? false;
                        });
                        _updateAccountHeadInDb(head);
                      }),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: _buildVisibilityCheckbox('Self Transfer', head.visibleSelfTransfer, (val) {
                        setState(() {
                          head.visibleSelfTransfer = val ?? false;
                        });
                        _updateAccountHeadInDb(head);
                      }),
                    ),
                    Expanded(
                      child: _buildVisibilityCheckbox('Journal', head.visibleJournal, (val) {
                        setState(() {
                          head.visibleJournal = val ?? false;
                        });
                        _updateAccountHeadInDb(head);
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _buildVisibilityCheckbox('None (Hide All)', head.visibleNone, (val) {
                        if (val == true) {
                          setState(() {
                            head.visibleReceipts = false;
                            head.visiblePayments = false;
                            head.visibleSelfTransfer = false;
                            head.visibleJournal = false;
                          });
                          _updateAccountHeadInDb(head);
                        }
                      }),
                    ),
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildVisibilityCheckbox(String label, bool isChecked, void Function(bool?) onChanged) {
    return Row(
      children: [
        SizedBox(
          height: 24,
          width: 24,
          child: Checkbox(
            value: isChecked,
            onChanged: onChanged,
            activeColor: AppColors.primaryGreen,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 13, color: isChecked ? AppColors.primaryGreen : AppColors.textDark, fontWeight: isChecked ? FontWeight.bold : FontWeight.w500)),
      ],
    );
  }

  void _showAddCustomCategoryDialog(BuildContext context) {
    final catCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Custom Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: TextField(
          controller: catCtrl,
          decoration: InputDecoration(
            hintText: 'e.g. Solar Maintenance Expenses',
            filled: true,
            fillColor: AppColors.appBackground,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newCat = catCtrl.text.trim();
              if (newCat.isEmpty) return;

              if (_isDuplicateCategory(newCat)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Category "$newCat" already exists! Duplicates are not allowed.'),
                    backgroundColor: AppColors.dangerRed,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }

              setState(() {
                _customCategories.add(newCat);
              });
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Custom Category "$newCat" created!'), backgroundColor: AppColors.primaryGreen),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
            child: const Text('Create', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAddAccountHeadModal(BuildContext context) {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    final headNameCtrl = TextEditingController();
    final customCategoryCtrl = TextEditingController();
    final initialBalanceCtrl = TextEditingController();
    String selectedGroup = _tabs[_tabController.index];
    String selectedCategory = 'None';

    bool receiptsVisible = true;
    bool paymentsVisible = true;
    bool selfTransferVisible = false;
    bool journalVisible = true;
    bool noneVisible = false;
    bool isAddingCustomCategory = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              height: MediaQuery.of(ctx).size.height * 0.88,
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
                        const Text('Create Custom Account Head', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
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
                          const Text('Custom Head Name *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: headNameCtrl,
                            decoration: InputDecoration(
                              hintText: 'e.g. Water Charges, Lift AMC, Generator Fuel',
                              filled: true,
                              fillColor: AppColors.appBackground,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 16),

                          const Text('Initial Amount Balance (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: initialBalanceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              hintText: 'Enter initial balance amount e.g. 10000',
                              prefixText: '₹ ',
                              prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                              filled: true,
                              fillColor: AppColors.appBackground,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 16),

                          const Text('Account Group Mapping *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: AppColors.appBackground,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedGroup,
                                isExpanded: true,
                                items: _tabs.map((g) {
                                  return DropdownMenuItem(value: g, child: Text(g));
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setModalState(() => selectedGroup = val);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Account Category *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                              TextButton(
                                onPressed: () {
                                  setModalState(() {
                                    isAddingCustomCategory = !isAddingCustomCategory;
                                  });
                                },
                                child: Text(isAddingCustomCategory ? 'Select Existing' : '+ Custom Category', style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (isAddingCustomCategory)
                            TextField(
                              controller: customCategoryCtrl,
                              decoration: InputDecoration(
                                hintText: 'Enter new category name',
                                filled: true,
                                fillColor: AppColors.appBackground,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppColors.appBackground,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: selectedCategory,
                                  isExpanded: true,
                                  items: _customCategories.map((c) {
                                    return DropdownMenuItem(value: c, child: Text(c));
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) setModalState(() => selectedCategory = val);
                                  },
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),

                          const Text('Entry Book Visibility Mapping', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryGreen)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _buildVisibilityCheckbox('Receipts', receiptsVisible, (v) {
                                  setModalState(() {
                                    receiptsVisible = v ?? false;
                                    if (receiptsVisible) noneVisible = false;
                                  });
                                }),
                              ),
                              Expanded(
                                child: _buildVisibilityCheckbox('Payments', paymentsVisible, (v) {
                                  setModalState(() {
                                    paymentsVisible = v ?? false;
                                    if (paymentsVisible) noneVisible = false;
                                  });
                                }),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _buildVisibilityCheckbox('Self Transfer', selfTransferVisible, (v) {
                                  setModalState(() {
                                    selfTransferVisible = v ?? false;
                                    if (selfTransferVisible) noneVisible = false;
                                  });
                                }),
                              ),
                              Expanded(
                                child: _buildVisibilityCheckbox('Journal', journalVisible, (v) {
                                  setModalState(() {
                                    journalVisible = v ?? false;
                                    if (journalVisible) noneVisible = false;
                                  });
                                }),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _buildVisibilityCheckbox('None (Hide All)', noneVisible, (v) {
                                  setModalState(() {
                                    noneVisible = v ?? false;
                                    if (noneVisible) {
                                      receiptsVisible = false;
                                      paymentsVisible = false;
                                      selfTransferVisible = false;
                                      journalVisible = false;
                                    }
                                  });
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 28),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final headName = headNameCtrl.text.trim();
                                if (headName.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter custom head name')));
                                  return;
                                }

                                if (_isDuplicateAccountHead(headName)) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Account Head "$headName" already exists for this society! Duplicates are not allowed.'),
                                      backgroundColor: AppColors.dangerRed,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }

                                String category = selectedCategory;
                                if (isAddingCustomCategory && customCategoryCtrl.text.trim().isNotEmpty) {
                                  category = customCategoryCtrl.text.trim();

                                  if (_isDuplicateCategory(category)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Category "$category" already exists! Duplicates are not allowed.'),
                                        backgroundColor: AppColors.dangerRed,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    return;
                                  }

                                  if (!_customCategories.contains(category)) {
                                    _customCategories.add(category);
                                  }
                                }

                                final double initBal = double.tryParse(initialBalanceCtrl.text.trim()) ?? 0.0;

                                final newItem = AccountHeadItem(
                                  headName: headName,
                                  groupName: selectedGroup,
                                  categoryName: category,
                                  initialBalance: initBal,
                                  visibleReceipts: noneVisible ? false : receiptsVisible,
                                  visiblePayments: noneVisible ? false : paymentsVisible,
                                  visibleSelfTransfer: noneVisible ? false : selfTransferVisible,
                                  visibleJournal: noneVisible ? false : journalVisible,
                                );

                                setState(() {
                                  _accountHeads.add(newItem);
                                });

                                Navigator.pop(ctx);
                                _updateAccountHeadInDb(newItem);

                                int idx = _tabs.indexOf(selectedGroup);
                                if (idx != -1) {
                                  _tabController.animateTo(idx);
                                }

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Custom Account Head "$headName" created!'),
                                    backgroundColor: AppColors.primaryGreen,
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.check_circle_outline, size: 20),
                              label: const Text('Save Custom Account Head', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
