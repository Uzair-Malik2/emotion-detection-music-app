// models/playlist_model.dart
class Playlist {
  String id;
  String name;
  List<Map<String, dynamic>> songs; // each song from Jamendo API

  Playlist({required this.id, required this.name, required this.songs});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'songs': songs};

  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'],
      name: json['name'],
      songs: List<Map<String, dynamic>>.from(json['songs']),
    );
  }
}
