import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/domain/entity/multimedia_item.dart';
import '../domain/social_models.dart';

class SocialApiException implements Exception {
  final String message;
  final int? statusCode;

  const SocialApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class SocialApiClient {
  final Dio _dio;

  SocialApiClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 12),
            ),
          );

  Options _authOptions(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  String _cleanBaseUrl(String baseUrl) =>
      baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  SocialApiException _mapError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      String msg = error.message ?? 'Network error';
      if (data is Map && data['detail'] != null) {
        msg = data['detail'].toString();
      }
      return SocialApiException(msg, statusCode: error.response?.statusCode);
    }
    return SocialApiException(error.toString());
  }

  Future<({String token, SocialUser user})> register({
    required String baseUrl,
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/auth/register',
        data: {
          'username': username.trim(),
          'email': email.trim(),
          'display_name': (displayName == null || displayName.trim().isEmpty)
              ? username.trim()
              : displayName.trim(),
          'password': password,
        },
      );
      final data = res.data!;
      return (
        token: data['access_token'] as String,
        user: SocialUser.fromJson(
          Map<String, dynamic>.from(data['user'] as Map),
        ),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<({String token, SocialUser user})> login({
    required String baseUrl,
    required String identifier,
    required String password,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/auth/login',
        data: {'identifier': identifier.trim(), 'password': password},
      );
      final data = res.data!;
      return (
        token: data['access_token'] as String,
        user: SocialUser.fromJson(
          Map<String, dynamic>.from(data['user'] as Map),
        ),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<SocialUser> getMe({
    required String baseUrl,
    required String token,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/auth/me',
        options: _authOptions(token),
      );
      return SocialUser.fromJson(res.data!);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<SocialUser>> searchUsers({
    required String baseUrl,
    required String token,
    required String query,
  }) async {
    try {
      final res = await _dio.get<List<dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/users/search',
        queryParameters: {'q': query.trim()},
        options: _authOptions(token),
      );
      return (res.data ?? const [])
          .map((e) => SocialUser.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<({List<FriendEntry> outgoing, List<FriendEntry> incoming})>
  getFriends({required String baseUrl, required String token}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/friends',
        options: _authOptions(token),
      );
      final data = res.data!;
      return (
        outgoing: (data['outgoing'] as List<dynamic>? ?? const [])
            .map(
              (e) => FriendEntry.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        incoming: (data['incoming'] as List<dynamic>? ?? const [])
            .map(
              (e) => FriendEntry.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> setFriend({
    required String baseUrl,
    required String token,
    required String targetUsername,
    required FriendTier tier,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/friends',
        data: {'target_username': targetUsername.trim(), 'tier': tier.apiValue},
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> removeFriend({
    required String baseUrl,
    required String token,
    required String targetUserId,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/friends/$targetUserId',
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<({List<SharedPlaylist> owned, List<SharedPlaylist> sharedWithMe})>
  getPlaylists({required String baseUrl, required String token}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/playlists',
        options: _authOptions(token),
      );
      final data = res.data!;
      return (
        owned: (data['owned'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  SharedPlaylist.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        sharedWithMe: (data['shared_with_me'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  SharedPlaylist.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<SharedPlaylist> createPlaylist({
    required String baseUrl,
    required String token,
    required String name,
    String? description,
    PlaylistVisibility visibility = PlaylistVisibility.closeFriends,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/playlists',
        data: {
          'name': name.trim(),
          'description': description?.trim(),
          'visibility': visibility.apiValue,
        },
        options: _authOptions(token),
      );
      return SharedPlaylist.fromJson(res.data!);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<SharedPlaylist> updatePlaylist({
    required String baseUrl,
    required String token,
    required String playlistId,
    String? name,
    String? description,
    PlaylistVisibility? visibility,
  }) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/playlists/$playlistId',
        data: {
          if (name != null) 'name': name.trim(),
          if (description != null) 'description': description.trim(),
          if (visibility != null) 'visibility': visibility.apiValue,
        },
        options: _authOptions(token),
      );
      return SharedPlaylist.fromJson(res.data!);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> deletePlaylist({
    required String baseUrl,
    required String token,
    required String playlistId,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/playlists/$playlistId',
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<SharedPlaylist> addItemToPlaylist({
    required String baseUrl,
    required String token,
    required String playlistId,
    required MultimediaItem item,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/playlists/$playlistId/items',
        data: {
          'item_url': item.url,
          'title': item.title,
          'poster_url': item.posterUrl,
          'banner_url': item.bannerUrl,
          'content_type': item.contentType.name,
          'provider': item.provider,
          'year': item.year,
          'score': item.score,
          'metadata': item.toJson(),
        },
        options: _authOptions(token),
      );
      return SharedPlaylist.fromJson(res.data!);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<SharedPlaylist> removeItemFromPlaylist({
    required String baseUrl,
    required String token,
    required String playlistId,
    required String itemId,
  }) async {
    try {
      final res = await _dio.delete<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/playlists/$playlistId/items/$itemId',
        options: _authOptions(token),
      );
      return SharedPlaylist.fromJson(res.data!);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<({List<PrivateBookmark> owned, List<PrivateBookmark> sharedWithMe})>
  getPrivateBookmarks({required String baseUrl, required String token}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/private-bookmarks',
        options: _authOptions(token),
      );
      final data = res.data!;
      return (
        owned: (data['owned'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  PrivateBookmark.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        sharedWithMe: (data['shared_with_me'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  PrivateBookmark.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<PrivateBookmark> upsertPrivateBookmark({
    required String baseUrl,
    required String token,
    required MultimediaItem item,
    String? note,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/private-bookmarks',
        data: {
          'item_url': item.url,
          'title': item.title,
          'poster_url': item.posterUrl,
          'banner_url': item.bannerUrl,
          'content_type': item.contentType.name,
          'provider': item.provider,
          'note': note,
          'metadata': item.toJson(),
        },
        options: _authOptions(token),
      );
      return PrivateBookmark.fromJson(res.data!);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> deletePrivateBookmarkByUrl({
    required String baseUrl,
    required String token,
    required String itemUrl,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/private-bookmarks/by-url',
        queryParameters: {'item_url': itemUrl},
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<Map<String, dynamic>>> getWatchHistory({
    required String baseUrl,
    required String token,
  }) async {
    try {
      final res = await _dio.get<List<dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/watch-history',
        options: _authOptions(token),
      );
      return (res.data ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> upsertWatchHistory({
    required String baseUrl,
    required String token,
    required MultimediaItem item,
    required int positionMs,
    required int durationMs,
    String? lastStreamUrl,
    String? lastEpisodeUrl,
    int? season,
    int? episode,
    String? episodeTitle,
    String? episodePosterUrl,
    int? updatedAt,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/watch-history',
        data: {
          'item_url': item.url,
          'title': item.title,
          'poster_url': item.posterUrl,
          'banner_url': item.bannerUrl,
          'content_type': item.contentType.name,
          'provider': item.provider,
          'position_ms': positionMs < 0 ? 0 : positionMs,
          'duration_ms': durationMs < 0 ? 0 : durationMs,
          'last_stream_url': lastStreamUrl,
          'last_episode_url': lastEpisodeUrl,
          'season': season,
          'episode': episode,
          'episode_title': episodeTitle,
          'episode_poster_url': episodePosterUrl,
          'updated_at': updatedAt ?? DateTime.now().millisecondsSinceEpoch,
        },
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> deleteWatchHistory({
    required String baseUrl,
    required String token,
    String? itemUrl,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/watch-history',
        queryParameters: itemUrl == null ? null : {'item_url': itemUrl},
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  String buildWebSocketUrl(String baseUrl) {
    final uri = Uri.parse(_cleanBaseUrl(baseUrl));
    final wsScheme = uri.scheme == 'https' ? 'wss' : 'ws';
    return uri
        .replace(
          scheme: wsScheme,
          path: '${uri.path.replaceAll(RegExp(r'/+$'), '')}/ws',
        )
        .toString();
  }

  Future<void> logoutAll({
    required String baseUrl,
    required String token,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/api/auth/logout-all',
        options: _authOptions(token),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<bool> checkHealth(String baseUrl) async {
    if (baseUrl.trim().isEmpty) return false;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${_cleanBaseUrl(baseUrl)}/health',
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<WebSocket> connectWebSocket({
    required String baseUrl,
    required String token,
  }) async {
    final wsUrl = buildWebSocketUrl(baseUrl);
    try {
      return await WebSocket.connect(
        wsUrl,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
    } catch (_) {
      // Fallback for reverse proxies that strip custom Authorization headers on WS upgrade.
      final uri = Uri.parse(wsUrl).replace(queryParameters: {'token': token});
      return WebSocket.connect(uri.toString()).timeout(const Duration(seconds: 8));
    }
  }

  static Map<String, dynamic>? parseWsMessage(dynamic raw) {
    if (raw is! String || raw == 'pong') return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}
