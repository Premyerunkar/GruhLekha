import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors
import 'login_screen.dart'; // For Logout navigation
import 'superadmin_screen.dart'; // For Superadmin Controls

class ProfileView extends StatefulWidget {
  final bool isSuperadmin;
  final String? societyCode;
  final String? flatNo;
  final String? username;
  final String? userRole;

  const ProfileView({
    super.key,
    this.isSuperadmin = false,
    this.societyCode,
    this.flatNo,
    this.username,
    this.userRole,
  });

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  String _displayName = 'User';
  String _displayFlat = 'N/A';
  String _displayRole = 'Resident';
  String _societyCode = 'N/A';
  String _societyName = 'No Society Mapped';
  String _societyLocation = 'N/A';
  int _totalFlatsCount = 0;

  bool _isLoading = true;

  bool get _isSuperAdmin {
    if (widget.userRole != null) {
      return widget.userRole!.toLowerCase() == 'superadmin';
    }
    if (_displayRole.toLowerCase() == 'superadmin') {
      return true;
    }
    return widget.isSuperadmin;
  }

  @override
  void initState() {
    super.initState();
    _loadProfileFromSessionAndDb();
  }

  Future<void> _loadProfileFromSessionAndDb() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? sessionUser = prefs.getString('username');
      final String? sessionFlat = prefs.getString('flat_no');
      final String? sessionRole = prefs.getString('role');
      final String? sessionCode = prefs.getString('society_code');

      final String effUser = widget.username ?? sessionUser ?? 'User';
      final String effFlat = widget.flatNo ?? sessionFlat ?? 'N/A';
      final String effRole = (widget.userRole ?? sessionRole ?? 'Resident').toUpperCase();
      final String effCode = widget.societyCode ?? sessionCode ?? 'N/A';

      if (mounted) {
        setState(() {
          _displayName = effUser;
          _displayFlat = effFlat;
          _displayRole = effRole;
          _societyCode = effCode;
        });
      }

      // Fetch Live Member & Society Details from Supabase
      if (effCode != 'N/A' && effCode.isNotEmpty) {
        final socRes = await Supabase.instance.client
            .from('societies')
            .select('*')
            .eq('society_code', effCode);

        if (socRes is List && socRes.isNotEmpty) {
          final s = socRes.first;
          final sName = s['society_name'] ?? 'Society';
          final loc = [s['district'] ?? '', s['state'] ?? ''].where((e) => e.toString().isNotEmpty).join(', ');

          if (mounted) {
            setState(() {
              _societyName = sName;
              _societyLocation = loc.isNotEmpty ? loc : 'N/A';
            });
          }
        }

        // Count Members in Society
        final memRes = await Supabase.instance.client
            .from('members')
            .select('id, member_name, flat_no')
            .eq('society_code', effCode);

        if (memRes is List) {
          if (mounted) {
            setState(() {
              _totalFlatsCount = memRes.length;
            });
          }

          if (effFlat != 'N/A') {
            final matched = memRes.where((m) => (m['flat_no'] ?? '').toString() == effFlat).toList();
            if (matched.isNotEmpty) {
              final mName = matched.first['member_name'] ?? effUser;
              if (mounted) {
                setState(() {
                  _displayName = mName;
                });
              }
            }
          }
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out of GruhLekha?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (!context.mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildProfileHeader(),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSocietyInfoCard(),
                if (_isSuperAdmin) ...[
                  const SizedBox(height: 16),
                  _buildSuperadminControls(context),
                ],
                const SizedBox(height: 16),
                _buildPreferencesSection(),
                const SizedBox(height: 16),
                _buildAboutSection(),
                const SizedBox(height: 32),
                _buildLogoutButton(context),
                const SizedBox(height: 80),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 80, bottom: 40),
      decoration: const BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(40),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.limeGreen.withOpacity(0.3), width: 2),
            ),
            child: Icon(
              _isSuperAdmin ? Icons.admin_panel_settings : Icons.person,
              color: AppColors.limeGreen,
              size: 54,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _displayName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.home_work_outlined, color: AppColors.limeGreen, size: 14),
                const SizedBox(width: 6),
                Text(
                  _displayFlat != 'N/A' ? 'Flat $_displayFlat • $_displayRole' : _displayRole,
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSocietyInfoCard() {
    return _buildSectionCard(
      title: 'Society Details',
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16, bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.domain, color: AppColors.primaryGreen, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_societyName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
                    const SizedBox(height: 4),
                    Text('Society Code: $_societyCode', style: const TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text('Location: $_societyLocation', style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    const SizedBox(height: 6),
                    Text('Registered Members: $_totalFlatsCount', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
                  ],
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildSuperadminControls(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.limeGreen.withOpacity(0.3)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen()));
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), shape: BoxShape.circle),
                  child: const Icon(Icons.admin_panel_settings, color: AppColors.limeGreen, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Superadmin Controls', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                      SizedBox(height: 4),
                      Text('Manage onboarding, societies, roles & system reset', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesSection() {
    return _buildSectionCard(
      title: 'Preferences',
      children: [
        _buildListTile(Icons.language, 'App Language', trailingText: 'English'),
        const Divider(height: 1, indent: 56),
        _buildListTile(Icons.dark_mode_outlined, 'Theme', trailingText: 'Light Mode'),
      ],
    );
  }

  Widget _buildAboutSection() {
    return _buildSectionCard(
      title: 'About & Security',
      children: [
        _buildListTile(Icons.shield_outlined, 'Privacy & Encryption', trailingText: '256-bit'),
        const Divider(height: 1, indent: 56),
        _buildListTile(Icons.info_outline, 'App Version', trailingText: 'v1.0.0 (Build 2026)'),
      ],
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _handleLogout(context),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          side: const BorderSide(color: Colors.red, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: const Icon(Icons.logout, color: Colors.red, size: 20),
        label: const Text('Logout', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
      ),
    );
  }

  Widget _buildSectionCard({required String title, required List<Widget> children}) {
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
            child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildListTile(IconData icon, String title, {String? trailingText}) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: AppColors.appBackground, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: AppColors.primaryGreen, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.textDark)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null)
            Text(trailingText, style: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
        ],
      ),
    );
  }
}
