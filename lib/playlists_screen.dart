import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/playlist_service.dart'; // Ensure this file exists
import '../models/playlist_model.dart'; // Ensure this file exists and contains the Playlist class
import 'playlist_detail_screen.dart'; // Ensure this file exists
import '../services/audio_player_service.dart'; // 1. ADD THIS IMPORT

class PlaylistsScreen extends StatefulWidget {
  final PlaylistServiceFirestore playlistService;

  const PlaylistsScreen({super.key, required this.playlistService});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  late Future<List<Playlist>> playlistsFuture;

  // 2. ADD THIS
  final AudioPlayerService _audioService = AudioPlayerService();

  // Color scheme matching your app
  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  // Add responsive text method from HomeScreen
  double responsiveText(BuildContext context, double size) {
    final width = MediaQuery.of(context).size.width;
    // Assuming a base screen width of 390 for scaling
    return size * (width / 390);
  }

  @override
  void initState() {
    super.initState();
    playlistsFuture = widget.playlistService.getPlaylists();
  }

  void _refresh() {
    setState(() {
      playlistsFuture = widget.playlistService.getPlaylists();
    });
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

  // --- Utility Methods: Dialogs and Helpers ---

  void _createPlaylist() {
    final nameController = TextEditingController();

    showDialog(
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
                color: accentBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accentBlue.withOpacity(0.3)),
              ),
              child: const Icon(
                Icons.playlist_add,
                color: accentBlue,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Create Playlist',
              style: GoogleFonts.poppins(
                color: textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: TextField(
          controller: nameController,
          autofocus: true,
          style: GoogleFonts.manrope(color: textPrimary, fontSize: 16),
          decoration: InputDecoration(
            hintText: 'Enter playlist name',
            hintStyle: GoogleFonts.manrope(color: textSecondary),
            filled: true,
            fillColor: primaryBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: cardBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: cardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: accentBlue, width: 2),
            ),
            prefixIcon: const Icon(Icons.music_note, color: accentBlue),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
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
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                await widget.playlistService.addPlaylist(nameController.text);
                if (mounted) Navigator.pop(context);
                _refresh();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Playlist created!',
                        style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
                      ),
                      backgroundColor: Colors.green,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: accentBlue,
              foregroundColor: textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Create',
              style: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePlaylist(Playlist playlist) async {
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
              'Delete Playlist?',
              style: GoogleFonts.poppins(
                color: textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${playlist.name}"? This action cannot be undone.',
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
              'Delete',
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
      // Use PlaylistServiceFirestore's deletePlaylist method
      await widget.playlistService.deletePlaylist(playlist.id);

      // Refresh UI
      _refresh();

      // Show confirmation
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✓ Playlist deleted',
              style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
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
  }

  // --- Widget Builders ---

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      children: [
        Icon(icon, color: accentBlue, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: textPrimary,
            fontSize: 24,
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

  Widget _buildPlaceholderCover(bool isSmallScreen) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentBlue.withOpacity(0.8), accentBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.library_music,
          color: textPrimary,
          size: isSmallScreen ? 28 : 32,
        ),
      ),
    );
  }

  Widget _buildPlaylistCard(Playlist playlist, bool isSmallScreen) {
    // Assuming Playlist model has a 'songs' property which is a list of maps,
    // and each map contains an 'image' key with a URL string.
    final hasImage =
        playlist.songs.isNotEmpty &&
        playlist.songs.first['image']?.toString().isNotEmpty == true;

    return GestureDetector(
      onTap: () async {
        // Fetch the latest playlist data before navigating
        final updatedPlaylist = await widget.playlistService.getPlaylistById(
          playlist.id,
        );
        if (updatedPlaylist != null && mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PlaylistDetailScreen(
                playlist: updatedPlaylist,
                playlistService: widget.playlistService,
              ),
            ),
          );
          // Refresh the playlist list after returning from the detail screen
          _refresh();
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: secondaryBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Playlist Cover
                  Container(
                    width: isSmallScreen ? 60 : 70,
                    height: isSmallScreen ? 60 : 70,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cardBorder),
                      gradient: hasImage
                          ? null
                          : LinearGradient(
                              colors: [accentBlue.withOpacity(0.8), accentBlue],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: hasImage
                          ? Image.network(
                              playlist.songs.first['image'],
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildPlaceholderCover(isSmallScreen);
                              },
                            )
                          : _buildPlaceholderCover(isSmallScreen),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Playlist Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          playlist.name,
                          style: GoogleFonts.poppins(
                            color: textPrimary,
                            fontSize: responsiveText(context, 16),
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accentBlue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: accentBlue.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.music_note,
                                    color: accentBlue,
                                    size: isSmallScreen ? 12 : 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${playlist.songs.length} songs',
                                    style: GoogleFonts.manrope(
                                      color: accentBlue,
                                      fontSize: responsiveText(context, 11),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Action Icon (Play Button)
                  Container(
                    decoration: BoxDecoration(
                      color: accentBlue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: accentBlue.withOpacity(0.3)),
                    ),
                    child: IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      padding: const EdgeInsets.all(10),
                      icon: const Icon(
                        Icons.play_arrow_rounded,
                        color: accentBlue,
                        size: 24,
                      ),
                      onPressed: () async {
                        // Logic to navigate to Playlist Detail Screen
                        final updatedPlaylist = await widget.playlistService
                            .getPlaylistById(playlist.id);
                        if (updatedPlaylist != null && mounted) {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PlaylistDetailScreen(
                                playlist: updatedPlaylist,
                                playlistService: widget.playlistService,
                              ),
                            ),
                          );
                          _refresh();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Delete Button
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  padding: const EdgeInsets.all(6),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 18,
                  ),
                  onPressed: () => _deletePlaylist(playlist),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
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
                    child: Icon(
                      Icons.playlist_add,
                      color: accentBlue,
                      size: 64,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'No playlists yet',
                  style: GoogleFonts.poppins(
                    color: textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Create your first playlist and start\norganizing your favorite music!',
                  style: GoogleFonts.manrope(
                    color: textSecondary,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: _createPlaylist,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(
                    'Create Playlist',
                    style: GoogleFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentBlue,
                    foregroundColor: textPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Main Build Method ---

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 400;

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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'My ',
                  style: GoogleFonts.poppins(
                    fontSize: responsiveText(context, 28),
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                TextSpan(
                  text: 'Library',
                  style: GoogleFonts.poppins(
                    fontSize: responsiveText(context, 28),
                    fontWeight: FontWeight.w800,
                    color: accentBlue,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [accentBlue, Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: accentBlue.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.add_rounded,
                  color: textPrimary,
                  size: 24,
                ),
                onPressed: _createPlaylist,
                tooltip: 'Create Playlist',
              ),
            ),
          ],
        ),
        body: FutureBuilder<List<Playlist>>(
          future: playlistsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done ||
                !snapshot.hasData) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(
                      color: accentBlue,
                      strokeWidth: 3,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Loading your playlists...',
                      style: GoogleFonts.manrope(
                        color: textSecondary,
                        fontSize: responsiveText(context, 16),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }

            final playlists = snapshot.data!;

            if (playlists.isEmpty) {
              return _buildEmptyState();
            }

            return RefreshIndicator(
              onRefresh: () async {
                _refresh();
                // Adding a small delay just for visual effect on refresh
                await Future.delayed(const Duration(milliseconds: 500));
              },
              color: accentBlue,
              backgroundColor: secondaryBg,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // Stats Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(isSmallScreen ? 16.0 : 24.0),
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
                          border: Border.all(
                            color: accentBlue.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatItem(
                              icon: Icons.playlist_play,
                              label: 'Playlists',
                              value: '${playlists.length}',
                            ),
                            Container(height: 40, width: 1, color: cardBorder),
                            _buildStatItem(
                              icon: Icons.music_note,
                              label: 'Total Songs',
                              value:
                                  '${playlists.fold<int>(0, (sum, p) => sum + p.songs.length)}',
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
                              border: Border.all(
                                color: accentBlue.withOpacity(0.3),
                              ),
                            ),
                            child: const Icon(
                              Icons.folder_special,
                              color: accentBlue,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Your Playlists',
                            style: GoogleFonts.poppins(
                              color: textPrimary,
                              fontSize: responsiveText(context, 22),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Playlist Grid
                  SliverPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 16.0 : 24.0,
                    ),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isSmallScreen ? 1 : 2,
                        // Adjusted aspect ratio for better look on different screens
                        childAspectRatio: isSmallScreen ? 3.5 : 3,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final playlist = playlists[index];
                        return _buildPlaylistCard(playlist, isSmallScreen);
                      }, childCount: playlists.length),
                    ),
                  ),

                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
