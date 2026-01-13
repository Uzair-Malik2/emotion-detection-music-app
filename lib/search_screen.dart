// COMPLETE SearchScreen.dart (with FINAL Overflow Fix and AudioPlayerService Integration)

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:itunes/_HomeScreenState.dart';
import 'dart:convert';
import 'package:just_audio/just_audio.dart';
import 'package:itunes/full_screen_player.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/playlist_service.dart';
import '../services/listening_stats_service.dart';
import '../services/audio_player_service.dart'; // ADD THIS IMPORT

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final AudioPlayerService _audioService =
      AudioPlayerService(); // CHANGED: AudioPlayerService instead of AudioPlayer
  final PlaylistServiceFirestore _playlistService = PlaylistServiceFirestore();
  final ListeningStatsService _statsService = ListeningStatsService();

  bool _isLoading = false;
  bool _isLoadingRecommended = false;
  bool _isLoadingTrending = false;
  bool _isLoadingFiltered = false;

  List<Map<String, dynamic>> _searchResults = [];
  List<Map<String, dynamic>> _recommended = [];
  List<Map<String, dynamic>> _trending = [];
  List<Map<String, dynamic>> _filteredResults = [];

  // REMOVED: Individual current song variables - using AudioPlayerService

  String _selectedLanguage = 'all';
  String _selectedYear = 'all';
  String _selectedGenre = 'all';

  static const String _clientId = 'd8cdaaaf';
  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  double responsiveText(BuildContext context, double size) {
    final width = MediaQuery.of(context).size.width;
    return size * (width / 390);
  }

  final List<Map<String, String>> _languages = [
    {'id': 'all', 'name': 'All Languages'},
    {'id': 'english', 'name': 'English'},
    {'id': 'spanish', 'name': 'Spanish'},
    {'id': 'french', 'name': 'French'},
    {'id': 'german', 'name': 'German'},
    {'id': 'italian', 'name': 'Italian'},
    {'id': 'portuguese', 'name': 'Portuguese'},
    {'id': 'japanese', 'name': 'Japanese'},
    {'id': 'korean', 'name': 'Korean'},
  ];

  final List<String> _years = [
    'all',
    '2024',
    '2023',
    '2022',
    '2021',
    '2020',
    '2019',
    '2018',
    '2017',
    '2016',
    '2015',
  ];

  final List<Map<String, String>> _genres = [
    {'id': 'all', 'name': 'All Genres'},
    {'id': 'happy', 'name': '😊 Happy'},
    {'id': 'sad', 'name': '😢 Sad'},
    {'id': 'angry', 'name': '😠 Angry'},
    {'id': 'relaxing', 'name': '😌 Relaxing'},
    {'id': 'energetic', 'name': '⚡ Energetic'},
    {'id': 'romantic', 'name': '💕 Romantic'},
    {'id': 'motivational', 'name': '💪 Motivational'},
    {'id': 'chill', 'name': '🎧 Chill'},
    {'id': 'party', 'name': '🎉 Party'},
    {'id': 'rock', 'name': '🎸 Rock'},
    {'id': 'pop', 'name': '🎤 Pop'},
    {'id': 'jazz', 'name': '🎷 Jazz'},
    {'id': 'electronic', 'name': '🎹 Electronic'},
    {'id': 'classical', 'name': '🎻 Classical'},
    {'id': 'hiphop', 'name': '🎤 Hip Hop'},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchRecommended();
      _fetchTrending();
    });
  }

  @override
  void dispose() {
    // REMOVED: _player.dispose() - AudioPlayerService handles its own disposal
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshAllLists() async {
    if (_searchResults.isNotEmpty) {
      final filtered = await _filterDislikedSongs(_searchResults);
      if (mounted) setState(() => _searchResults = filtered);
    }
    if (_recommended.isNotEmpty) {
      final filtered = await _filterDislikedSongs(_recommended);
      if (mounted) setState(() => _recommended = filtered);
    }
    if (_trending.isNotEmpty) {
      final filtered = await _filterDislikedSongs(_trending);
      if (mounted) setState(() => _trending = filtered);
    }
    if (_filteredResults.isNotEmpty) {
      final filtered = await _filterDislikedSongs(_filteredResults);
      if (mounted) setState(() => _filteredResults = filtered);
    }
  }

  Future<List<Map<String, dynamic>>> _filterDislikedSongs(
    List<Map<String, dynamic>> songs,
  ) async {
    return await _playlistService.filterDislikedSongs(songs);
  }

  Future<void> _fetchRecommended() async {
    setState(() => _isLoadingRecommended = true);
    final url = Uri.parse(
      'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId&format=json&limit=10&fuzzytags=pop&audioformat=mp31',
    );
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null) {
          final results = data['results'] as List;
          final songs = results
              .map(
                (track) => {
                  'id':
                      track['id']?.toString() ??
                      DateTime.now().millisecondsSinceEpoch.toString(),
                  'title': track['name'] ?? 'Unknown Title',
                  'artist': track['artist_name'] ?? 'Unknown Artist',
                  'audio': track['audio'] ?? '',
                  'image': track['album_image'] ?? '',
                },
              )
              .toList();
          final filtered = await _filterDislikedSongs(songs);
          if (mounted) setState(() => _recommended = filtered);
        }
      }
    } catch (e) {
      print('Recommendation fetch error: $e');
    } finally {
      if (mounted) setState(() => _isLoadingRecommended = false);
    }
  }

  Future<void> _fetchTrending() async {
    setState(() => _isLoadingTrending = true);
    final url = Uri.parse(
      'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId&format=json&limit=15&order=popularity_week&audioformat=mp31',
    );
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null) {
          final results = data['results'] as List;
          final songs = results
              .map(
                (track) => {
                  'id':
                      track['id']?.toString() ??
                      DateTime.now().millisecondsSinceEpoch.toString(),
                  'title': track['name'] ?? 'Unknown Title',
                  'artist': track['artist_name'] ?? 'Unknown Artist',
                  'audio': track['audio'] ?? '',
                  'image': track['album_image'] ?? '',
                },
              )
              .toList();
          final filtered = await _filterDislikedSongs(songs);
          if (mounted) setState(() => _trending = filtered);
        }
      }
    } catch (e) {
      print('Trending fetch error: $e');
    } finally {
      if (mounted) setState(() => _isLoadingTrending = false);
    }
  }

  Future<void> _fetchFilteredSongs() async {
    if (_selectedLanguage == 'all' &&
        _selectedYear == 'all' &&
        _selectedGenre == 'all') {
      setState(() => _filteredResults = []);
      return;
    }
    setState(() => _isLoadingFiltered = true);
    String urlString =
        'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId&format=json&limit=30&audioformat=mp31';
    List<String> tags = [];
    if (_selectedLanguage != 'all') tags.add(_selectedLanguage);
    if (_selectedGenre != 'all') tags.add(_selectedGenre);
    if (tags.isNotEmpty) urlString += '&fuzzytags=${tags.join('+')}';
    if (_selectedYear != 'all')
      urlString += '&datebetween=$_selectedYear-01-01_$_selectedYear-12-31';
    urlString += '&order=popularity_month';
    final url = Uri.parse(urlString);
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null) {
          final results = data['results'] as List;
          if (results.isEmpty && tags.isNotEmpty) {
            final fallbackUrl = Uri.parse(
              'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId&format=json&limit=30&audioformat=mp31&search=${tags.join(' ')}${_selectedYear != 'all' ? '&datebetween=$_selectedYear-01-01_$_selectedYear-12-31' : ''}',
            );
            final fallbackResponse = await http.get(fallbackUrl);
            if (fallbackResponse.statusCode == 200) {
              final fallbackData = json.decode(fallbackResponse.body);
              final fallbackResults = fallbackData['results'] as List;
              final songs = fallbackResults
                  .map(
                    (track) => {
                      'id':
                          track['id']?.toString() ??
                          DateTime.now().millisecondsSinceEpoch.toString(),
                      'title': track['name'] ?? 'Unknown Title',
                      'artist': track['artist_name'] ?? 'Unknown Artist',
                      'audio': track['audio'] ?? '',
                      'image': track['album_image'] ?? '',
                    },
                  )
                  .toList();
              final filtered = await _filterDislikedSongs(songs);
              if (mounted) setState(() => _filteredResults = filtered);
            }
          } else {
            final songs = results
                .map(
                  (track) => {
                    'id':
                        track['id']?.toString() ??
                        DateTime.now().millisecondsSinceEpoch.toString(),
                    'title': track['name'] ?? 'Unknown Title',
                    'artist': track['artist_name'] ?? 'Unknown Artist',
                    'audio': track['audio'] ?? '',
                    'image': track['album_image'] ?? '',
                  },
                )
                .toList();
            final filtered = await _filterDislikedSongs(songs);
            if (mounted) setState(() => _filteredResults = filtered);
          }
        }
      }
    } catch (e) {
      print('Filtered fetch error: $e');
    } finally {
      if (mounted) setState(() => _isLoadingFiltered = false);
    }
  }

  Future<void> _searchSongs(String query) async {
    if (query.trim().isEmpty) return;
    setState(() {
      _isLoading = true;
      _searchResults.clear();
    });
    final url = Uri.parse(
      'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId&format=json&limit=20&search=${Uri.encodeComponent(query)}&audioformat=mp31&order=popularity_total',
    );
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null) {
          final results = data['results'] as List;
          if (results.isNotEmpty) {
            final songs = results
                .map(
                  (track) => {
                    'id':
                        track['id']?.toString() ??
                        DateTime.now().millisecondsSinceEpoch.toString(),
                    'title': track['name'] ?? 'Unknown Title',
                    'artist': track['artist_name'] ?? 'Unknown Artist',
                    'audio': track['audio'] ?? '',
                    'image': track['album_image'] ?? '',
                  },
                )
                .toList();
            final filtered = await _filterDislikedSongs(songs);
            if (mounted) setState(() => _searchResults = filtered);
          } else {
            final tagUrl = Uri.parse(
              'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId&format=json&limit=20&fuzzytags=${Uri.encodeComponent(query)}&audioformat=mp31&order=popularity_total',
            );
            final tagResponse = await http.get(tagUrl);
            if (tagResponse.statusCode == 200) {
              final tagData = json.decode(tagResponse.body);
              if (tagData['results'] != null) {
                final tagResults = tagData['results'] as List;
                final songs = tagResults
                    .map(
                      (track) => {
                        'id':
                            track['id']?.toString() ??
                            DateTime.now().millisecondsSinceEpoch.toString(),
                        'title': track['name'] ?? 'Unknown Title',
                        'artist': track['artist_name'] ?? 'Unknown Artist',
                        'audio': track['audio'] ?? '',
                        'image': track['album_image'] ?? '',
                      },
                    )
                    .toList();
                final filtered = await _filterDislikedSongs(songs);
                if (mounted) setState(() => _searchResults = filtered);
              }
            }
          }
        }
      }
    } catch (e) {
      print('Search error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Search failed. Please try again.',
              style: GoogleFonts.manrope(color: textPrimary),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _playSong(
    String url,
    String title,
    String artist,
    String image,
    String songId,
  ) async {
    if (url.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Audio not available for this track',
              style: GoogleFonts.manrope(color: textPrimary),
            ),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
      return;
    }
    try {
      // UPDATED: Use AudioPlayerService to play song
      await _audioService.playSong(
        audioUrl: url,
        title: title,
        artist: artist,
        image: image,
        songId: songId,
      );

      // Force UI to update
      if (mounted) setState(() {});

      await _statsService.recordSongPlay({
        'id': songId,
        'title': title,
        'artist': artist,
        'audio': url,
        'image': image,
      });
    } catch (e) {
      print('Audio error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to play audio',
              style: GoogleFonts.manrope(color: textPrimary),
            ),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  // --- UI Widgets and Build Methods (Start) ---

  Widget _buildDropdown({
    required String value,
    required List<Map<String, String>> items,
    required Function(String?) onChanged,
    required IconData icon,
    required String hint,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentBlue, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                hint: Text(
                  hint,
                  style: GoogleFonts.manrope(
                    color: textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                dropdownColor: secondaryBg,
                icon: const Icon(
                  Icons.arrow_drop_down_rounded,
                  color: accentBlue,
                ),
                style: GoogleFonts.manrope(
                  color: textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                items: items
                    .map(
                      (item) => DropdownMenuItem<String>(
                        value: item['id'],
                        child: Text(
                          item['name']!,
                          style: GoogleFonts.manrope(
                            color: textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYearDropdown({
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentBlue, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                dropdownColor: secondaryBg,
                icon: const Icon(
                  Icons.arrow_drop_down_rounded,
                  color: accentBlue,
                ),
                style: GoogleFonts.manrope(
                  color: textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                items: items
                    .map(
                      (year) => DropdownMenuItem<String>(
                        value: year,
                        child: Text(
                          year == 'all' ? 'All Years' : year,
                          style: GoogleFonts.manrope(
                            color: textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Search ',
                  style: GoogleFonts.poppins(
                    fontSize: responsiveText(context, 28),
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                TextSpan(
                  text: 'Music',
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
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomeScreen()),
            ),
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
                Icons.library_music_rounded,
                color: accentBlue,
                size: 20,
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.all(isSmallScreen ? 16.0 : 24.0),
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
                child: TextField(
                  controller: _searchController,
                  style: GoogleFonts.manrope(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search songs, artists, albums...',
                    hintStyle: GoogleFonts.manrope(
                      color: textSecondary,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: Container(
                      padding: const EdgeInsets.all(16),
                      child: const Icon(
                        Icons.search_rounded,
                        color: accentBlue,
                        size: 20,
                      ),
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 18,
                      horizontal: 16,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.red.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.clear_rounded,
                                color: Colors.red,
                                size: 18,
                              ),
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchResults.clear());
                            },
                          )
                        : null,
                  ),
                  onSubmitted: _searchSongs,
                  onChanged: (value) => setState(() {}),
                ),
              ),
            ),
            if (_searchResults.isEmpty)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmallScreen ? 16.0 : 24.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: accentBlue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.filter_list_rounded,
                            color: accentBlue,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Filter by:',
                          style: GoogleFonts.poppins(
                            color: textPrimary,
                            fontSize: responsiveText(context, 20),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildDropdown(
                      value: _selectedLanguage,
                      items: _languages,
                      onChanged: (value) {
                        setState(() => _selectedLanguage = value!);
                        _fetchFilteredSongs();
                      },
                      icon: Icons.language_rounded,
                      hint: 'Select Language',
                    ),
                    const SizedBox(height: 12),
                    _buildYearDropdown(
                      value: _selectedYear,
                      items: _years,
                      onChanged: (value) {
                        setState(() => _selectedYear = value!);
                        _fetchFilteredSongs();
                      },
                      icon: Icons.calendar_today_rounded,
                    ),
                    const SizedBox(height: 12),
                    _buildDropdown(
                      value: _selectedGenre,
                      items: _genres,
                      onChanged: (value) {
                        setState(() => _selectedGenre = value!);
                        _fetchFilteredSongs();
                      },
                      icon: Icons.music_note_rounded,
                      hint: 'Select Genre/Mood',
                    ),
                    if (_selectedLanguage != 'all' ||
                        _selectedYear != 'all' ||
                        _selectedGenre != 'all')
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Center(
                          child: TextButton.icon(
                            onPressed: () => setState(() {
                              _selectedLanguage = 'all';
                              _selectedYear = 'all';
                              _selectedGenre = 'all';
                              _filteredResults = [];
                            }),
                            icon: const Icon(
                              Icons.clear_all_rounded,
                              color: Colors.red,
                              size: 18,
                            ),
                            label: Text(
                              'Clear All Filters',
                              style: GoogleFonts.manrope(
                                color: Colors.red,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.red.withOpacity(0.1),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Colors.red.withOpacity(0.3),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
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
                            'Searching for amazing songs...',
                            style: GoogleFonts.manrope(
                              color: textSecondary,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _searchResults.isNotEmpty
                  ? _buildSearchResults()
                  : _buildDefaultView(isSmallScreen),
            ),
          ],
        ),
        // UPDATED: Use _audioService.currentAudio instead of _currentAudio
        bottomNavigationBar: _audioService.currentAudio != null
            ? _buildMiniPlayer()
            : null,
      ),
    );
  }

  Widget _buildDefaultView(bool isSmallScreen) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: isSmallScreen ? 16.0 : 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_filteredResults.isNotEmpty) ...[
              _buildSectionHeader(
                'Filtered Results',
                Icons.filter_list_rounded,
                _filteredResults.length,
              ),
              const SizedBox(height: 16),
              _buildSongGrid(_filteredResults),
              const SizedBox(height: 32),
            ] else if (_isLoadingFiltered) ...[
              _buildSectionHeader(
                'Filtered Results',
                Icons.filter_list_rounded,
                0,
              ),
              const SizedBox(height: 16),
              _buildLoadingIndicator('Loading filtered songs...'),
              const SizedBox(height: 32),
            ],
            _buildSectionHeader(
              'Trending This Week',
              Icons.trending_up_rounded,
              _trending.length,
            ),
            const SizedBox(height: 16),
            _isLoadingTrending
                ? _buildLoadingIndicator('Loading trending songs...')
                : _buildHorizontalSongList(_trending),
            const SizedBox(height: 32),
            _buildSectionHeader(
              'Recommended for You',
              Icons.recommend_rounded,
              _recommended.length,
            ),
            const SizedBox(height: 16),
            _isLoadingRecommended
                ? _buildLoadingIndicator('Loading recommendations...')
                : _buildSongGrid(_recommended),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            'Search Results',
            Icons.search_rounded,
            _searchResults.length,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              physics: const BouncingScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                // FIX: Adjusted ratio from 0.75 to 0.70 to prevent overflow
                childAspectRatio: 0.70,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: _searchResults.length,
              itemBuilder: (context, index) =>
                  _buildSongTile(_searchResults[index]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, int count) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: accentBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accentBlue.withOpacity(0.3)),
          ),
          child: Icon(icon, color: accentBlue, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              color: textPrimary,
              fontSize: responsiveText(context, 20),
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: accentBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accentBlue.withOpacity(0.3)),
            ),
            child: Text(
              '$count',
              style: GoogleFonts.manrope(
                color: accentBlue,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLoadingIndicator(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: accentBlue, strokeWidth: 3),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.manrope(
                color: textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalSongList(List<Map<String, dynamic>> songs) {
    if (songs.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: secondaryBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorder),
        ),
        child: Center(
          child: Text(
            'No trending songs available',
            style: GoogleFonts.manrope(
              color: textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: 200,
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        scrollDirection: Axis.horizontal,
        itemCount: songs.length,
        itemBuilder: (context, index) => _buildHorizontalSongCard(songs[index]),
      ),
    );
  }

  Widget _buildHorizontalSongCard(Map<String, dynamic> song) {
    final hasAudio = song['audio']?.isNotEmpty == true;
    return GestureDetector(
      onTap: hasAudio
          ? () => _playSong(
              song['audio'],
              song['title'],
              song['artist'],
              song['image'],
              song['id']?.toString() ?? '',
            )
          : null,
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 16),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardBorder,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  child: song['image']?.isNotEmpty == true
                      ? Image.network(
                          song['image'],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildPlaceholderArt(),
                        )
                      : _buildPlaceholderArt(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song['title'],
                    style: GoogleFonts.manrope(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    song['artist'],
                    style: GoogleFonts.manrope(
                      color: textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongGrid(List<Map<String, dynamic>> songs) {
    if (songs.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: secondaryBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBorder.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(50),
                ),
                child: const Icon(
                  Icons.music_off_rounded,
                  color: textSecondary,
                  size: 48,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No songs found',
                style: GoogleFonts.poppins(
                  color: textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Try different filters or search',
                style: GoogleFonts.manrope(
                  color: textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        // FIX: Adjusted ratio from 0.75 to 0.70 to prevent overflow
        childAspectRatio: 0.70,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: songs.length,
      itemBuilder: (context, index) => _buildSongTile(songs[index]),
    );
  }

  Widget _buildSongTile(Map<String, dynamic> song) {
    final hasAudio = song['audio']?.isNotEmpty == true;
    return GestureDetector(
      onTap: hasAudio
          ? () => _playSong(
              song['audio'],
              song['title'],
              song['artist'],
              song['image'],
              song['id']?.toString() ?? '',
            )
          : null,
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardBorder,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  child: song['image']?.isNotEmpty == true
                      ? Image.network(
                          song['image'],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildPlaceholderArt(),
                        )
                      : _buildPlaceholderArt(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // FIX: Title height reduced to 32.0 (from 34.0) to ensure fit with new childAspectRatio: 0.70
                  SizedBox(
                    height: 32.0,
                    child: Text(
                      song['title'],
                      style: GoogleFonts.manrope(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    song['artist'],
                    style: GoogleFonts.manrope(
                      color: textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      decoration: BoxDecoration(
                        color: hasAudio ? accentBlue : cardBorder,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: hasAudio
                            ? [
                                BoxShadow(
                                  color: accentBlue.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        padding: const EdgeInsets.all(8),
                        icon: Icon(
                          hasAudio ? Icons.play_arrow_rounded : Icons.block,
                          color: textPrimary,
                          size: 18,
                        ),
                        onPressed: hasAudio
                            ? () => _playSong(
                                song['audio'],
                                song['title'],
                                song['artist'],
                                song['image'],
                                song['id']?.toString() ?? '',
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // UPDATED: New _buildMiniPlayer() method using AudioPlayerService
  Widget _buildMiniPlayer() {
    // Use service state
    final currentAudio = _audioService.currentAudio;
    final currentTitle = _audioService.currentTitle;
    final currentArtist = _audioService.currentArtist;
    final currentImage = _audioService.currentImage;
    final currentSongId = _audioService.currentSongId;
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
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FullScreenPlayer(
                player: _audioService.player,
                title: currentTitle,
                artist: currentArtist,
                image: currentImage,
                isPlaying: isPlaying,
                onPlayPause: (bool playing) {
                  _audioService.setIsPlaying(playing);
                  if (mounted) setState(() {});
                },
                songData: {
                  'id':
                      currentSongId ??
                      DateTime.now().millisecondsSinceEpoch.toString(),
                  'title': currentTitle ?? 'Unknown',
                  'artist': currentArtist ?? 'Unknown',
                  'image': currentImage ?? '',
                  'audio': currentAudio,
                },
              ),
            ),
          ).then((_) async => await _refreshAllLists());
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
        child: Icon(Icons.music_note_rounded, color: textPrimary, size: 40),
      ),
    );
  }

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
}
// END OF COMPLETE SEARCHSCREEN