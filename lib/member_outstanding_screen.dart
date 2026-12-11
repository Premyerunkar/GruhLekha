import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors
import 'test_date_config.dart';

class MemberOutstandingScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const MemberOutstandingScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<MemberOutstandingScreen> createState() => _MemberOutstandingScreenState();
}

class _MemberOutstandingScreenState extends State<MemberOutstandingScreen> {
  String? _societyCode;
  String? _societyName;

  List<dynamic> _members = [];
  List<dynamic> _filteredMembers = [];
  Map<String, double> _flatTotalPaidMap = {};
  Map<String, Map<int, double>> _flatMonthPaidMap = {};
  Map<String, double> _flatCurrentFyPaidMap = {};
  Map<String, double> _flatPriorFyPaidMap = {};

  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  RealtimeChannel? _realtimeChannel;

  bool _sessionIsSuperAdmin = false;
  String? _sessionRole;
  String? _sessionFlatNo;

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
      final String? flat = prefs.getString('flat_no');

      if (mounted) {
        setState(() {
          _sessionRole = role;
          _sessionIsSuperAdmin = isSuper || (role?.toLowerCase() == 'superadmin');
          _sessionFlatNo = flat;
          if (_societyCode == null || _societyCode!.isEmpty) {
            _societyCode = code;
          }
        });

        if (_isOnlySuperAdmin && widget.initialSocietyCode == null) {
          _promptSocietySelection();
        } else if (_societyCode != null && _societyCode!.isNotEmpty) {
          _fetchMemberOutstandingData();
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
          .channel('public:members_outstanding:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'members',
            callback: (payload) => _fetchMemberOutstandingData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'receipts',
            callback: (payload) => _fetchMemberOutstandingData(),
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
          _fetchMemberOutstandingData();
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
                            Icon(Icons.warning_amber_rounded, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Outstanding', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Track member overdue dues for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchMemberOutstandingData();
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

  Future<void> _fetchMemberOutstandingData() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      dynamic memberQuery = Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', _societyCode!);

      if (_isResident && _sessionFlatNo != null && _sessionFlatNo!.isNotEmpty) {
        memberQuery = memberQuery.eq('flat_no', _sessionFlatNo!);
      }

      final response = await memberQuery.order('flat_no', ascending: true);

      final rRes = await Supabase.instance.client
          .from('receipts')
          .select('*')
          .eq('society_code', _societyCode!);

      final receipts = rRes is List ? rRes : [];
      final Map<String, double> totalPaidMap = {};
      final Map<String, Map<int, double>> monthPaidMap = {};
      final Map<String, double> currentFyPaidMap = {};
      final Map<String, double> priorFyPaidMap = {};

      final DateTime fyStartDate = FinancialYearConfig.getFyStartDate();

      for (var r in receipts) {
        final String flat = (r['flat_no'] ?? '').toString();
        final String rDateStr = (r['receipt_date'] ?? '').toString();
        final List<dynamic> details = r['account_details'] as List? ?? [];

        double memberContribAmountInReceipt = 0.0;
        if (details.isNotEmpty) {
          for (var d in details) {
            final String hName = (d['head_name'] ?? '').toString().toLowerCase();
            if (hName.contains('contribution') || hName.contains('maintenance')) {
              memberContribAmountInReceipt += (d['amount'] ?? 0.0).toDouble();
            }
          }
        } else {
          memberContribAmountInReceipt = (r['total_amount'] ?? 0.0).toDouble();
        }

        if (flat.isNotEmpty && memberContribAmountInReceipt > 0) {
          totalPaidMap[flat] = (totalPaidMap[flat] ?? 0.0) + memberContribAmountInReceipt;

          if (rDateStr.isNotEmpty) {
            final DateTime? dt = DateTime.tryParse(rDateStr);
            if (dt != null) {
              final int mNum = dt.month;
              if (!monthPaidMap.containsKey(flat)) {
                monthPaidMap[flat] = {};
              }
              monthPaidMap[flat]![mNum] = (monthPaidMap[flat]![mNum] ?? 0.0) + memberContribAmountInReceipt;

              if (dt.isBefore(fyStartDate)) {
                priorFyPaidMap[flat] = (priorFyPaidMap[flat] ?? 0.0) + memberContribAmountInReceipt;
              } else {
                currentFyPaidMap[flat] = (currentFyPaidMap[flat] ?? 0.0) + memberContribAmountInReceipt;
              }
            } else {
              currentFyPaidMap[flat] = (currentFyPaidMap[flat] ?? 0.0) + memberContribAmountInReceipt;
            }
          } else {
            currentFyPaidMap[flat] = (currentFyPaidMap[flat] ?? 0.0) + memberContribAmountInReceipt;
          }
        }
      }

      if (mounted) {
        final list = response is List ? List<dynamic>.from(response) : <dynamic>[];
        setState(() {
          _members = list;
          _filteredMembers = list;
          _flatTotalPaidMap = totalPaidMap;
          _flatMonthPaidMap = monthPaidMap;
          _flatCurrentFyPaidMap = currentFyPaidMap;
          _flatPriorFyPaidMap = priorFyPaidMap;
          _isLoading = false;
        });
        _filterMembers(_searchController.text);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterMembers(String query) {
    if (query.trim().isEmpty) {
      setState(() => _filteredMembers = List.from(_members));
      return;
    }
    final q = query.trim().toLowerCase();
    setState(() {
      _filteredMembers = _members.where((m) {
        final name = (m['member_name'] ?? m['name'] ?? '').toString().toLowerCase();
        final flat = (m['flat_no'] ?? '').toString().toLowerCase();
        final phone = (m['phone'] ?? m['mobile'] ?? '').toString().toLowerCase();
        return name.contains(q) || flat.contains(q) || phone.contains(q);
      }).toList();
    });
  }

  double _computePendingDues(Map<String, dynamic> m) {
    final String flat = (m['flat_no'] ?? '').toString();
    final double rawPrevOutstanding = double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0.0;
    final double monthlyContrib = double.tryParse((m['monthly_contribution'] ?? 0).toString()) ?? 0.0;
    final double annualContrib = double.tryParse((m['annual_contribution'] ?? (monthlyContrib * 12)).toString()) ?? (monthlyContrib * 12);

    final double priorPaid = _flatPriorFyPaidMap[flat] ?? 0.0;
    final double currentFyPaid = _flatCurrentFyPaidMap[flat] ?? 0.0;

    final double carriedForwardPrevOut = rawPrevOutstanding - priorPaid;
    final double effectivePrevOut = carriedForwardPrevOut < 0 ? 0.0 : carriedForwardPrevOut;

    final double totalAllowed = effectivePrevOut + annualContrib;
    final double netDues = totalAllowed - currentFyPaid;

    return netDues < 0 ? 0.0 : netDues;
  }

  List<Map<String, dynamic>> _buildFinancialYearMonths(String flatNo, double monthlyContrib) {
    final List<Map<String, dynamic>> monthDefs = [
      {'name': 'April', 'month_num': 4},
      {'name': 'May', 'month_num': 5},
      {'name': 'June', 'month_num': 6},
      {'name': 'July', 'month_num': 7},
      {'name': 'August', 'month_num': 8},
      {'name': 'September', 'month_num': 9},
      {'name': 'October', 'month_num': 10},
      {'name': 'November', 'month_num': 11},
      {'name': 'December', 'month_num': 12},
      {'name': 'January', 'month_num': 1},
      {'name': 'February', 'month_num': 2},
      {'name': 'March', 'month_num': 3},
    ];

    final Map<int, double> memberMonths = _flatMonthPaidMap[flatNo] ?? {};
    final List<Map<String, dynamic>> monthsGrid = [];

    for (var mDef in monthDefs) {
      final String mName = mDef['name'];
      final int mNum = mDef['month_num'];

      final double paidAmt = memberMonths[mNum] ?? 0.0;
      final bool isPaid = paidAmt >= monthlyContrib && monthlyContrib > 0;

      monthsGrid.add({
        'month': mName,
        'month_num': mNum,
        'paid_amount': paidAmt,
        'is_paid': isPaid,
        'monthly_due': monthlyContrib,
      });
    }

    return monthsGrid;
  }

  @override
  Widget build(BuildContext context) {
    double totalOverdueDues = 0.0;
    int pendingCount = 0;
    int clearedCount = 0;

    for (var m in _members) {
      final dues = _computePendingDues(Map<String, dynamic>.from(m));
      totalOverdueDues += dues;
      if (dues > 0) {
        pendingCount++;
      } else {
        clearedCount++;
      }
    }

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
                  const SizedBox(height: 20),
                  _buildSummaryCards(totalOverdueDues, pendingCount, clearedCount),
                  if (!_isResident) ...[
                    const SizedBox(height: 20),
                    _buildSearchField(),
                  ],
                  const SizedBox(height: 20),
                  _buildMemberList(),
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
                Text(
                  _isResident ? 'My Member Outstanding' : 'Member Outstanding',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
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
            const Text('Member Outstanding', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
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

  Widget _buildSummaryCards(double totalDues, int pending, int cleared) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.headerDark.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_isResident ? 'My Outstanding Dues' : 'Total Outstanding Dues', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('₹ ${totalDues.toStringAsFixed(2)}', style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.w900, fontSize: 22)),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), shape: BoxShape.circle),
                child: const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 26),
              ),
            ],
          ),
          if (!_isResident) ...[
            const SizedBox(height: 16),
            const Divider(color: Colors.white24, height: 1),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Pending Members: $pending', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                Text('Cleared Members: $cleared', style: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.bold, fontSize: 13)),
              ],
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: _filterMembers,
      decoration: InputDecoration(
        hintText: 'Search by member name, flat number, or phone...',
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
        prefixIcon: const Icon(Icons.search, color: Colors.grey),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.grey),
                onPressed: () {
                  _searchController.clear();
                  _filterMembers('');
                },
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  Widget _buildMemberList() {
    if (_isLoading) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)));
    }

    if (_filteredMembers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: const Center(child: Text('No member outstanding records found.', style: TextStyle(color: AppColors.textMuted))),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filteredMembers.length,
      separatorBuilder: (c, i) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final m = Map<String, dynamic>.from(_filteredMembers[index]);
        final String name = m['member_name'] ?? m['name'] ?? 'Member';
        final String flat = m['flat_no'] ?? 'N/A';
        final String phone = m['phone'] ?? m['mobile'] ?? 'N/A';

        final double rawPrevOutstanding = double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0.0;
        final double monthlyContrib = double.tryParse((m['monthly_contribution'] ?? 0).toString()) ?? 0.0;

        final double priorPaid = _flatPriorFyPaidMap[flat] ?? 0.0;
        final double effectivePrevOut = (rawPrevOutstanding - priorPaid) < 0 ? 0.0 : (rawPrevOutstanding - priorPaid);

        final double pendingDues = _computePendingDues(m);
        final bool hasDues = pendingDues > 0;

        final monthGrid = _buildFinancialYearMonths(flat, monthlyContrib);

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
          ),
          child: ExpansionTile(
            shape: const Border(),
            initiallyExpanded: _isResident,
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.lightGreenSurface,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'M',
                style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
            subtitle: Text('Flat No: $flat • Mobile: $phone', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('₹ ${pendingDues.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: hasDues ? Colors.red.shade700 : AppColors.primaryGreen)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: hasDues ? const Color(0xFFFFF4E5) : AppColors.lightGreenSurface,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    hasDues ? 'PENDING' : 'CLEARED ✓',
                    style: TextStyle(
                      color: hasDues ? const Color(0xFFD97706) : AppColors.primaryGreen,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            children: [
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: hasDues ? Colors.orange.shade50 : AppColors.lightGreenSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: hasDues ? Colors.orange.shade200 : AppColors.primaryGreen.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(hasDues ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: hasDues ? Colors.orange.shade800 : AppColors.primaryGreen, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              hasDues
                                  ? 'Outstanding Balance: ₹ ${pendingDues.toStringAsFixed(2)} (Rolled-Over Prev Dues: ₹ ${effectivePrevOut.toStringAsFixed(2)})'
                                  : 'ALL DUES CLEARED FOR CURRENT FINANCIAL YEAR ✓ (No further transaction needed)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: hasDues ? Colors.orange.shade900 : AppColors.primaryGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text('Financial Year Monthly Breakdown (April - March)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                    const SizedBox(height: 10),

                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 2.8,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: monthGrid.length,
                      itemBuilder: (context, mIdx) {
                        final mData = monthGrid[mIdx];
                        final String monthName = mData['month'];
                        final bool isPaid = mData['is_paid'];
                        final double paidAmt = (mData['paid_amount'] as double);
                        final double monthlyDue = (mData['monthly_due'] as double);

                        return Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isPaid ? AppColors.lightGreenSurface : (paidAmt > 0 ? Colors.orange.shade50 : Colors.red.shade50),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: isPaid ? AppColors.primaryGreen.withOpacity(0.3) : (paidAmt > 0 ? Colors.orange.shade200 : Colors.red.shade200)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(monthName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textDark)),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: isPaid ? AppColors.primaryGreen : (paidAmt > 0 ? Colors.orange.shade800 : Colors.red.shade700),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isPaid ? 'PAID ✓' : (paidAmt > 0 ? 'PARTIAL' : 'PENDING'),
                                      style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isPaid
                                    ? '₹ ${paidAmt.toStringAsFixed(0)} Paid'
                                    : (paidAmt > 0
                                        ? '₹ ${paidAmt.toStringAsFixed(0)} Paid (Due: ₹ ${(monthlyDue - paidAmt).toStringAsFixed(0)})'
                                        : 'Due: ₹ ${monthlyDue.toStringAsFixed(0)}'),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isPaid ? AppColors.primaryGreen : (paidAmt > 0 ? Colors.orange.shade900 : Colors.red.shade900),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
