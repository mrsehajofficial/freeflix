import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../domain/social_models.dart';

class SocialLocalCache {
  static const String _boxName = 'social_sync_cache_box';
  static const String _tokenKey = 'skystream_social_jwt';
  static const String _serverUrlKey = 'server_url';
  static const String _userKey = 'current_user';
  static const String _ownedPlaylistsKey = 'owned_playlists';
  static const String _sharedPlaylistsKey = 'shared_playlists';
  static const String _ownedPrivateBookmarksKey = 'owned_private_bookmarks';
  static const String _sharedPrivateBookmarksKey = 'shared_private_bookmarks';
  static const String _outgoingFriendsKey = 'outgoing_friends';
  static const String _incomingFriendsKey = 'incoming_friends';

  final FlutterSecureStorage _secureStorage;
  Box<dynamic>? _box;

  SocialLocalCache({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  Future<Box<dynamic>> _ensureBox() async {
    final existing = _box;
    if (existing != null && existing.isOpen) return existing;
    if (Hive.isBoxOpen(_boxName)) {
      _box = Hive.box<dynamic>(_boxName);
      return _box!;
    }
    _box = await Hive.openBox<dynamic>(_boxName);
    return _box!;
  }

  String defaultServerUrl() => '';

  Future<String> getServerUrl() async {
    if (!kDebugMode) return defaultServerUrl();
    final box = await _ensureBox();
    final saved = box.get(_serverUrlKey) as String?;
    if (saved != null && saved.trim().isNotEmpty) return saved.trim();
    return defaultServerUrl();
  }

  Future<void> setServerUrl(String url) async {
    if (!kDebugMode) return;
    final box = await _ensureBox();
    await box.put(_serverUrlKey, url.trim().replaceAll(RegExp(r'/+$'), ''));
  }

  Future<String?> getToken() async {
    try {
      return await _secureStorage.read(key: _tokenKey);
    } catch (_) {
      final box = await _ensureBox();
      return box.get('fallback_jwt') as String?;
    }
  }

  Future<void> saveToken(String? token) async {
    try {
      if (token == null) {
        await _secureStorage.delete(key: _tokenKey);
      } else {
        await _secureStorage.write(key: _tokenKey, value: token);
      }
    } catch (_) {
      final box = await _ensureBox();
      if (token == null) {
        await box.delete('fallback_jwt');
      } else {
        await box.put('fallback_jwt', token);
      }
    }
  }

  Future<SocialUser?> getUser() async {
    final box = await _ensureBox();
    final raw = box.get(_userKey) as String?;
    if (raw == null) return null;
    try {
      return SocialUser.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveUser(SocialUser? user) async {
    final box = await _ensureBox();
    if (user == null) {
      await box.delete(_userKey);
    } else {
      await box.put(_userKey, jsonEncode(user.toJson()));
    }
  }

  Future<List<SharedPlaylist>> getOwnedPlaylists() =>
      _readList(_ownedPlaylistsKey, SharedPlaylist.fromJson);

  Future<void> saveOwnedPlaylists(List<SharedPlaylist> items) =>
      _writeList(_ownedPlaylistsKey, items.map((e) => e.toJson()).toList());

  Future<List<SharedPlaylist>> getSharedPlaylists() =>
      _readList(_sharedPlaylistsKey, SharedPlaylist.fromJson);

  Future<void> saveSharedPlaylists(List<SharedPlaylist> items) =>
      _writeList(_sharedPlaylistsKey, items.map((e) => e.toJson()).toList());

  Future<List<PrivateBookmark>> getOwnedPrivateBookmarks() =>
      _readList(_ownedPrivateBookmarksKey, PrivateBookmark.fromJson);

  Future<void> saveOwnedPrivateBookmarks(List<PrivateBookmark> items) =>
      _writeList(
        _ownedPrivateBookmarksKey,
        items.map((e) => e.toJson()).toList(),
      );

  Future<List<PrivateBookmark>> getSharedPrivateBookmarks() =>
      _readList(_sharedPrivateBookmarksKey, PrivateBookmark.fromJson);

  Future<void> saveSharedPrivateBookmarks(List<PrivateBookmark> items) =>
      _writeList(
        _sharedPrivateBookmarksKey,
        items.map((e) => e.toJson()).toList(),
      );

  Future<List<FriendEntry>> getOutgoingFriends() =>
      _readList(_outgoingFriendsKey, FriendEntry.fromJson);

  Future<void> saveOutgoingFriends(List<FriendEntry> items) =>
      _writeList(_outgoingFriendsKey, items.map((e) => e.toJson()).toList());

  Future<List<FriendEntry>> getIncomingFriends() =>
      _readList(_incomingFriendsKey, FriendEntry.fromJson);

  Future<void> saveIncomingFriends(List<FriendEntry> items) =>
      _writeList(_incomingFriendsKey, items.map((e) => e.toJson()).toList());

  Future<void> clearAccountData() async {
    await saveToken(null);
    await saveUser(null);
    await saveOwnedPlaylists(const []);
    await saveSharedPlaylists(const []);
    await saveOwnedPrivateBookmarks(const []);
    await saveSharedPrivateBookmarks(const []);
    await saveOutgoingFriends(const []);
    await saveIncomingFriends(const []);
  }

  Future<List<T>> _readList<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final box = await _ensureBox();
    final raw = box.get(key) as String?;
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    final box = await _ensureBox();
    await box.put(key, jsonEncode(items));
  }
}
