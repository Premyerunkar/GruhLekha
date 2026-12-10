import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors and ResidentDashboard
import 'member_details_screen.dart';

class SuperadminDashboardScreen extends StatefulWidget {
  const SuperadminDashboardScreen({super.key});

  @override
  State<SuperadminDashboardScreen> createState() => _SuperadminDashboardScreenState();
}

class _SuperadminDashboardScreenState extends State<SuperadminDashboardScreen> {
  List<dynamic> _societies = [];
  List<dynamic> _filteredSocieties = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchSocieties();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterSocieties(String query) {
    if (query.trim().isEmpty) {
      setState(() => _filteredSocieties = List.from(_societies));
      return;
    }
    final q = query.trim().toLowerCase();
    setState(() {
      _filteredSocieties = _societies.where((s) {
        final name = (s['society_name'] ?? '').toString().toLowerCase();
        final code = (s['society_code'] ?? '').toString().toLowerCase();
        final state = (s['state'] ?? '').toString().toLowerCase();
        final district = (s['district'] ?? '').toString().toLowerCase();
        return name.contains(q) || code.contains(q) || state.contains(q) || district.contains(q);
      }).toList();
    });
  }

  Future<void> _fetchSocieties() async {
    setState(() => _isLoading = true);
    try {
      dynamic response;
      try {
        response = await Supabase.instance.client
            .from('societies')
            .select('*');
      } catch (_) {}

      // Fallback to RPC if direct select returns empty or fails (e.g. due to Supabase RLS policies)
      if (response == null || (response is List && response.isEmpty)) {
        try {
          final rpcResp = await Supabase.instance.client.rpc('get_all_societies');
          if (rpcResp != null && rpcResp is List && rpcResp.isNotEmpty) {
            response = rpcResp;
          }
        } catch (_) {}
      }
          
      if (!mounted) return;
      
      final list = response is List ? List<dynamic>.from(response) : <dynamic>[];
      setState(() {
        _societies = list;
        _filteredSocieties = list;
        _isLoading = false;
      });
      _filterSocieties(_searchController.text);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching societies: $e'), backgroundColor: AppColors.dangerRed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSearchBar(),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Onboarded Societies',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: AppColors.lightGreenSurface, borderRadius: BorderRadius.circular(12)),
                              child: Text('${_filteredSocieties.length} Total', style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                            )
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (_filteredSocieties.isEmpty)
                           const Padding(
                             padding: EdgeInsets.all(32.0),
                             child: Center(child: Text('No societies found.', style: TextStyle(color: AppColors.textMuted))),
                           )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _filteredSocieties.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              final society = _filteredSocieties[index];
                              return _buildSocietyCard(society);
                            },
                          ),
                        const SizedBox(height: 80), // Padding for FAB
                      ],
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSocietyModal(context),
        backgroundColor: AppColors.primaryGreen,
        icon: const Icon(Icons.add_business, color: Colors.white),
        label: const Text('New Society', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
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
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.admin_panel_settings, color: AppColors.limeGreen, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Superadmin Center',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('ROOT', style: TextStyle(color: AppColors.headerDark, fontSize: 10, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    const Text('Manage all instances', style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: _filterSocieties,
      decoration: InputDecoration(
        hintText: 'Search societies by code or name...',
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
        prefixIcon: const Icon(Icons.search, color: Colors.grey),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.grey),
                onPressed: () {
                  _searchController.clear();
                  _filterSocieties('');
                },
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildSocietyCard(Map<String, dynamic> society) {
    String name = society['society_name'] ?? 'Unknown';
    String code = society['society_code'] ?? 'N/A';
    String state = society['state'] ?? '';
    String district = society['district'] ?? '';
    String location = [state, district].where((e) => e.isNotEmpty).join(', ');
    if (location.isEmpty) location = 'No location provided';

    // Parse the users count from the joined table
    int usersCount = 0; // Temporarily hiding exact count to prevent joined query crashes

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(color: AppColors.lightGreenSurface, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.domain, color: AppColors.primaryGreen, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
                      const SizedBox(height: 4),
                      Text(location, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(6)),
                        child: Text('Code: $code', style: const TextStyle(color: AppColors.textDark, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showManageUsersModal(context, name, code),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.manage_accounts_outlined, color: AppColors.primaryGreen, size: 20),
                    SizedBox(width: 8),
                    Text('Manage Users & Credentials', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryGreen, fontSize: 14)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- ADD SOCIETY MODAL ---
  void _showAddSocietyModal(BuildContext context) {
    final Map<String, List<String>> stateDistricts = {
      'Maharashtra': ['Mumbai', 'Pune', 'Thane', 'Navi Mumbai', 'Nagpur'],
      'Gujarat': ['Ahmedabad', 'Surat', 'Vadodara', 'Rajkot'],
      'Karnataka': ['Bengaluru', 'Mysuru', 'Mangaluru'],
      'Delhi': ['New Delhi', 'North Delhi', 'South Delhi'],
    };

    String? selectedState;
    String? selectedDistrict;

    final _codeCtrl = TextEditingController();
    final _nameCtrl = TextEditingController();
    final _adminUserCtrl = TextEditingController();
    final _adminPassCtrl = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.9, // Covers 90% of screen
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
                        const Text('Register New Society', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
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
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                                const SizedBox(width: 12),
                                Expanded(child: Text('This will create a new distinct ERP instance. Code and Admin User are mandatory.', style: TextStyle(color: Colors.blue.shade800, fontSize: 12))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          const Text('SOCIETY DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                          const SizedBox(height: 12),
                          _buildTextField('Society Code *', hint: 'e.g., GVH-4821', controller: _codeCtrl),
                          const SizedBox(height: 16),
                          _buildTextField('Society Name *', hint: 'e.g., Greenview Heights CHS', controller: _nameCtrl),
                          const SizedBox(height: 24),

                          const Text('LOCATION (OPTIONAL)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                          const SizedBox(height: 12),

                          // State Dropdown
                          _buildDropdown(
                            'State',
                            stateDistricts.keys.toList(),
                            value: selectedState,
                            onChanged: (val) {
                              setModalState(() {
                                selectedState = val;
                                selectedDistrict = null; // Reset district when state changes
                              });
                            },
                          ),
                          const SizedBox(height: 16),

                          // District Dropdown (Depends on State)
                          _buildDropdown(
                            'District / Region',
                            selectedState != null ? stateDistricts[selectedState]! : [],
                            value: selectedDistrict,
                            onChanged: selectedState == null ? null : (val) {
                              setModalState(() {
                                selectedDistrict = val;
                              });
                            },
                            hint: selectedState == null ? 'Select a state first' : 'Select district',
                          ),
                          const SizedBox(height: 24),

                          const Text('PRIMARY ADMIN USER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textMuted, letterSpacing: 1.2)),
                          const SizedBox(height: 12),
                          _buildTextField('Admin Username *', hint: 'e.g., admin_gvh', controller: _adminUserCtrl),
                          const SizedBox(height: 16),
                          _buildTextField('Admin Password *', hint: 'Create a secure password', isPassword: true, controller: _adminPassCtrl),
                          const SizedBox(height: 32),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: isSaving ? null : () async {
                                if (_codeCtrl.text.isEmpty || _nameCtrl.text.isEmpty || _adminUserCtrl.text.isEmpty || _adminPassCtrl.text.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all mandatory * fields')));
                                  return;
                                }

                                setModalState(() => isSaving = true);

                                try {
                                  final response = await Supabase.instance.client.rpc(
                                    'create_society_with_admin',
                                    params: {
                                      'p_society_code': _codeCtrl.text.trim(),
                                      'p_society_name': _nameCtrl.text.trim(),
                                      'p_state': selectedState ?? '',
                                      'p_district': selectedDistrict ?? '',
                                      'p_admin_username': _adminUserCtrl.text.trim(),
                                      'p_admin_password': _adminPassCtrl.text.trim(), // In production, never send plain text unless hashed by DB/RPC
                                    }
                                  );

                                  if (response['success'] == true) {
                                    Navigator.pop(context);
                                    _fetchSocieties(); // Refresh list
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Society Registered Successfully!'), backgroundColor: AppColors.primaryGreen));
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(response['error'] ?? 'Error occurred'), backgroundColor: AppColors.dangerRed));
                                  }
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.dangerRed));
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
                                : const Text('Create Society Instance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
        );
      },
    );
  }

  // --- MANAGE USERS MODAL (Now Stateful to fetch & Edit) ---
  void _showManageUsersModal(BuildContext context, String societyName, String societyCode) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ManageUsersBottomSheet(societyName: societyName, societyCode: societyCode),
    );
  }

  Widget _buildTextField(String label, {required String hint, bool isPassword = false, TextEditingController? controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: isPassword,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            filled: true,
            fillColor: AppColors.appBackground,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5)),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(String label, List<String> items, {String? value, void Function(String?)? onChanged, String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.appBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              hint: hint != null ? Text(hint, style: TextStyle(color: Colors.grey.shade400, fontSize: 13)) : null,
              icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
              style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w500),
              items: items.map((String item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: Text(item),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

// --- Stateful Bottom Sheet for Managing Users of a specific Society ---
class _ManageUsersBottomSheet extends StatefulWidget {
  final String societyName;
  final String societyCode;
  const _ManageUsersBottomSheet({required this.societyName, required this.societyCode});

  @override
  State<_ManageUsersBottomSheet> createState() => _ManageUsersBottomSheetState();
}

class _ManageUsersBottomSheetState extends State<_ManageUsersBottomSheet> {
  List<dynamic> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    try {
      dynamic response;
      try {
        response = await Supabase.instance.client
            .from('app_users')
            .select()
            .eq('society_code', widget.societyCode);
      } catch (_) {}

      if (response == null || (response is List && response.isEmpty)) {
        try {
          final rpcResp = await Supabase.instance.client.rpc('get_society_users', params: {
            'p_society_code': widget.societyCode,
          });
          if (rpcResp != null && rpcResp is List && rpcResp.isNotEmpty) {
            response = rpcResp;
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _users = response is List ? List<dynamic>.from(response) : <dynamic>[];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _showEditUserDialog(Map<String, dynamic> user) {
    final usernameCtrl = TextEditingController(text: user['username']);
    String selectedRole = user['role'] ?? 'resident';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text('Edit User', style: TextStyle(fontWeight: FontWeight.bold)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Username', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: usernameCtrl,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.appBackground,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Role', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedRole,
                        isExpanded: true,
                        items: ['admin', 'resident', 'superadmin'].map((String role) {
                          return DropdownMenuItem(value: role, child: Text(role.toUpperCase()));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedRole = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    // Update Database
                    try {
                      await Supabase.instance.client
                          .from('app_users')
                          .update({
                            'username': usernameCtrl.text.trim(),
                            'role': selectedRole,
                          })
                          .eq('id', user['id']);

                      Navigator.pop(context);
                      _fetchUsers(); // Refresh list
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User updated!'), backgroundColor: AppColors.primaryGreen));
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error updating user: $e'), backgroundColor: AppColors.dangerRed));
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  child: const Text('Save Changes', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          }
        );
      }
    );
  }

  Future<void> _showCreateUserFlow(BuildContext context) async {
    List<dynamic> members = [];
    try {
      final response = await Supabase.instance.client
          .from('members')
          .select('*')
          .eq('society_code', widget.societyCode);
      if (response is List) {
        members = List<dynamic>.from(response);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching society members: $e'), backgroundColor: AppColors.dangerRed),
      );
      return;
    }

    if (!mounted) return;

    if (members.isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.info_outline, color: Colors.orange),
              SizedBox(width: 8),
              Text('No Members Found', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: Text('No society members registered for ${widget.societyName} yet. Please create members in the Member Details module first.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MemberDetailsScreen(
                      initialSocietyCode: widget.societyCode,
                      initialSocietyName: widget.societyName,
                      isSuperAdmin: true,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
              icon: const Icon(Icons.group_add, size: 16, color: Colors.white),
              label: const Text('Go to Member Details', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = members.where((m) {
              final name = (m['member_name'] ?? '').toString().toLowerCase();
              final flat = (m['flat_no'] ?? '').toString().toLowerCase();
              final phone = (m['contact_no'] ?? '').toString().toLowerCase();
              final q = searchQuery.toLowerCase();
              return name.contains(q) || flat.contains(q) || phone.contains(q);
            }).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.8,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                            const Text('Select Member to Create User', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                            Text('Step 1 of 2 • ${widget.societyName}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: TextField(
                      onChanged: (val) => setModalState(() => searchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Search member by name or flat...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        filled: true,
                        fillColor: AppColors.appBackground,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No matching members found.'))
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: filtered.length,
                            separatorBuilder: (c, i) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final mem = filtered[index];
                              final String name = mem['member_name'] ?? 'Unknown';
                              final String flat = mem['flat_no'] ?? 'N/A';
                              final String phone = mem['contact_no'] ?? 'N/A';

                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.lightGreenSurface,
                                  child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'M', style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
                                ),
                                title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                subtitle: Text('Flat: $flat • Phone: $phone', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                trailing: const Icon(Icons.chevron_right, color: AppColors.primaryGreen),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _showCreateUserDialog(mem);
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
  }

  void _showCreateUserDialog(Map<String, dynamic> member) {
    final usernameCtrl = TextEditingController(
      text: (member['member_name'] ?? '').toString().toLowerCase().replaceAll(' ', '_'),
    );
    final passwordCtrl = TextEditingController();
    String selectedRole = 'resident';
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Set User Credentials', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(height: 4),
                  Text('Member: ${member['member_name']} (Flat: ${member['flat_no']})', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Flat Number', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                    child: Text(member['flat_no'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textDark)),
                  ),
                  const SizedBox(height: 12),
                  const Text('Login Username *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: usernameCtrl,
                    decoration: InputDecoration(
                      hintText: 'Username',
                      filled: true,
                      fillColor: AppColors.appBackground,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Password *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'Enter login password',
                      filled: true,
                      fillColor: AppColors.appBackground,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('System Role *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(10)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedRole,
                        isExpanded: true,
                        items: ['resident', 'admin', 'superadmin'].map((String role) {
                          return DropdownMenuItem(value: role, child: Text(role.toUpperCase()));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedRole = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: isSaving ? null : () async {
                    if (usernameCtrl.text.trim().isEmpty || passwordCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Username and Password are required')));
                      return;
                    }

                    setDialogState(() => isSaving = true);

                    try {
                      await Supabase.instance.client.from('app_users').insert({
                        'society_code': widget.societyCode,
                        'flat_no': member['flat_no'],
                        'username': usernameCtrl.text.trim(),
                        'password': passwordCtrl.text.trim(),
                        'role': selectedRole,
                      });

                      Navigator.pop(dialogCtx);
                      _fetchUsers();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('User account created for ${member['member_name']}!'), backgroundColor: AppColors.primaryGreen),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error creating user: $e'), backgroundColor: AppColors.dangerRed),
                      );
                    }

                    setDialogState(() => isSaving = false);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  child: isSaving
                      ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Create Account', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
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
                    const Text('Manage Users', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                    Text(widget.societyName, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showCreateUserFlow(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.person_add, color: AppColors.primaryGreen, size: 20),
                label: const Text('Create New User', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
              : _users.isEmpty
                ? const Center(child: Text('No users found for this society.'))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _users.length,
                    separatorBuilder: (c, i) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final user = _users[index];
                      bool isAdmin = user['role'] == 'admin' || user['role'] == 'superadmin';
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: isAdmin ? Colors.orange.shade50 : AppColors.appBackground,
                          child: Icon(Icons.person, color: isAdmin ? Colors.orange.shade700 : AppColors.primaryGreen),
                        ),
                        title: Text(user['username'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text(user['role'].toString().toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, color: AppColors.primaryGreen),
                              onPressed: () => _showEditUserDialog(user),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () async {
                                await Supabase.instance.client.from('app_users').delete().eq('id', user['id']);
                                _fetchUsers();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          )
        ],
      ),
    );
  }
}
