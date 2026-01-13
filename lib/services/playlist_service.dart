// services/playlist_service_firestore.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/playlist_model.dart';

class PlaylistServiceFirestore {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String _playlistsCollection = 'playlists';
  static const String _likedSongsCollection = 'liked_songs';
  static const String _dislikedSongsCollection = 'disliked_songs';
  static const String _likedPlaylistId = 'liked_songs_playlist';

  /// Ensure user is signed in
  String _uidOrThrow() {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No authenticated user.');
    return user.uid;
  }

  /// Convert Firestore doc -> Playlist model
  Playlist _playlistFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Playlist(
      id: doc.id,
      name: data['name']?.toString() ?? '',
      songs:
          (data['songs'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
    );
  }

  /// GET all playlists (includes Liked Songs synthesized)
  Future<List<Playlist>> getPlaylists() async {
    final uid = _uidOrThrow();

    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .get();

    final playlists = snap.docs.map(_playlistFromDoc).toList();

    // Build Liked Songs playlist from liked_songs collection
    final likedSongsData = await getLikedSongsData();

    final likedPlaylist = Playlist(
      id: _likedPlaylistId,
      name: '❤️ Liked Songs',
      songs: likedSongsData,
    );

    // Ensure liked playlist is first and not duplicated
    playlists.removeWhere((p) => p.id == _likedPlaylistId);
    return [likedPlaylist, ...playlists];
  }

  /// CREATE/UPDATE single playlist document
  Future<void> savePlaylist(Playlist playlist) async {
    final uid = _uidOrThrow();

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(playlist.id);

    final data = playlist.toJson();

    await docRef.set(data, SetOptions(merge: true));
  }

  /// CREATE playlist (generates id if not provided)
  Future<String> addPlaylist(String name) async {
    final uid = _uidOrThrow();

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(); // auto-id

    final playlist = Playlist(id: docRef.id, name: name, songs: []);

    await docRef.set(playlist.toJson());

    return docRef.id;
  }

  /// UPDATE playlist details
  Future<void> updatePlaylist({
    required String playlistId,
    required String name,
  }) async {
    final uid = _uidOrThrow();

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(playlistId);

    await docRef.update({'name': name});
  }

  /// DELETE playlist
  Future<void> deletePlaylist(String playlistId) async {
    final uid = _uidOrThrow();
    if (playlistId == _likedPlaylistId)
      return; // cannot delete synthesized liked playlist

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(playlistId);

    await docRef.delete();
  }

  /// Add single song to playlist (prevents duplicates)
  Future<void> addSongToPlaylist(
    String playlistId,
    Map<String, dynamic> song,
  ) async {
    final uid = _uidOrThrow();

    if (playlistId == _likedPlaylistId) {
      await likeSong(song);
      return;
    }

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(playlistId);

    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(docRef);
      if (!snapshot.exists) {
        // Create playlist if doesn't exist
        final playlist = Playlist(id: playlistId, name: '', songs: [song]);
        tx.set(docRef, playlist.toJson());
        return;
      }

      final data = snapshot.data()!;
      final songs =
          (data['songs'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [];

      final songId = song['id']?.toString() ?? '';
      final exists = songs.any((s) => s['id']?.toString() == songId);
      if (!exists) {
        songs.add(song);
        tx.update(docRef, {'songs': songs});
      }
    });
  }

  /// Add multiple songs
  Future<void> addSongsToPlaylist(
    String playlistId,
    List<Map<String, dynamic>> songs,
  ) async {
    for (final song in songs) {
      await addSongToPlaylist(playlistId, song);
    }
  }

  /// LIKE SONG: save song as a document in liked_songs collection
  Future<void> likeSong(Map<String, dynamic> song) async {
    final uid = _uidOrThrow();
    final songId = song['id']?.toString() ?? '';
    if (songId.isEmpty) throw Exception('Song must have an id');

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_likedSongsCollection)
        .doc(songId);

    await docRef.set(song);

    // Also ensure if it exists in disliked collection it is removed
    final dislikedRef = _db
        .collection('users')
        .doc(uid)
        .collection(_dislikedSongsCollection)
        .doc(songId);

    final dislikedSnap = await dislikedRef.get();
    if (dislikedSnap.exists) {
      await dislikedRef.delete();
    }
  }

  /// UNLIKE SONG
  Future<void> unlikeSong(String songId) async {
    final uid = _uidOrThrow();
    if (songId.isEmpty) return;

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_likedSongsCollection)
        .doc(songId);

