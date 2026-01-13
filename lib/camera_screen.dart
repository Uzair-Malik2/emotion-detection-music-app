import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:camera/camera.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'dart:convert';
import 'dart:io';
import 'package:google_fonts/google_fonts.dart';
import '../services/audio_player_service.dart'; // ADD THIS IMPORT

import 'music_screen.dart';
import '_HomeScreenState.dart';
import 'login_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _isAnalyzing = false;

  // ADD THIS
  final AudioPlayerService _audioService = AudioPlayerService();

  // API Configuration - UPDATED to use new endpoint
  static const String API_BASE_URL = 'http://localhost:3000';

  // Color scheme
  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  // Add responsive text method from HomeScreen
  double responsiveText(BuildContext context, double size) {
    final width = MediaQuery.of(context).size.width;
    return size * (width / 390);
  }

  // User data variables
  User? user = FirebaseAuth.instance.currentUser;
  String? userName;
  String? userEmail;
  bool isLoadingUserData = true;

  CameraController? _cameraController;
  Future<void>? _initializeControllerFuture;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _setupCamera();
    _loadUserData();
  }

  Future<void> _setupCamera() async {
    final cameras = await availableCameras();
    final firstCamera = cameras.first;

    _cameraController = CameraController(firstCamera, ResolutionPreset.medium);
    _initializeControllerFuture = _cameraController!.initialize();
    if (mounted) setState(() {});
  }

  Future<void> _loadUserData() async {
    if (user != null) {
      try {
        userName = user!.displayName ?? "User";
        userEmail = user!.email ?? "user@example.com";

        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection("users")
            .doc(user!.uid)
            .get();

        if (userDoc.exists) {
          setState(() {
            userName = userDoc["name"] ?? userName;
            userEmail = userDoc["email"] ?? userEmail;
          });
        }
      } catch (e) {
        debugPrint("Error loading user data: $e");
      }
    }
    setState(() {
      isLoadingUserData = false;
    });
  }

  /// NEW METHOD: Predict emotion AND age with music recommendations
  Future<Map<String, dynamic>> _predictEmotionAndAge(XFile imageFile) async {
    try {
      debugPrint("🔍 Calling emotion + age prediction API...");

      var uri = Uri.parse('$API_BASE_URL/predict-with-recommendations');
      var request = http.MultipartRequest('POST', uri);

      final bytes = await imageFile.readAsBytes();

      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          bytes,
          filename: 'emotion_image.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      request.headers.addAll({'Content-Type': 'multipart/form-data'});

      var response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('API request timeout');
        },
      );

      var responseBody = await response.stream.bytesToString();
      debugPrint("📡 API Response Status: ${response.statusCode}");
      debugPrint("📡 API Response Body: $responseBody");

      if (response.statusCode == 200) {
        var jsonResponse = json.decode(responseBody);

        debugPrint("✅ JSON Decoded Successfully");
        debugPrint("✅ Status: ${jsonResponse['status']}");
        debugPrint("✅ Emotion: ${jsonResponse['emotion']}");
        debugPrint("✅ Age Category: ${jsonResponse['age_category']}");
        debugPrint("✅ Is Child: ${jsonResponse['is_child']}");
        debugPrint(
          "✅ Recommendations count: ${jsonResponse['music_recommendations']?.length ?? 0}",
        );

        if (jsonResponse['status'] == 'success' ||
            jsonResponse['status'] == 'partial_success') {
          String emotion = jsonResponse['emotion'] ?? 'Neutral';
          double emotionConfidence = (jsonResponse['emotion_confidence'] ?? 0.0)
              .toDouble();
          String ageCategory = jsonResponse['age_category'] ?? 'Adult';
          bool isChild = jsonResponse['is_child'] ?? false;
          List<dynamic> recommendations =
              jsonResponse['music_recommendations'] ?? [];

          return {
            'emotion': emotion,
            'emotion_confidence': emotionConfidence,
            'age_category': ageCategory,
            'is_child': isChild,
            'music_recommendations': recommendations,
            'status': 'success',
          };
        } else {
          debugPrint("❌ API Error: ${jsonResponse['error']}");
          return {
            'emotion': 'Neutral',
            'is_child': false,
            'age_category': 'Adult',
            'music_recommendations': [],
            'status': 'error',
            'error': jsonResponse['error'],
          };
        }
      } else {
        debugPrint("❌ HTTP Error: ${response.statusCode}");
        return {
          'emotion': 'Neutral',
          'is_child': false,
          'age_category': 'Adult',
          'music_recommendations': [],
          'status': 'error',
          'error': 'HTTP ${response.statusCode}',
        };
      }
    } catch (e, stackTrace) {
      debugPrint("💥 Prediction error: $e");
      debugPrint("💥 Stack trace: $stackTrace");
      return {
        'emotion': 'Neutral',
        'is_child': false,
        'age_category': 'Adult',
        'music_recommendations': [],
        'status': 'error',
        'error': e.toString(),
      };
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  // ADD THIS: Mini Player Widget for CameraScreen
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
                MaterialPageRoute(builder: (_) => const HomeScreen()),
              );
            },
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accentBlue.withOpacity(0.2),
                      accentBlue.withOpacity(0.1),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentBlue.withOpacity(0.3)),
                ),
                child: const Icon(
                  Icons.psychology_rounded,
                  color: accentBlue,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF60A5FA), Color(0xFF3B82F6)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ).createShader(bounds),
                child: Text(
                  'Mood Detection',
                  style: GoogleFonts.poppins(
                    fontSize: responsiveText(context, 20),
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          ),
          centerTitle: true,
          actions: const [
            SizedBox(width: 56), // Balance the back button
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
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Enhanced Camera Preview
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                return Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accentBlue.withOpacity(
                          0.2 + (_pulseController.value * 0.3),
                        ),
                        accentBlue.withOpacity(
                          0.1 + (_pulseController.value * 0.2),
                        ),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accentBlue.withOpacity(
                          0.3 + (_pulseController.value * 0.2),
                        ),
                        blurRadius: 30,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: _cameraController == null
                          ? Container(
                              decoration: BoxDecoration(color: secondaryBg),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  color: accentBlue,
                                  strokeWidth: 3,
                                ),
                              ),
                            )
                          : FutureBuilder<void>(
                              future: _initializeControllerFuture,
                              builder: (context, snapshot) {
                                if (snapshot.connectionState ==
                                    ConnectionState.done) {
                                  return CameraPreview(_cameraController!);
                                } else {
                                  return Container(
                                    decoration: BoxDecoration(
                                      color: secondaryBg,
                                    ),
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        color: accentBlue,
                                        strokeWidth: 3,
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                    ),
                  ),
                );
              },
            ).animate().scale(delay: 200.ms, duration: 500.ms),

            const SizedBox(height: 48),

            // Instruction Card - UPDATED
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [secondaryBg, secondaryBg.withOpacity(0.8)],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cardBorder, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accentBlue.withOpacity(0.2),
                          accentBlue.withOpacity(0.1),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accentBlue.withOpacity(0.3)),
                    ),
                    child: const Icon(
                      Icons.face_rounded,
                      color: accentBlue,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Detection',
                          style: GoogleFonts.poppins(
                            color: textPrimary,
                            fontSize: responsiveText(context, 16),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Detects emotion & age for perfect songs',
                          style: GoogleFonts.manrope(
                            color: textSecondary,
                            fontSize: responsiveText(context, 14),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.2, delay: 400.ms),

            const SizedBox(height: 48),

            // Capture Button - UPDATED
            Container(
              width: double.infinity,
              height: 64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [accentBlue, Color(0xFF8B5CF6)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: accentBlue.withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _isAnalyzing
                    ? null
                    : () async {
                        try {
                          await _initializeControllerFuture;
                          setState(() => _isAnalyzing = true);

                          final XFile imageFile = await _cameraController!
                              .takePicture();
                          debugPrint("📸 Picture taken: ${imageFile.path}");

                          // NEW: Call combined prediction API
                          Map<String, dynamic> predictionResult =
                              await _predictEmotionAndAge(imageFile);

                          if (predictionResult['status'] == 'success') {
                            String emotion = predictionResult['emotion'];
                            bool isChild = predictionResult['is_child'];
                            String ageCategory =
                                predictionResult['age_category'];
                            List<dynamic> recommendations =
                                predictionResult['music_recommendations'] ?? [];

                            if (mounted) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => MusicScreen(
                                    emotion: emotion,
                                    isChild: isChild,
                                    ageCategory: ageCategory,
                                    apiRecommendations: recommendations,
                                  ),
                                ),
                              ).then(
                                (_) => setState(() => _isAnalyzing = false),
                              );
                            }
                          } else {
                            // Error handling - show snackbar
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Detection failed. Using default recommendations.',
                                    style: GoogleFonts.manrope(
                                      color: textPrimary,
                                    ),
                                  ),
                                  backgroundColor: Colors.orange,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );

                              // Navigate with defaults
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => MusicScreen(
                                    emotion:
                                        predictionResult['emotion'] ??
                                        'Neutral',
                                    isChild: false,
                                    ageCategory: 'Adult',
                                    apiRecommendations: [],
                                  ),
                                ),
                              ).then(
                                (_) => setState(() => _isAnalyzing = false),
                              );
                            }
                          }
                        } catch (e) {
                          debugPrint("❌ Error: $e");
                          setState(() => _isAnalyzing = false);

                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Error: $e',
                                  style: GoogleFonts.manrope(
                                    color: textPrimary,
                                  ),
                                ),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            );
                          }
                        }
                      },
                child: _isAnalyzing
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: textPrimary,
                              strokeWidth: 2.5,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Text(
                            'ANALYZING...',
                            style: GoogleFonts.poppins(
                              fontSize: responsiveText(context, 16),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: textPrimary.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              color: textPrimary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Text(
                            'CAPTURE & ANALYZE',
                            style: GoogleFonts.poppins(
                              fontSize: responsiveText(context, 16),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
              ),
            ).animate().scale(delay: 600.ms, duration: 400.ms),
          ],
        ),
      ),
    );
  }
}
