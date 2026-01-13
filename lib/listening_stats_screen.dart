// screens/listening_stats_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/listening_stats_service.dart';
import '../services/playlist_service.dart';
import '../services/audio_player_service.dart'; // 1. ADD THIS IMPORT

class ListeningStatsScreen extends StatefulWidget {
  const ListeningStatsScreen({super.key});

  @override
  State<ListeningStatsScreen> createState() => _ListeningStatsScreenState();
}

class _ListeningStatsScreenState extends State<ListeningStatsScreen>
    with SingleTickerProviderStateMixin {
  final ListeningStatsService _statsService = ListeningStatsService();
  final PlaylistServiceFirestore _playlistService = PlaylistServiceFirestore();

  // 2. ADD THIS
  final AudioPlayerService _audioService = AudioPlayerService();

  late TabController _tabController;
  bool _isLoading = true;

  Map<String, dynamic> _totalStats = {};
  List<Map<String, dynamic>> _thisWeekSongs = [];
  List<Map<String, dynamic>> _lastWeekTopSongs = [];
  List<Map<String, dynamic>> _topArtists = [];
  List<Map<String, dynamic>> _likedSongs = [];

  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAllStats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllStats() async {
    setState(() => _isLoading = true);

    try {
      // Load all statistics
      final totalStats = await _statsService.getTotalStats();
      final thisWeekSongs = await _statsService.getThisWeekSongs();
      final lastWeekTopSongs = await _statsService.getTopSongsForWeek(1);
      final topArtists = await _statsService.getTopArtists(limit: 20);
      final likedSongsData = await _playlistService.getLikedSongsData();

      if (mounted) {
        setState(() {
          _totalStats = totalStats;
          _thisWeekSongs = thisWeekSongs;
          _lastWeekTopSongs = lastWeekTopSongs;
          _topArtists = topArtists;
          _likedSongs = likedSongsData;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading stats: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // 3. ADD THIS: Mini Player Widget (copied from PlaylistsScreen)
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
    return Container(
      decoration: const BoxDecoration(color: primaryBg),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // 5. ADD THIS: Mini player at the bottom
        bottomNavigationBar: _audioService.currentAudio != null
            ? _buildMiniPlayer()
            : null,
        appBar: AppBar(
          backgroundColor: primaryBg,
          elevation: 0,
          title: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Listening ',
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                TextSpan(
                  text: 'Stats',
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: accentBlue,
                  ),
                ),
              ],
            ),
          ),
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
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
          actions: [
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentBlue.withOpacity(0.3)),
                ),
                child: const Icon(
                  Icons.refresh_rounded,
                  color: accentBlue,
                  size: 20,
                ),
              ),
              onPressed: _loadAllStats,
            ),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: accentBlue,
            labelColor: accentBlue,
            unselectedLabelColor: textSecondary,
            labelStyle: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'This Week'),
              Tab(text: 'Artists'),
              Tab(text: 'Favorites'),
            ],
          ),
        ),
        body: _isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(
                      color: accentBlue,
                      strokeWidth: 3,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Loading your stats...',
                      style: GoogleFonts.inter(
                        color: textSecondary,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              )
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewTab(),
                  _buildThisWeekTab(),
                  _buildArtistsTab(),
                  _buildFavoritesTab(),
                ],
              ),
      ),
    );
  }

  // Rest of the existing methods remain the same...
  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            'Your Stats at a Glance',
            Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Total Plays',
                  _totalStats['totalPlays']?.toString() ?? '0',
                  Icons.play_circle_filled_rounded,
                  Colors.purple,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildStatCard(
                  'Hours Listened',
                  _totalStats['estimatedHours']?.toString() ?? '0',
                  Icons.access_time_rounded,
                  Colors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Unique Songs',
                  _totalStats['uniqueSongs']?.toString() ?? '0',
                  Icons.music_note_rounded,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildStatCard(
                  'Artists',
                  _totalStats['uniqueArtists']?.toString() ?? '0',
                  Icons.person_rounded,
                  Colors.blue,
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),
          _buildSectionHeader('Last Week\'s Top 5', Icons.trending_up_rounded),
          const SizedBox(height: 16),

          if (_lastWeekTopSongs.isEmpty)
            _buildEmptyState(
              'No data from last week',
              Icons.calendar_today_rounded,
            )
          else
            ..._lastWeekTopSongs.take(5).map((item) {
              final song = item['song'];
              final playCount = item['playCount'];
              return _buildSongListItem(
                song,
                playCount,
                index: _lastWeekTopSongs.indexOf(item),
              );
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildThisWeekTab() {
    final sortedSongs = List<Map<String, dynamic>>.from(_thisWeekSongs);
    sortedSongs.sort(
      (a, b) => (b['playCount'] as int).compareTo(a['playCount'] as int),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('This Week', Icons.headphones_rounded),
          const SizedBox(height: 8),
          Text(
            '${sortedSongs.length} songs played this week',
            style: GoogleFonts.inter(color: textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 16),

          if (sortedSongs.isEmpty)
            _buildEmptyState(
              'No songs played this week yet',
              Icons.music_off_rounded,
            )
          else
            ...sortedSongs.map((item) {
              final song = item['song'];
              final playCount = item['playCount'];
              return _buildSongListItem(
                song,
                playCount,
                index: sortedSongs.indexOf(item),
              );
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildArtistsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Your Top Artists', Icons.star_rounded),
          const SizedBox(height: 8),
          Text(
            'Based on all-time listening',
            style: GoogleFonts.inter(color: textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 16),

          if (_topArtists.isEmpty)
            _buildEmptyState('No artist data yet', Icons.people_outline_rounded)
          else
            ..._topArtists.map((artist) {
              final index = _topArtists.indexOf(artist);
              return _buildArtistListItem(
                artist['artist'],
                artist['playCount'],
                artist['songCount'],
                index,
              );
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildFavoritesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Your Liked Songs', Icons.favorite_rounded),
          const SizedBox(height: 8),
          Text(
            '${_likedSongs.length} songs in your favorites',
            style: GoogleFonts.inter(color: textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 16),

          if (_likedSongs.isEmpty)
            _buildEmptyState(
              'No liked songs yet',
              Icons.favorite_border_rounded,
            )
          else
            ..._likedSongs.map((song) {
              return _buildFavoriteSongItem(song);
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: accentBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accentBlue.withOpacity(0.3)),
          ),
          child: Icon(icon, color: accentBlue, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.inter(
              color: textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: GoogleFonts.inter(
              color: textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              color: textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSongListItem(
    Map<String, dynamic> song,
    int playCount, {
    required int index,
  }) {
    final topColors = [Colors.amber, Colors.grey[400]!, Colors.orange[800]!];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: index < 3 ? topColors[index].withOpacity(0.1) : cardBorder,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: GoogleFonts.inter(
                  color: index < 3 ? topColors[index] : textSecondary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song['title'] ?? 'Unknown',
                  style: GoogleFonts.inter(
                    color: textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  song['artist'] ?? 'Unknown Artist',
                  style: GoogleFonts.inter(color: textSecondary, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: accentBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accentBlue.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.play_arrow_rounded,
                  color: accentBlue,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  '$playCount',
                  style: GoogleFonts.inter(
                    color: accentBlue,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArtistListItem(
    String artist,
    int playCount,
    int songCount,
    int index,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: accentBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: accentBlue.withOpacity(0.3)),
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: GoogleFonts.inter(
                  color: accentBlue,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  artist,
                  style: GoogleFonts.inter(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.play_arrow_rounded,
                      color: textSecondary,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$playCount plays',
                      style: GoogleFonts.inter(
                        color: textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(
                      Icons.music_note_rounded,
                      color: textSecondary,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$songCount songs',
                      style: GoogleFonts.inter(
                        color: textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFavoriteSongItem(Map<String, dynamic> song) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: cardBorder,
              borderRadius: BorderRadius.circular(8),
            ),
            child: song['image'] != null && song['image'].toString().isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      song['image'],
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.music_note_rounded,
                          color: textSecondary,
                        );
                      },
                    ),
                  )
                : const Icon(Icons.music_note_rounded, color: textSecondary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song['title'] ?? 'Unknown',
                  style: GoogleFonts.inter(
                    color: textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  song['artist'] ?? 'Unknown Artist',
                  style: GoogleFonts.inter(color: textSecondary, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.favorite, color: Colors.red, size: 20),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(48),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBorder.withOpacity(0.5),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Icon(icon, color: textSecondary, size: 48),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.inter(color: textSecondary, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
