import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:just_audio/just_audio.dart';
import 'camera_screen.dart';
import 'package:itunes/full_screen_player.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import './services/playlist_service.dart';
import '../services/listening_stats_service.dart';

class MusicScreen extends StatefulWidget {
  final String emotion;
  final bool isChild;
  final String ageCategory;
  final List<dynamic> apiRecommendations;

  const MusicScreen({
    super.key,
    required this.emotion,
    this.isChild = false,
    this.ageCategory = 'Adult',
    this.apiRecommendations = const [],
  });

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen>
    with TickerProviderStateMixin {
  final AudioPlayer _player = AudioPlayer();
  final ListeningStatsService _statsService = ListeningStatsService();

  List<Map<String, dynamic>> _songs = [];
  bool _isLoading = true;
  bool _isPlaying = false;
  String? _currentTitle;
  String? _currentArtist;
  String? _currentAudio;
  String? _currentImage;
  String? _currentSongId;
  Timer? _previewTimer;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  static const String _clientId = 'd8cdaaaf';

  static const Color primaryBg = Color(0xFF0A0A0B);
  static const Color secondaryBg = Color(0xFF1A1A1B);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color accentPink = Color(0xFFEC4899);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color cardBorder = Color(0xFF374151);

  double responsiveText(BuildContext context, double size) {
    final width = MediaQuery.of(context).size.width;
    return size * (width / 390);
  }

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );
    _loadSongs();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _player.dispose();
    _previewTimer?.cancel();
    super.dispose();
  }

  String _mapEmotionToJamendoTags(String emotion, bool isChild) {
    if (isChild) {
      switch (emotion.toLowerCase()) {
        case "happy":
          return "children,kids,happy,fun,upbeat";
        case "sad":
          return "children,calm,soft,lullaby,relaxing";
        case "angry":
          return "children,energetic,playful,dance";
        case "fear":
          return "children,calm,peaceful,soothing";
        case "surprise":
          return "children,fun,upbeat,exciting";
        case "neutral":
        default:
          return "children,educational,fun,learning";
      }
    } else {
      switch (emotion.toLowerCase()) {
        case "happy":
          return "pop,dance,upbeat,happy,electronic";
        case "sad":
          return "acoustic,ambient,melancholic,sad,indie";
        case "angry":
          return "rock,metal,aggressive,energetic,punk";
        case "fear":
          return "ambient,dark,atmospheric,cinematic";
        case "disgust":
          return "alternative,indie,experimental,electronic";
        case "surprise":
          return "electronic,dance,energetic,upbeat,pop";
        case "neutral":
        default:
          return "jazz,instrumental,lounge,chill,acoustic";
      }
    }
  }

  String _getEmotionEmoji(String emotion) {
    switch (emotion.toLowerCase()) {
      case "happy":
        return "😊";
      case "sad":
        return "😢";
      case "angry":
        return "😠";
      case "fear":
        return "😨";
      case "disgust":
        return "🤢";
      case "surprise":
        return "😲";
      case "neutral":
      default:
        return "😐";
    }
  }

  String _getAgeEmoji() {
    return widget.isChild ? "👶" : "👤";
  }

  Color _getAccentColor() {
    return widget.isChild ? accentPink : accentBlue;
  }

  Future<void> _loadSongs() async {
    debugPrint("🎵 Loading songs...");
    debugPrint(
      "📊 API Recommendations count: ${widget.apiRecommendations.length}",
    );

    // First, process API recommendations
    await _processApiRecommendations();

    // Always ensure we have at least 10 songs total
    final totalSongsNeeded = 10;
    final currentCount = _songs.length;

    if (currentCount < totalSongsNeeded) {
      final neededSongs = totalSongsNeeded - currentCount;
      debugPrint("📥 Fetching $neededSongs additional songs from Jamendo");
      await _fetchSongsFromJamendo(neededSongs);
    }

    // If still no songs, load fallback songs
    if (_songs.isEmpty) {
      debugPrint("⚠️ No songs found, loading fallback songs");
      await _loadFallbackSongs();
    } else if (_songs.length < totalSongsNeeded) {
      // If we have some songs but still less than 10, try fallback
      final remainingSongs = totalSongsNeeded - _songs.length;
      debugPrint("🔄 Getting $remainingSongs fallback songs");
      await _loadAdditionalFallbackSongs(remainingSongs);
    }

    debugPrint("📊 FINAL SONG COUNT: ${_songs.length}");

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
      _fadeController.forward();
    }
  }

  Future<void> _processApiRecommendations() async {
    final List<Map<String, dynamic>> apiSongs = [];

    debugPrint(
      "🔄 Processing ${widget.apiRecommendations.length} API recommendations",
    );

    // Process ALL API recommendations, don't limit to 10
    for (var song in widget.apiRecommendations) {
      try {
        // Validate that the song has required fields
        final audioUrl = song['audio']?.toString() ?? '';
        final title = song['title']?.toString() ?? 'Unknown Title';
        final artist = song['artist']?.toString() ?? 'Unknown Artist';

        if (audioUrl.isEmpty) {
          debugPrint("⚠️ Skipping song with no audio URL: $title");
          continue;
        }

        // Validate that the audio URL is accessible
        final isValidAudio = await _validateAudioUrl(audioUrl);
        if (!isValidAudio) {
          debugPrint("⚠️ Skipping song with invalid audio URL: $title");
          continue;
        }

        final songData = {
          'id':
              song['id']?.toString() ??
              'api_${DateTime.now().millisecondsSinceEpoch}_${apiSongs.length}',
          'title': title,
          'artist': artist,
          'audio': audioUrl,
          'image': song['image']?.toString() ?? '',
          'genre': song['genre']?.toString() ?? 'Recommended',
          'source': 'api',
        };

        debugPrint("✅ Added API song: $title by $artist");
        apiSongs.add(songData);
      } catch (e) {
        debugPrint("❌ Error processing API song: $e");
      }
    }

    setState(() {
      _songs.addAll(apiSongs);
    });

    debugPrint("📊 Songs after API processing: ${_songs.length}");
  }

  Future<bool> _validateAudioUrl(String url) async {
    try {
      final response = await http.head(Uri.parse(url));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("❌ Audio URL validation failed for $url: $e");
      return false;
    }
  }

  Future<void> _fetchSongsFromJamendo(int count) async {
    final emotion = widget.emotion.toLowerCase();
    final tags = _mapEmotionToJamendoTags(emotion, widget.isChild);

    debugPrint("🎵 Fetching $count songs from Jamendo with tags: $tags");

    final url = Uri.parse(
      'https://api.jamendo.com/v3.0/tracks/?client_id=$_clientId'
      '&format=json&limit=$count&tags=$tags&audioformat=mp31&include=musicinfo',
    );

    try {
      final response = await http.get(url);
      debugPrint("📡 Jamendo API response status: ${response.statusCode}");

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        debugPrint("📊 Jamendo API response keys: ${data.keys}");

        if (data.containsKey('results') && data['results'] is List) {
          final results = data['results'] as List;
          debugPrint("🎵 Found ${results.length} tracks from Jamendo");
          _addJamendoTracks(results, count); // Pass the count to limit
        } else {
          debugPrint("⚠️ No results from Jamendo API");
        }
      } else {
        debugPrint("❌ Jamendo API error: ${response.statusCode}");
        debugPrint("❌ Response body: ${response.body}");
      }
    } catch (e) {
      debugPrint('❌ Error fetching from Jamendo: $e');
    }
  }

  void _addJamendoTracks(List<dynamic> tracks, int maxCount) {
    final List<Map<String, dynamic>> newSongs = [];

    for (final track in tracks) {
      try {
        final audioUrl = track['audio']?.toString() ?? '';
        final title = track['name']?.toString() ?? 'Unknown Title';
        final artist = track['artist_name']?.toString() ?? 'Unknown Artist';

        if (audioUrl.isEmpty) {
          debugPrint("⚠️ Skipping Jamendo track with no audio: $title");
          continue;
        }

        final newSong = {
          'id':
              track['id']?.toString() ??
              'jamendo_${DateTime.now().millisecondsSinceEpoch}_${newSongs.length}',
          'title': title,
          'artist': artist,
          'audio': audioUrl,
          'image': track['album_image']?.toString() ?? '',
          'genre': track['musicinfo']?['genre']?.toString() ?? 'Jamendo',
          'source': 'jamendo',
        };

        debugPrint("✅ Added Jamendo song: $title by $artist");
        newSongs.add(newSong);

        // Stop if we reach the maximum count needed
        if (newSongs.length >= maxCount) break;
      } catch (e) {
        debugPrint("❌ Error processing Jamendo track: $e");
      }
    }

    setState(() {
      _songs.addAll(newSongs);
    });

    debugPrint("📊 Total songs after Jamendo fetch: ${_songs.length}");
  }

  Future<void> _loadAdditionalFallbackSongs(int count) async {
    debugPrint("🔄 Loading $count additional fallback songs");

    final emotion = widget.emotion.toLowerCase();
    final fallbackSongs = widget.isChild
        ? _getChildFallbackSongs()
        : _getAdultFallbackSongs();

    final emotionSongs = fallbackSongs[emotion] ?? fallbackSongs['neutral']!;

    // Take the needed number of songs
    final selectedSongs = emotionSongs.take(count).toList();

    final newSongs = selectedSongs.map((song) {
      return {
        'id': song['id'] ?? 'fallback_${DateTime.now().millisecondsSinceEpoch}',
        'title': song['title'] ?? 'Unknown Title',
        'artist': song['artist'] ?? 'Unknown Artist',
        'audio': song['audio'] ?? '',
        'image': song['image'] ?? '',
        'genre': song['genre'] ?? 'Fallback',
        'source': 'fallback',
      };
    }).toList();

    setState(() {
      _songs.addAll(newSongs);
    });

    debugPrint("📊 Added ${newSongs.length} additional fallback songs");
  }

  Future<void> _loadFallbackSongs() async {
    debugPrint("🔄 Loading fallback songs");

    final emotion = widget.emotion.toLowerCase();
    final fallbackSongs = widget.isChild
        ? _getChildFallbackSongs()
        : _getAdultFallbackSongs();

    final emotionSongs = fallbackSongs[emotion] ?? fallbackSongs['neutral']!;

    // Take up to 10 songs
    final selectedSongs = emotionSongs.take(10).toList();

    setState(() {
      _songs = selectedSongs.map((song) {
        return {
          'id':
              song['id'] ?? 'fallback_${DateTime.now().millisecondsSinceEpoch}',
          'title': song['title'] ?? 'Unknown Title',
          'artist': song['artist'] ?? 'Unknown Artist',
          'audio': song['audio'] ?? '',
          'image': song['image'] ?? '',
          'genre': song['genre'] ?? 'Fallback',
          'source': 'fallback',
        };
      }).toList();
    });

    debugPrint("📊 Loaded ${_songs.length} fallback songs");
  }

  Map<String, List<Map<String, String>>> _getChildFallbackSongs() {
    return {
      'happy': [
        {
          'id': 'child_happy_1',
          'title': 'Happy Kids Song',
          'artist': 'Children\'s Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372041&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287793&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_happy_2',
          'title': 'Fun Time',
          'artist': 'Kids Fun',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372042&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287794&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_happy_3',
          'title': 'Playful Day',
          'artist': 'Children\'s Corner',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372043&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287795&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_happy_4',
          'title': 'Sunshine Smiles',
          'artist': 'Happy Kids',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372044&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287796&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_happy_5',
          'title': 'Rainbow Dance',
          'artist': 'Kids Party',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372045&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287797&width=300',
          'genre': 'Children\'s Music',
        },
      ],
      'sad': [
        {
          'id': 'child_sad_1',
          'title': 'Calm Lullaby',
          'artist': 'Kids Relaxation',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372046&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287798&width=300',
          'genre': 'Lullaby',
        },
        {
          'id': 'child_sad_2',
          'title': 'Peaceful Dreams',
          'artist': 'Bedtime Stories',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372047&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287799&width=300',
          'genre': 'Lullaby',
        },
        {
          'id': 'child_sad_3',
          'title': 'Gentle Night',
          'artist': 'Sleepy Time',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372048&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287800&width=300',
          'genre': 'Lullaby',
        },
        {
          'id': 'child_sad_4',
          'title': 'Quiet Moments',
          'artist': 'Calm Kids',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372049&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287801&width=300',
          'genre': 'Lullaby',
        },
      ],
      'angry': [
        {
          'id': 'child_angry_1',
          'title': 'Energy Release',
          'artist': 'Active Kids',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372050&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287802&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_angry_2',
          'title': 'Dance It Out',
          'artist': 'Fun Movement',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372051&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287803&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_angry_3',
          'title': 'Happy Dance',
          'artist': 'Kids Energy',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372052&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287804&width=300',
          'genre': 'Children\'s Music',
        },
      ],
      'fear': [
        {
          'id': 'child_fear_1',
          'title': 'Comfort Song',
          'artist': 'Safe Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372053&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287805&width=300',
          'genre': 'Lullaby',
        },
        {
          'id': 'child_fear_2',
          'title': 'Brave Heart',
          'artist': 'Courage Songs',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372054&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287806&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_fear_3',
          'title': 'Safe Space',
          'artist': 'Comfort Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372055&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287807&width=300',
          'genre': 'Lullaby',
        },
      ],
      'surprise': [
        {
          'id': 'child_surprise_1',
          'title': 'Magical Adventure',
          'artist': 'Wonder Songs',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372056&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287808&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_surprise_2',
          'title': 'Discovery Time',
          'artist': 'Adventure Kids',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372057&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287809&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_surprise_3',
          'title': 'Wonder World',
          'artist': 'Magic Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372058&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287810&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_surprise_4',
          'title': 'Exciting Journey',
          'artist': 'Explorer Songs',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372059&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287811&width=300',
          'genre': 'Children\'s Music',
        },
      ],
      'neutral': [
        {
          'id': 'child_neutral_1',
          'title': 'Fun Learning Time',
          'artist': 'Educational Songs',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372060&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287812&width=300',
          'genre': 'Educational',
        },
        {
          'id': 'child_neutral_2',
          'title': 'Everyday Fun',
          'artist': 'Daily Songs',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372061&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287813&width=300',
          'genre': 'Children\'s Music',
        },
        {
          'id': 'child_neutral_3',
          'title': 'Playtime Melody',
          'artist': 'Kids Zone',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372062&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287814&width=300',
          'genre': 'Children\'s Music',
        },
      ],
    };
  }

  Map<String, List<Map<String, String>>> _getAdultFallbackSongs() {
    return {
      'happy': [
        {
          'id': 'adult_happy_1',
          'title': 'Happy Days',
          'artist': 'Jamendo Artist',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372041&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287793&width=300',
          'genre': 'Pop',
        },
        {
          'id': 'adult_happy_2',
          'title': 'Summer Vibes',
          'artist': 'Independent Musician',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372042&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287794&width=300',
          'genre': 'Electronic',
        },
        {
          'id': 'adult_happy_3',
          'title': 'Dance All Night',
          'artist': 'DJ Fun',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372043&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287795&width=300',
          'genre': 'Dance',
        },
        {
          'id': 'adult_happy_4',
          'title': 'Sunshine',
          'artist': 'Happy Beats',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372044&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287796&width=300',
          'genre': 'Pop',
        },
        {
          'id': 'adult_happy_5',
          'title': 'Good Times',
          'artist': 'Positive Vibes',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372045&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287797&width=300',
          'genre': 'Pop',
        },
        {
          'id': 'adult_happy_6',
          'title': 'Celebration',
          'artist': 'Party Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372046&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287798&width=300',
          'genre': 'Dance',
        },
        {
          'id': 'adult_happy_7',
          'title': 'Joyful Moments',
          'artist': 'Happy Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372047&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287799&width=300',
          'genre': 'Pop',
        },
      ],
      'sad': [
        {
          'id': 'adult_sad_1',
          'title': 'Peaceful Moments',
          'artist': 'Calm Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372048&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287800&width=300',
          'genre': 'Ambient',
        },
        {
          'id': 'adult_sad_2',
          'title': 'Melancholy',
          'artist': 'Sad Songs',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372049&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287801&width=300',
          'genre': 'Acoustic',
        },
        {
          'id': 'adult_sad_3',
          'title': 'Rainy Days',
          'artist': 'Moody Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372050&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287802&width=300',
          'genre': 'Indie',
        },
        {
          'id': 'adult_sad_4',
          'title': 'Heartstrings',
          'artist': 'Emotional Tunes',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372051&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287803&width=300',
          'genre': 'Acoustic',
        },
        {
          'id': 'adult_sad_5',
          'title': 'Solitude',
          'artist': 'Quiet Thoughts',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372052&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287804&width=300',
          'genre': 'Ambient',
        },
      ],
      'angry': [
        {
          'id': 'adult_angry_1',
          'title': 'Power Drive',
          'artist': 'Rock Band',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372053&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287805&width=300',
          'genre': 'Rock',
        },
        {
          'id': 'adult_angry_2',
          'title': 'Rage',
          'artist': 'Metal Heads',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372054&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287806&width=300',
          'genre': 'Metal',
        },
        {
          'id': 'adult_angry_3',
          'title': 'Thunder',
          'artist': 'Hard Rock',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372055&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287807&width=300',
          'genre': 'Rock',
        },
        {
          'id': 'adult_angry_4',
          'title': 'Fury',
          'artist': 'Angry Beats',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372056&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287808&width=300',
          'genre': 'Metal',
        },
        {
          'id': 'adult_angry_5',
          'title': 'Intensity',
          'artist': 'Power Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372057&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287809&width=300',
          'genre': 'Rock',
        },
      ],
      'fear': [
        {
          'id': 'adult_fear_1',
          'title': 'Dark Passage',
          'artist': 'Mystery Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372058&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287810&width=300',
          'genre': 'Ambient',
        },
        {
          'id': 'adult_fear_2',
          'title': 'Echoes',
          'artist': 'Cinematic Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372059&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287811&width=300',
          'genre': 'Cinematic',
        },
        {
          'id': 'adult_fear_3',
          'title': 'Shadows',
          'artist': 'Dark Ambient',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372060&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287812&width=300',
          'genre': 'Ambient',
        },
      ],
      'surprise': [
        {
          'id': 'adult_surprise_1',
          'title': 'Unexpected',
          'artist': 'Surprise Artist',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372061&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287813&width=300',
          'genre': 'Electronic',
        },
        {
          'id': 'adult_surprise_2',
          'title': 'Twist',
          'artist': 'Unexpected Beats',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372062&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287814&width=300',
          'genre': 'Dance',
        },
        {
          'id': 'adult_surprise_3',
          'title': 'Revelation',
          'artist': 'Discovery Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372063&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287815&width=300',
          'genre': 'Electronic',
        },
        {
          'id': 'adult_surprise_4',
          'title': 'Wonder',
          'artist': 'Amazing Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372064&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287816&width=300',
          'genre': 'Pop',
        },
        {
          'id': 'adult_surprise_5',
          'title': 'Astonishing',
          'artist': 'Surprise Hits',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372065&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287817&width=300',
          'genre': 'Dance',
        },
        {
          'id': 'adult_surprise_6',
          'title': 'Unexpected Joy',
          'artist': 'Happy Surprise',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372066&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287818&width=300',
          'genre': 'Pop',
        },
        {
          'id': 'adult_surprise_7',
          'title': 'Magic Moment',
          'artist': 'Special Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372067&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287819&width=300',
          'genre': 'Electronic',
        },
      ],
      'neutral': [
        {
          'id': 'adult_neutral_1',
          'title': 'Chillout Session',
          'artist': 'Lounge Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372068&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287820&width=300',
          'genre': 'Lounge',
        },
        {
          'id': 'adult_neutral_2',
          'title': 'Relaxing Time',
          'artist': 'Chill Beats',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372069&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287821&width=300',
          'genre': 'Jazz',
        },
        {
          'id': 'adult_neutral_3',
          'title': 'Mellow Mood',
          'artist': 'Smooth Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372070&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287822&width=300',
          'genre': 'Jazz',
        },
        {
          'id': 'adult_neutral_4',
          'title': 'Easy Listening',
          'artist': 'Background Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372071&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287823&width=300',
          'genre': 'Lounge',
        },
        {
          'id': 'adult_neutral_5',
          'title': 'Calm Waters',
          'artist': 'Peaceful Tunes',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372072&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287824&width=300',
          'genre': 'Ambient',
        },
      ],
      'disgust': [
        {
          'id': 'adult_disgust_1',
          'title': 'Experimental Sound',
          'artist': 'Alternative Beats',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372073&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287825&width=300',
          'genre': 'Experimental',
        },
        {
          'id': 'adult_disgust_2',
          'title': 'Unconventional',
          'artist': 'Different Sounds',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372074&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287826&width=300',
          'genre': 'Alternative',
        },
        {
          'id': 'adult_disgust_3',
          'title': 'Unique Vibes',
          'artist': 'Original Music',
          'audio': 'https://mp3l.jamendo.com/?trackid=1372075&format=mp31',
          'image':
              'https://usercontent.jamendo.com?type=album&id=287827&width=300',
          'genre': 'Experimental',
        },
      ],
    };
  }

  Future<void> _playSong(
    String url,
    String title,
    String artist,
    String image,
    String songId,
  ) async {
    debugPrint("🎵 Attempting to play: $title");
    debugPrint("🔗 Audio URL: $url");

    if (url.isEmpty) {
      debugPrint("❌ ERROR: Empty audio URL for $title");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cannot play: No audio URL available',
            style: GoogleFonts.manrope(color: textPrimary),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    try {
      _previewTimer?.cancel();
      await _player.stop();

      debugPrint("🔄 Setting audio source...");
      await _player.setUrl(url);

      debugPrint("▶️ Starting playback...");
      await _player.play();

      setState(() {
        _currentAudio = url;
        _currentTitle = title;
        _currentArtist = artist;
        _currentImage = image;
        _currentSongId = songId;
        _isPlaying = true;
      });

      debugPrint("✅ Playback started successfully");

      await _statsService.recordSongPlay({
        'id': songId,
        'title': title,
        'artist': artist,
        'audio': url,
        'image': image,
      });

      _previewTimer = Timer(const Duration(seconds: 30), () {
        if (_isPlaying) {
          _player.pause();
          setState(() => _isPlaying = false);
        }
      });

      _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          _previewTimer?.cancel();
          setState(() => _isPlaying = false);
        }
      });
    } catch (e) {
      debugPrint("❌ Playback error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to load audio. Please try another song.',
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
  }

  @override
  Widget build(BuildContext context) {
    final emotion = widget.emotion;
    final prettyEmotion = emotion[0].toUpperCase() + emotion.substring(1);
    final emotionEmoji = _getEmotionEmoji(emotion);
    final ageEmoji = _getAgeEmoji();
    final accentColor = _getAccentColor();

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
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                emotionEmoji,
                style: TextStyle(fontSize: responsiveText(context, 28)),
              ),
              const SizedBox(width: 4),
              Text(
                ageEmoji,
                style: TextStyle(fontSize: responsiveText(context, 24)),
              ),
              const SizedBox(width: 8),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '$prettyEmotion ',
                      style: GoogleFonts.poppins(
                        fontSize: responsiveText(context, 24),
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    TextSpan(
                      text: 'Music',
                      style: GoogleFonts.poppins(
                        fontSize: responsiveText(context, 24),
                        fontWeight: FontWeight.w800,
                        color: accentColor,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ).animate().fadeIn(duration: 500.ms).slideX(begin: 0.1),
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
              MaterialPageRoute(builder: (context) => const CameraScreen()),
            ),
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/grid_pattern.png'),
              repeat: ImageRepeat.repeat,
              opacity: 0.05,
            ),
          ),
          child: _isLoading
              ? _buildLoadingWidget()
              : _buildContent(
                  emotion,
                  prettyEmotion,
                  emotionEmoji,
                  accentColor,
                ),
        ),
        bottomNavigationBar: _currentAudio != null
            ? _buildMiniPlayer(accentColor)
            : null,
      ),
    );
  }

  Widget _buildLoadingWidget() {
    final accentColor = _getAccentColor();
    return Center(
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
            child: SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                color: accentColor,
                strokeWidth: 3,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            widget.isChild
                ? 'Finding fun songs for you...'
                : 'Finding your perfect songs...',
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

  Widget _buildContent(
    String emotion,
    String prettyEmotion,
    String emotionEmoji,
    Color accentColor,
  ) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(
                constraints,
                prettyEmotion,
                emotionEmoji,
                accentColor,
              ),
              _buildSectionTitle(constraints, accentColor),
              const SizedBox(height: 16),
              Flexible(
                child: _songs.isEmpty
                    ? _buildEmptyState(constraints)
                    : _buildSongsList(constraints, accentColor),
              ),
              SizedBox(height: _currentAudio != null ? 120 : 20),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(
    BoxConstraints constraints,
    String prettyEmotion,
    String emotionEmoji,
    Color accentColor,
  ) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: constraints.maxWidth < 400 ? 16 : 24,
        vertical: 16,
      ),
      padding: EdgeInsets.all(constraints.maxWidth < 400 ? 16 : 24),
      decoration: BoxDecoration(
        color: secondaryBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withOpacity(0.3)),
                ),
                child: Text(emotionEmoji, style: const TextStyle(fontSize: 32)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isChild
                          ? 'Fun songs for $prettyEmotion kids!'
                          : 'Perfect for when you feel $prettyEmotion',
                      style: GoogleFonts.poppins(
                        fontSize: responsiveText(context, 18),
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.isChild
                          ? 'Kid-friendly music just for you'
                          : 'Curated for ${widget.ageCategory.toLowerCase()}s',
                      style: GoogleFonts.manrope(
                        color: textSecondary,
                        fontSize: responsiveText(context, 14),
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildInfoChip(
                '${_songs.length} songs',
                Icons.music_note_rounded,
                accentColor,
              ),
              _buildInfoChip(
                widget.ageCategory,
                widget.isChild ? Icons.child_care : Icons.person,
                accentColor,
              ),
              if (widget.apiRecommendations.isNotEmpty)
                _buildInfoChip('AI Selected', Icons.auto_awesome, accentColor),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.1);
  }

  Widget _buildInfoChip(String label, IconData icon, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accentColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.manrope(
              fontSize: responsiveText(context, 12),
              color: accentColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BoxConstraints constraints, Color accentColor) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: constraints.maxWidth < 400 ? 16 : 24,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.queue_music_rounded,
              color: accentColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Recommended Tracks',
            style: GoogleFonts.poppins(
              color: textPrimary,
              fontSize: responsiveText(context, 20),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BoxConstraints constraints) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: EdgeInsets.symmetric(
          horizontal: constraints.maxWidth < 400 ? 16 : 24,
        ),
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
                size: 48,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No songs available',
              style: GoogleFonts.poppins(
                color: textPrimary,
                fontSize: responsiveText(context, 18),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongsList(BoxConstraints constraints, Color accentColor) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(
        horizontal: constraints.maxWidth < 400 ? 16 : 24,
        vertical: 8,
      ),
      itemCount: _songs.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final song = _songs[index];
        final hasAudio = song['audio']?.isNotEmpty == true;
        return _buildSongCard(song, hasAudio, index, constraints, accentColor);
      },
    );
  }

  Widget _buildSongCard(
    Map<String, dynamic> song,
    bool hasAudio,
    int index,
    BoxConstraints constraints,
    Color accentColor,
  ) {
    return GestureDetector(
      onTap: hasAudio
          ? () => _playSong(
              song['audio'],
              song['title'],
              song['artist'],
              song['image'],
              song['id']?.toString() ??
                  DateTime.now().millisecondsSinceEpoch.toString(),
            )
          : null,
      child:
          Container(
                padding: const EdgeInsets.all(16),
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
                child: Row(
                  children: [
                    Container(
                      width: constraints.maxWidth < 400 ? 50 : 60,
                      height: constraints.maxWidth < 400 ? 50 : 60,
                      decoration: BoxDecoration(
                        color: cardBorder,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: song['image']?.isNotEmpty == true
                            ? Image.network(
                                song['image'],
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _buildPlaceholderArt(accentColor),
                              )
                            : _buildPlaceholderArt(accentColor),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song['title'] ?? 'Unknown Title',
                            style: GoogleFonts.manrope(
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: responsiveText(context, 14),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            song['artist'] ?? 'Unknown Artist',
                            style: GoogleFonts.manrope(
                              color: textSecondary,
                              fontSize: responsiveText(context, 12),
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (song['genre']?.isNotEmpty ?? false)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: accentColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  song['genre'],
                                  style: GoogleFonts.manrope(
                                    color: accentColor,
                                    fontSize: responsiveText(context, 10),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: hasAudio ? accentColor : cardBorder,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: hasAudio
                            ? [
                                BoxShadow(
                                  color: accentColor.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: const EdgeInsets.all(8),
                        icon: Icon(
                          hasAudio ? Icons.play_arrow_rounded : Icons.block,
                          color: textPrimary,
                          size: 20,
                        ),
                        onPressed: hasAudio
                            ? () => _playSong(
                                song['audio'],
                                song['title'],
                                song['artist'],
                                song['image'],
                                song['id']?.toString() ??
                                    DateTime.now().millisecondsSinceEpoch
                                        .toString(),
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              )
              .animate(delay: (index * 100).ms)
              .fadeIn(duration: 500.ms)
              .slideX(begin: 0.2),
    );
  }

  Widget _buildPlaceholderArt(Color accentColor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentColor.withOpacity(0.8), accentColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(
        widget.isChild ? Icons.child_care : Icons.album_rounded,
        color: textPrimary,
        size: 30,
      ),
    );
  }

  Widget _buildMiniPlayer(Color accentColor) {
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
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FullScreenPlayer(
              player: _player,
              title: _currentTitle,
              artist: _currentArtist,
              image: _currentImage,
              isPlaying: _isPlaying,
              onPlayPause: (bool isPlaying) =>
                  setState(() => _isPlaying = isPlaying),
              songData: {
                'id':
                    _currentSongId ??
                    _currentAudio ??
                    DateTime.now().millisecondsSinceEpoch.toString(),
                'title': _currentTitle ?? 'Unknown',
                'artist': _currentArtist ?? 'Unknown',
                'image': _currentImage ?? '',
                'audio': _currentAudio ?? '',
              },
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Container(
              margin: EdgeInsets.all(constraints.maxWidth < 400 ? 12 : 16),
              padding: EdgeInsets.all(constraints.maxWidth < 400 ? 12 : 16),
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
                      stream: _player.positionStream,
                      builder: (context, snapshot) {
                        final position = snapshot.data ?? Duration.zero;
                        final total =
                            _player.duration ?? const Duration(seconds: 1);
                        final progress =
                            position.inMilliseconds / total.inMilliseconds;
                        return FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  accentColor,
                                  accentColor.withOpacity(0.7),
                                ],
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
                        width: constraints.maxWidth < 400 ? 40 : 48,
                        height: constraints.maxWidth < 400 ? 40 : 48,
                        decoration: BoxDecoration(
                          color: cardBorder,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _currentImage?.isNotEmpty ?? false
                              ? Image.network(
                                  _currentImage!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _buildMiniPlayerPlaceholder(accentColor),
                                )
                              : _buildMiniPlayerPlaceholder(accentColor),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _currentTitle ?? 'Unknown',
                              style: GoogleFonts.manrope(
                                color: textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: responsiveText(context, 14),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _currentArtist ?? 'Unknown Artist',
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
                      Container(
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accentColor.withOpacity(0.3),
                          ),
                        ),
                        child: IconButton(
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.all(10),
                          iconSize: constraints.maxWidth < 400 ? 20 : 24,
                          icon: Icon(
                            _isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: accentColor,
                          ),
                          onPressed: () {
                            if (_isPlaying) {
                              _player.pause();
                              _previewTimer?.cancel();
                            } else {
                              _player.play();
                              _previewTimer = Timer(
                                Duration(
                                  seconds: 30 - _player.position.inSeconds,
                                ),
                                () {
                                  if (_isPlaying) {
                                    _player.pause();
                                    setState(() => _isPlaying = false);
                                  }
                                },
                              );
                            }
                            setState(() => _isPlaying = !_isPlaying);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.red.withOpacity(0.3),
                          ),
                        ),
                        child: IconButton(
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.all(10),
                          iconSize: constraints.maxWidth < 400 ? 16 : 20,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.red,
                          ),
                          onPressed: () {
                            _player.stop();
                            _previewTimer?.cancel();
                            setState(() {
                              _currentAudio = null;
                              _currentTitle = null;
                              _currentArtist = null;
                              _currentImage = null;
                              _currentSongId = null;
                              _isPlaying = false;
                            });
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

  Widget _buildMiniPlayerPlaceholder(Color accentColor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentColor.withOpacity(0.8), accentColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(
        widget.isChild ? Icons.child_care : Icons.music_note_rounded,
        color: textPrimary,
        size: 20,
      ),
    );
  }
}
