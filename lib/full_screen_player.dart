import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/playlist_service.dart';
import '../services/listening_stats_service.dart';

class FullScreenPlayer extends StatefulWidget {
  final AudioPlayer player;
  final String? title;
  final String? artist;
  final String? image;
  final bool isPlaying;
  final Function(bool) onPlayPause;
  final String? lyrics;
  final Map<String, dynamic>? songData;
  final Function()? onNext;
  final Function()? onPrevious;
  final bool hasNext;
  final bool hasPrevious;

  const FullScreenPlayer({
    Key? key,
    required this.player,
    required this.title,
    required this.artist,
    required this.image,
    required this.isPlaying,
    required this.onPlayPause,
    this.lyrics,
    this.songData,
    this.onNext,
    this.onPrevious,
    this.hasNext = false,
    this.hasPrevious = false,
  }) : super(key: key);

  @override
  State<FullScreenPlayer> createState() => _FullScreenPlayerState();
}

class _FullScreenPlayerState extends State<FullScreenPlayer> {
  late bool _isPlaying;
  bool _isLiked = false;
  bool _isDisliked = false;
  final PlaylistServiceFirestore _playlistService = PlaylistServiceFirestore();
  final ListeningStatsService _statsService = ListeningStatsService();

  // Seek control variables
  bool _isSeeking = false;
  double _currentSeekPosition = 0.0;
  Duration? _currentPosition;

  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  @override
  void initState() {
    super.initState();
    _isPlaying = widget.isPlaying;
    _checkIfLiked();
    _recordPlay();
  }

  Future<void> _recordPlay() async {
    if (widget.songData != null) {
      await _statsService.recordSongPlay(widget.songData!);
    }
  }

  Future<void> _checkIfLiked() async {
    if (widget.songData != null) {
      final songId = widget.songData!['id']?.toString() ?? '';
      if (songId.isNotEmpty) {
        final isLiked = await _playlistService.isSongLiked(songId);
        final isDisliked = await _playlistService.isSongDisliked(songId);
        if (mounted) {
          setState(() {
            _isLiked = isLiked;
            _isDisliked = isDisliked;
          });
        }
      }
    }
  }

  // Seek methods
  void _startSeeking(double value, Duration totalDuration) {
    setState(() {
      _isSeeking = true;
      _currentSeekPosition = value;
    });
  }

  void _updateSeeking(double value, Duration totalDuration) {
    setState(() {
      _currentSeekPosition = value;
    });
  }

  void _endSeeking(double value, Duration totalDuration) {
    final newPosition = Duration(
      milliseconds: (value * totalDuration.inMilliseconds).toInt(),
    );
    widget.player.seek(newPosition);
    setState(() {
      _isSeeking = false;
      _currentPosition = newPosition;
    });
  }

  // Skip forward/backward methods
  void _skipForward() {
    final currentPosition = _currentPosition ?? Duration.zero;
    final newPosition = currentPosition + const Duration(seconds: 10);
    final totalDuration = widget.player.duration ?? const Duration(seconds: 1);

    if (newPosition < totalDuration) {
      widget.player.seek(newPosition);
    } else {
      widget.player.seek(totalDuration - const Duration(milliseconds: 100));
    }
  }

  void _skipBackward() {
    final currentPosition = _currentPosition ?? Duration.zero;
    final newPosition = currentPosition - const Duration(seconds: 10);

    if (newPosition > Duration.zero) {
      widget.player.seek(newPosition);
    } else {
      widget.player.seek(Duration.zero);
    }
  }

  Future<void> _toggleLike() async {
    if (widget.songData == null) {
      _showSnackBar('⚠️ Cannot like: Song data not available', Colors.red);
      return;
    }

    final songId = widget.songData!['id']?.toString() ?? '';
    if (_isLiked) {
      await _playlistService.unlikeSong(songId);
      if (mounted) {
        setState(() {
          _isLiked = false;
          _isDisliked = false;
        });
        _showSnackBar(
          'Removed from Liked Songs',
          Colors.grey[800]!,
          icon: Icons.heart_broken,
        );
      }
    } else {
      await _playlistService.likeSong(widget.songData!);
      if (mounted) {
        setState(() {
          _isLiked = true;
          _isDisliked = false;
        });
        _showSnackBar(
          'Added to Liked Songs ❤️',
          Colors.green,
          icon: Icons.favorite,
        );
      }
    }
  }

