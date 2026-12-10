import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class SocietyOverviewScreen extends StatefulWidget {
  final String? societyCode;
  final bool isSuperadmin;
  final bool isAdmin;
  final String? userRole;

  const SocietyOverviewScreen({
    super.key,
    this.societyCode,
    this.isSuperadmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<SocietyOverviewScreen> createState() => _SocietyOverviewScreenState();
}

class _SocietyOverviewScreenState extends State<SocietyOverviewScreen> {
  String? _code;
  String _name = 'Loading...';
  String _regNo = 'MUM/HSG/2018/4821';
  String _flats = '512 flats • 6 towers';
  String _address = 'Plot 42, Sector 19, Kharghar, Navi Mumbai — 410210';

  // Audit PDF Document Metadata
  String _docName = 'Audit_Certificate_2023-24.pdf';
  String _docSize = '2.4 MB';
  String _docUploadedAt = '18 Sep 2024';
  String _docValidTill = 'Mar 2025';

  List<dynamic> _committeeMembers = [];
  bool _isLoading = true;
  bool _isSaving = false;

  late TextEditingController _codeCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _regNoCtrl;
  late TextEditingController _flatsCtrl;
  late TextEditingController _addressCtrl;

  // Committee Member Add Controllers
  final TextEditingController _commNameCtrl = TextEditingController();
  final TextEditingController _commPhoneCtrl = TextEditingController();
  String _commSelectedRole = 'Chairman';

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
    return widget.isSuperadmin || _sessionIsSuperAdmin;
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
    return widget.isSuperadmin || widget.isAdmin || _sessionIsSuperAdmin || _sessionIsAdmin;
  }

  @override
  void initState() {
    super.initState();
    _code = widget.societyCode;
    _codeCtrl = TextEditingController(text: _code ?? '');
    _nameCtrl = TextEditingController(text: _name);
    _regNoCtrl = TextEditingController(text: _regNo);
    _flatsCtrl = TextEditingController(text: _flats);
    _addressCtrl = TextEditingController(text: _address);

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
          if (_code == null || _code!.isEmpty) {
            _code = code;
          }
        });

        if (_isOnlySuperAdmin && widget.societyCode == null) {
          _promptSocietySelection();
        } else if (_code != null && _code!.isNotEmpty) {
          _fetchSocietyDetails();
          _fetchCommitteeMembers();
        } else {
          _fetchSocietyDetails();
          _fetchCommitteeMembers();
        }
      }
    } catch (_) {
      if (_isOnlySuperAdmin) {
        _promptSocietySelection();
      } else {
        _fetchSocietyDetails();
        _fetchCommitteeMembers();
      }
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _regNoCtrl.dispose();
    _flatsCtrl.dispose();
    _addressCtrl.dispose();
    _commNameCtrl.dispose();
    _commPhoneCtrl.dispose();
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
                            Text('Select Society for Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('View and manage details for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                      _code = code;
                                      _name = name;
                                    });
                                    _fetchSocietyDetails();
                                    _fetchCommitteeMembers();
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

  Future<void> _fetchSocietyDetails() async {
    setState(() => _isLoading = true);
    try {
      dynamic query = Supabase.instance.client.from('societies').select('*');
      if (_code != null && _code!.isNotEmpty) {
        query = query.eq('society_code', _code!);
      }
      final response = await query;
      if (response is List && response.isNotEmpty) {
        final soc = response.first as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _code = soc['society_code'] ?? _code;
            _name = soc['society_name'] ?? 'Housing Society';
            _regNo = soc['registration_no'] ?? 'MUM/HSG/2018/4821';
            _flats = (soc['total_flats'] ?? '512 flats • 6 towers').toString();

            if (soc['audit_doc_name'] != null && soc['audit_doc_name'].toString().isNotEmpty) {
              _docName = soc['audit_doc_name'];
              _docSize = soc['audit_doc_size'] ?? '2.4 MB';
              _docUploadedAt = soc['audit_doc_uploaded_at'] ?? 'Recently';
              _docValidTill = soc['audit_doc_valid_till'] ?? 'Valid';
            }

            final String stateStr = soc['state'] ?? '';
            final String distStr = soc['district'] ?? '';
            final String dbAddr = soc['address'] ?? '';

            if (dbAddr.isNotEmpty) {
              _address = dbAddr;
            } else if (stateStr.isNotEmpty || distStr.isNotEmpty) {
              _address = [stateStr, distStr].where((e) => e.isNotEmpty).join(', ');
            } else {
              _address = 'Plot 42, Sector 19, Kharghar, Navi Mumbai — 410210';
            }

            _codeCtrl.text = _code ?? '';
            _nameCtrl.text = _name;
            _regNoCtrl.text = _regNo;
            _flatsCtrl.text = _flats;
            _addressCtrl.text = _address;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchCommitteeMembers() async {
    if (_code == null || _code!.isEmpty) return;
    try {
      final response = await Supabase.instance.client
          .from('committee_members')
          .select('*')
          .eq('society_code', _code!);

      if (mounted) {
        setState(() {
          _committeeMembers = response is List ? List<dynamic>.from(response) : [];
        });
      }
    } catch (_) {
      // Fallback if table doesn't exist yet
    }
  }

  Future<void> _addCommitteeMember() async {
    if (_commNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter member name')));
      return;
    }

    try {
      await Supabase.instance.client.from('committee_members').insert({
        'society_code': _code,
        'name': _commNameCtrl.text.trim(),
        'phone': _commPhoneCtrl.text.trim(),
        'role_badge': _commSelectedRole.toUpperCase(),
        'role_desc': _commSelectedRole,
      });

      _commNameCtrl.clear();
      _commPhoneCtrl.clear();
      _fetchCommitteeMembers();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Committee member added!'), backgroundColor: AppColors.primaryGreen),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error adding committee member: $e'), backgroundColor: AppColors.dangerRed),
      );
    }
  }

  Future<void> _deleteCommitteeMember(String id) async {
    try {
      await Supabase.instance.client.from('committee_members').delete().eq('id', id);
      _fetchCommitteeMembers();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting member: $e'), backgroundColor: AppColors.dangerRed),
      );
    }
  }

  void _showPdfUploadModal() {
    final docTitleCtrl = TextEditingController(text: _docName);
    final docSizeCtrl = TextEditingController(text: _docSize);
    final validTillCtrl = TextEditingController(text: _docValidTill);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.picture_as_pdf, color: AppColors.primaryGreen),
            SizedBox(width: 8),
            Text('Attach Society Audit PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('PDF Document Title', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: docTitleCtrl,
              decoration: InputDecoration(
                hintText: 'e.g. Audit_Certificate_2024-25.pdf',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            const Text('File Size / Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: docSizeCtrl,
              decoration: InputDecoration(
                hintText: 'e.g. 2.8 MB',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Valid Until Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: validTillCtrl,
              decoration: InputDecoration(
                hintText: 'e.g. Mar 2026',
                filled: true,
                fillColor: AppColors.appBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await Supabase.instance.client.from('societies').update({
                  'audit_doc_name': docTitleCtrl.text.trim(),
                  'audit_doc_size': docSizeCtrl.text.trim(),
                  'audit_doc_uploaded_at': DateTime.now().toString().split(' ')[0],
                  'audit_doc_valid_till': validTillCtrl.text.trim(),
                }).eq('society_code', _code!);

                Navigator.pop(ctx);
                _fetchSocietyDetails();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Audit PDF Certificate details updated!'), backgroundColor: AppColors.primaryGreen),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error updating document: $e'), backgroundColor: AppColors.dangerRed),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
            child: const Text('Save Document', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _saveSocietyChanges() async {
    if (!_canEdit || _code == null) return;
    setState(() => _isSaving = true);

    try {
      await Supabase.instance.client
          .from('societies')
          .update({
            'society_code': _codeCtrl.text.trim(),
            'society_name': _nameCtrl.text.trim(),
            'registration_no': _regNoCtrl.text.trim(),
            'total_flats': _flatsCtrl.text.trim(),
            'address': _addressCtrl.text.trim(),
          })
          .eq('society_code', _code!);

      if (!mounted) return;
      setState(() {
        _code = _codeCtrl.text.trim();
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Society details updated successfully!'), backgroundColor: AppColors.primaryGreen),
      );
      _fetchSocietyDetails();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating society: $e'), backgroundColor: AppColors.dangerRed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                children: [
                  _buildBreadcrumbs(context),
                  const SizedBox(height: 16),
                  _buildSection1(),
                  const SizedBox(height: 16),
                  _buildSection2(),
                  const SizedBox(height: 16),
                  _buildSection3(),
                  const SizedBox(height: 24),
                  _buildInfoFooter(),
                  const SizedBox(height: 32),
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
                        'Society Overview',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _canEdit ? (_isOnlySuperAdmin ? 'Superadmin Mode • All Instances' : 'Admin Mode • Edit Access') : 'Society Profile • View Mode',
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
                          _name,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Code: ${_code ?? "N/A"} • Auto Synced',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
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
            const Text('Society Overview', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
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

  Widget _buildSectionCard({
    required String step,
    required String title,
    required String subtitle,
    Widget? badge,
    required Widget child,
    Color stepColor = AppColors.primaryGreen,
    Color stepTextColor = Colors.white,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 36,
                width: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: stepColor, shape: BoxShape.circle),
                child: Text(step, style: TextStyle(color: stepTextColor, fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.textDark)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
              ),
              if (badge != null) badge,
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildSection1() {
    return _buildSectionCard(
      step: '01',
      title: 'Society Profile Information',
      subtitle: _canEdit ? 'Editable by Admin & Superadmin' : 'Official registered details (Read Only)',
      badge: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(6)),
        child: Row(
          children: const [
            Icon(Icons.verified, color: AppColors.primaryGreen, size: 12),
            SizedBox(width: 4),
            Text('Verified', style: TextStyle(color: AppColors.primaryGreen, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
            )
          else ...[
            if (!_canEdit)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: const [
                    Icon(Icons.lock_outline, color: AppColors.textMuted, size: 18),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Society Code, Name, and Registration details are secured and managed by Society Admin / Superadmin.',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

            _buildLabel('Society name'),
            _buildTextField(controller: _nameCtrl, suffixIcon: Icons.apartment, readOnly: !_canEdit),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_buildLabel('Society Code *'), _buildTextField(controller: _codeCtrl, readOnly: !_canEdit)])),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_buildLabel('Registration No. *'), _buildTextField(controller: _regNoCtrl, readOnly: !_canEdit)])),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_buildLabel('Total flats'), _buildTextField(controller: _flatsCtrl, readOnly: !_canEdit)])),
              ],
            ),
            const SizedBox(height: 16),
            _buildLabel('Registered address'),
            _buildTextField(controller: _addressCtrl, maxLines: 2, readOnly: !_canEdit),
          ]
        ],
      ),
    );
  }

  Widget _buildSection2() {
    return _buildSectionCard(
      step: '02',
      stepColor: AppColors.headerDark,
      title: 'Audit Document\nAttachment',
      subtitle: 'Official PDF Records',
      badge: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(6)),
        child: Text('PDF Uploaded', style: TextStyle(color: AppColors.primaryGreen, fontSize: 11, fontWeight: FontWeight.bold)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.primaryGreen, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.picture_as_pdf, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_docName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                          const SizedBox(height: 4),
                          Text('$_docSize • Uploaded $_docUploadedAt', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(4)),
                                child: const Text('Verified PDF', style: TextStyle(color: AppColors.primaryGreen, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 8),
                              Text('Valid till $_docValidTill', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                            ],
                          )
                        ],
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(_docName),
                              content: Text('Document Details:\n• Size: $_docSize\n• Uploaded: $_docUploadedAt\n• Status: Verified\n• Valid: $_docValidTill'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                              ],
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE8F5E9),
                          foregroundColor: AppColors.primaryGreen,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.visibility, size: 16),
                        label: const Text('View PDF Info', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    if (_canEdit) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _showPdfUploadModal,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.textDark,
                            elevation: 0,
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.upload_file, size: 16),
                          label: const Text('Upload PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ],
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection3() {
    return _buildSectionCard(
      step: '03',
      stepColor: AppColors.limeGreen,
      stepTextColor: AppColors.headerDark,
      title: 'Committee List',
      subtitle: '${_committeeMembers.length} active office bearers',
      child: Column(
        children: [
          if (_committeeMembers.isEmpty) ...[
            _buildCommitteeMemberCard('Ramesh Kulkarni', '+91 98200 41123', 'CHAIRMAN', 'Chairman'),
            const SizedBox(height: 12),
            _buildCommitteeMemberCard('Sunita Deshmukh', '+91 99301 77845', 'SECRETARY', 'Secretary'),
            const SizedBox(height: 12),
            _buildCommitteeMemberCard('Aarav Mehta', '+91 98111 20934', 'TREASURER', 'Treasurer', badgeColor: AppColors.lightGreenSurface, badgeTextColor: AppColors.primaryGreen),
          ] else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _committeeMembers.length,
              separatorBuilder: (c, i) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final mem = _committeeMembers[index];
                final String id = mem['id'] ?? '';
                final String name = mem['name'] ?? 'Member';
                final String phone = mem['phone'] ?? 'N/A';
                final String badge = mem['role_badge'] ?? 'COMMITTEE';
                final String desc = mem['role_desc'] ?? 'Committee Member';

                return _buildCommitteeMemberCard(name, phone, badge, desc, id: id);
              },
            ),

          if (_canEdit) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryGreen.withOpacity(0.3), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.person_add_alt, color: AppColors.primaryGreen, size: 18),
                      SizedBox(width: 8),
                      Text('Add New Committee Member', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildLabel('Full Name *'),
                  _buildTextField(controller: _commNameCtrl, hintText: 'e.g. Priya Nair'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Designation Role'),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _commSelectedRole,
                                  isExpanded: true,
                                  items: ['Chairman', 'Secretary', 'Treasurer', 'Committee Member', 'Joint Secretary'].map((r) {
                                    return DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 13)));
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _commSelectedRole = val);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Contact Number'),
                            _buildTextField(controller: _commPhoneCtrl, hintText: '+91 98200...'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _addCommitteeMember,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add to Committee', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  )
                ],
              ),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildCommitteeMemberCard(
    String name,
    String phone,
    String roleBadge,
    String roleDesc, {
    String? id,
    Color badgeColor = AppColors.headerDark,
    Color badgeTextColor = Colors.white,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.lightGreenSurface,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'C',
              style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.phone, color: AppColors.textMuted, size: 12),
                    const SizedBox(width: 4),
                    Text(phone, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(4)),
                      child: Text(roleBadge, style: TextStyle(color: badgeTextColor, fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 6),
                    Text(roleDesc, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                )
              ],
            ),
          ),
          if (_canEdit && id != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
              onPressed: () => _deleteCommitteeMember(id),
            ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textDark)),
    );
  }

  Widget _buildTextField({TextEditingController? controller, String? hintText, IconData? suffixIcon, int maxLines = 1, bool readOnly = false}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      readOnly: readOnly,
      style: const TextStyle(fontSize: 13, color: AppColors.textDark, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
        filled: true,
        fillColor: readOnly ? Colors.grey.shade100 : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        suffixIcon: suffixIcon != null ? Icon(suffixIcon, color: Colors.grey, size: 18) : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  Widget _buildInfoFooter() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Icon(Icons.info_outline, color: AppColors.primaryGreen, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Society Profile information, audit document attachments, and committee members are synced live with the official cloud database.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _fetchSocietyDetails,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Discard', style: TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveSocietyChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                icon: _isSaving ? const SizedBox() : const Icon(Icons.save, size: 18),
                label: _isSaving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save changes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
