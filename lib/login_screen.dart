import 'dart:ui';
import 'package:flutter/material.dart';
import 'main.dart'; // To access AppColors and ResidentDashboard

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late AnimationController _bgController;

  // Staggered Animations for the Card and its contents
  late Animation<double> _fadeCard;
  late Animation<Offset> _slideCard;

  late Animation<Offset> _slideField1;
  late Animation<Offset> _slideField2;
  late Animation<Offset> _slideField3;
  late Animation<Offset> _slideButtons;
  late Animation<double> _fadeItems;

  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();

    // 1. Background Mesh Gradient Controller (Continuous slow pulse/orbit)
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);

    // 2. Entrance Controller
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    // Animations Mapping
    _fadeCard = CurvedAnimation(parent: _entranceController, curve: const Interval(0.0, 0.5, curve: Curves.easeOut));
    _slideCard = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic)),
    );

    // Staggered Fields inside the form
    _slideField1 = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.3, 0.7, curve: Curves.easeOutCubic)),
    );
    _slideField2 = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.4, 0.8, curve: Curves.easeOutCubic)),
    );
    _slideField3 = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.5, 0.9, curve: Curves.easeOutCubic)),
    );
    _slideButtons = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _entranceController, curve: const Interval(0.6, 1.0, curve: Curves.easeOutCubic)),
    );
    _fadeItems = CurvedAnimation(parent: _entranceController, curve: const Interval(0.3, 1.0, curve: Curves.easeOut));

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _bgController.dispose();
    super.dispose();
  }

  void _handleLogin() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const ResidentDashboard(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: Stack(
        children: [
          // --- MODERN ANIMATED MESH GRADIENT BACKGROUND ---
          Positioned(
            top: -size.height * 0.2,
            left: -size.width * 0.2,
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(
                    50 * MediaQuery.of(context).size.width / 400 * _bgController.value,
                    30 * MediaQuery.of(context).size.height / 800 * _bgController.value,
                  ),
                  child: Container(
                    height: size.width * 1.2,
                    width: size.width * 1.2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primaryGreen.withOpacity(0.15),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: -size.height * 0.1,
            right: -size.width * 0.3,
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(
                    -40 * MediaQuery.of(context).size.width / 400 * _bgController.value,
                    -60 * MediaQuery.of(context).size.height / 800 * _bgController.value,
                  ),
                  child: Container(
                    height: size.width * 1.4,
                    width: size.width * 1.4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.limeGreen.withOpacity(0.15),
                    ),
                  ),
                );
              },
            ),
          ),
          // Blur layer to create the frosted mesh effect
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: Container(color: Colors.transparent),
            ),
          ),

          // --- FOREGROUND SCROLLABLE CONTENT ---
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: FadeTransition(
                  opacity: _fadeCard,
                  child: SlideTransition(
                    position: _slideCard,
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 450), // Nice constraint for tablets too
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.headerDark.withOpacity(0.08),
                            blurRadius: 40,
                            offset: const Offset(0, 20),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // LOGO & HEADER
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.lightGreenSurface,
                              shape: BoxShape.circle,
                            ),
                            child: Image.asset(
                              'assets/images/logo.png',
                              height: 48,
                              width: 48,
                              errorBuilder: (c, e, s) => const Icon(Icons.apartment, size: 48, color: AppColors.primaryGreen),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'GruhLekha',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: AppColors.headerDark,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Society ERP & Audit',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.primaryGreen,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 40),

                          // FORM FIELDS
                          _buildStaggeredItem(
                            _slideField1,
                            _buildTextField(label: 'Society Code', icon: Icons.domain, hint: 'e.g., GVH-4821'),
                          ),
                          const SizedBox(height: 20),

                          _buildStaggeredItem(
                            _slideField2,
                            _buildTextField(label: 'Username', icon: Icons.person_outline, hint: 'Enter your username'),
                          ),
                          const SizedBox(height: 20),

                          _buildStaggeredItem(
                            _slideField3,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _buildTextField(label: 'Password', icon: Icons.lock_outline, hint: 'Enter your password', isPassword: true),
                                const SizedBox(height: 4),
                                TextButton(
                                  onPressed: () {},
                                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                  child: const Text('Forgot Password?', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),

                          // VERTICAL BUTTONS (Professional UX)
                          _buildStaggeredItem(
                            _slideButtons,
                            Column(
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: _handleLogin,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primaryGreen,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 18),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    ),
                                    child: const Text('Login to Dashboard', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed: () {},
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 18),
                                      side: BorderSide(color: AppColors.primaryGreen.withOpacity(0.5), width: 1.5),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    ),
                                    child: const Text('Book a Demo', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                GestureDetector(
                                  onTap: () {},
                                  child: RichText(
                                    text: const TextSpan(
                                      text: 'Trouble signing in? ',
                                      style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                                      children: [
                                        TextSpan(text: 'Contact Technical Team', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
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

  Widget _buildTextField({required String label, required IconData icon, required String hint, bool isPassword = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          obscureText: isPassword ? _obscurePassword : false,
          style: const TextStyle(fontSize: 15, color: AppColors.textDark, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14, fontWeight: FontWeight.normal),
            prefixIcon: Icon(icon, color: AppColors.primaryGreen, size: 22),
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey, size: 20),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  )
                : null,
            filled: true,
            fillColor: AppColors.appBackground,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.primaryGreen, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
