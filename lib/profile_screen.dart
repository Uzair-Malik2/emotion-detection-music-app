import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:itunes/_HomeScreenState.dart';
import 'login_screen.dart';
import 'listening_stats_screen.dart';
import '../services/audio_player_service.dart'; // ADD THIS IMPORT

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with TickerProviderStateMixin {
  User? user = FirebaseAuth.instance.currentUser;
  String? name;
  String? email;
  String? country;
  String? language;
  String? memberSince;
  bool isLoading = true;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // ADD THIS
  final AudioPlayerService _audioService = AudioPlayerService();

  // Website-inspired color scheme (matching SearchScreen)
  static const Color primaryBg = Color(0xFF0A0A0B); // Very dark background
  static const Color secondaryBg = Color(0xFF1A1A1B); // Card background
  static const Color accentBlue = Color(0xFF3B82F6); // Blue accent
  static const Color textPrimary = Color(0xFFFFFFFF); // White text
  static const Color textSecondary = Color(0xFF9CA3AF); // Gray text
  static const Color cardBorder = Color(0xFF374151); // Border color

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    // Load initial data from Firebase Auth immediately
    _loadInitialData();
    // Then load additional data from Firestore
    _loadFirestoreData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // Load basic data from Firebase Auth (fast)
  void _loadInitialData() {
    if (user != null) {
      setState(() {
        name = user!.displayName ?? "User";
        email = user!.email ?? "No email";
        country = "Loading...";
        language = "Loading...";
        memberSince =
            user!.metadata.creationTime?.toLocal().toString().split(" ")[0] ??
            "N/A";
      });
    }
  }

  // Load additional data from Firestore
  Future<void> _loadFirestoreData() async {
    if (user == null) {
      setState(() => isLoading = false);
      _animationController.forward();
      return;
    }

    try {
      // Use get() instead of snapshots for one-time faster fetch
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user!.uid)
          .get()
          .timeout(const Duration(seconds: 10)); // Add timeout

      if (userDoc.exists && mounted) {
        final data = userDoc.data() as Map<String, dynamic>?;

        if (data != null) {
          setState(() {
            // Get name with multiple fallback options
            name =
                data["name"] ??
                data["displayName"] ??
                data["username"] ??
                user!.displayName ??
                "User";

            email = data["email"] ?? user!.email ?? "No email";
            country = data["country"] ?? "Not set";
            language = data["language"] ?? "Not set";

            // Handle createdAt timestamp
            if (data["createdAt"] != null) {
              memberSince = (data["createdAt"] as Timestamp)
                  .toDate()
                  .toLocal()
                  .toString()
                  .split(" ")[0];
            } else if (data["created_at"] != null) {
              memberSince = (data["created_at"] as Timestamp)
                  .toDate()
                  .toLocal()
                  .toString()
                  .split(" ")[0];
            } else {
              memberSince =
                  user!.metadata.creationTime?.toLocal().toString().split(
                    " ",
                  )[0] ??
                  "N/A";
            }
          });
        }
      } else {
        // If no Firestore document, use Auth data
        setState(() {
          country = "Not set";
          language = "Not set";
        });
      }
    } catch (e) {
      debugPrint("Error loading Firestore data: $e");
      // Fallback to Auth data if Firestore fails
      if (mounted) {
        setState(() {
          country = "Error loading";
          language = "Error loading";
        });
      }
    }

    if (mounted) {
      setState(() => isLoading = false);
      _animationController.forward();
    }
  }

  Future<void> updateProfile(
    String newName,
    String newEmail,
    String newCountry,
    String newLanguage,
  ) async {
    if (user != null) {
      try {
        // Update email in Firebase Auth if it changed
        if (newEmail != email && newEmail.isNotEmpty) {
          await user!.updateEmail(newEmail);
        }

        // Update display name in Firebase Auth
        if (newName.isNotEmpty) {
          await user!.updateDisplayName(newName);
        }

        // Update Firestore document with all fields
        await FirebaseFirestore.instance
            .collection("users")
            .doc(user!.uid)
            .set({
              "name": newName,
              "email": newEmail,
              "country": newCountry,
              "language": newLanguage,
              "updatedAt": FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));

        setState(() {
          name = newName;
          email = newEmail;
          country = newCountry;
          language = newLanguage;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Profile updated successfully!',
                style: GoogleFonts.manrope(color: textPrimary),
              ),
              backgroundColor: const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      } catch (e) {
        debugPrint("Error updating profile: $e");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error updating profile: ${e.toString()}',
                style: GoogleFonts.manrope(color: textPrimary),
              ),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> changePassword(String newPassword) async {
    if (user != null) {
      try {
        await user!.updatePassword(newPassword);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Password changed successfully!',
                style: GoogleFonts.manrope(color: textPrimary),
              ),
              backgroundColor: const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      } catch (e) {
        debugPrint("Error changing password: $e");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error changing password: ${e.toString()}',
                style: GoogleFonts.manrope(color: textPrimary),
              ),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> logout() async {
    // Stop and clear audio player before logging out
    await _audioService.stopAndClear(); // ADD THIS LINE

    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  // ADD THIS: Mini Player Widget for ProfileScreen
  Widget _buildMiniPlayer() {
    final currentAudio = _audioService.currentAudio;
    final currentTitle = _audioService.currentTitle;
    final currentArtist = _audioService.currentArtist;
    final currentImage = _audioService.currentImage;
    final isPlaying = _audioService.isPlaying;

    if (currentAudio == null) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primaryBg, primaryBg, secondaryBg.withOpacity(0.5)],
        ),
        border: Border(top: BorderSide(color: cardBorder, width: 1)),
      ),
      child: GestureDetector(
        onTap: () {
          // You might want to navigate to full screen player
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Now playing: $currentTitle',
                style: GoogleFonts.manrope(color: textPrimary),
              ),
              backgroundColor: accentBlue,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isSmallScreen = constraints.maxWidth < 400;
            return Container(
              margin: EdgeInsets.all(isSmallScreen ? 12 : 16),
              padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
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
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: StreamBuilder<Duration>(
                      stream: _audioService.player.positionStream,
                      builder: (context, snapshot) {
                        final position = snapshot.data ?? Duration.zero;
                        final total =
                            _audioService.player.duration ??
                            const Duration(seconds: 1);
                        final progress =
                            position.inMilliseconds / total.inMilliseconds;
                        return FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [accentBlue, Color(0xFF8B5CF6)],
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: isSmallScreen ? 40 : 48,
                        height: isSmallScreen ? 40 : 48,
                        decoration: BoxDecoration(
                          color: cardBorder,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: currentImage?.isNotEmpty ?? false
                              ? Image.network(
                                  currentImage!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      _buildMiniPlaceholderArt(),
                                )
                              : _buildMiniPlaceholderArt(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentTitle ?? 'Unknown',
                              style: GoogleFonts.manrope(
                                color: textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: isSmallScreen ? 14 : 16,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              currentArtist ?? 'Unknown Artist',
                              style: GoogleFonts.manrope(
                                color: textSecondary,
                                fontSize: isSmallScreen ? 12 : 14,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: accentBlue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: accentBlue.withOpacity(0.3),
                          ),
                        ),
                        child: IconButton(
                          icon: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: accentBlue,
                            size: isSmallScreen ? 20 : 24,
                          ),
                          onPressed: () {
                            if (isPlaying) {
                              _audioService.player.pause();
                            } else {
                              _audioService.player.play();
                            }
                            _audioService.setIsPlaying(!isPlaying);
                            setState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.red.withOpacity(0.3),
                          ),
                        ),
                        child: IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: Colors.red,
                            size: isSmallScreen ? 16 : 20,
                          ),
                          onPressed: () {
                            _audioService.player.stop();
                            _audioService.clearCurrentSong();
                            setState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ADD THIS: Placeholder art for mini player
  Widget _buildMiniPlaceholderArt() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentBlue.withOpacity(0.8), accentBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.music_note_rounded, color: textPrimary, size: 20),
      ),
    );
  }

  Widget _buildInfoCard(String title, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: accentBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accentBlue.withOpacity(0.3)),
            ),
            child: Icon(icon, color: accentBlue, size: 24),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    color: textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.manrope(
                    fontSize: 16,
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideX(begin: 0.2);
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required Color color,
    Color? iconColor,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: textPrimary, size: 20),
        ),
        label: Text(
          label,
          style: GoogleFonts.poppins(
            color: textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
          shadowColor: color.withOpacity(0.3),
        ),
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.2);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primaryBg, primaryBg, secondaryBg.withOpacity(0.5)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        bottomNavigationBar: _audioService.currentAudio != null
            ? _buildMiniPlayer()
            : null, // ADD THIS
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'My ',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                TextSpan(
                  text: 'Profile',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: accentBlue,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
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
                MaterialPageRoute(builder: (context) => const HomeScreen()),
              );
            },
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accentBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accentBlue.withOpacity(0.3)),
              ),
              child: const Icon(
                Icons.settings_rounded,
                color: accentBlue,
                size: 20,
              ),
            ),
          ],
        ),
        body: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/grid_pattern.png'),
              repeat: ImageRepeat.repeat,
              opacity: 0.05,
            ),
          ),
          child: SafeArea(
            child: isLoading
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: secondaryBg,
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(color: cardBorder),
                          ),
                          child: const SizedBox(
                            width: 32,
                            height: 32,
                            child: CircularProgressIndicator(
                              color: accentBlue,
                              strokeWidth: 3,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Loading profile data...',
                          style: GoogleFonts.manrope(
                            color: textSecondary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 20),
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: accentBlue.withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: accentBlue, width: 2),
                              ),
                              child: CircleAvatar(
                                radius: 65,
                                backgroundColor: secondaryBg,
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: accentBlue.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.person_rounded,
                                    size: 70,
                                    color: accentBlue,
                                  ),
                                ),
                              ),
                            ),
                          ).animate().scale(duration: 800.ms),
                          const SizedBox(height: 30),
                          Text(
                                name ?? "User",
                                style: GoogleFonts.poppins(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                  letterSpacing: 0.5,
                                ),
                                textAlign: TextAlign.center,
                              )
                              .animate()
                              .fadeIn(duration: 600.ms)
                              .slideY(begin: 0.3),
                          const SizedBox(height: 40),
                          Container(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: accentBlue.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: accentBlue.withOpacity(0.3),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.info_rounded,
                                    color: accentBlue,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Personal Information',
                                  style: GoogleFonts.poppins(
                                    color: textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ).animate().fadeIn(duration: 500.ms),
                          _buildInfoCard(
                            "Email Address",
                            email ?? "No email",
                            Icons.email_outlined,
                          ),
                          _buildInfoCard(
                            "Country",
                            country ?? "Not set",
                            Icons.location_on_outlined,
                          ),
                          _buildInfoCard(
                            "Language",
                            language ?? "Not set",
                            Icons.language_outlined,
                          ),
                          _buildInfoCard(
                            "Member Since",
                            memberSince ?? "N/A",
                            Icons.calendar_today_outlined,
                          ),
                          const SizedBox(height: 40),
                          Container(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: accentBlue.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: accentBlue.withOpacity(0.3),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.settings_rounded,
                                    color: accentBlue,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Account Actions',
                                  style: GoogleFonts.poppins(
                                    color: textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ).animate().fadeIn(duration: 500.ms),
                          _buildActionButton(
                            label: "Edit Profile",
                            icon: Icons.edit_rounded,
                            color: accentBlue,
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (context) {
                                  final nameController = TextEditingController(
                                    text: name,
                                  );
                                  final emailController = TextEditingController(
                                    text: email,
                                  );
                                  final countryController =
                                      TextEditingController(text: country);
                                  final languageController =
                                      TextEditingController(text: language);

                                  return AlertDialog(
                                    backgroundColor: secondaryBg,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: BorderSide(color: cardBorder),
                                    ),
                                    title: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: accentBlue.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.edit_rounded,
                                            color: accentBlue,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          "Edit Profile",
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                            fontSize: 20,
                                          ),
                                        ),
                                      ],
                                    ),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          decoration: BoxDecoration(
                                            color: primaryBg,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: cardBorder,
                                            ),
                                          ),
                                          child: TextField(
                                            controller: nameController,
                                            style: GoogleFonts.manrope(
                                              color: textPrimary,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            decoration: InputDecoration(
                                              labelText: "Name",
                                              labelStyle: GoogleFonts.manrope(
                                                color: textSecondary,
                                                fontSize: 14,
                                              ),
                                              border: InputBorder.none,
                                              contentPadding:
                                                  const EdgeInsets.all(16),
                                              prefixIcon: const Icon(
                                                Icons.person_outline,
                                                color: accentBlue,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: primaryBg,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: cardBorder,
                                            ),
                                          ),
                                          child: TextField(
                                            controller: emailController,
                                            style: GoogleFonts.manrope(
                                              color: textPrimary,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            decoration: InputDecoration(
                                              labelText: "Email",
                                              labelStyle: GoogleFonts.manrope(
                                                color: textSecondary,
                                                fontSize: 14,
                                              ),
                                              border: InputBorder.none,
                                              contentPadding:
                                                  const EdgeInsets.all(16),
                                              prefixIcon: const Icon(
                                                Icons.email_outlined,
                                                color: accentBlue,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: primaryBg,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: cardBorder,
                                            ),
                                          ),
                                          child: TextField(
                                            controller: countryController,
                                            style: GoogleFonts.manrope(
                                              color: textPrimary,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            decoration: InputDecoration(
                                              labelText: "Country",
                                              labelStyle: GoogleFonts.manrope(
                                                color: textSecondary,
                                                fontSize: 14,
                                              ),
                                              border: InputBorder.none,
                                              contentPadding:
                                                  const EdgeInsets.all(16),
                                              prefixIcon: const Icon(
                                                Icons.location_on_outlined,
                                                color: accentBlue,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: primaryBg,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: cardBorder,
                                            ),
                                          ),
                                          child: TextField(
                                            controller: languageController,
                                            style: GoogleFonts.manrope(
                                              color: textPrimary,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            decoration: InputDecoration(
                                              labelText: "Language",
                                              labelStyle: GoogleFonts.manrope(
                                                color: textSecondary,
                                                fontSize: 14,
                                              ),
                                              border: InputBorder.none,
                                              contentPadding:
                                                  const EdgeInsets.all(16),
                                              prefixIcon: const Icon(
                                                Icons.language_outlined,
                                                color: accentBlue,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        style: TextButton.styleFrom(
                                          backgroundColor: cardBorder,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          "Cancel",
                                          style: GoogleFonts.manrope(
                                            color: textPrimary,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton(
                                        onPressed: () async {
                                          await updateProfile(
                                            nameController.text,
                                            emailController.text,
                                            countryController.text,
                                            languageController.text,
                                          );
                                          Navigator.pop(context);
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: accentBlue,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          "Save",
                                          style: GoogleFonts.manrope(
                                            color: textPrimary,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                          _buildActionButton(
                            label: "Change Password",
                            icon: Icons.lock_rounded,
                            color: const Color(0xFF059669),
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (context) {
                                  final passwordController =
                                      TextEditingController();
                                  return AlertDialog(
                                    backgroundColor: secondaryBg,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: BorderSide(color: cardBorder),
                                    ),
                                    title: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF059669,
                                            ).withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.lock_rounded,
                                            color: Color(0xFF059669),
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          "Change Password",
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                            fontSize: 20,
                                          ),
                                        ),
                                      ],
                                    ),
                                    content: Container(
                                      decoration: BoxDecoration(
                                        color: primaryBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: cardBorder),
                                      ),
                                      child: TextField(
                                        controller: passwordController,
                                        obscureText: true,
                                        style: GoogleFonts.manrope(
                                          color: textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: "New Password",
                                          labelStyle: GoogleFonts.manrope(
                                            color: textSecondary,
                                            fontSize: 14,
                                          ),
                                          border: InputBorder.none,
                                          contentPadding: const EdgeInsets.all(
                                            16,
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.lock_outline,
                                            color: accentBlue,
                                          ),
                                        ),
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        style: TextButton.styleFrom(
                                          backgroundColor: cardBorder,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          "Cancel",
                                          style: GoogleFonts.manrope(
                                            color: textPrimary,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton(
                                        onPressed: () async {
                                          if (passwordController.text.length <
                                              6) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Password must be at least 6 characters',
                                                  style: GoogleFonts.manrope(
                                                    color: textPrimary,
                                                  ),
                                                ),
                                                backgroundColor: const Color(
                                                  0xFFEF4444,
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                            );
                                            return;
                                          }
                                          await changePassword(
                                            passwordController.text,
                                          );
                                          Navigator.pop(context);
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF059669,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          "Save",
                                          style: GoogleFonts.manrope(
                                            color: textPrimary,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                          // ADDED: Listening Stats Button
                          _buildActionButton(
                            label: "Listening Stats",
                            icon: Icons.bar_chart_rounded,
                            color: const Color(0xFF8B5CF6), // Purple color
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const ListeningStatsScreen(),
                                ),
                              );
                            },
                          ),
                          _buildActionButton(
                            label: "Logout",
                            icon: Icons.logout_rounded,
                            color: const Color(0xFFEF4444),
                            onPressed: logout,
                          ),
                          const SizedBox(height: 40),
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
