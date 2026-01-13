import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:itunes/login_screen.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // Focus nodes for field highlighting
  final FocusNode _nameFocusNode = FocusNode();
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final FocusNode _confirmPasswordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  String? _selectedCountry;
  String? _selectedLanguage;

  // Password strength indicators
  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasDigit = false;
  bool _hasSpecialChar = false;

  final List<String> _countries = ['USA', 'India', 'UK', 'Canada', 'Australia'];
  final List<String> _languages = [
    'English',
    'Spanish',
    'Hindi',
    'French',
    'German',
  ];

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId:
        "48898819247-jccaj4s2brp1us340r2789pnb2kd5vop.apps.googleusercontent.com",
  );
  final _formKey = GlobalKey<FormState>();

  // Website-inspired color scheme
  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  // Add these colors to your existing color declarations
  static const Color successGreen = Color(0xFF10B981);
  static const Color errorRed = Color(0xFFEF4444);

  @override
  void initState() {
    super.initState();
    // Add listeners to focus nodes
    _nameFocusNode.addListener(() => setState(() {}));
    _emailFocusNode.addListener(() => setState(() {}));
    _passwordFocusNode.addListener(() => setState(() {}));
    _confirmPasswordFocusNode.addListener(() => setState(() {}));

    // Add password strength listener
    _passwordController.addListener(_updatePasswordStrength);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocusNode.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  // ==================== STRICT EMAIL VALIDATION ====================
  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "Email address is required";
    }

    final email = value.trim().toLowerCase();

    // Basic format check
    if (!email.contains('@')) {
      return "Email must contain @ symbol";
    }

    // Split email into local and domain parts
    final parts = email.split('@');
    if (parts.length != 2) {
      return "Invalid email format";
    }

    final local = parts[0];
    final domain = parts[1];

    // Check local part (before @)
    if (local.isEmpty) {
      return "Email cannot start with @";
    }
    if (local.length > 64) {
      return "Email username too long (max 64 characters)";
    }
    if (local.startsWith('.') || local.endsWith('.')) {
      return "Email cannot start or end with a dot";
    }
    if (local.contains('..')) {
      return "Email cannot contain consecutive dots";
    }

    // Check domain part (after @)
    if (domain.isEmpty) {
      return "Email must have a domain";
    }
    if (!domain.contains('.')) {
      return "Email domain must contain a dot";
    }

    final domainParts = domain.split('.');
    if (domainParts.any((part) => part.isEmpty)) {
      return "Invalid domain format";
    }
    if (domainParts.last.length < 2) {
      return "Invalid domain extension";
    }

    // Check for valid characters - strict regex
    final validEmailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    if (!validEmailRegex.hasMatch(email)) {
      return "Email contains invalid characters";
    }

    // Block disposable email domains
    final disposableDomains = [
      'tempmail.com',
      'throwaway.email',
      '10minutemail.com',
      'guerrillamail.com',
      'mailinator.com',
      'trashmail.com',
    ];
    if (disposableDomains.any((d) => domain.endsWith(d))) {
      return "Disposable email addresses not allowed";
    }

    return null; // Valid email
  }

  // ==================== STRICT PASSWORD VALIDATION ====================
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return "Password is required";
    }

    if (value.length < 8) {
      return "Password must be at least 8 characters";
    }

    if (value.length > 128) {
      return "Password too long (max 128 characters)";
    }

    if (!value.contains(RegExp(r'[A-Z]'))) {
      return "Must contain at least one uppercase letter";
    }

    if (!value.contains(RegExp(r'[a-z]'))) {
      return "Must contain at least one lowercase letter";
    }

    if (!value.contains(RegExp(r'[0-9]'))) {
      return "Must contain at least one number";
    }

    if (!value.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=]'))) {
      return "Must contain at least one special character";
    }

    // Check for common weak passwords
    final weakPasswords = [
      'password',
      'password123',
      '12345678',
      'qwerty123',
      'admin123',
      'welcome123',
      'letmein123',
      'abc12345',
    ];
    if (weakPasswords.contains(value.toLowerCase())) {
      return "Password too common. Choose a stronger one";
    }

    // Check for sequential characters
    if (RegExp(
      r'(012|123|234|345|456|567|678|789|abc|bcd|cde|def)',
    ).hasMatch(value.toLowerCase())) {
      return "Avoid sequential characters";
    }

    // Check for repeated characters
    if (RegExp(r'(.)\1{2,}').hasMatch(value)) {
      return "Avoid repeated characters (e.g., aaa, 111)";
    }

    return null; // Valid password
  }

  // ==================== PASSWORD STRENGTH UPDATER ====================
  void _updatePasswordStrength() {
    final password = _passwordController.text;
    setState(() {
      _hasMinLength = password.length >= 8;
      _hasUppercase = password.contains(RegExp(r'[A-Z]'));
      _hasLowercase = password.contains(RegExp(r'[a-z]'));
      _hasDigit = password.contains(RegExp(r'[0-9]'));
      _hasSpecialChar = password.contains(
        RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=]'),
      );
    });
  }

  // ==================== PASSWORD STRENGTH INDICATOR WIDGET ====================
  Widget _buildPasswordStrengthIndicator() {
    if (_passwordController.text.isEmpty) {
      return const SizedBox.shrink();
    }

    final requirements = [
      {'text': '8+ characters', 'met': _hasMinLength},
      {'text': 'Uppercase letter (A-Z)', 'met': _hasUppercase},
      {'text': 'Lowercase letter (a-z)', 'met': _hasLowercase},
      {'text': 'Number (0-9)', 'met': _hasDigit},
      {'text': 'Special character (!@#\$%)', 'met': _hasSpecialChar},
    ];

    final metCount = requirements.where((r) => r['met'] == true).length;
    final strength = metCount / requirements.length;

    Color strengthColor;
    String strengthText;

    if (strength < 0.4) {
      strengthColor = errorRed;
      strengthText = 'Weak';
    } else if (strength < 0.8) {
      strengthColor = Colors.orange;
      strengthText = 'Medium';
    } else {
      strengthColor = successGreen;
      strengthText = 'Strong';
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Strength Progress Bar
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: strength,
                    backgroundColor: cardBorder,
                    color: strengthColor,
                    minHeight: 6,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: strengthColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: strengthColor.withOpacity(0.5)),
                ),
                child: Text(
                  strengthText,
                  style: GoogleFonts.poppins(
                    color: strengthColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Requirements Header
          Text(
            'Password Requirements:',
            style: GoogleFonts.manrope(
              color: textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),

          // Requirements Checklist
          ...requirements.map(
            (req) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    req['met'] == true
                        ? Icons.check_circle_rounded
                        : Icons.cancel_rounded,
                    size: 16,
                    color: req['met'] == true
                        ? successGreen
                        : textSecondary.withOpacity(0.5),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      req['text'] as String,
                      style: GoogleFonts.manrope(
                        color: req['met'] == true
                            ? successGreen
                            : textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        decoration: req['met'] == true
                            ? TextDecoration.lineThrough
                            : null,
                      ),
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

  // Regular email/password sign up
  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_passwordController.text.trim() !=
        _confirmPasswordController.text.trim()) {
      _showSnackBar("Passwords do not match", isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      UserCredential userCredential = await _auth
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

      User? user = userCredential.user;

      if (user != null) {
        // Save details in Firestore
        await _firestore.collection("users").doc(user.uid).set({
          "name": _nameController.text.trim(),
          "email": _emailController.text.trim(),
          "country": _selectedCountry ?? "N/A",
          "language": _selectedLanguage ?? "N/A",
          "provider": "email",
          "photoUrl": "",
          "createdAt": FieldValue.serverTimestamp(),
        });

        // Also update FirebaseAuth displayName
        await user.updateDisplayName(_nameController.text.trim());
      }

      _showSnackBar(
        "Account created successfully! Please log in.",
        isError: false,
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        _showSnackBar(
          "Email already in use. Redirecting to login...",
          isError: true,
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
        );
      } else if (e.code == 'weak-password') {
        _showSnackBar(
          "Password should be at least 6 characters.",
          isError: true,
        );
      } else if (e.code == 'invalid-email') {
        _showSnackBar("Invalid email format.", isError: true);
      } else {
        _showSnackBar("Error: ${e.message}", isError: true);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Google Sign-Up Implementation
  Future<void> _signUpWithGoogle() async {
    setState(() => _isGoogleLoading = true);

    try {
      // Clear any previous sign-in
      await _googleSignIn.signOut();

      // Trigger the authentication flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // User canceled the sign-in
        setState(() => _isGoogleLoading = false);
        return;
      }

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with Google credentials
      UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      User? user = userCredential.user;

      if (user != null) {
        // Check if this is a new user or existing user
        if (userCredential.additionalUserInfo?.isNewUser == true) {
          // New user - save their data to Firestore
          await _firestore.collection("users").doc(user.uid).set({
            "name": user.displayName ?? "Google User",
            "email": user.email ?? "",
            "photoUrl": user.photoURL ?? "",
            "provider": "google",
            "country": "N/A",
            "language": "N/A",
            "createdAt": FieldValue.serverTimestamp(),
          });

          _showSnackBar(
            "Account created successfully with Google!",
            isError: false,
          );
        } else {
          _showSnackBar("Welcome back! Signed in with Google.", isError: false);
        }

        // Navigate to login page or home screen
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage;
      switch (e.code) {
        case 'account-exists-with-different-credential':
          errorMessage =
              "An account already exists with this email using a different sign-in method.";
          break;
        case 'invalid-credential':
          errorMessage = "Invalid Google credentials.";
          break;
        case 'operation-not-allowed':
          errorMessage = "Google sign-in is not enabled in Firebase Console.";
          break;
        case 'user-disabled':
          errorMessage = "This user account has been disabled.";
          break;
        default:
          errorMessage = "Google sign-up failed: ${e.message}";
      }
      _showSnackBar(errorMessage, isError: true);
    } catch (e) {
      _showSnackBar("Google sign-up failed. Please try again.", isError: true);
    } finally {
      setState(() => _isGoogleLoading = false);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.manrope(
            color: textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: isError
            ? const Color(0xFFEF4444)
            : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required FocusNode focusNode,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final bool isFocused = focusNode.hasFocus;

    return Container(
      decoration: BoxDecoration(
        color: isFocused ? Colors.white.withOpacity(0.95) : secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isFocused ? accentBlue : cardBorder,
          width: isFocused ? 2 : 1,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: accentBlue.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: GoogleFonts.manrope(
          color: isFocused ? const Color(0xFF1A1A1B) : textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.manrope(
            color: isFocused ? accentBlue : textSecondary,
            fontSize: 16,
          ),
          prefixIcon: Icon(
            icon,
            color: isFocused ? accentBlue : accentBlue.withOpacity(0.7),
            size: 20,
          ),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 16,
          ),
          errorStyle: GoogleFonts.manrope(
            color: const Color(0xFFEF4444),
            fontSize: 12,
          ),
          errorMaxLines: 2,
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required IconData icon,
    required String? value,
    required List<String> items,
    required void Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: DropdownButtonFormField<String>(
        value: value,
        items: items
            .map(
              (item) => DropdownMenuItem(
                value: item,
                child: Text(
                  item,
                  style: GoogleFonts.manrope(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )
            .toList(),
        onChanged: onChanged,
        style: GoogleFonts.manrope(color: textPrimary, fontSize: 16),
        dropdownColor: secondaryBg,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.manrope(color: textSecondary, fontSize: 16),
          prefixIcon: Icon(icon, color: accentBlue, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 16,
          ),
          errorStyle: GoogleFonts.manrope(
            color: const Color(0xFFEF4444),
            fontSize: 12,
          ),
        ),
        validator: validator,
      ),
    );
  }

  // Google Sign-Up Button Widget
  Widget _buildGoogleSignUpButton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isGoogleLoading ? null : _signUpWithGoogle,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isGoogleLoading)
                  const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Color(0xFF4285F4),
                      strokeWidth: 2,
                    ),
                  )
                else
                  Image.network(
                    'https://developers.google.com/identity/images/g-logo.png',
                    height: 20,
                    width: 20,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.g_mobiledata_rounded,
                        color: Color(0xFF4285F4),
                        size: 24,
                      );
                    },
                  ),
                const SizedBox(width: 12),
                Text(
                  _isGoogleLoading
                      ? 'Creating Account...'
                      : 'Continue with Google',
                  style: GoogleFonts.manrope(
                    color: const Color(0xFF333333),
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // OR Divider Widget
  Widget _buildOrDivider() {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: cardBorder)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'OR',
            style: GoogleFonts.manrope(
              color: textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(child: Container(height: 1, color: cardBorder)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 400;

    return Container(
      decoration: const BoxDecoration(color: primaryBg),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: primaryBg,
          elevation: 0,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: secondaryBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cardBorder),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: textPrimary,
                size: 20,
              ),
            ),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginPage()),
              );
            },
          ),
          title: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Create ',
                  style: GoogleFonts.poppins(
                    fontSize: isSmallScreen ? 24 : 28,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                TextSpan(
                  text: 'Account',
                  style: GoogleFonts.poppins(
                    fontSize: isSmallScreen ? 24 : 28,
                    fontWeight: FontWeight.w800,
                    color: accentBlue,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isSmallScreen ? 16.0 : 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: isSmallScreen ? 12 : 20),

                // Welcome Message - CENTERED
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Join the Music Revolution',
                      style: GoogleFonts.poppins(
                        color: textPrimary,
                        fontSize: isSmallScreen ? 20 : 24,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Create your account to discover amazing music',
                      style: GoogleFonts.manrope(
                        color: textSecondary,
                        fontSize: isSmallScreen ? 14 : 16,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                SizedBox(height: isSmallScreen ? 24 : 32),

                // Google Sign-Up Button (placed at top)
                _buildGoogleSignUpButton(),
                SizedBox(height: isSmallScreen ? 20 : 24),

                // OR Divider
                _buildOrDivider(),
                SizedBox(height: isSmallScreen ? 20 : 24),

                // Form with regular signup
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      // Full Name Field
                      _buildTextField(
                        controller: _nameController,
                        label: "Full Name",
                        icon: Icons.person_outline_rounded,
                        focusNode: _nameFocusNode,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return "Please enter your full name";
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Email Field - WITH STRICT VALIDATION
                      _buildTextField(
                        controller: _emailController,
                        label: "Email Address",
                        icon: Icons.email_outlined,
                        focusNode: _emailFocusNode,
                        keyboardType: TextInputType.emailAddress,
                        validator: _validateEmail, // ← Use the strict validator
                      ),
                      const SizedBox(height: 20),

                      // Password Field - WITH STRICT VALIDATION
                      _buildTextField(
                        controller: _passwordController,
                        label: "Password",
                        icon: Icons.lock_outline_rounded,
                        focusNode: _passwordFocusNode,
                        obscureText: _obscurePassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: _passwordFocusNode.hasFocus
                                ? accentBlue
                                : accentBlue.withOpacity(0.7),
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        validator:
                            _validatePassword, // ← Use the strict validator
                      ),

                      // ADD PASSWORD STRENGTH INDICATOR RIGHT AFTER THE PASSWORD FIELD
                      _buildPasswordStrengthIndicator(), // ← Shows strength indicator
                      const SizedBox(height: 20),

                      // Confirm Password Field
                      _buildTextField(
                        controller: _confirmPasswordController,
                        label: "Confirm Password",
                        icon: Icons.lock_outline_rounded,
                        focusNode: _confirmPasswordFocusNode,
                        obscureText: _obscureConfirmPassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: _confirmPasswordFocusNode.hasFocus
                                ? accentBlue
                                : accentBlue.withOpacity(0.7),
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return "Please confirm your password";
                          }
                          if (value != _passwordController.text) {
                            return "Passwords do not match";
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Country Dropdown
                      _buildDropdown(
                        label: "Country",
                        icon: Icons.location_on_outlined,
                        value: _selectedCountry,
                        items: _countries,
                        onChanged: (value) {
                          setState(() {
                            _selectedCountry = value;
                          });
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return "Please select a country";
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Language Dropdown
                      _buildDropdown(
                        label: "Language",
                        icon: Icons.language_outlined,
                        value: _selectedLanguage,
                        items: _languages,
                        onChanged: (value) {
                          setState(() {
                            _selectedLanguage = value;
                          });
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return "Please select a language";
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),

                SizedBox(height: isSmallScreen ? 24 : 32),

                // Sign Up Button
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentBlue,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  onPressed: _isLoading ? null : _signUp,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: textPrimary,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Create Account',
                          style: GoogleFonts.poppins(
                            color: textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),

                SizedBox(height: isSmallScreen ? 24 : 32),

                // Login Link
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Already have an account? ",
                      style: GoogleFonts.manrope(
                        color: textSecondary,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginPage(),
                          ),
                        );
                      },
                      child: Text(
                        "Sign In",
                        style: GoogleFonts.poppins(
                          color: accentBlue,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: isSmallScreen ? 24 : 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
