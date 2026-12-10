import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart'; // To access AppColors and ResidentDashboard

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late AnimationController _bgController;

  late ScrollController _carouselController;
  Timer? _carouselTimer;

  late Animation<double> _fadeCard;
  late Animation<Offset> _slideCard;

  late Animation<Offset> _slideField1;
  late Animation<Offset> _slideField2;
  late Animation<Offset> _slideField3;
  late Animation<Offset> _slideField4;
  late Animation<Offset> _slideButtons;
  late Animation<double> _fadeItems;

  bool _obscurePassword = true;
  bool _isLoading = false;

  final _societyCodeController = TextEditingController();
  final _flatNoController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  // Fallback network images if assets are still compiling
  final List<String> _fallbackImages = [
    'https://images.unsplash.com/photo-1545324418-cc1a3fa10c00?w=500',
    'https://images.unsplash.com/photo-1576013551627-0cc20b96c2a7?w=500',
    'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=500',
    'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?w=500',
  ];

  @override
  void initState() {
    super.initState();

    _carouselController = ScrollController();

    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _fadeCard = CurvedAnimation(parent: _entranceController, curve: const Interval(0.0, 0.5, curve: Curves.easeOut));
    _slideCard = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic)),
    );

    _slideField1 = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.2, 0.6, curve: Curves.easeOutCubic)),
    );
    _slideField2 = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.3, 0.7, curve: Curves.easeOutCubic)),
    );
    _slideField3 = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.4, 0.8, curve: Curves.easeOutCubic)),
    );
    _slideField4 = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.5, 0.9, curve: Curves.easeOutCubic)),
    );
    _slideButtons = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.6, 1.0, curve: Curves.easeOutCubic)),
    );
    _fadeItems = CurvedAnimation(parent: _entranceController, curve: const Interval(0.2, 1.0, curve: Curves.easeOut));

    _entranceController.forward();
    _startCarouselAutoScroll();
  }

  void _startCarouselAutoScroll() {
    _carouselTimer?.cancel();
    _carouselTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (_carouselController.hasClients) {
        final maxScroll = _carouselController.position.maxScrollExtent;
        final currentScroll = _carouselController.position.pixels;
        if (currentScroll >= maxScroll - 5) {
          _carouselController.jumpTo(0);
        } else {
          _carouselController.jumpTo(currentScroll + 1.2);
        }
      }
    });
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _carouselController.dispose();
    _entranceController.dispose();
    _bgController.dispose();
    _societyCodeController.dispose();
    _flatNoController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    final societyCode = _societyCodeController.text.trim();
    final flatNo = _flatNoController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (societyCode.isEmpty || flatNo.isEmpty || username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client.rpc(
        'secure_society_login',
        params: {
          'p_society_code': societyCode,
          'p_flat_no': flatNo,
          'p_username': username,
          'p_password': password,
        }
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (response['success'] == true) {
        bool isSuperadmin = response['role'] == 'superadmin';
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', true);
        await prefs.setString('society_code', societyCode);
        await prefs.setString('flat_no', flatNo);
        await prefs.setString('username', username);
        await prefs.setString('role', response['role']?.toString() ?? 'resident');
        await prefs.setBool('is_superadmin', isSuperadmin);

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => ResidentDashboard(
              isSuperadmin: isSuperadmin,
              societyCode: societyCode,
              flatNo: flatNo,
              username: username,
              role: response['role']?.toString(),
            ),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 600),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Invalid Credentials'),
            backgroundColor: AppColors.dangerRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEFEFEF),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // --- TOP DEEP GREEN HEADER & CAROUSEL SECTION ---
            _buildTopHeader(),

            // --- SIGN IN CARD SECTION ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: FadeTransition(
                opacity: _fadeCard,
                child: SlideTransition(
                  position: _slideCard,
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxWidth: 450),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sign In',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Form Fields
                        _buildStaggeredItem(
                          _slideField1,
                          _buildFormField(
                            label: 'Society Code',
                            icon: Icons.tag,
                            hint: 'Enter society code',
                            controller: _societyCodeController,
                          ),
                        ),
                        const SizedBox(height: 16),

                        _buildStaggeredItem(
                          _slideField2,
                          _buildFormField(
                            label: 'Flat No',
                            icon: Icons.apartment,
                            hint: 'e.g. A-101',
                            controller: _flatNoController,
                          ),
                        ),
                        const SizedBox(height: 16),

                        _buildStaggeredItem(
                          _slideField3,
                          _buildFormField(
                            label: 'Username',
                            icon: Icons.person_outline,
                            hint: 'Enter username',
                            controller: _usernameController,
                          ),
                        ),
                        const SizedBox(height: 16),

                        _buildStaggeredItem(
                          _slideField4,
                          _buildFormField(
                            label: 'Password',
                            icon: Icons.lock_outline,
                            hint: 'Enter password',
                            isPassword: true,
                            controller: _passwordController,
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Buttons
                        _buildStaggeredItem(
                          _slideButtons,
                          Column(
                            children: [
                              // Login Button
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: _isLoading ? null : _handleLogin,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16523D),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  icon: _isLoading
                                      ? const SizedBox()
                                      : const Icon(Icons.login, size: 20),
                                  label: _isLoading
                                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                      : const Text('Login', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Book Now Button
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Demo Booking portal coming soon!')),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFD6F0DD),
                                    foregroundColor: const Color(0xFF16523D),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                                  label: const Text('Book Now', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // --- BOTTOM CONTACT BANNER ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Technical Support'),
                      content: const Text('For assistance with login credentials, contact your society admin or support@gruhlekha.com.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
                      ],
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 450),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2EBE5),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.headset_mic_outlined, size: 20, color: Color(0xFF16523D)),
                      const SizedBox(width: 8),
                      RichText(
                        text: const TextSpan(
                          text: 'Trouble signing in? ',
                          style: TextStyle(color: AppColors.textDark, fontSize: 13),
                          children: [
                            TextSpan(
                              text: 'Contact Technical Team',
                              style: TextStyle(color: Color(0xFF16523D), fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return SizedBox(
      height: 330,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Background Deep Green Container
          Container(
            height: 270,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF13322B), Color(0xFF186049)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            padding: const EdgeInsets.only(top: 54, left: 20, right: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Brand Row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset(
                        'assets/images/logo.png',
                        height: 36,
                        width: 36,
                        errorBuilder: (c, e, s) => const Icon(Icons.apartment, size: 36, color: AppColors.primaryGreen),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'GruhLekha',
                          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                        ),
                        Text(
                          'Smart Society Management',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Welcome Back! 👋',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Sign in to access your society portal',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),

          // Decorative Circle Overlay
          Positioned(
            top: -20,
            right: -40,
            child: Container(
              height: 180,
              width: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.05),
              ),
            ),
          ),

          // Infinite Loop Auto-Sliding Image Carousel (1.png, 2.png, 3.png, 4.png)
          Positioned(
            top: 200,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 110,
              child: ListView.builder(
                controller: _carouselController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: 1000,
                itemBuilder: (context, index) {
                  final int imageNum = (index % 4) + 1; // 1, 2, 3, 4
                  return Container(
                    width: 160,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/$imageNum.png',
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => Image.asset(
                          'assets/$imageNum.png',
                          fit: BoxFit.cover,
                          errorBuilder: (c2, e2, s2) => Image.network(
                            _fallbackImages[(imageNum - 1) % _fallbackImages.length],
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaggeredItem(Animation<Offset> slide, Widget child) {
    return FadeTransition(
      opacity: _fadeItems,
      child: SlideTransition(
        position: slide,
        child: child,
      ),
    );
  }

  Widget _buildFormField({
    required String label,
    required IconData icon,
    required String hint,
    bool isPassword = false,
    TextEditingController? controller,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: isPassword ? _obscurePassword : false,
          style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14, fontWeight: FontWeight.normal),
            prefixIcon: Icon(icon, color: Colors.grey.shade600, size: 20),
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.grey, size: 20),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
              borderSide: const BorderSide(color: Color(0xFF16523D), width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