    await docRef.delete();
  }

  /// TOGGLE like status
  Future<void> toggleLikeSong(Map<String, dynamic> song) async {
    final songId = song['id']?.toString() ?? '';
    final isLiked = await isSongLiked(songId);
    if (isLiked) {
      await unlikeSong(songId);
    } else {
      await likeSong(song);
    }
  }

  /// CHECK if song is liked
  Future<bool> isSongLiked(String songId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_likedSongsCollection)
        .doc(songId);

    final snap = await docRef.get();
    return snap.exists;
  }

  /// Get liked songs data
  Future<List<Map<String, dynamic>>> getLikedSongsData() async {
    final uid = _uidOrThrow();

    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection(_likedSongsCollection)
        .get();

    return snap.docs.map((d) => d.data()).toList();
  }

  /// REMOVE SONG from playlist or from liked songs if playlistId is liked playlist
  Future<void> removeSong(String playlistId, String songId) async {
    final uid = _uidOrThrow();
    if (playlistId == _likedPlaylistId) {
      await unlikeSong(songId);
      return;
    }

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(playlistId);

    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(docRef);
      if (!snapshot.exists) return;

      final data = snapshot.data()!;
      final songs =
          (data['songs'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [];

      songs.removeWhere((s) => s['id']?.toString() == songId.toString());
      tx.update(docRef, {'songs': songs});
    });
  }

  /// Get single playlist by id (handles liked songs specially)
  Future<Playlist?> getPlaylistById(String id) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;

    if (id == _likedPlaylistId) {
      final liked = await getLikedSongsData();
      return Playlist(
        id: _likedPlaylistId,
        name: '❤️ Liked Songs',
        songs: liked,
      );
    }

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_playlistsCollection)
        .doc(id);

    final snap = await docRef.get();
    if (!snap.exists) return null;

    return _playlistFromDoc(snap);
  }

  /// Get liked songs playlist id
  String getLikedSongsPlaylistId() => _likedPlaylistId;

  /// DISLIKE SONG
  Future<void> dislikeSong(Map<String, dynamic> song) async {
    final uid = _uidOrThrow();
    final songId = song['id']?.toString() ?? '';
    if (songId.isEmpty) throw Exception('Song must have an id');

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_dislikedSongsCollection)
        .doc(songId);

    await docRef.set(song);

    // If liked, remove like
    final likedRef = _db
        .collection('users')
        .doc(uid)
        .collection(_likedSongsCollection)
        .doc(songId);

    final likedSnap = await likedRef.get();
    if (likedSnap.exists) {
      await likedRef.delete();
    }
  }

  /// REMOVE FROM DISLIKED
  Future<void> removeDislikedSong(String songId) async {
    final uid = _uidOrThrow();
    if (songId.isEmpty) return;

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_dislikedSongsCollection)
        .doc(songId);

    await docRef.delete();
  }

  /// CHECK if song is disliked
  Future<bool> isSongDisliked(String songId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final docRef = _db
        .collection('users')
        .doc(uid)
        .collection(_dislikedSongsCollection)
        .doc(songId);

    final snap = await docRef.get();
    return snap.exists;
  }

  /// Get all disliked song IDs
  Future<List<String>> getDislikedSongIds() async {
    final uid = _uidOrThrow();

    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection(_dislikedSongsCollection)
        .get();

    return snap.docs.map((d) => d.id).toList();
  }

  /// Filter out disliked songs from list
  Future<List<Map<String, dynamic>>> filterDislikedSongs(
    List<Map<String, dynamic>> songs,
  ) async {
    final dislikedIds = await getDislikedSongIds();
    return songs.where((song) {
      final songId = song['id']?.toString() ?? '';
      return !dislikedIds.contains(songId);
    }).toList();
  }

  /// Clear local caches — DO NOT delete server-side data here. This is intended
  /// to clear any local-only caches if you keep some cached state.
  Future<void> clearLocalCache() async {
    // No-op for now — keep for API parity with previous service
    return Future.value();
  }

  /// Get playlist stats
  Future<Map<String, dynamic>> getPlaylistStats(String playlistId) async {
    final playlist = await getPlaylistById(playlistId);
    if (playlist == null) return {};

    final totalSongs = playlist.songs.length;
    final totalDuration = playlist.songs.fold<int>(0, (prev, song) {
      final duration = song['duration'] ?? 0;
      return prev + (duration is int ? duration : 0);
    });

    return {
      'totalSongs': totalSongs,
      'totalDurationSeconds': totalDuration,
      'averageDurationSeconds': totalSongs > 0
          ? (totalDuration ~/ totalSongs)
          : 0,
    };
  }

  /// Optional helper: migrate existing SharedPreferences data into Firestore.
  /// Keep this out of production if you don't use SharedPreferences anymore.
  Future<void> migrateLocalPlaylistsToFirestore(
    List<Playlist> localPlaylists,
  ) async {
    final uid = _uidOrThrow();
    final batch = _db.batch();

    for (final p in localPlaylists) {
      final docRef = _db
          .collection('users')
          .doc(uid)
          .collection(_playlistsCollection)
          .doc(p.id);

      batch.set(docRef, p.toJson());
    }

    await batch.commit();
  }
}
