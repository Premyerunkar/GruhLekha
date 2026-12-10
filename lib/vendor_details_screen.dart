import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors

class VendorDetailsScreen extends StatefulWidget {
  final String? initialSocietyCode;
  final String? initialSocietyName;
  final bool isSuperAdmin;
  final bool isAdmin;
  final String? userRole;

  const VendorDetailsScreen({
    super.key,
    this.initialSocietyCode,
    this.initialSocietyName,
    this.isSuperAdmin = false,
    this.isAdmin = false,
    this.userRole,
  });

  @override
  State<VendorDetailsScreen> createState() => _VendorDetailsScreenState();
}

class _VendorDetailsScreenState extends State<VendorDetailsScreen> {
  String? _societyCode;
  String? _societyName;

  List<dynamic> _vendors = [];
  List<dynamic> _filteredVendors = [];
  bool _isLoading = false;
  final TextEditingController _searchController = TextEditingController();
  RealtimeChannel? _realtimeChannel;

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
          _fetchVendors();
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
          .channel('public:vendors:$_societyCode')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vendors',
            callback: (payload) {
              _fetchVendors();
            },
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
          _fetchVendors();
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
                            Icon(Icons.storefront, color: AppColors.primaryGreen, size: 28),
                            SizedBox(width: 12),
                            Text('Select Society for Vendors', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Manage registered service vendors for society:', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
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
                                    _fetchVendors();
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

  Future<void> _fetchVendors() async {
    if (_societyCode == null) return;
    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client
          .from('vendors')
          .select('*')
          .eq('society_code', _societyCode!)
          .order('vendor_name', ascending: true);

      if (mounted) {
        final list = response is List ? List<dynamic>.from(response) : <dynamic>[];
        setState(() {
          _vendors = list;
          _filteredVendors = list;
          _isLoading = false;
        });
        _filterVendors(_searchController.text);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _filterVendors(String query) {
    if (query.trim().isEmpty) {
      setState(() => _filteredVendors = List.from(_vendors));
      return;
    }
    final q = query.trim().toLowerCase();
    setState(() {
      _filteredVendors = _vendors.where((v) {
        final name = (v['vendor_name'] ?? '').toString().toLowerCase();
        final code = (v['vendor_code'] ?? '').toString().toLowerCase();
        final desig = (v['designation'] ?? '').toString().toLowerCase();
        final contractor = (v['contractor_name'] ?? '').toString().toLowerCase();
        final phone = (v['mobile_number'] ?? '').toString().toLowerCase();
        return name.contains(q) || code.contains(q) || desig.contains(q) || contractor.contains(q) || phone.contains(q);
      }).toList();
    });
  }

  // --- CSV IMPORT FOR VENDORS ---
  Future<void> _processCsvImportForVendors(String csvContent) async {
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
    if (firstLine.contains('code') || firstLine.contains('vendor') || firstLine.contains('name')) {
      startIdx = 1;
    }

    for (int i = startIdx; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      final parts = line.split(',');
      if (parts.length >= 2) {
        final code = parts[0].trim();
        final name = parts[1].trim();
        final desig = parts.length > 2 ? parts[2].trim() : 'Contractor';
        final contractor = parts.length > 3 ? parts[3].trim() : '';
        final phone = parts.length > 4 ? parts[4].trim() : '';
        final pan = parts.length > 5 ? parts[5].trim() : '';
        final aadhaar = parts.length > 6 ? parts[6].trim() : '';

        if (code.isNotEmpty && name.isNotEmpty) {
          try {
            await Supabase.instance.client.from('vendors').upsert({
              'society_code': _societyCode,
              'vendor_code': code,
              'vendor_name': name,
              'designation': desig,
              'contractor_name': contractor,
              'mobile_number': phone,
              'pan_number': pan,
              'aadhaar_number': aadhaar,
            }, onConflict: 'society_code,vendor_code');
            successCount++;
          } catch (_) {
            failCount++;
          }
        }
      }
    }

    _fetchVendors();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('CSV Import Complete: $successCount vendors processed successfully!${failCount > 0 ? " ($failCount failed)" : ""}'),
        backgroundColor: AppColors.primaryGreen,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showCsvImportModalForVendors(BuildContext context) {
    final csvCtrl = TextEditingController();
    const String sampleCsv = 'vendor_code,vendor_name,designation,contractor_name,mobile_number,pan_number,aadhaar_number\n'
        'VEN-101,CleanWorks Services,Housekeeping Agency,Rajesh Sharma,9820012345,ABCDE1234F,123456789012\n'
        'VEN-102,Rapid Electricals,Electrical AMC,Suresh Kumar,9930188765,XYZDE5678G,987654321098';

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
                      Text('Import Vendors CSV', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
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
                                const SnackBar(content: Text('Sample Vendor CSV template loaded into import editor!')),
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
                        hintText: 'Paste comma-separated rows here...\nvendor_code,vendor_name,designation,contractor_name,mobile_number,pan_number,aadhaar_number',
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
                          _processCsvImportForVendors(content);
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

  // --- ADD / EDIT VENDOR MODAL ---
  void _showAddVendorModal(BuildContext context, {Map<String, dynamic>? vendorToEdit}) {
    if (_societyCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a society first')));
      return;
    }

    final bool isEditing = vendorToEdit != null;

    final codeCtrl = TextEditingController(text: isEditing ? (vendorToEdit['vendor_code'] ?? '') : '');
    final nameCtrl = TextEditingController(text: isEditing ? (vendorToEdit['vendor_name'] ?? '') : '');
    final desigCtrl = TextEditingController(text: isEditing ? (vendorToEdit['designation'] ?? '') : '');
    final contractorCtrl = TextEditingController(text: isEditing ? (vendorToEdit['contractor_name'] ?? '') : '');
    final phoneCtrl = TextEditingController(text: isEditing ? (vendorToEdit['mobile_number'] ?? '') : '');
    final panCtrl = TextEditingController(text: isEditing ? (vendorToEdit['pan_number'] ?? '') : '');
    final aadhaarCtrl = TextEditingController(text: isEditing ? (vendorToEdit['aadhaar_number'] ?? '') : '');

    bool isSaving = false;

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
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isEditing ? 'Edit Vendor Details' : 'Register New Vendor', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                            Text(_societyName ?? _societyCode!, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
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
                        children: [
                          _buildFormField('Vendor Code *', hintText: 'e.g., VEN-101', controller: codeCtrl),
                          const SizedBox(height: 14),
                          _buildFormField('Vendor Name *', hintText: 'e.g., CleanWorks Housekeeping Services', controller: nameCtrl),
                          const SizedBox(height: 14),
                          _buildFormField('Designation / Service *', hintText: 'e.g., Housekeeping & Security Agency', controller: desigCtrl),
                          const SizedBox(height: 14),
                          _buildFormField('Contractor Name', hintText: 'e.g., Rajesh Sharma', controller: contractorCtrl),
                          const SizedBox(height: 14),
                          _buildFormField('Mobile Number', hintText: '+91 98200...', controller: phoneCtrl, isNumber: true),
                          const SizedBox(height: 14),
                          _buildFormField('PAN Card Number', hintText: 'e.g., ABCDE1234F', controller: panCtrl),
                          const SizedBox(height: 14),
                          _buildFormField('Aadhaar Card Number', hintText: 'Enter 12-digit Aadhaar number', controller: aadhaarCtrl, isNumber: true),
                          const SizedBox(height: 28),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: isSaving ? null : () async {
                                if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Vendor Code and Vendor Name')));
                                  return;
                                }

                                setModalState(() => isSaving = true);

                                final payload = {
                                  'society_code': _societyCode,
                                  'vendor_code': codeCtrl.text.trim(),
                                  'vendor_name': nameCtrl.text.trim(),
                                  'designation': desigCtrl.text.trim(),
                                  'contractor_name': contractorCtrl.text.trim(),
                                  'mobile_number': phoneCtrl.text.trim(),
                                  'pan_number': panCtrl.text.trim(),
                                  'aadhaar_number': aadhaarCtrl.text.trim(),
                                };

                                try {
                                  if (isEditing) {
                                    await Supabase.instance.client
                                        .from('vendors')
                                        .update(payload)
                                        .eq('id', vendorToEdit['id']);
                                  } else {
                                    await Supabase.instance.client
                                        .from('vendors')
                                        .insert(payload);
                                  }

                                  Navigator.pop(ctx);
                                  _fetchVendors();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(isEditing ? 'Vendor updated successfully!' : 'Vendor registered successfully!'),
                                      backgroundColor: AppColors.primaryGreen,
                                    ),
                                  );
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error saving vendor: $e'), backgroundColor: AppColors.dangerRed),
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
                                  : Text(isEditing ? 'Update Vendor Details' : 'Save Vendor Details', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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

  // --- READ ONLY VIEW MODAL FOR RESIDENTS ---
  void _showViewVendorModal(BuildContext context, Map<String, dynamic> vendor) {
    final String name = vendor['vendor_name'] ?? 'Unknown Vendor';
    final String code = vendor['vendor_code'] ?? 'N/A';
    final String desig = vendor['designation'] ?? 'N/A';
    final String contractor = vendor['contractor_name'] ?? 'N/A';
    final String phone = vendor['mobile_number'] ?? 'N/A';
    final String pan = vendor['pan_number'] ?? 'N/A';
    final String aadhaar = vendor['aadhaar_number'] ?? 'N/A';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                        Text('Vendor Code: $code • View Details', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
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
                      const Text('VENDOR DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                      const SizedBox(height: 12),
                      _buildDetailRow('Vendor Code', code),
                      _buildDetailRow('Vendor Name', name),
                      _buildDetailRow('Designation / Service', desig),
                      _buildDetailRow('Contractor Name', contractor),
                      _buildDetailRow('Mobile Number', phone),
                      const SizedBox(height: 20),

                      const Text('IDENTIFICATION DOCUMENTS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                      const SizedBox(height: 12),
                      _buildDetailRow('PAN Number', pan),
                      _buildDetailRow('Aadhaar Number', aadhaar),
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

  @override
  Widget build(BuildContext context) {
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
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Vendor Stats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                      if (_isOnlySuperAdmin)
                        TextButton.icon(
                          onPressed: _promptSocietySelection,
                          icon: const Icon(Icons.swap_horiz, size: 16, color: AppColors.primaryGreen),
                          label: const Text('Change Society', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildHorizontalStats(),
                  const SizedBox(height: 24),
                  _buildActionsSection(),
                  const SizedBox(height: 24),
                  _buildVendorsList(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _canEdit
          ? FloatingActionButton(
              onPressed: () => _showAddVendorModal(context),
              backgroundColor: AppColors.primaryGreen,
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              tooltip: 'Add new vendor',
              child: const Icon(Icons.add, color: Colors.white, size: 28),
            )
          : null,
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
                        'Vendor Details',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _canEdit ? (_isOnlySuperAdmin ? 'Superadmin Mode • All Instances' : 'Admin Mode • Edit Access') : 'Vendor Directory • View Mode',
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
                    child: const Icon(Icons.storefront, color: AppColors.headerDark, size: 28),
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
                          '${_vendors.length} registered vendors',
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
            const Text('Vendor Details', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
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

  Widget _buildHorizontalStats() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _buildStatCard('Total Vendors', '${_vendors.length}', 'Registered service providers', Icons.storefront, false),
          const SizedBox(width: 12),
          _buildStatCard('Society Code', _societyCode ?? 'N/A', 'Active instance', Icons.domain, true),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, String subtitle, IconData icon, bool isHighlighted) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHighlighted ? AppColors.primaryGreen : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isHighlighted ? Colors.transparent : Colors.grey.shade200),
        boxShadow: isHighlighted ? [BoxShadow(color: AppColors.primaryGreen.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: isHighlighted ? Colors.white : AppColors.textDark)),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isHighlighted ? Colors.white.withOpacity(0.2) : AppColors.lightGreenSurface,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: isHighlighted ? AppColors.limeGreen : AppColors.primaryGreen),
              )
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isHighlighted ? Colors.white : AppColors.textDark)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: isHighlighted ? Colors.white70 : AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildActionsSection() {
    return Column(
      children: [
        TextField(
          controller: _searchController,
          onChanged: _filterVendors,
          decoration: InputDecoration(
            hintText: 'Search by vendor name, code, or phone...',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            prefixIcon: const Icon(Icons.search, color: Colors.grey),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.grey),
                    onPressed: () {
                      _searchController.clear();
                      _filterVendors('');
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
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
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
                  onPressed: () => _showAddVendorModal(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.add_business, size: 20),
                  label: const Text('Add New Vendor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: () => _showCsvImportModalForVendors(context),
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

  Widget _buildVendorsList() {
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
                const Text('All Vendors', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                  child: Text('${_filteredVendors.length}', style: const TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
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
          else if (_filteredVendors.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: Text('No registered vendors found for this society.', style: TextStyle(color: AppColors.textMuted))),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _filteredVendors.length,
              separatorBuilder: (c, i) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
              itemBuilder: (context, index) {
                final v = _filteredVendors[index];
                final String name = v['vendor_name'] ?? 'Unknown Vendor';
                final String code = v['vendor_code'] ?? 'N/A';
                final String desig = v['designation'] ?? 'Service Provider';
                final String phone = v['mobile_number'] ?? 'N/A';

                return InkWell(
                  onTap: _canEdit
                      ? () => _showAddVendorModal(context, vendorToEdit: v)
                      : () => _showViewVendorModal(context, v),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.lightGreenSurface,
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'V',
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
                              Text('$code • $desig', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.phone, color: AppColors.textMuted, size: 12),
                                  const SizedBox(width: 4),
                                  Text(phone, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (_canEdit) ...[
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: AppColors.primaryGreen, size: 20),
                            onPressed: () => _showAddVendorModal(context, vendorToEdit: v),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Vendor'),
                                  content: Text('Are you sure you want to delete vendor $name ($code)?'),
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
                                await Supabase.instance.client.from('vendors').delete().eq('id', v['id']);
                                _fetchVendors();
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