  Future<void> _toggleDislike() async {
    if (widget.songData == null) {
      _showSnackBar('⚠️ Cannot dislike: Song data not available', Colors.red);
      return;
    }

    final songId = widget.songData!['id']?.toString() ?? '';

    if (_isDisliked) {
      // Remove from disliked songs
      await _playlistService.removeDislikedSong(songId);
      if (mounted) {
        setState(() {
          _isDisliked = false;
        });
        _showSnackBar(
          'Removed from disliked songs',
          Colors.grey[800]!,
          icon: Icons.undo,
        );
      }
    } else {
      // Add to disliked songs
      await _playlistService.dislikeSong(widget.songData!);
      if (mounted) {
        setState(() {
          _isDisliked = true;
          _isLiked = false; // Can't be both liked and disliked
        });
        _showSnackBar(
          'We won\'t recommend this song again 🚫',
          Colors.orange,
          icon: Icons.block,
        );
      }
    }
  }

  void _handleShare() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _buildShareBottomSheet(),
    );
  }

  Widget _buildShareBottomSheet() {
    final title = widget.title ?? 'Unknown';
    final artist = widget.artist ?? 'Unknown Artist';
    final shareText = '🎵 Now playing: "$title" by $artist';

    return Container(
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: cardBorder),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: cardBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentBlue.withOpacity(0.3)),
                ),
                child: const Icon(
                  Icons.share_rounded,
                  color: accentBlue,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Share Song',
                style: GoogleFonts.inter(
                  color: textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 4,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildShareOption(
                icon: Icons.content_copy_rounded,
                label: 'Copy',
                color: Colors.grey,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: shareText));
                  Navigator.pop(context);
                  _showShareSuccess('Copied to clipboard!');
                },
              ),
              _buildShareOption(
                icon: Icons.more_horiz_rounded,
                label: 'More',
                color: accentBlue,
                onTap: () {
                  Navigator.pop(context);
                  Share.share(shareText, subject: 'Check out this song!');
                },
              ),
              _buildShareOption(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                color: const Color(0xFF25D366),
                onTap: () => _shareToWhatsApp(shareText),
              ),
              _buildShareOption(
                icon: Icons.email_rounded,
                label: 'Email',
                color: Colors.redAccent,
                onTap: () => _shareViaEmail(title, artist, shareText),
              ),
              _buildShareOption(
                icon: Icons.play_circle_fill_rounded,
                label: 'YouTube',
                color: const Color(0xFFFF0000),
                onTap: () => _searchOnYouTube(title, artist),
              ),
              _buildShareOption(
                icon: Icons.music_note_rounded,
                label: 'TikTok',
                color: Colors.black,
                onTap: () => _searchOnTikTok(title, artist),
              ),
              _buildShareOption(
                icon: Icons.thumb_up_rounded,
                label: 'Facebook',
                color: const Color(0xFF1877F2),
                onTap: () => _shareToFacebook(shareText),
              ),
              _buildShareOption(
                icon: Icons.flight_takeoff_rounded,
                label: 'Twitter',
                color: const Color(0xFF1DA1F2),
                onTap: () => _shareToTwitter(shareText),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildShareOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color.withOpacity(0.2), color.withOpacity(0.1)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.4)),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              color: textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _shareToWhatsApp(String text) async {
    final encodedText = Uri.encodeComponent(text);
    final url = Uri.parse('https://wa.me/?text=$encodedText');

    debugPrint('WhatsApp URL: $url');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
        Navigator.pop(context);
        _showShareSuccess('Opened WhatsApp!');
      } else {
        Navigator.pop(context);
        // Fallback to system share
        Share.share(text, subject: 'Check out this song!');
      }
    } catch (e) {
      debugPrint('WhatsApp share error: $e');
      Navigator.pop(context);
      // Fallback to system share
      Share.share(text, subject: 'Check out this song!');
    }
  }

  Future<void> _shareViaEmail(String title, String artist, String text) async {
    final subject = Uri.encodeComponent(
      'Check out this song: $title by $artist',
    );
    final body = Uri.encodeComponent('$text\n\nListen to this amazing song!');
    final url = Uri.parse('mailto:?subject=$subject&body=$body');

    debugPrint('Email URL: $url');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
        Navigator.pop(context);
        _showShareSuccess('Opened email client!');
      } else {
        Navigator.pop(context);
        _showShareError('No email app found');
      }
    } catch (e) {
      debugPrint('Email share error: $e');
      Navigator.pop(context);
      _showShareError('Failed to open email');
    }
  }

  Future<void> _searchOnYouTube(String title, String artist) async {
    final query = Uri.encodeComponent('$title $artist official');
    final url = Uri.parse(
      'https://www.youtube.com/results?search_query=$query',
    );

    debugPrint('YouTube URL: $url');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
        Navigator.pop(context);
        _showShareSuccess('Searching on YouTube!');
      } else {
        Navigator.pop(context);
        _showShareError('Cannot open YouTube');
      }
    } catch (e) {
      debugPrint('YouTube share error: $e');
      Navigator.pop(context);
      _showShareError('Failed to open YouTube');
    }
  }

  Future<void> _searchOnTikTok(String title, String artist) async {
    final query = Uri.encodeComponent('$title $artist');
    final url = Uri.parse('https://www.tiktok.com/search?q=$query');

    debugPrint('TikTok URL: $url');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
        Navigator.pop(context);
        _showShareSuccess('Searching on TikTok!');
      } else {
        Navigator.pop(context);
        _showShareError('Cannot open TikTok');
      }
    } catch (e) {
      debugPrint('TikTok share error: $e');
      Navigator.pop(context);
      _showShareError('Failed to open TikTok');
    }
  }

  Future<void> _shareToFacebook(String text) async {
    final encodedText = Uri.encodeComponent(text);
    final url = Uri.parse(
      'https://www.facebook.com/sharer/sharer.php?u=https://example.com&quote=$encodedText',
    );

    debugPrint('Facebook URL: $url');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
        Navigator.pop(context);
        _showShareSuccess('Opened Facebook!');
      } else {
        Navigator.pop(context);
        _showShareError('Cannot open Facebook');
      }
    } catch (e) {
      debugPrint('Facebook share error: $e');
      Navigator.pop(context);
      _showShareError('Failed to open Facebook');
    }
  }

  Future<void> _shareToTwitter(String text) async {
    final encodedText = Uri.encodeComponent(text);
    final url = Uri.parse('https://twitter.com/intent/tweet?text=$encodedText');

    debugPrint('Twitter URL: $url');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
        Navigator.pop(context);
        _showShareSuccess('Opened Twitter!');
      } else {
        Navigator.pop(context);
        _showShareError('Cannot open Twitter');
      }
    } catch (e) {
      debugPrint('Twitter share error: $e');
      Navigator.pop(context);
      _showShareError('Failed to open Twitter');
    }
  }

  void _showShareSuccess(String message) {
    _showSnackBar(message, Colors.green, icon: Icons.check_circle);
  }

  void _showShareError(String message) {
    _showSnackBar(message, Colors.orange, icon: Icons.error_outline);
  }

  void _showSnackBar(String message, Color bgColor, {IconData? icon}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Progress section with seek controls
  Widget _buildProgressSection() {
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: StreamBuilder<Duration>(
        stream: widget.player.positionStream,
        builder: (context, snapshot) {
          final position = snapshot.data ?? Duration.zero;
          final total = widget.player.duration ?? const Duration(seconds: 1);

          // Update current position if not seeking
          if (!_isSeeking) {
            _currentPosition = position;
            _currentSeekPosition =
                position.inMilliseconds / total.inMilliseconds;
          }

          final displayPosition = _isSeeking
              ? Duration(
                  milliseconds: (_currentSeekPosition * total.inMilliseconds)
                      .toInt(),
                )
              : position;

          return Column(
            children: [
              // Progress bar with seek gesture
              GestureDetector(
                onHorizontalDragStart: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final localPosition = box.globalToLocal(
                      details.globalPosition,
                    );
                    final newValue = localPosition.dx / box.size.width;
                    _startSeeking(newValue.clamp(0.0, 1.0), total);
                  }
                },
                onHorizontalDragUpdate: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final localPosition = box.globalToLocal(
                      details.globalPosition,
                    );
                    final newValue = localPosition.dx / box.size.width;
                    _updateSeeking(newValue.clamp(0.0, 1.0), total);
                  }
                },
                onHorizontalDragEnd: (details) {
                  _endSeeking(_currentSeekPosition, total);
                },
                onTapDown: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final localPosition = box.globalToLocal(
                      details.globalPosition,
                    );
                    final newValue = localPosition.dx / box.size.width;
                    _startSeeking(newValue.clamp(0.0, 1.0), total);
                    _endSeeking(newValue.clamp(0.0, 1.0), total);
                  }
                },
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: cardBorder,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Stack(
                      children: [
                        // Background
                        Container(color: cardBorder),
                        // Progress
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          width: double.infinity,
                          height: 6,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            gradient: LinearGradient(
                              colors: [accentBlue, accentBlue.withOpacity(0.8)],
                            ),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _currentSeekPosition,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color: accentBlue,
                              ),
                            ),
                          ),
                        ),
                        // Seek thumb
                        if (_isSeeking)
                          Positioned(
                            left:
                                (_currentSeekPosition *
                                    (context.size?.width ?? 0)) -
                                8,
                            top: -4,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: accentBlue,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: accentBlue.withOpacity(0.5),
                                    blurRadius: 4,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: isSmallScreen ? 12 : 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(displayPosition),
                    style: GoogleFonts.inter(
                      color: textSecondary,
                      fontSize: isSmallScreen ? 12 : 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    _formatDuration(total),
                    style: GoogleFonts.inter(
                      color: textSecondary,
                      fontSize: isSmallScreen ? 12 : 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  // Playback controls section with skip buttons
  Widget _buildPlaybackControls() {
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        children: [
          // Skip forward/backward buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Skip backward 10s
              Container(
                decoration: BoxDecoration(
                  color: cardBorder.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.replay_10_rounded,
                    size: isSmallScreen ? 24 : 28,
                  ),
                  color: textSecondary,
                  onPressed: _skipBackward,
                ),
              ),

              // Previous track
              Container(
                decoration: BoxDecoration(
                  color: widget.hasPrevious
                      ? cardBorder.withOpacity(0.5)
                      : cardBorder.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.skip_previous_rounded,
                    size: isSmallScreen ? 28 : 32,
                  ),
                  color: widget.hasPrevious
                      ? textSecondary
                      : textSecondary.withOpacity(0.3),
                  onPressed: widget.hasPrevious ? widget.onPrevious : null,
                ),
              ),

              // Play/Pause
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accentBlue, accentBlue.withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: accentBlue.withOpacity(0.4),
                      blurRadius: 12,
                      spreadRadius: 2,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: IconButton(
                  icon: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: isSmallScreen ? 36 : 40,
                  ),
                  color: textPrimary,
                  onPressed: () {
                    if (_isPlaying) {
                      widget.player.pause();
                    } else {
                      widget.player.play();
                    }
                    setState(() => _isPlaying = !_isPlaying);
                    widget.onPlayPause(_isPlaying);
                  },
                ),
              ),

              // Next track
              Container(
                decoration: BoxDecoration(
                  color: widget.hasNext
                      ? cardBorder.withOpacity(0.5)
                      : cardBorder.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.skip_next_rounded,
                    size: isSmallScreen ? 28 : 32,
                  ),
                  color: widget.hasNext
                      ? textSecondary
                      : textSecondary.withOpacity(0.3),
                  onPressed: widget.hasNext ? widget.onNext : null,
                ),
              ),

              // Skip forward 10s
              Container(
                decoration: BoxDecoration(
                  color: cardBorder.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.forward_10_rounded,
                    size: isSmallScreen ? 24 : 28,
                  ),
                  color: textSecondary,
                  onPressed: _skipForward,
                ),
              ),
            ],
          ),

          // Playback speed control
          SizedBox(height: isSmallScreen ? 16 : 20),
          StreamBuilder<double>(
            stream: widget.player.speedStream,
            builder: (context, snapshot) {
              final speed = snapshot.data ?? 1.0;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Speed: ',
                    style: GoogleFonts.inter(
                      color: textSecondary,
                      fontSize: isSmallScreen ? 12 : 14,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: cardBorder.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButton<double>(
                      value: speed,
                      items: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0].map((speed) {
                        return DropdownMenuItem<double>(
                          value: speed,
                          child: Text(
                            '${speed}x',
                            style: GoogleFonts.inter(
                              color: textPrimary,
                              fontSize: isSmallScreen ? 12 : 14,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (newSpeed) {
                        if (newSpeed != null) {
                          widget.player.setSpeed(newSpeed);
                        }
                      },
                      dropdownColor: secondaryBg,
                      underline: const SizedBox(),
                      icon: Icon(Icons.arrow_drop_down, color: textSecondary),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _handleAddToPlaylist() async {
    if (widget.songData == null) {
      _showSnackBar(
        '⚠️ Cannot add to playlist: Song data not available',
        Colors.red,
      );
      return;
    }

    final playlists = await _playlistService.getPlaylists();
    if (playlists.isEmpty || playlists.length == 1) {
      _showCreatePlaylistDialog();
    } else {
      _showPlaylistSelector(playlists);
    }
  }

  void _showCreatePlaylistDialog() {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1B),
        title: const Text(
          'Create Playlist',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            hintText: 'Enter playlist name',
            hintStyle: TextStyle(color: Colors.white54),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white24),
            ),
          ),
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                await _playlistService.addPlaylist(nameController.text);
                Navigator.pop(context);
                _showSnackBar('Playlist created!', Colors.green);
              }
            },
            child: const Text(
              'Create',
              style: TextStyle(color: Colors.blueAccent),
            ),
          ),
        ],
      ),
    );
  }

  void _showPlaylistSelector(playlists) {
    final regularPlaylists = playlists
        .where((p) => p.id != _playlistService.getLikedSongsPlaylistId())
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0A0A0B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Add to Playlist',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            for (var playlist in regularPlaylists)
              ListTile(
                title: Text(
                  playlist.name,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  '${playlist.songs.length} songs',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                leading: const Icon(
                  Icons.playlist_play,
                  color: Colors.blueAccent,
                ),
                onTap: () async {
                  await _playlistService.addSongToPlaylist(
                    playlist.id,
                    widget.songData!,
                  );
                  Navigator.pop(context);
                  _showSnackBar('Added to "${playlist.name}"', Colors.green);
                },
              ),
          ],
        );
      },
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
        child: Icon(Icons.music_note_rounded, color: textPrimary, size: 80),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool isActive = false,
    bool isSmall = false,
    Color? activeColor,
  }) {
    final color = isActive && activeColor != null ? activeColor : textSecondary;
    final iconSize = isSmall ? 20.0 : 24.0;
    final fontSize = isSmall ? 10.0 : 12.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: isActive
                ? color.withOpacity(0.1)
                : cardBorder.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
            border: isActive ? Border.all(color: color.withOpacity(0.3)) : null,
          ),
          child: IconButton(
            icon: Icon(icon, size: iconSize),
            color: color,
            onPressed: onPressed,
            constraints: isSmall
                ? const BoxConstraints(minWidth: 40, minHeight: 40)
                : const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.inter(
            color: textSecondary,
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));

    final hours = duration.inHours;
    if (hours > 0) {
      return '${twoDigits(hours)}:$minutes:$seconds';
    }

    return '$minutes:$seconds';
  }

  // Screen size helpers
  bool get isSmallScreen {
    final screenSize = MediaQuery.of(context).size;
    return screenSize.width < 400;
  }

  bool get isVerySmallScreen {
    final screenSize = MediaQuery.of(context).size;
    return screenSize.width < 350;
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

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
            child: Column(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isSmallScreen ? 12 : 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      IconButton(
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
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 16 : 24,
                    ),
                    child: Column(
                      children: [
                        // Album Art
                        Container(
                          width:
                              screenSize.width *
                              (isVerySmallScreen
                                  ? 0.8
                                  : isSmallScreen
                                  ? 0.75
                                  : 0.7),
                          height:
                              screenSize.width *
                              (isVerySmallScreen
                                  ? 0.8
                                  : isSmallScreen
                                  ? 0.75
                                  : 0.7),
                          constraints: const BoxConstraints(
                            minWidth: 200,
                            minHeight: 200,
                            maxWidth: 350,
                            maxHeight: 350,
                          ),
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
                              BoxShadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 15,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: widget.image?.isNotEmpty ?? false
                                ? Image.network(
                                    widget.image!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return _buildPlaceholderArt();
                                    },
                                  )
                                : _buildPlaceholderArt(),
                          ),
                        ),
                        SizedBox(height: isSmallScreen ? 24 : 32),

                        // Song info
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
                          decoration: BoxDecoration(
                            color: secondaryBg,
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
                          child: Column(
                            children: [
                              Text(
                                widget.title ?? 'Unknown',
                                style: GoogleFonts.inter(
                                  color: textPrimary,
                                  fontSize: isVerySmallScreen
                                      ? 20
                                      : isSmallScreen
                                      ? 22
                                      : 24,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.artist ?? 'Unknown Artist',
                                style: GoogleFonts.inter(
                                  color: textSecondary,
                                  fontSize: isSmallScreen ? 14 : 16,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: isSmallScreen ? 20 : 24),

                        // Progress section with seek
                        _buildProgressSection(),
                        SizedBox(height: isSmallScreen ? 20 : 24),

                        // Playback controls with skip buttons
                        _buildPlaybackControls(),
                        SizedBox(height: isSmallScreen ? 20 : 24),

                        // Action buttons
                        Container(
                          padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
                          decoration: BoxDecoration(
                            color: secondaryBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: cardBorder),
                          ),
                          child: isVerySmallScreen
                              ? Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _buildActionButton(
                                          icon: _isDisliked
                                              ? Icons.thumb_down
                                              : Icons.thumb_down_outlined,
                                          label: 'Dislike',
                                          isActive: _isDisliked,
                                          activeColor: Colors.orange,
                                          isSmall: true,
                                          onPressed: _toggleDislike,
                                        ),
                                        _buildActionButton(
                                          icon: Icons.playlist_add_rounded,
                                          label: 'Playlist',
                                          isSmall: true,
                                          onPressed: _handleAddToPlaylist,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _buildActionButton(
                                          icon: _isLiked
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          label: 'Like',
                                          isActive: _isLiked,
                                          activeColor: Colors.red,
                                          isSmall: true,
                                          onPressed: _toggleLike,
                                        ),
                                        _buildActionButton(
                                          icon: Icons.share_rounded,
                                          label: 'Share',
                                          isSmall: true,
                                          onPressed: _handleShare,
                                        ),
                                      ],
                                    ),
                                  ],
                                )
                              : Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _buildActionButton(
                                      icon: _isDisliked
                                          ? Icons.thumb_down
                                          : Icons.thumb_down_outlined,
                                      label: 'Dislike',
                                      isActive: _isDisliked,
                                      activeColor: Colors.orange,
                                      isSmall: isSmallScreen,
                                      onPressed: _toggleDislike,
                                    ),
                                    _buildActionButton(
                                      icon: Icons.playlist_add_rounded,
                                      label: 'Playlist',
                                      isSmall: isSmallScreen,
                                      onPressed: _handleAddToPlaylist,
                                    ),
                                    _buildActionButton(
                                      icon: _isLiked
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      label: 'Like',
                                      isActive: _isLiked,
                                      activeColor: Colors.red,
                                      isSmall: isSmallScreen,
                                      onPressed: _toggleLike,
                                    ),
                                    _buildActionButton(
                                      icon: Icons.share_rounded,
                                      label: 'Share',
                                      isSmall: isSmallScreen,
                                      onPressed: _handleShare,
                                    ),
                                  ],
                                ),
                        ),
                        SizedBox(height: isSmallScreen ? 20 : 24),

                        // Lyrics section
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
                          decoration: BoxDecoration(
                            color: secondaryBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: cardBorder),
                          ),
                          child: Column(
                            children: [
                              Row(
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
                                      Icons.lyrics_rounded,
                                      color: accentBlue,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Lyrics',
                                    style: GoogleFonts.inter(
                                      color: textPrimary,
                                      fontSize: isSmallScreen ? 16 : 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isSmallScreen ? 16 : 20),
                              if (widget.lyrics != null &&
                                  widget.lyrics!.isNotEmpty) ...[
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(
                                    isSmallScreen ? 12 : 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primaryBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: cardBorder),
                                  ),
                                  child: Text(
                                    widget.lyrics!,
                                    style: GoogleFonts.inter(
                                      color: textPrimary,
                                      fontSize: isSmallScreen ? 14 : 16,
                                      fontWeight: FontWeight.w400,
                                      height: 1.6,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(
                                    isSmallScreen ? 16 : 24,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primaryBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: cardBorder),
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(
                                          isSmallScreen ? 8 : 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cardBorder.withOpacity(0.5),
                                          borderRadius: BorderRadius.circular(
                                            50,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.music_note_rounded,
                                          color: textSecondary,
                                          size: isSmallScreen ? 20 : 24,
                                        ),
                                      ),
                                      SizedBox(height: isSmallScreen ? 8 : 12),
                                      Text(
                                        'No lyrics available',
                                        style: GoogleFonts.inter(
                                          color: textSecondary,
                                          fontSize: isSmallScreen ? 14 : 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: isSmallScreen ? 16 : 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
