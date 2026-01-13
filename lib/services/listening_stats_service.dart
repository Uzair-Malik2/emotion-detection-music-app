// services/listening_stats_service.dart
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ListeningStatsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;

  /// Get reference to user's listening history collection
  CollectionReference? get _listeningHistoryRef {
    if (_userId == null) return null;
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('listening_history');
  }

  /// Get reference to user stats document
  DocumentReference? get _userStatsRef {
    if (_userId == null) return null;
    return _firestore.collection('users').doc(_userId);
  }

  /// Record when a song is played
  Future<void> recordSongPlay(Map<String, dynamic> song) async {
    if (_userId == null) {
      print('User not authenticated - cannot record play');
      return;
    }

    try {
      final currentWeek = _getWeekNumber(DateTime.now());
      final currentYear = DateTime.now().year;
      final songId = song['id']?.toString() ?? song['title'] ?? 'unknown';

      // Create play record
      await _listeningHistoryRef!.add({
        'songId': songId,
        'song': song,
        'timestamp': FieldValue.serverTimestamp(),
        'week': currentWeek,
        'year': currentYear,
      });

      // Update weekly stats
      await _updateWeeklyStats(song, currentWeek, currentYear, songId);

      // Update artist stats
      await _updateArtistStats(song);
    } catch (e) {
      print('Error recording song play: $e');
    }
  }

  /// Get current week number
  int _getWeekNumber(DateTime date) {
    final firstDayOfYear = DateTime(date.year, 1, 1);
    final daysDifference = date.difference(firstDayOfYear).inDays;
    return ((daysDifference + firstDayOfYear.weekday) / 7).ceil();
  }

  /// Update weekly statistics
  Future<void> _updateWeeklyStats(
    Map<String, dynamic> song,
    int week,
    int year,
    String songId,
  ) async {
    if (_userId == null) return;

    try {
      final weekKey = '${year}_week_$week';
      final weeklyStatsRef = _userStatsRef!
          .collection('weekly_stats')
          .doc(weekKey);

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(weeklyStatsRef);

        if (!snapshot.exists) {
          // Create new week stats
          transaction.set(weeklyStatsRef, {
            'songs': {
              songId: {'song': song, 'playCount': 1},
            },
            'totalPlays': 1,
            'startDate': FieldValue.serverTimestamp(),
            'week': week,
            'year': year,
          });
        } else {
          // Update existing week stats
          final data = snapshot.data() as Map<String, dynamic>;
          final songs = Map<String, dynamic>.from(data['songs'] ?? {});

          if (songs.containsKey(songId)) {
            songs[songId]['playCount'] = (songs[songId]['playCount'] ?? 0) + 1;
          } else {
            songs[songId] = {'song': song, 'playCount': 1};
          }

          transaction.update(weeklyStatsRef, {
            'songs': songs,
            'totalPlays': FieldValue.increment(1),
          });
        }
      });
    } catch (e) {
      print('Error updating weekly stats: $e');
    }
  }

  /// Update artist statistics
  Future<void> _updateArtistStats(Map<String, dynamic> song) async {
    if (_userId == null) return;

    try {
      final artist = song['artist'] ?? 'Unknown Artist';
      final songId = song['id']?.toString() ?? song['title'] ?? 'unknown';
      final artistStatsRef = _userStatsRef!
          .collection('artist_stats')
          .doc(artist);

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(artistStatsRef);

        if (!snapshot.exists) {
          // Create new artist stats
          transaction.set(artistStatsRef, {
            'artist': artist,
            'playCount': 1,
            'songs': {songId: song},
            'firstPlayed': FieldValue.serverTimestamp(),
            'lastPlayed': FieldValue.serverTimestamp(),
          });
        } else {
          // Update existing artist stats
          final data = snapshot.data() as Map<String, dynamic>;
          final songs = Map<String, dynamic>.from(data['songs'] ?? {});
          songs[songId] = song;

          transaction.update(artistStatsRef, {
            'playCount': FieldValue.increment(1),
            'songs': songs,
            'lastPlayed': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (e) {
      print('Error updating artist stats: $e');
    }
  }

  /// Get listening stats for current week
  Future<Map<String, dynamic>> getCurrentWeekStats() async {
    if (_userId == null) return {};

    try {
      final currentWeek = _getWeekNumber(DateTime.now());
      final currentYear = DateTime.now().year;
      final weekKey = '${currentYear}_week_$currentWeek';

      final doc = await _userStatsRef!
          .collection('weekly_stats')
          .doc(weekKey)
          .get();

      return doc.exists ? doc.data() as Map<String, dynamic> : {};
    } catch (e) {
      print('Error getting current week stats: $e');
      return {};
    }
  }

  /// Get listening stats for previous week
  Future<Map<String, dynamic>> getPreviousWeekStats() async {
    if (_userId == null) return {};

    try {
      final previousWeekDate = DateTime.now().subtract(const Duration(days: 7));
      final previousWeek = _getWeekNumber(previousWeekDate);
      final year = previousWeekDate.year;
      final weekKey = '${year}_week_$previousWeek';

      final doc = await _userStatsRef!
          .collection('weekly_stats')
          .doc(weekKey)
          .get();

      return doc.exists ? doc.data() as Map<String, dynamic> : {};
    } catch (e) {
      print('Error getting previous week stats: $e');
      return {};
    }
  }

  /// Get top songs for a specific week
  Future<List<Map<String, dynamic>>> getTopSongsForWeek(int weekOffset) async {
    if (_userId == null) return [];

    try {
      final targetDate = DateTime.now().subtract(
        Duration(days: 7 * weekOffset),
      );
      final weekNumber = _getWeekNumber(targetDate);
      final year = targetDate.year;
      final weekKey = '${year}_week_$weekNumber';

      final doc = await _userStatsRef!
          .collection('weekly_stats')
          .doc(weekKey)
          .get();

      if (!doc.exists) return [];

      final data = doc.data() as Map<String, dynamic>;
      final songs = data['songs'] as Map<String, dynamic>? ?? {};

      // Convert to list and sort by play count
      final songsList = songs.entries.map((entry) {
        final value = entry.value as Map<String, dynamic>;
        return {'song': value['song'], 'playCount': value['playCount'] ?? 0};
      }).toList();

      songsList.sort(
        (a, b) => (b['playCount'] as int).compareTo(a['playCount'] as int),
      );

      return songsList.take(10).toList();
    } catch (e) {
      print('Error getting top songs for week: $e');
      return [];
    }
  }

  /// Get top artists
  Future<List<Map<String, dynamic>>> getTopArtists({int limit = 10}) async {
    if (_userId == null) return [];

    try {
      final snapshot = await _userStatsRef!
          .collection('artist_stats')
          .orderBy('playCount', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'artist': data['artist'] ?? 'Unknown',
          'playCount': data['playCount'] ?? 0,
          'songCount': (data['songs'] as Map?)?.length ?? 0,
          'lastPlayed': data['lastPlayed'],
        };
      }).toList();
    } catch (e) {
      print('Error getting top artists: $e');
      return [];
    }
  }

  /// Get recent listening history
  Future<List<Map<String, dynamic>>> getRecentHistory({int limit = 50}) async {
    if (_userId == null) return [];

    try {
      final snapshot = await _listeningHistoryRef!
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'song': data['song'],
          'timestamp': (data['timestamp'] as Timestamp?)?.toDate(),
          'week': data['week'],
          'year': data['year'],
        };
      }).toList();
    } catch (e) {
      print('Error getting recent history: $e');
      return [];
    }
  }

  /// Get total listening time (estimated)
  Future<Map<String, dynamic>> getTotalStats() async {
    if (_userId == null)
      return {
        'totalPlays': 0,
        'estimatedHours': 0,
        'uniqueSongs': 0,
        'uniqueArtists': 0,
      };

    try {
      // Get total play count
      final historySnapshot = await _listeningHistoryRef!.get();
      final totalPlays = historySnapshot.docs.length;

      // Calculate estimated time
      final estimatedMinutes = totalPlays * 3.5;
      final estimatedHours = (estimatedMinutes / 60).round();

      // Get unique songs
      final uniqueSongs = <String>{};
      for (var doc in historySnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final songId = data['songId'] ?? 'unknown';
        uniqueSongs.add(songId);
      }

      // Get unique artists count
      final artistsSnapshot = await _userStatsRef!
          .collection('artist_stats')
          .get();
      final uniqueArtists = artistsSnapshot.docs.length;

      return {
        'totalPlays': totalPlays,
        'estimatedHours': estimatedHours,
        'uniqueSongs': uniqueSongs.length,
        'uniqueArtists': uniqueArtists,
      };
    } catch (e) {
      print('Error getting total stats: $e');
      return {
        'totalPlays': 0,
        'estimatedHours': 0,
        'uniqueSongs': 0,
        'uniqueArtists': 0,
      };
    }
  }

  /// Get songs listened to this week (full list)
  Future<List<Map<String, dynamic>>> getThisWeekSongs() async {
    final currentWeekStats = await getCurrentWeekStats();
    if (currentWeekStats.isEmpty) return [];

    try {
      final songs = currentWeekStats['songs'] as Map<String, dynamic>? ?? {};

      return songs.entries.map((entry) {
        final value = entry.value as Map<String, dynamic>;
        return {'song': value['song'], 'playCount': value['playCount'] ?? 0};
      }).toList();
    } catch (e) {
      print('Error getting this week songs: $e');
      return [];
    }
  }

  /// Clear all statistics (for testing or reset)
  Future<void> clearAllStats() async {
    if (_userId == null) return;

    try {
      // Delete all listening history
      final historySnapshot = await _listeningHistoryRef!.get();
      for (var doc in historySnapshot.docs) {
        await doc.reference.delete();
      }

      // Delete all weekly stats
      final weeklySnapshot = await _userStatsRef!
          .collection('weekly_stats')
          .get();
      for (var doc in weeklySnapshot.docs) {
        await doc.reference.delete();
      }

      // Delete all artist stats
      final artistSnapshot = await _userStatsRef!
          .collection('artist_stats')
          .get();
      for (var doc in artistSnapshot.docs) {
        await doc.reference.delete();
      }

      print('All stats cleared successfully');
    } catch (e) {
      print('Error clearing stats: $e');
    }
  }

  /// Clear all user-specific listening data (useful for logout)
  Future<void> clearUserData() async {
    await clearAllStats();
  }

  /// Check if user is authenticated
  bool isUserAuthenticated() {
    return _userId != null;
  }
}
