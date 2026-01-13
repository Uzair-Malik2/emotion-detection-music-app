import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/playlist_model.dart';
import '../services/playlist_service.dart';
import '../services/audio_player_service.dart'; // 1. ADD THIS IMPORT
import 'full_screen_player.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final Playlist playlist;
  final PlaylistServiceFirestore playlistService;

  const PlaylistDetailScreen({
    Key? key,
    required this.playlist,
    required this.playlistService,
  }) : super(key: key);

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  // _playlist is initialized immediately in initState and updated later.
  late Playlist _playlist;
  final AudioPlayer _player = AudioPlayer();
  int _currentIndex = -1;
  bool _isPlaying = false;

  // 2. ADD THIS
  final AudioPlayerService _audioService = AudioPlayerService();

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
    // Using a slightly more aggressive multiplier for smallest screens
    return size * (width / 390);
  }

  @override
  void initState() {
    super.initState();
    _playlist = widget.playlist; // Initialize with widget.playlist immediately
    _loadUpdatedPlaylist();
  }

  /// Reload updated playlist from storage to avoid stale data
  Future<void> _loadUpdatedPlaylist() async {
    final refreshed = await widget.playlistService.getPlaylistById(
      widget.playlist.id,
    );
    if (mounted) {
      setState(() {
        _playlist = refreshed ?? widget.playlist;
      });
    }
  }

  /// Remove Song (instant + persistent)
  Future<void> _removeSong(String songId) async {
    await widget.playlistService.removeSong(_playlist.id, songId);
    await _loadUpdatedPlaylist();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ Song removed',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  /// Play Song in FullScreenPlayer
  Future<void> _playSong(int index) async {
    final song = _playlist.songs[index];

    // 🔧 DEBUG: Print the entire song object to see what's saved
    print("🎵 Song data: $song");
    print("🔑 Available keys: ${song.keys.toList()}");

    // Try multiple possible audio URL keys
    final String? url =
        song['audio'] ??
        song['audiodownload'] ??
        song['audio_url'] ??
        song['url'] ??
        song['stream'] ??
        song['shareurl'];

    print("🎧 Extracted URL: $url");

    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "⚠ Unable to play: No audio URL saved",
                style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                "Keys found: ${song.keys.toList()}",
                style: GoogleFonts.manrope(fontSize: 11),
              ),
            ],
          ),
          duration: const Duration(seconds: 5),
          backgroundColor: Colors.red[800],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
      return;
    }

    try {
      // Use AudioPlayerService to play song
      await _audioService.playSong(
        audioUrl: url,
        title: song['title'] ?? song['name'] ?? "Unknown",
        artist: song['artist'] ?? song['artist_name'] ?? "Unknown Artist",
        image: song['image'] ?? song['album_image'] ?? "",
        songId:
            song['id']?.toString() ??
            '${DateTime.now().millisecondsSinceEpoch}',
      );

      setState(() {
        _currentIndex = index;
        _isPlaying = true;
      });

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FullScreenPlayer(
            player: _audioService.player, // Use shared player
            title: song['title'] ?? song['name'] ?? "Unknown",
            artist: song['artist'] ?? song['artist_name'] ?? "Unknown Artist",
            image: song['image'] ?? song['album_image'] ?? "",
            isPlaying: true,
            lyrics: song['lyrics'] ?? "",
            songData: song,
            onPlayPause: (playing) {
              if (mounted) {
                setState(() => _isPlaying = playing);
              }
            },
          ),
        ),
      );
    } catch (e) {
      print("❌ Playback error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Error playing audio: $e",
              style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
            ),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red[700],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  // 3. ADD THIS: Mini Player Widget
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

  // 4. ADD THIS: Placeholder art for mini player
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
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 400;

    // 🚩 FIX: Removed the illegal syntax check `if (!::_playlist.isInitialized)` (original lines 211-214)
    // The variable `_playlist` is already initialized in `initState`.

    if (_playlist.songs.isEmpty) {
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
            title: Text(
              _playlist.name,
              style: GoogleFonts.poppins(
                color: textPrimary,
                fontSize: responsiveText(context, 20),
                fontWeight: FontWeight.w700,
              ),
            ),
            backgroundColor: Colors.transparent,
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
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: secondaryBg,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: cardBorder, width: 2),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: accentBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: const Icon(
                        Icons.music_note_outlined,
                        color: accentBlue,
                        size: 64,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'No songs yet',
                    style: GoogleFonts.poppins(
                      color: textPrimary,
                      fontSize: responsiveText(context, 28),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Add songs from the search screen\nto build your playlist',
                    style: GoogleFonts.manrope(
                      color: textSecondary,
                      fontSize: responsiveText(context, 16),
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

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
            : null, // 5. ADD THIS
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // App Bar with Playlist Header
            SliverAppBar(
              expandedHeight: 280,
              pinned: true,
              backgroundColor: Colors.transparent,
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
                onPressed: () => Navigator.pop(context),
              ),
              flexibleSpace: FlexibleSpaceBar(
                // FIX 1: Ensure the FlexibleSpaceBar's background is correctly constrained
                background: _buildPlaylistHeader(isSmallScreen, 280),
              ),
            ),

            // Stats Section
            SliverToBoxAdapter(
              child: Padding(
                // Reduced vertical padding for small screens to conserve space
                padding: EdgeInsets.all(isSmallScreen ? 12.0 : 24.0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accentBlue.withOpacity(0.1),
                        accentBlue.withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accentBlue.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem(
                        icon: Icons.music_note,
                        label: 'Songs',
                        value: '${_playlist.songs.length}',
                      ),
                      Container(height: 40, width: 1, color: cardBorder),
                      _buildStatItem(
                        icon: Icons.access_time,
                        label: 'Duration',
                        value: _calculateTotalDuration(),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Section Header
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isSmallScreen ? 16.0 : 24.0,
                  0,
                  isSmallScreen ? 16.0 : 24.0,
                  16,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accentBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: accentBlue.withOpacity(0.3)),
                      ),
                      child: const Icon(
                        Icons.queue_music_rounded,
                        color: accentBlue,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Tracks',
                      style: GoogleFonts.poppins(
                        color: textPrimary,
                        fontSize: responsiveText(context, 22),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: accentBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: accentBlue.withOpacity(0.3)),
                      ),
                      child: Text(
                        '${_playlist.songs.length}',
                        style: GoogleFonts.manrope(
                          color: accentBlue,
                          fontSize: responsiveText(context, 12),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Songs List
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: isSmallScreen ? 16.0 : 24.0,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final song = _playlist.songs[index];
                  final isCurrentSong = _currentIndex == index && _isPlaying;
                  return _buildSongTile(
                    song,
                    index,
                    isCurrentSong,
                    isSmallScreen,
                  );
                }, childCount: _playlist.songs.length),
              ),
            ),

            // Add padding to the bottom to ensure the last song tile is visible above any persistent player or system bars
            const SliverToBoxAdapter(
              child: SizedBox(height: 24 + 60),
            ), // Extra height for bottom controls/safe area
          ],
        ),
      ),
    );
  }

  Widget _buildPlaylistHeader(bool isSmallScreen, double height) {
    final hasImage =
        _playlist.songs.isNotEmpty &&
        _playlist.songs.first['image']?.toString().isNotEmpty == true;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryBg, secondaryBg],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        // FIX 2: Removed fixed height here, let the FlexibleSpaceBar handle it.
        child: Container(
          // height: height, <-- REMOVED: Rely on parent FlexibleSpaceBar/SliverAppBar
          padding: const EdgeInsets.fromLTRB(16, 60, 16, 20),
          child: Column(
            // FIX 3: Ensure content aligns to the bottom, pushing up to the top.
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Playlist Cover Art
              Container(
                width: isSmallScreen
                    ? 110
                    : 140, // Slightly reduced size on small screen
                height: isSmallScreen
                    ? 110
                    : 140, // Slightly reduced size on small screen
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: accentBlue.withOpacity(0.3),
                      blurRadius: 20,
                      spreadRadius: 2,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: hasImage
                      ? Image.network(
                          _playlist.songs.first['image'],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _buildPlaceholderArt();
                          },
                        )
                      : _buildPlaceholderArt(),
                ),
              ),

              const SizedBox(
                height: 12,
              ), // Reduced spacing further on small screen
              // Playlist Name
              Text(
                _playlist.name,
                style: GoogleFonts.poppins(
                  color: textPrimary,
                  fontSize: responsiveText(context, 22), // Smaller font
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 8), // Reduced spacing
              // Play All Button
              ElevatedButton.icon(
                onPressed: () {
                  if (_playlist.songs.isNotEmpty) {
                    _playSong(0);
                  }
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(
                  'Play All',
                  style: GoogleFonts.manrope(
                    fontSize: 13, // Smaller font
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentBlue,
                  foregroundColor: textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18, // Reduced padding
                    vertical: 8, // Reduced padding
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12), // Smaller radius
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      children: [
        Icon(icon, color: accentBlue, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.manrope(
            color: textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSongTile(
    Map<String, dynamic> song,
    int index,
    bool isCurrentSong,
    bool isSmallScreen,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isCurrentSong ? accentBlue.withOpacity(0.1) : secondaryBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrentSong ? accentBlue.withOpacity(0.5) : cardBorder,
          width: isCurrentSong ? 2 : 1,
        ),
        boxShadow: isCurrentSong
            ? [
                BoxShadow(
                  color: accentBlue.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _playSong(index),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Track Number / Playing Indicator
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isCurrentSong
                        ? accentBlue
                        : cardBorder.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: isCurrentSong
                        ? const Icon(
                            Icons.graphic_eq_rounded,
                            color: textPrimary,
                            size: 16,
                          )
                        : Text(
                            '${index + 1}',
                            style: GoogleFonts.manrope(
                              color: textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),

                const SizedBox(width: 12),

                // Album Art
                Container(
                  width: isSmallScreen ? 48 : 56,
                  height: isSmallScreen ? 48 : 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cardBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child:
                        (song['image'] ?? song['album_image'] ?? "").isNotEmpty
                        ? Image.network(
                            song['image'] ?? song['album_image'],
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildMiniPlaceholder();
                            },
                          )
                        : _buildMiniPlaceholder(),
                  ),
                ),

                const SizedBox(width: 12),

                // Song Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song['title'] ?? song['name'] ?? "Unknown Song",
                        style: GoogleFonts.manrope(
                          color: isCurrentSong ? accentBlue : textPrimary,
                          fontSize: responsiveText(context, 14),
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        song['artist'] ??
                            song['artist_name'] ??
                            "Unknown Artist",
                        style: GoogleFonts.manrope(
                          color: textSecondary,
                          fontSize: responsiveText(context, 12),
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Actions
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Play Button
                    Container(
                      decoration: BoxDecoration(
                        color: isCurrentSong
                            ? accentBlue
                            : accentBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: accentBlue.withOpacity(0.3)),
                      ),
                      child: IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: const EdgeInsets.all(8),
                        icon: Icon(
                          isCurrentSong
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: isCurrentSong ? textPrimary : accentBlue,
                          size: 20,
                        ),
                        onPressed: () => _playSong(index),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Delete Button
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                      ),
                      child: IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: const EdgeInsets.all(8),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                          size: 18,
                        ),
                        onPressed: () => _confirmDelete(song),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholderArt() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentBlue.withOpacity(0.8), accentBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.library_music, color: textPrimary, size: 64),
      ),
    );
  }

  Widget _buildMiniPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentBlue.withOpacity(0.8), accentBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.music_note_rounded, color: textPrimary, size: 24),
      ),
    );
  }

  String _calculateTotalDuration() {
    // Estimate: avg song is 3:30
    final minutes = (_playlist.songs.length * 3.5).round();
    if (minutes < 60) {
      return '~$minutes min';
    } else {
      final hours = minutes ~/ 60;
      final mins = minutes % 60;
      return '~${hours}h ${mins}m';
    }
  }

  Future<void> _confirmDelete(Map<String, dynamic> song) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: secondaryBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cardBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: const Icon(
                Icons.warning_rounded,
                color: Colors.red,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Remove Song?',
              style: GoogleFonts.poppins(
                color: textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: Text(
          'Remove "${song['title'] ?? song['name'] ?? 'this song'}" from playlist?',
          style: GoogleFonts.manrope(
            color: textSecondary,
            fontSize: 14,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              backgroundColor: cardBorder,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Cancel',
              style: GoogleFonts.manrope(
                color: textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Remove',
              style: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed ?? false) {
      _removeSong(song['id'].toString());
    }
  }
}
