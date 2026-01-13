import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:itunes/camera_screen.dart';
import 'package:itunes/signup_screen.dart';
import 'package:itunes/_HomeScreenState.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // Focus nodes for field highlighting
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId:
        "48898819247-jccaj4s2brp1us340r2789pnb2kd5vop.apps.googleusercontent.com",
  );

  // Website-inspired color scheme (matching SearchScreen & SignupPage)
  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  @override
  void initState() {
    super.initState();
    // Add listeners to focus nodes
    _emailFocusNode.addListener(() {
      setState(() {});
    });
    _passwordFocusNode.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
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

    return null; // Valid password
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _auth.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    } on FirebaseAuthException catch (e) {
      String message;
      if (e.code == "user-not-found") {
        message = "No account found with this email. Please sign up.";
      } else if (e.code == "wrong-password") {
        message = "Incorrect password. Please try again.";
      } else if (e.code == "invalid-email") {
        message = "Invalid email format.";
      } else if (e.code == "user-disabled") {
        message = "This account has been disabled.";
      } else if (e.code == "too-many-requests") {
        message = "Too many failed attempts. Please try again later.";
      } else if (e.code == "invalid-credential") {
        message = "Invalid email or password. Please check and try again.";
      } else {
        message = "Login failed: ${e.message}";
      }

      _showSnackBar(message, isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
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

        // Navigate to camera screen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const CameraScreen()),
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
          errorMessage = "Google sign-in failed: ${e.message}";
      }
      _showSnackBar(errorMessage, isError: true);
    } catch (e) {
      _showSnackBar("Google sign-in failed. Please try again.", isError: true);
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
          errorMaxLines: 2, // ← ADDED: Allow multi-line error messages
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildGoogleSignInButton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isGoogleLoading ? null : _signInWithGoogle,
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
                  _isGoogleLoading ? 'Signing in...' : 'Continue with Google',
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

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 400;

    return Container(
      decoration: const BoxDecoration(color: primaryBg),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/grid_pattern.png'),
              repeat: ImageRepeat.repeat,
              opacity: 0.05,
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isSmallScreen ? 16.0 : 24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: isSmallScreen ? 20 : 40),

                    // App Icon
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: secondaryBg,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: accentBlue.withOpacity(0.2),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          color: accentBlue,
                          size: 60,
                        ),
                      ),
                    ),
                    SizedBox(height: isSmallScreen ? 24 : 40),

                    // Welcome Message
                    Column(
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: 'Welcome to ',
                                style: GoogleFonts.poppins(
                                  fontSize: isSmallScreen ? 24 : 28,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              TextSpan(
                                text: 'MoodTunes',
                                style: GoogleFonts.poppins(
                                  fontSize: isSmallScreen ? 24 : 28,
                                  fontWeight: FontWeight.w800,
                                  color: accentBlue,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Log in to discover music for your mood',
                          style: GoogleFonts.manrope(
                            color: textSecondary,
                            fontSize: isSmallScreen ? 14 : 16,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                    SizedBox(height: isSmallScreen ? 32 : 40),

                    // Google Sign In Button (at the top)
                    _buildGoogleSignInButton(),
                    SizedBox(height: isSmallScreen ? 20 : 24),

                    // OR Divider
                    Row(
                      children: [
                        Expanded(
                          child: Container(height: 1, color: cardBorder),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            "OR",
                            style: GoogleFonts.manrope(
                              color: textSecondary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(height: 1, color: cardBorder),
                        ),
                      ],
                    ),
                    SizedBox(height: isSmallScreen ? 20 : 24),

                    // Login Form Container
                    Container(
                      padding: EdgeInsets.all(isSmallScreen ? 20 : 24),
                      decoration: BoxDecoration(
                        color: secondaryBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Form Title
                          Text(
                            'Sign In with Email',
                            style: GoogleFonts.poppins(
                              color: textPrimary,
                              fontSize: isSmallScreen ? 20 : 24,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: isSmallScreen ? 24 : 32),

                          // Email Field - WITH STRICT VALIDATION
                          _buildTextField(
                            controller: _emailController,
                            label: "Email Address",
                            icon: Icons.email_outlined,
                            focusNode: _emailFocusNode,
                            keyboardType: TextInputType.emailAddress,
                            validator: _validateEmail, // ← Use strict validator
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
                                _validatePassword, // ← Use strict validator
                          ),

                          const SizedBox(height: 12),

                          // Forgot Password
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                _showSnackBar(
                                  "Forgot password feature coming soon!",
                                  isError: false,
                                );
                              },
                              child: Text(
                                "Forgot password?",
                                style: GoogleFonts.manrope(
                                  color: accentBlue,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Login Button
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accentBlue,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                            onPressed: _isLoading ? null : _login,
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
                                    'Sign In',
                                    style: GoogleFonts.poppins(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: isSmallScreen ? 24 : 32),

                    // Sign Up Link
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account? ",
                          style: GoogleFonts.manrope(
                            color: textSecondary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const SignupPage(),
                              ),
                            );
                          },
                          child: Text(
                            "Sign Up",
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
        ),
      ),
    );
  }
}
