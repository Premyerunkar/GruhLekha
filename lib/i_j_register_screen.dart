import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class IJRegisterScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const IJRegisterScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<IJRegisterScreen> createState() => _IJRegisterScreenState();
}

class _IJRegisterScreenState extends State<IJRegisterScreen> with TickerProviderStateMixin {
  String? _societyCode;
  String? _societyName;
  bool _isLoading = true;

  late TabController _tabController;
  RealtimeChannel? _realtimeChannel;

  List<dynamic> _members = [];
  List<dynamic> _filteredMembers = [];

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
          _fetchMembersData();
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
          .channel('public:ij_register_updates:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'members',
            callback: (payload) => _fetchMembersData(),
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
          _fetchMembersData();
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
                            Icon(Icons.collections_bookmark, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for I & J Register', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View statutory I & J register for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchMembersData();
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

  Future<void> _fetchMembersData() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('flat_no', ascending: true);

      if (mounted) {
        final list = response is List ? List<dynamic>.from(response) : <dynamic>[];
        setState(() {
          _members = list;
          _filteredMembers = list;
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
        final coOwner = (m['co_owner_name'] ?? '').toString().toLowerCase();
        final phone = (m['contact_no'] ?? m['phone'] ?? '').toString().toLowerCase();

        // Check nominees
        bool nomineeMatch = false;
        final nominees = m['nominees'] as List? ?? [];
        for (var nom in nominees) {
          final nomName = (nom['nominee_name'] ?? nom['name'] ?? '').toString().toLowerCase();
          if (nomName.contains(q)) nomineeMatch = true;
        }

        return name.contains(q) || flat.contains(q) || coOwner.contains(q) || phone.contains(q) || nomineeMatch;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      body: Column(
        children: [
          _buildHeader(context),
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
                Tab(text: 'I Register (Shares & Profile)'),
                Tab(text: 'J Register (Nominee Details)'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildIRegisterTabContent(),
                      _buildJRegisterTabContent(),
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
                  'I & J Register',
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
                const SnackBar(content: Text('Exporting Statutory I & J Register (PDF/Excel)...'), backgroundColor: AppColors.primaryGreen),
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

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 12),
      child: TextField(
        controller: _searchController,
        onChanged: _filterMembers,
        decoration: InputDecoration(
          hintText: 'Search by member, flat, co-owner, or nominee...',
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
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
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
        ),
      ),
    );
  }

  // --- TAB 1: I REGISTER (MEMBER PROFILE & SHARE CAPITAL DETAILS) ---
  Widget _buildIRegisterTabContent() {
    if (_filteredMembers.isEmpty) {
      return const Center(child: Text('No members found in I Register.', style: TextStyle(color: AppColors.textMuted)));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16).copyWith(bottom: 40),
      itemCount: _filteredMembers.length,
      separatorBuilder: (c, i) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final m = Map<String, dynamic>.from(_filteredMembers[index]);
        final String name = m['member_name'] ?? m['name'] ?? 'Member';
        final String coOwner = m['co_owner_name'] ?? 'None';
        final String flat = m['flat_no'] ?? 'N/A';
        final String phone = m['contact_no'] ?? m['phone'] ?? 'N/A';
        final String address = m['permanent_address'] ?? 'N/A';

        final int allocatedShares = int.tryParse((m['allocated_shares'] ?? 10).toString()) ?? 10;
        final String serialAlloc = m['serial_allocation'] ?? 'SH-001 - SH-010';
        final double perShareVal = double.tryParse((m['per_share_value'] ?? 50.0).toString()) ?? 50.0;
        final double totalSharesVal = double.tryParse((m['total_shares'] ?? (allocatedShares * perShareVal)).toString()) ?? (allocatedShares * perShareVal);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Member Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.lightGreenSurface,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'M',
                      style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                        const SizedBox(height: 2),
                        Text('Flat No: $flat • Co-Owner: $coOwner', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.lightGreenSurface, borderRadius: BorderRadius.circular(6)),
                    child: const Text('I REGISTER', style: TextStyle(color: AppColors.primaryGreen, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Share Capital Certificate Details Banner
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.appBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.pie_chart_outline, color: AppColors.primaryGreen, size: 18),
                            SizedBox(width: 6),
                            Text('Share Capital Allocation', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                          ],
                        ),
                        Text('Serial: $serialAlloc', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.primaryGreen)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildShareInfoColumn('Allocated Shares', '$allocatedShares Shares'),
                        _buildShareInfoColumn('Per Share Value', '₹ ${perShareVal.toStringAsFixed(2)}'),
                        _buildShareInfoColumn('Total Share Capital', '₹ ${totalSharesVal.toStringAsFixed(2)}', isBold: true),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Contact & Address Details
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 14, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Text('Mobile: $phone', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.home_outlined, size: 14, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Address: $address', style: const TextStyle(fontSize: 12, color: AppColors.textMuted), overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildShareInfoColumn(String label, String value, {bool isBold = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 12, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: isBold ? AppColors.primaryGreen : AppColors.textDark)),
      ],
    );
  }

  // --- TAB 2: J REGISTER (MEMBER PROFILE & NOMINEE DETAILS) ---
  Widget _buildJRegisterTabContent() {
    if (_filteredMembers.isEmpty) {
      return const Center(child: Text('No members found in J Register.', style: TextStyle(color: AppColors.textMuted)));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16).copyWith(bottom: 40),
      itemCount: _filteredMembers.length,
      separatorBuilder: (c, i) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final m = Map<String, dynamic>.from(_filteredMembers[index]);
        final String name = m['member_name'] ?? m['name'] ?? 'Member';
        final String flat = m['flat_no'] ?? 'N/A';
        final List<dynamic> rawNominees = m['nominees'] as List? ?? [];

        // Build list of nominees
        List<Map<String, dynamic>> nomineesList = [];
        if (rawNominees.isNotEmpty) {
          nomineesList = rawNominees.map((n) => Map<String, dynamic>.from(n)).toList();
        } else if (m['nominee_1_name'] != null && (m['nominee_1_name'] as String).isNotEmpty) {
          nomineesList.add({
            'nominee_name': m['nominee_1_name'],
            'relationship': m['nominee_1_relation'] ?? 'Nominee',
            'share_percentage': '100',
          });
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Member Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.lightGreenSurface,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'M',
                      style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                        const SizedBox(height: 2),
                        Text('Flat No: $flat • Registered Member', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(6)),
                    child: Text('J REGISTER', style: TextStyle(color: Colors.blue.shade800, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),

              Row(
                children: const [
                  Icon(Icons.family_restroom, color: AppColors.primaryGreen, size: 18),
                  SizedBox(width: 8),
                  Text('Nominee Allocation Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                ],
              ),
              const SizedBox(height: 10),

              if (nomineesList.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.info_outline, color: Colors.orange, size: 18),
                      SizedBox(width: 8),
                      Text('No Nominee Declaration Recorded', style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: nomineesList.length,
                  separatorBuilder: (c, i) => const SizedBox(height: 8),
                  itemBuilder: (context, nIdx) {
                    final nom = nomineesList[nIdx];
                    final String nomName = nom['nominee_name'] ?? nom['name'] ?? 'Nominee';
                    final String relation = nom['relationship'] ?? nom['relation'] ?? 'Relative';
                    final String share = (nom['share_percentage'] ?? nom['share'] ?? '100').toString();

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.appBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: AppColors.lightGreenSurface,
                            child: Text('${nIdx + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(nomName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                                const SizedBox(height: 2),
                                Text('Relationship: $relation', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: AppColors.primaryGreen, borderRadius: BorderRadius.circular(6)),
                            child: Text('$share% Share', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
