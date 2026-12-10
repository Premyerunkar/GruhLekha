import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart'; // To access AppColors
import 'login_screen.dart'; // For Logout navigation
import 'superadmin_screen.dart'; // For Superadmin Controls

class ProfileView extends StatelessWidget {
  final bool isSuperadmin;
  const ProfileView({super.key, this.isSuperadmin = false});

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
                if (isSuperadmin) ...[
                  const SizedBox(height: 16),
                  _buildSuperadminControls(context),
                ],
                const SizedBox(height: 16),
                _buildPreferencesSection(),
                const SizedBox(height: 16),
                _buildAboutSection(),
                const SizedBox(height: 32),
                _buildLogoutButton(context),
                const SizedBox(height: 80), // Padding to clear bottom navigation bar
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
        gradient: LinearGradient(
          colors: [AppColors.headerDark, AppColors.primaryGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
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
              boxShadow: [
                BoxShadow(
                  color: AppColors.limeGreen.withOpacity(0.1),
                  blurRadius: 20,
                  spreadRadius: 5,
                )
              ],
            ),
            child: const Icon(
              Icons.admin_panel_settings,
              color: AppColors.limeGreen,
              size: 54,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Prem Yerunkar',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.headerDark.withOpacity(0.4),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.location_on, color: AppColors.limeGreen, size: 14),
                SizedBox(width: 6),
                Text(
                  'Tower G • Flat 1204',
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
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
                  children: const [
                    Text('Greenview Heights CHS Ltd.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
                    SizedBox(height: 4),
                    Text('Registration: MUM/HSG/2018/4821', style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    SizedBox(height: 2),
                    Text('Kharghar, Navi Mumbai - 410210', style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    SizedBox(height: 6),
                    Text('Total Flats: 512', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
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
        gradient: LinearGradient(colors: [Colors.orange.shade800, Colors.orange.shade500]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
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
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                  child: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Superadmin Controls', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                      const SizedBox(height: 4),
                      Text('Manage modules, roles & global settings', style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12)),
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
        const Divider(height: 1, indent: 56),
        _buildListTile(Icons.notifications_active_outlined, 'Push Notifications',
            trailingWidget: Switch(value: true, activeColor: AppColors.primaryGreen, onChanged: (v) {})),
      ],
    );
  }

  Widget _buildAboutSection() {
    return _buildSectionCard(
      title: 'About Application',
      children: [
        _buildListTile(Icons.info_outline, 'About GruhLekha', trailingWidget: const Icon(Icons.chevron_right, color: Colors.grey)),
        const Divider(height: 1, indent: 56),
        _buildListTile(Icons.verified_user_outlined, 'Privacy Policy & Terms', trailingWidget: const Icon(Icons.chevron_right, color: Colors.grey)),
        const Divider(height: 1, indent: 56),
        _buildListTile(Icons.system_update_alt, 'Version Info', trailingText: 'v1.0.0 (Build 24)'),
      ],
    );
  }

  Widget _buildSectionCard({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 16, right: 16, bottom: 8),
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textDark)),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildListTile(IconData icon, String title, {String? trailingText, Widget? trailingWidget}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.appBackground, shape: BoxShape.circle),
                child: Icon(icon, color: AppColors.primaryGreen, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.textDark)),
              ),
              if (trailingWidget != null)
                trailingWidget
              else if (trailingText != null)
                Text(trailingText, style: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.clear();

          if (!context.mounted) return;

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        },
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          side: const BorderSide(color: AppColors.dangerRed, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          foregroundColor: AppColors.dangerRed,
        ),
        icon: const Icon(Icons.logout, size: 20),
        label: const Text('Secure Logout', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ),
    );
  }
}
