import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class MemberDetailsScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperAdmin;
  final bool isAdmin;
  final String? userRole;

  const MemberDetailsScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperAdmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<MemberDetailsScreen> createState() => _MemberDetailsScreenState();
}

class _MemberDetailsScreenState extends State<MemberDetailsScreen> {
  String? _societyCode;
  String? _societyName;
  List<dynamic> _members = [];
  List<dynamic> _filteredMembers = [];
  bool _isLoading = false;
  final TextEditingController _searchController = TextEditingController();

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
          _fetchMembers();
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
          _fetchMembers();
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchController.dispose();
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
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) {
          String searchQuery = '';

          return StatefulBuilder(
            builder: (context, setModalState) {
              final filteredSocieties = societies.where((soc) {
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
                            Text(
                              'Select Society',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.grey),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Choose a society to view and manage member details:',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (val) {
                        setModalState(() {
                          searchQuery = val;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search society by name or code...',
                        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                        prefixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
                        suffixIcon: searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, color: Colors.grey, size: 18),
                                onPressed: () {
                                  setModalState(() {
                                    searchQuery = '';
                                  });
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.appBackground,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: filteredSocieties.isEmpty
                          ? const Center(
                              child: Text(
                                'No matching societies found.',
                                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredSocieties.length,
                              separatorBuilder: (c, i) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final soc = filteredSocieties[index];
                                final name = soc['society_name'] ?? 'Unknown';
                                final code = soc['society_code'] ?? 'N/A';
                                final location = [soc['state'] ?? '', soc['district'] ?? ''].where((e) => e.toString().isNotEmpty).join(', ');

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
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
                                    _fetchMembers();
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching societies: $e')),
      );
    }
  }

  Future<void> _syncMemberOutstandingToAccountHeads() async {
    if (_societyCode == null) return;
    try {
      final res = await Supabase.instance.client
          .from('members')
          .select('previous_outstanding')
          .eq('society_code', _societyCode!);

      double totalPrevOutstanding = 0.0;
      if (res is List && res.isNotEmpty) {
        for (var m in res) {
          totalPrevOutstanding += double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0.0;
        }
      }

      await Supabase.instance.client.from('account_heads').upsert({
        'society_code': _societyCode,
        'head_name': 'Member outstanding',
        'group_name': 'Assets',
        'category_name': 'Current Assets',
        'initial_balance': totalPrevOutstanding,
        'visible_receipts': true,
        'visible_payments': false,
        'visible_self_transfer': false,
        'visible_journal': true,
        'is_reserved': true,
      }, onConflict: 'society_code,head_name');
    } catch (_) {}
  }

  Future<void> _fetchMembers() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', _societyCode!);

      if (!mounted) return;

      final list = response is List ? List<dynamic>.from(response) : <dynamic>[];
      setState(() {
        _members = list;
        _filteredMembers = list;
        _isLoading = false;
      });
      _filterMembers(_searchController.text);
      _syncMemberOutstandingToAccountHeads();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching members: $e'), backgroundColor: AppColors.dangerRed),
      );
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
        final name = (m['member_name'] ?? '').toString().toLowerCase();
        final flat = (m['flat_no'] ?? '').toString().toLowerCase();
        final phone = (m['contact_no'] ?? '').toString().toLowerCase();
        return name.contains(q) || flat.contains(q) || phone.contains(q);
      }).toList();
    });
  }

  // --- CSV IMPORT FOR MEMBERS ---
  Future<void> _processCsvImportForMembers(String csvContent) async {
    if (_societyCode == null) return;

    final lines = csvContent.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV content is empty')));
      return;
    }

    int successCount = 0;
    int failCount = 0;

    int startIdx = 0;
    final firstLine = lines.first.toLowerCase();
    if (firstLine.contains('flat') || firstLine.contains('member') || firstLine.contains('name')) {
      startIdx = 1;
    }

    for (int i = startIdx; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      final parts = line.split(',');
      if (parts.length >= 2) {
        final flatNo = parts[0].trim();
        final name = parts[1].trim();
        final phone = parts.length > 2 ? parts[2].trim() : '';
        final double monthly = parts.length > 3 ? (double.tryParse(parts[3].trim()) ?? 1500.0) : 1500.0;
        final double prevOut = parts.length > 4 ? (double.tryParse(parts[4].trim()) ?? 0.0) : 0.0;
        final int shares = parts.length > 5 ? (int.tryParse(parts[5].trim()) ?? 10) : 10;
        final double annualContrib = monthly * 12;

        if (flatNo.isNotEmpty && name.isNotEmpty) {
          try {
            await Supabase.instance.client.from('members').upsert({
              'society_code': _societyCode,
              'flat_no': flatNo,
              'member_name': name,
              'contact_no': phone,
              'monthly_contribution': monthly,
              'annual_contribution': annualContrib,
              'previous_outstanding': prevOut,
              'allocated_shares': shares,
              'per_share_value': 50.0,
              'total_shares': shares * 50.0,
            }, onConflict: 'society_code,flat_no');
            successCount++;
          } catch (_) {
            failCount++;
          }
        }
      }
    }

    _fetchMembers();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('CSV Import Complete: $successCount members processed successfully!${failCount > 0 ? " ($failCount failed)" : ""}'),
        backgroundColor: AppColors.primaryGreen,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showCsvImportModalForMembers(BuildContext context) {
    final csvCtrl = TextEditingController();
    const String sampleCsv = 'flat_no,member_name,phone,monthly_contribution,previous_outstanding,allocated_shares\n'
        'A-101,Rajesh Sharma,9820041123,1500,2500,10\n'
        'A-102,Priya Nair,9930177845,1500,0,10\n'
        'B-201,Sunita Deshmukh,9811120934,2000,1200,20';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.85,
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
                      Icon(Icons.file_upload_outlined, color: AppColors.primaryGreen, size: 26),
                      SizedBox(width: 10),
                      Text('Import Members CSV', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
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
                    const Text('Sample CSV Template Format', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SelectableText(
                            sampleCsv,
                            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: AppColors.textDark),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () {
                              csvCtrl.text = sampleCsv;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Sample CSV template loaded into import editor!')),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.lightGreenSurface,
                              foregroundColor: AppColors.primaryGreen,
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.copy, size: 16),
                            label: const Text('Load Sample Template', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Text('Paste CSV Data *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: csvCtrl,
                      maxLines: 8,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: AppColors.textDark),
                      decoration: InputDecoration(
                        hintText: 'Paste comma-separated rows here...\nflat_no,member_name,phone,monthly_contribution,previous_outstanding,allocated_shares',
                        filled: true,
                        fillColor: AppColors.appBackground,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final content = csvCtrl.text.trim();
                          if (content.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter or paste CSV content')));
                            return;
                          }
                          Navigator.pop(ctx);
                          _processCsvImportForMembers(content);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.cloud_upload_outlined, size: 20),
                        label: const Text('Import CSV & Sync Database', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- ADD / EDIT MEMBER MODAL FORM ---
  void _showAddMemberModal(BuildContext context, {Map<String, dynamic>? memberToEdit}) {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    final bool isEditing = memberToEdit != null;

    final flatCtrl = TextEditingController(text: isEditing ? (memberToEdit['flat_no'] ?? '') : '');
    final nameCtrl = TextEditingController(text: isEditing ? (memberToEdit['member_name'] ?? '') : '');
    final coOwnerCtrl = TextEditingController(text: isEditing ? (memberToEdit['co_owner_name'] ?? '') : '');
    final contactCtrl = TextEditingController(text: isEditing ? (memberToEdit['contact_no'] ?? '') : '');
    final areaCtrl = TextEditingController(text: isEditing ? (memberToEdit['area_sq_ft'] ?? '').toString() : '');
    final emailCtrl = TextEditingController(text: isEditing ? (memberToEdit['email_address'] ?? '') : '');
    final addressCtrl = TextEditingController(text: isEditing ? (memberToEdit['permanent_address'] ?? '') : '');

    final allocatedSharesCtrl = TextEditingController(text: isEditing ? (memberToEdit['allocated_shares'] ?? '').toString() : '');
    final serialCtrl = TextEditingController(text: isEditing ? (memberToEdit['serial_allocation'] ?? '') : '');
    final perShareValCtrl = TextEditingController(text: isEditing ? (memberToEdit['per_share_value'] ?? '').toString() : '');
    final totalSharesCtrl = TextEditingController(text: isEditing ? (memberToEdit['total_shares'] ?? '').toString() : '');

    final prevOutstandingCtrl = TextEditingController(text: isEditing ? (memberToEdit['previous_outstanding'] ?? '').toString() : '');
    final monthlyContribCtrl = TextEditingController(text: isEditing ? (memberToEdit['monthly_contribution'] ?? '').toString() : '');
    final annualContribCtrl = TextEditingController(text: isEditing ? (memberToEdit['annual_contribution'] ?? '').toString() : '');

    List<Map<String, TextEditingController>> nominees = [];

    // Pre-fill nominees if editing
    if (isEditing && memberToEdit['nominees'] is List) {
      for (var n in memberToEdit['nominees']) {
        nominees.add({
          'name': TextEditingController(text: n['nominee_name'] ?? ''),
          'share': TextEditingController(text: n['percent_share'] ?? ''),
          'contact': TextEditingController(text: n['contact'] ?? ''),
          'address': TextEditingController(text: n['nominee_address'] ?? ''),
        });
      }
    }

    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void recalculateTotalShares() {
              final shares = double.tryParse(allocatedSharesCtrl.text.trim()) ?? 0;
              final val = double.tryParse(perShareValCtrl.text.trim()) ?? 0;
              final total = shares * val;
              setModalState(() {
                totalSharesCtrl.text = total == 0 ? '' : (total == total.toInt() ? total.toInt().toString() : total.toStringAsFixed(2));
              });
            }

            void recalculateAnnualContrib() {
              final monthly = double.tryParse(monthlyContribCtrl.text.trim()) ?? 0;
              final annual = monthly * 12;
              setModalState(() {
                annualContribCtrl.text = annual == 0 ? '' : (annual == annual.toInt() ? annual.toInt().toString() : annual.toStringAsFixed(2));
              });
            }

            void addNominee() {
              if (nominees.length >= 3) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Maximum 3 nominees allowed')));
                return;
              }
              setModalState(() {
                nominees.add({
                  'name': TextEditingController(),
                  'share': TextEditingController(),
                  'contact': TextEditingController(),
                  'address': TextEditingController(),
                });
              });
            }

            void removeNominee(int index) {
              setModalState(() {
                nominees[index]['name']?.dispose();
                nominees[index]['share']?.dispose();
                nominees[index]['contact']?.dispose();
                nominees[index]['address']?.dispose();
                nominees.removeAt(index);
              });
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.92,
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
                            Text(isEditing ? 'Edit Member Details' : 'Add New Society Member', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                            Text(_societyName ?? _societyCode!, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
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
                          const Text('MEMBER INFORMATION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _buildFormField('Flat No. *', hint: 'e.g., A-101', controller: flatCtrl)),
                              const SizedBox(width: 12),
                              Expanded(child: _buildFormField('Member Name *', hint: 'Full Name', controller: nameCtrl)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _buildFormField('Co-Owner Name', hint: 'Optional', controller: coOwnerCtrl)),
                              const SizedBox(width: 12),
                              Expanded(child: _buildFormField('Contact No. *', hint: '+91 98200...', controller: contactCtrl)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _buildFormField('Area (sq ft)', hint: 'e.g., 750', controller: areaCtrl, keyboardType: TextInputType.number)),
                              const SizedBox(width: 12),
                              Expanded(child: _buildFormField('Email Address', hint: 'name@mail.com', controller: emailCtrl, keyboardType: TextInputType.emailAddress)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildFormField('Permanent Address', hint: 'Full residential address', controller: addressCtrl, maxLines: 2),
                          const SizedBox(height: 24),

                          const Text('SHARE CAPITAL DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _buildFormField(
                                  'Allocated Shares',
                                  hint: 'e.g., 5',
                                  controller: allocatedSharesCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => recalculateTotalShares(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: _buildFormField('Serial Allocation', hint: 'e.g., 101-105', controller: serialCtrl)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _buildFormField(
                                  'Per Share Value (₹)',
                                  hint: 'e.g., 50',
                                  controller: perShareValCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => recalculateTotalShares(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildFormField(
                                  'Total Shares Value (₹) [Auto]',
                                  hint: 'Calculated',
                                  controller: totalSharesCtrl,
                                  readOnly: true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          const Text('DUES & CONTRIBUTIONS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _buildFormField('Prev. Outstanding (₹)', hint: '0', controller: prevOutstandingCtrl, keyboardType: TextInputType.number)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildFormField(
                                  'Monthly Contrib (₹)',
                                  hint: '2500',
                                  controller: monthlyContribCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => recalculateAnnualContrib(),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildFormField(
                            'Annual Contribution (₹) [Monthly × 12]',
                            hint: 'Calculated',
                            controller: annualContribCtrl,
                            readOnly: true,
                          ),
                          const SizedBox(height: 24),

                          // --- NOMINEE ALLOCATION SECTION ---
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('NOMINEE ALLOCATION (UP TO 3)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                              TextButton.icon(
                                onPressed: nominees.length < 3 ? addNominee : null,
                                icon: const Icon(Icons.add, size: 16, color: AppColors.primaryGreen),
                                label: const Text('Add Nominee', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          if (nominees.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                              child: const Center(child: Text('No nominees added. Click + Add Nominee above.', style: TextStyle(fontSize: 12, color: AppColors.textMuted))),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: nominees.length,
                              separatorBuilder: (c, i) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final nom = nominees[index];
                                return Container(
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
                                          Text('Nominee #${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryGreen)),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                            onPressed: () => removeNominee(index),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          Expanded(child: _buildFormField('Nominee Name', hint: 'Full Name', controller: nom['name']!)),
                                          const SizedBox(width: 8),
                                          Expanded(child: _buildFormField('% Share', hint: 'e.g., 50%', controller: nom['share']!, keyboardType: TextInputType.number)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(child: _buildFormField('Contact No.', hint: 'Phone', controller: nom['contact']!, keyboardType: TextInputType.phone)),
                                          const SizedBox(width: 8),
                                          Expanded(child: _buildFormField('Address', hint: 'Address', controller: nom['address']!)),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          const SizedBox(height: 32),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: isSaving ? null : () async {
                                if (flatCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Flat No and Member Name')));
                                  return;
                                }

                                setModalState(() => isSaving = true);

                                // Construct nominees JSON
                                List<Map<String, String>> nomineeList = nominees.map((nom) {
                                  return {
                                    'nominee_name': nom['name']!.text.trim(),
                                    'percent_share': nom['share']!.text.trim(),
                                    'contact': nom['contact']!.text.trim(),
                                    'nominee_address': nom['address']!.text.trim(),
                                  };
                                }).toList();

                                final payload = {
                                  'society_code': _societyCode,
                                  'flat_no': flatCtrl.text.trim(),
                                  'member_name': nameCtrl.text.trim(),
                                  'co_owner_name': coOwnerCtrl.text.trim(),
                                  'contact_no': contactCtrl.text.trim(),
                                  'area_sq_ft': double.tryParse(areaCtrl.text.trim()) ?? 0,
                                  'email_address': emailCtrl.text.trim(),
                                  'permanent_address': addressCtrl.text.trim(),
                                  'allocated_shares': allocatedSharesCtrl.text.trim(),
                                  'serial_allocation': serialCtrl.text.trim(),
                                  'per_share_value': double.tryParse(perShareValCtrl.text.trim()) ?? 0,
                                  'total_shares': double.tryParse(totalSharesCtrl.text.trim()) ?? 0,
                                  'previous_outstanding': double.tryParse(prevOutstandingCtrl.text.trim()) ?? 0,
                                  'monthly_contribution': double.tryParse(monthlyContribCtrl.text.trim()) ?? 0,
                                  'annual_contribution': double.tryParse(annualContribCtrl.text.trim()) ?? 0,
                                  'nominees': nomineeList,
                                };

                                try {
                                  if (isEditing) {
                                    await Supabase.instance.client
                                        .from('members')
                                        .update(payload)
                                        .eq('id', memberToEdit['id']);
                                  } else {
                                    await Supabase.instance.client
                                        .from('members')
                                        .insert(payload);
                                  }

                                  Navigator.pop(context);
                                  _fetchMembers();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(isEditing ? 'Member updated successfully!' : 'Member added successfully!'),
                                      backgroundColor: AppColors.primaryGreen,
                                    ),
                                  );
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error saving member: $e'), backgroundColor: AppColors.dangerRed),
                                  );
                                }

                                setModalState(() => isSaving = false);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              icon: isSaving ? const SizedBox() : const Icon(Icons.check_circle_outline, size: 20),
                              label: isSaving
                                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : Text(isEditing ? 'Update Member Details' : 'Save Member Details', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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

  // --- READ ONLY DETAILED MEMBER INFO MODAL FOR RESIDENTS ---
  void _showViewMemberDetailsModal(BuildContext context, Map<String, dynamic> member) {
    final String name = member['member_name'] ?? 'Unknown';
    final String flat = member['flat_no'] ?? 'N/A';
    final String coOwner = member['co_owner_name'] ?? 'None';
    final String phone = member['contact_no'] ?? 'N/A';
    final String area = member['area_sq_ft'] != null && member['area_sq_ft'].toString() != '0' ? '${member['area_sq_ft']} sq.ft' : 'N/A';
    final String email = member['email_address'] ?? 'N/A';
    final String address = member['permanent_address'] ?? 'N/A';

    final String allocatedShares = (member['allocated_shares'] ?? 'N/A').toString();
    final String serial = member['serial_allocation'] ?? 'N/A';
    final String perShareVal = (member['per_share_value'] ?? 0).toString();
    final String totalSharesVal = (member['total_shares'] ?? 0).toString();

    final String prevOutstanding = (member['previous_outstanding'] ?? 0).toString();
    final String monthlyContrib = (member['monthly_contribution'] ?? 0).toString();
    final String annualContrib = (member['annual_contribution'] ?? 0).toString();

    final List<dynamic> nominees = member['nominees'] is List ? member['nominees'] : [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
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
                        Text('Flat No: $flat • Detailed Information', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      ],
                    ),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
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
                      const Text('MEMBER INFORMATION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                      const SizedBox(height: 12),
                      _buildDetailRow('Flat Number', flat),
                      _buildDetailRow('Member Name', name),
                      _buildDetailRow('Co-Owner Name', coOwner),
                      _buildDetailRow('Contact Number', phone),
                      _buildDetailRow('Area (sq ft)', area),
                      _buildDetailRow('Email Address', email),
                      _buildDetailRow('Permanent Address', address),
                      const SizedBox(height: 24),

                      const Text('SHARE CAPITAL DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                      const SizedBox(height: 12),
                      _buildDetailRow('Allocated Shares', allocatedShares),
                      _buildDetailRow('Serial Allocation', serial),
                      _buildDetailRow('Per Share Value', '₹$perShareVal'),
                      _buildDetailRow('Total Shares Value', '₹$totalSharesVal'),
                      const SizedBox(height: 24),

                      const Text('DUES & CONTRIBUTIONS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                      const SizedBox(height: 12),
                      _buildDetailRow('Previous Outstanding', '₹$prevOutstanding'),
                      _buildDetailRow('Monthly Contribution', '₹$monthlyContrib'),
                      _buildDetailRow('Annual Contribution', '₹$annualContrib'),
                      const SizedBox(height: 24),

                      const Text('NOMINEES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                      const SizedBox(height: 12),
                      if (nominees.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                          child: const Text('No nominees registered.', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: nominees.length,
                          separatorBuilder: (c, i) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final nom = nominees[index];
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.appBackground,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Nominee #${index + 1}: ${nom['nominee_name'] ?? 'N/A'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryGreen)),
                                  const SizedBox(height: 4),
                                  Text('% Share: ${nom['percent_share'] ?? 'N/A'} • Phone: ${nom['contact'] ?? 'N/A'}', style: const TextStyle(fontSize: 12, color: AppColors.textDark)),
                                  if (nom['nominee_address'] != null && nom['nominee_address'].toString().isNotEmpty)
                                    Text('Address: ${nom['nominee_address']}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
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

  Widget _buildFormField(
    String label, {
    required String hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
    int maxLines = 1,
    bool readOnly = false,
    void Function(String)? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textDark)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          readOnly: readOnly,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 12),
            filled: true,
            fillColor: readOnly ? Colors.grey.shade100 : AppColors.appBackground,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: readOnly ? Colors.transparent : AppColors.primaryGreen, width: 1.5)),
          ),
        ),
      ],
    );
  }

  @override
  @override
  Widget build(BuildContext context) {
    double totalOutstanding = 0;
    for (var m in _members) {
      totalOutstanding += double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      bottomNavigationBar: _canEdit ? _buildBottomBar() : null,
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
                      const Text('Society & Member Stats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                      if (_isOnlySuperAdmin)
                        TextButton.icon(
                          onPressed: _promptSocietySelection,
                          icon: const Icon(Icons.swap_horiz, size: 16, color: AppColors.primaryGreen),
                          label: const Text('Change Society', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildHorizontalStats(totalOutstanding),
                  const SizedBox(height: 24),
                  _buildActionsSection(),
                  const SizedBox(height: 24),
                  _buildMembersList(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Member Details',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _canEdit ? (_isOnlySuperAdmin ? 'Superadmin Mode • All Instances' : 'Admin Mode • Edit Access') : 'View Mode • Read Only',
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
                    child: const Icon(Icons.domain, color: AppColors.headerDark, size: 28),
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
                          '${_members.length} members onboarded',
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
            const Text('Member Details', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        Row(
          children: const [
            Icon(Icons.circle, color: AppColors.primaryGreen, size: 8),
            SizedBox(width: 6),
            Text('Updated just now', style: TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        )
      ],
    );
  }

  Widget _buildHorizontalStats(double totalOutstanding) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _buildStatCard('Total Members', '${_members.length}', 'Registered members', Icons.people_outline, false),
          const SizedBox(width: 12),
          _buildStatCard('Member Outstanding', '₹${totalOutstanding.toStringAsFixed(0)}', 'Total pending dues', Icons.warning_amber_rounded, totalOutstanding > 0),
          const SizedBox(width: 12),
          _buildStatCard('Society Code', _societyCode ?? 'N/A', 'Registered CHS code', Icons.copy, false),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, String subtitle, IconData icon, bool isAlert) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isAlert ? Colors.orange.shade200 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textDark)),
              Icon(icon, size: 18, color: isAlert ? Colors.orange.shade700 : AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.textDark)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildActionsSection() {
    return Column(
      children: [
        TextField(
          controller: _searchController,
          onChanged: _filterMembers,
          decoration: InputDecoration(
            hintText: 'Search by name, flat no., or phone...',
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
        ),
        if (_canEdit) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: () => _showAddMemberModal(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.person_add, size: 18),
                  label: const Text('Add Member', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: () => _showCsvImportModalForMembers(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.upload_file, size: 18, color: AppColors.primaryGreen),
                  label: const Text('Import CSV', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
                ),
              ),
            ],
          ),
        ]
      ],
    );
  }

  Widget _buildMembersList() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Text('All Members', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                  child: Text('${_filteredMembers.length}', style: const TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
                )
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
            )
          else if (_filteredMembers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: Text('No members found for this society.', style: TextStyle(color: AppColors.textMuted))),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _filteredMembers.length,
              separatorBuilder: (c, i) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
              itemBuilder: (context, index) {
                final m = _filteredMembers[index];
                final String name = m['member_name'] ?? 'Unknown';
                final String flat = m['flat_no'] ?? 'N/A';
                final String phone = m['contact_no'] ?? 'N/A';
                final double outstanding = double.tryParse((m['previous_outstanding'] ?? 0).toString()) ?? 0;
                final bool isOverdue = outstanding > 0;
                final String status = isOverdue ? '₹${outstanding.toStringAsFixed(0)} Overdue' : 'Paid';

                return InkWell(
                  onTap: _canEdit
                      ? () => _showAddMemberModal(context, memberToEdit: m)
                      : () => _showViewMemberDetailsModal(context, m),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.lightGreenSurface,
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'M',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
                              const SizedBox(height: 2),
                              Text('Flat: $flat', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.phone, color: AppColors.textMuted, size: 12),
                                  const SizedBox(width: 4),
                                  Text(phone, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isOverdue ? Colors.red.shade50 : AppColors.lightGreenSurface,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    color: isOverdue ? Colors.red.shade700 : AppColors.primaryGreen,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            ],
                          ),
                        ),
                        if (_canEdit) ...[
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: AppColors.primaryGreen, size: 20),
                            onPressed: () => _showAddMemberModal(context, memberToEdit: m),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Member'),
                                  content: Text('Are you sure you want to delete member $name?'),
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
                                await Supabase.instance.client.from('members').delete().eq('id', m['id']);
                                _fetchMembers();
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      color: AppColors.headerDark,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Showing ${_filteredMembers.length} of ${_members.length} members', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showAddMemberModal(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Add new member', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
