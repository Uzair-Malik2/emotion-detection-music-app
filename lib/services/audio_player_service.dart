// services/audio_player_service.dart
import 'package:just_audio/just_audio.dart';

class AudioPlayerService {
  // Singleton instance with static getter
  static final AudioPlayerService _instance = AudioPlayerService._internal();

  factory AudioPlayerService() => _instance;

  AudioPlayerService._internal();

  // Single audio player instance
  final AudioPlayer _player = AudioPlayer();

  // Current song data
  String? _currentTitle;
  String? _currentArtist;
  String? _currentAudio;
  String? _currentImage;
  String? _currentSongId;
  bool _isPlaying = false;

  // Playback completion listener
  bool _isInitialized = false;

  // Getters
  AudioPlayer get player => _player;
  String? get currentTitle => _currentTitle;
  String? get currentArtist => _currentArtist;
  String? get currentAudio => _currentAudio;
  String? get currentImage => _currentImage;
  String? get currentSongId => _currentSongId;
  bool get isPlaying => _isPlaying;

  // Play song method
  Future<void> playSong({
    required String audioUrl,
    required String title,
    required String artist,
    required String image,
    required String songId,
  }) async {
    try {
      // If playing a different song, stop current
      if (_currentAudio != null && _currentAudio != audioUrl) {
        await _player.stop();
      }

      // Update current song data
      updateCurrentSong(
        title: title,
        artist: artist,
        audio: audioUrl,
        image: image,
        songId: songId,
      );

      // Set up player
      await _player.setUrl(audioUrl);
      await _player.play();
      _isPlaying = true;

      // Initialize completion listener if not already done
      if (!_isInitialized) {
        _player.playerStateStream.listen((state) {
          if (state.processingState == ProcessingState.completed) {
            _isPlaying = false;
          }
        });
        _isInitialized = true;
      }
    } catch (e) {
      print('Error playing song: $e');
      rethrow;
    }
  }

  // Methods to update current song
  void updateCurrentSong({
    required String title,
    required String artist,
    required String audio,
    required String image,
    required String songId,
  }) {
    _currentTitle = title;
    _currentArtist = artist;
    _currentAudio = audio;
    _currentImage = image;
    _currentSongId = songId;
  }

  void setIsPlaying(bool playing) {
    _isPlaying = playing;
  }

  // Toggle play/pause
  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play();
    }
    _isPlaying = !_isPlaying;
  }

  // Clear current song (when user clicks close)
  Future<void> clearCurrentSong() async {
    await _player.stop();
    _currentTitle = null;
    _currentArtist = null;
    _currentAudio = null;
    _currentImage = null;
    _currentSongId = null;
    _isPlaying = false;
  }

  // Stop and clear (called on logout)
  Future<void> stopAndClear() async {
    await _player.stop();
    clearCurrentSong();
  }

  // Dispose (only call on app termination)
  Future<void> dispose() async {
    await _player.dispose();
  }
}
