import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/entity/multimedia_item.dart';
import '../../../core/storage/history_repository.dart';
import '../../library/presentation/history_provider.dart';
import '../data/social_api_client.dart';
import '../data/social_local_cache.dart';
import '../domain/social_models.dart';

@immutable
class SocialState {
  final bool initialized;
  final bool isSyncing;
  final bool isServerOnline;
  final bool isRealtimeConnected;
  final String serverUrl;
  final SocialUser? currentUser;
  final String? errorMessage;
  final List<SharedPlaylist> ownedPlaylists;
  final List<SharedPlaylist> sharedPlaylists;
  final List<PrivateBookmark> ownedPrivateBookmarks;
  final List<PrivateBookmark> sharedPrivateBookmarks;
  final List<FriendEntry> outgoingFriends;
  final List<FriendEntry> incomingFriends;

  const SocialState({
    this.initialized = false,
    this.isSyncing = false,
    this.isServerOnline = false,
    this.isRealtimeConnected = false,
    this.serverUrl = '',
    this.currentUser,
    this.errorMessage,
    this.ownedPlaylists = const [],
    this.sharedPlaylists = const [],
    this.ownedPrivateBookmarks = const [],
    this.sharedPrivateBookmarks = const [],
    this.outgoingFriends = const [],
    this.incomingFriends = const [],
  });

  bool get isLoggedIn => currentUser != null;

  bool isPrivatelyBookmarked(String itemUrl) =>
      ownedPrivateBookmarks.any((b) => b.itemUrl == itemUrl);

  bool isInPlaylist(String playlistId, String itemUrl) {
    final idx = ownedPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return false;
    return ownedPlaylists[idx].items.any((i) => i.itemUrl == itemUrl);
  }

  SocialState copyWith({
    bool? initialized,
    bool? isSyncing,
    bool? isServerOnline,
    bool? isRealtimeConnected,
    String? serverUrl,
    SocialUser? currentUser,
    bool clearUser = false,
    String? errorMessage,
    bool clearError = false,
    List<SharedPlaylist>? ownedPlaylists,
    List<SharedPlaylist>? sharedPlaylists,
    List<PrivateBookmark>? ownedPrivateBookmarks,
    List<PrivateBookmark>? sharedPrivateBookmarks,
    List<FriendEntry>? outgoingFriends,
    List<FriendEntry>? incomingFriends,
  }) {
    return SocialState(
      initialized: initialized ?? this.initialized,
      isSyncing: isSyncing ?? this.isSyncing,
      isServerOnline: isServerOnline ?? this.isServerOnline,
      isRealtimeConnected: isRealtimeConnected ?? this.isRealtimeConnected,
      serverUrl: serverUrl ?? this.serverUrl,
      currentUser: clearUser ? null : (currentUser ?? this.currentUser),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      ownedPlaylists: ownedPlaylists ?? this.ownedPlaylists,
      sharedPlaylists: sharedPlaylists ?? this.sharedPlaylists,
      ownedPrivateBookmarks:
          ownedPrivateBookmarks ?? this.ownedPrivateBookmarks,
      sharedPrivateBookmarks:
          sharedPrivateBookmarks ?? this.sharedPrivateBookmarks,
      outgoingFriends: outgoingFriends ?? this.outgoingFriends,
      incomingFriends: incomingFriends ?? this.incomingFriends,
    );
  }
}

final socialLocalCacheProvider = Provider<SocialLocalCache>(
  (ref) => SocialLocalCache(),
);

final socialApiClientProvider = Provider<SocialApiClient>(
  (ref) => SocialApiClient(),
);

final socialProvider = NotifierProvider<SocialNotifier, SocialState>(
  SocialNotifier.new,
);

class SocialNotifier extends Notifier<SocialState> {
  WebSocket? _ws;
  StreamSubscription<dynamic>? _wsSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _disposed = false;

  SocialLocalCache get _cache => ref.read(socialLocalCacheProvider);
  SocialApiClient get _api => ref.read(socialApiClientProvider);

  @override
  SocialState build() {
    ref.onDispose(() {
      _disposed = true;
      _closeSocket();
    });
    Future.microtask(_bootstrap);
    return SocialState(serverUrl: _cache.defaultServerUrl());
  }

  Future<void> _bootstrap() async {
    final serverUrl = await _cache.getServerUrl();
    final user = await _cache.getUser();
    final token = await _cache.getToken();
    final ownedPlaylists = await _cache.getOwnedPlaylists();
    final sharedPlaylists = await _cache.getSharedPlaylists();
    final ownedPrivate = await _cache.getOwnedPrivateBookmarks();
    final sharedPrivate = await _cache.getSharedPrivateBookmarks();
    final outgoingFriends = await _cache.getOutgoingFriends();
    final incomingFriends = await _cache.getIncomingFriends();

    if (_disposed) return;
    state = state.copyWith(
      initialized: true,
      serverUrl: serverUrl,
      currentUser: user,
      ownedPlaylists: ownedPlaylists,
      sharedPlaylists: sharedPlaylists,
      ownedPrivateBookmarks: ownedPrivate,
      sharedPrivateBookmarks: sharedPrivate,
      outgoingFriends: outgoingFriends,
      incomingFriends: incomingFriends,
    );

    if (token != null && user != null) {
      await syncAll();
      unawaited(_connectWebSocket(serverUrl, token));
    }
  }

  Future<void> setServerUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return;
    await _cache.setServerUrl(cleaned);
    state = state.copyWith(serverUrl: cleaned, clearError: true);
    final token = await _cache.getToken();
    if (token != null && state.isLoggedIn) {
      _closeSocket();
      await syncAll();
      unawaited(_connectWebSocket(cleaned, token));
    }
  }

  Future<void> register({
    required String serverUrl,
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      await setServerUrl(serverUrl);
      final auth = await _api.register(
        baseUrl: state.serverUrl,
        username: username,
        email: email,
        password: password,
        displayName: displayName,
      );
      await _onAuthenticated(auth.token, auth.user);
    } on SocialApiException catch (e) {
      state = state.copyWith(isSyncing: false, errorMessage: e.message);
      rethrow;
    } catch (e) {
      state = state.copyWith(isSyncing: false, errorMessage: e.toString());
      rethrow;
    }
  }

  Future<void> login({
    required String serverUrl,
    required String identifier,
    required String password,
  }) async {
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      await setServerUrl(serverUrl);
      final auth = await _api.login(
        baseUrl: state.serverUrl,
        identifier: identifier,
        password: password,
      );
      await _onAuthenticated(auth.token, auth.user);
    } on SocialApiException catch (e) {
      state = state.copyWith(isSyncing: false, errorMessage: e.message);
      rethrow;
    } catch (e) {
      state = state.copyWith(isSyncing: false, errorMessage: e.toString());
      rethrow;
    }
  }

  Future<void> _onAuthenticated(String token, SocialUser user) async {
    await _cache.saveToken(token);
    await _cache.saveUser(user);
    state = state.copyWith(
      currentUser: user,
      isSyncing: false,
      isServerOnline: true,
      clearError: true,
    );
    await syncAll();
    unawaited(_connectWebSocket(state.serverUrl, token));
  }

  Future<void> logout({bool revokeAllDevices = false}) async {
    if (revokeAllDevices) {
      final token = await _cache.getToken();
      if (token != null) {
        try {
          await _api.logoutAll(baseUrl: state.serverUrl, token: token);
        } catch (_) {}
      }
    }
    _closeSocket();
    await _cache.clearAccountData();
    state = state.copyWith(
      clearUser: true,
      isServerOnline: false,
      isRealtimeConnected: false,
      ownedPlaylists: const [],
      sharedPlaylists: const [],
      ownedPrivateBookmarks: const [],
      sharedPrivateBookmarks: const [],
      outgoingFriends: const [],
      incomingFriends: const [],
      clearError: true,
    );
  }

  Future<void> syncAll() async {
    final token = await _cache.getToken();
    if (token == null || !state.isLoggedIn) return;
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final results = await Future.wait([
        _api.getPlaylists(baseUrl: state.serverUrl, token: token),
        _api.getPrivateBookmarks(baseUrl: state.serverUrl, token: token),
        _api.getFriends(baseUrl: state.serverUrl, token: token),
      ]);
      final playlistsRes =
          results[0]
              as ({
                List<SharedPlaylist> owned,
                List<SharedPlaylist> sharedWithMe,
              });
      final privateRes =
          results[1]
              as ({
                List<PrivateBookmark> owned,
                List<PrivateBookmark> sharedWithMe,
              });
      final friendsRes =
          results[2]
              as ({List<FriendEntry> outgoing, List<FriendEntry> incoming});

      await Future.wait([
        _cache.saveOwnedPlaylists(playlistsRes.owned),
        _cache.saveSharedPlaylists(playlistsRes.sharedWithMe),
        _cache.saveOwnedPrivateBookmarks(privateRes.owned),
        _cache.saveSharedPrivateBookmarks(privateRes.sharedWithMe),
        _cache.saveOutgoingFriends(friendsRes.outgoing),
        _cache.saveIncomingFriends(friendsRes.incoming),
      ]);

      if (_disposed) return;
      state = state.copyWith(
        isSyncing: false,
        isServerOnline: true,
        ownedPlaylists: playlistsRes.owned,
        sharedPlaylists: playlistsRes.sharedWithMe,
        ownedPrivateBookmarks: privateRes.owned,
        sharedPrivateBookmarks: privateRes.sharedWithMe,
        outgoingFriends: friendsRes.outgoing,
        incomingFriends: friendsRes.incoming,
      );
      unawaited(syncWatchHistory());
    } on SocialApiException catch (e) {
      if (e.statusCode == 401) {
        await logout();
        return;
      }
      if (!_disposed) {
        state = state.copyWith(isSyncing: false, errorMessage: e.message);
      }
    } catch (_) {
      if (!_disposed) {
        final reachable = await _api.checkHealth(state.serverUrl);
        if (!_disposed) {
          state = state.copyWith(
            isSyncing: false,
            isServerOnline: reachable,
          );
        }
      }
    }
  }

  // --- Friends & Close Friends ---

  Future<List<SocialUser>> searchUsers(String query) async {
    final token = await _cache.getToken();
    if (token == null || query.trim().isEmpty) return const [];
    return _api.searchUsers(
      baseUrl: state.serverUrl,
      token: token,
      query: query,
    );
  }

  Future<void> setFriend(String targetUsername, FriendTier tier) async {
    final token = await _cache.getToken();
    if (token == null) {
      throw const SocialApiException('Sign in required to manage friends');
    }
    await _api.setFriend(
      baseUrl: state.serverUrl,
      token: token,
      targetUsername: targetUsername,
      tier: tier,
    );
    await syncAll();
  }

  Future<void> removeFriend(String targetUserId) async {
    final token = await _cache.getToken();
    if (token == null) return;
    await _api.removeFriend(
      baseUrl: state.serverUrl,
      token: token,
      targetUserId: targetUserId,
    );
    await syncAll();
  }

  // --- Playlists ---

  Future<SharedPlaylist> createPlaylist({
    required String name,
    String? description,
    PlaylistVisibility visibility = PlaylistVisibility.closeFriends,
  }) async {
    final token = await _cache.getToken();
    if (token != null && state.isLoggedIn) {
      final created = await _api.createPlaylist(
        baseUrl: state.serverUrl,
        token: token,
        name: name,
        description: description,
        visibility: visibility,
      );
      final updated = [created, ...state.ownedPlaylists];
      await _cache.saveOwnedPlaylists(updated);
      state = state.copyWith(ownedPlaylists: updated);
      return created;
    }

    // Offline local playlist fallback when not logged in
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final local = SharedPlaylist(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      ownerId: 'local',
      ownerUsername: 'local',
      ownerDisplayName: 'Local',
      name: name.trim(),
      description: description?.trim(),
      visibility: visibility,
      isOwner: true,
      createdAt: now,
      updatedAt: now,
    );
    final updated = [local, ...state.ownedPlaylists];
    await _cache.saveOwnedPlaylists(updated);
    state = state.copyWith(ownedPlaylists: updated);
    return local;
  }

  Future<void> updatePlaylist({
    required String playlistId,
    String? name,
    String? description,
    PlaylistVisibility? visibility,
  }) async {
    final token = await _cache.getToken();
    if (token != null &&
        state.isLoggedIn &&
        !playlistId.startsWith('local_')) {
      final updatedPl = await _api.updatePlaylist(
        baseUrl: state.serverUrl,
        token: token,
        playlistId: playlistId,
        name: name,
        description: description,
        visibility: visibility,
      );
      final updated = state.ownedPlaylists
          .map((p) => p.id == playlistId ? updatedPl : p)
          .toList();
      await _cache.saveOwnedPlaylists(updated);
      state = state.copyWith(ownedPlaylists: updated);
      return;
    }

    final updated = state.ownedPlaylists.map((p) {
      if (p.id != playlistId) return p;
      return p.copyWith(
        name: name?.trim() ?? p.name,
        description: description?.trim() ?? p.description,
        visibility: visibility ?? p.visibility,
      );
    }).toList();
    await _cache.saveOwnedPlaylists(updated);
    state = state.copyWith(ownedPlaylists: updated);
  }

  Future<void> deletePlaylist(String playlistId) async {
    final token = await _cache.getToken();
    if (token != null &&
        state.isLoggedIn &&
        !playlistId.startsWith('local_')) {
      await _api.deletePlaylist(
        baseUrl: state.serverUrl,
        token: token,
        playlistId: playlistId,
      );
    }
    final updated = state.ownedPlaylists
        .where((p) => p.id != playlistId)
        .toList();
    await _cache.saveOwnedPlaylists(updated);
    state = state.copyWith(ownedPlaylists: updated);
  }

  Future<void> addItemToPlaylist(String playlistId, MultimediaItem item) async {
    final token = await _cache.getToken();
    if (token != null &&
        state.isLoggedIn &&
        !playlistId.startsWith('local_')) {
      final updatedPl = await _api.addItemToPlaylist(
        baseUrl: state.serverUrl,
        token: token,
        playlistId: playlistId,
        item: item,
      );
      final updated = state.ownedPlaylists
          .map((p) => p.id == playlistId ? updatedPl : p)
          .toList();
      await _cache.saveOwnedPlaylists(updated);
      state = state.copyWith(ownedPlaylists: updated);
      return;
    }

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final updated = state.ownedPlaylists.map((p) {
      if (p.id != playlistId) return p;
      if (p.items.any((e) => e.itemUrl == item.url)) return p;
      final newItem = PlaylistItemEntry(
        id: 'local_item_${DateTime.now().microsecondsSinceEpoch}',
        playlistId: playlistId,
        itemUrl: item.url,
        title: item.title,
        posterUrl: item.posterUrl,
        bannerUrl: item.bannerUrl,
        contentType: item.contentType.name,
        provider: item.provider,
        year: item.year,
        score: item.score,
        metadata: item.toJson(),
        position: p.items.length,
        addedBy: 'local',
        createdAt: now,
      );
      return p.copyWith(items: [...p.items, newItem], updatedAt: now);
    }).toList();
    await _cache.saveOwnedPlaylists(updated);
    state = state.copyWith(ownedPlaylists: updated);
  }

  Future<void> removeItemFromPlaylist(String playlistId, String itemId) async {
    final token = await _cache.getToken();
    if (token != null &&
        state.isLoggedIn &&
        !playlistId.startsWith('local_')) {
      final updatedPl = await _api.removeItemFromPlaylist(
        baseUrl: state.serverUrl,
        token: token,
        playlistId: playlistId,
        itemId: itemId,
      );
      final updated = state.ownedPlaylists
          .map((p) => p.id == playlistId ? updatedPl : p)
          .toList();
      await _cache.saveOwnedPlaylists(updated);
      state = state.copyWith(ownedPlaylists: updated);
      return;
    }

    final updated = state.ownedPlaylists.map((p) {
      if (p.id != playlistId) return p;
      return p.copyWith(
        items: p.items.where((i) => i.id != itemId).toList(),
      );
    }).toList();
    await _cache.saveOwnedPlaylists(updated);
    state = state.copyWith(ownedPlaylists: updated);
  }

  // --- Private Bookmarks ---

  Future<void> togglePrivateBookmark(MultimediaItem item, {String? note}) async {
    final exists = state.isPrivatelyBookmarked(item.url);
    final token = await _cache.getToken();

    if (exists) {
      if (token != null && state.isLoggedIn) {
        try {
          await _api.deletePrivateBookmarkByUrl(
            baseUrl: state.serverUrl,
            token: token,
            itemUrl: item.url,
          );
        } on SocialApiException catch (e) {
          if (e.statusCode != 404) rethrow;
        }
      }
      final updated = state.ownedPrivateBookmarks
          .where((b) => b.itemUrl != item.url)
          .toList();
      await _cache.saveOwnedPrivateBookmarks(updated);
      state = state.copyWith(ownedPrivateBookmarks: updated);
      return;
    }

    if (token != null && state.isLoggedIn) {
      final created = await _api.upsertPrivateBookmark(
        baseUrl: state.serverUrl,
        token: token,
        item: item,
        note: note,
      );
      final updated = [
        created,
        ...state.ownedPrivateBookmarks.where((b) => b.itemUrl != item.url),
      ];
      await _cache.saveOwnedPrivateBookmarks(updated);
      state = state.copyWith(ownedPrivateBookmarks: updated);
      return;
    }

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final local = PrivateBookmark(
      id: 'local_pb_${DateTime.now().microsecondsSinceEpoch}',
      ownerId: 'local',
      ownerUsername: 'local',
      ownerDisplayName: 'Local',
      itemUrl: item.url,
      title: item.title,
      posterUrl: item.posterUrl,
      bannerUrl: item.bannerUrl,
      contentType: item.contentType.name,
      provider: item.provider,
      note: note,
      metadata: item.toJson(),
      isOwner: true,
      createdAt: now,
      updatedAt: now,
    );
    final updated = [local, ...state.ownedPrivateBookmarks];
    await _cache.saveOwnedPrivateBookmarks(updated);
    state = state.copyWith(ownedPrivateBookmarks: updated);
  }

  // --- Watch History (Continue Watching) Sync ---

  Future<void> syncWatchHistory() async {
    final token = await _cache.getToken();
    if (token == null || !state.isLoggedIn || state.serverUrl.trim().isEmpty) {
      return;
    }
    try {
      final remoteList = await _api.getWatchHistory(
        baseUrl: state.serverUrl,
        token: token,
      );
      if (_disposed) return;

      final historyRepo = ref.read(historyRepositoryProvider);
      final localList = historyRepo.getWatchHistory();
      final localByUrl = {for (final h in localList) h.item.url: h};
      final remoteByUrl = {
        for (final r in remoteList) (r['item_url'] as String? ?? ''): r,
      };

      bool changedLocal = false;
      for (final r in remoteList) {
        final url = (r['item_url'] as String?) ?? '';
        if (url.isEmpty) continue;
        final remoteUpdated = (r['updated_at'] as num?)?.toInt() ?? 0;
        final local = localByUrl[url];
        if (local == null || remoteUpdated > local.timestamp) {
          final item = MultimediaItem(
            title: (r['title'] as String?) ?? '',
            url: url,
            posterUrl: (r['poster_url'] as String?) ?? '',
            bannerUrl: r['banner_url'] as String?,
            contentType: MultimediaItem.parseContentType(
              (r['content_type'] as String?) ?? 'movie',
            ),
            provider: r['provider'] as String?,
          );
          await historyRepo.saveProgress(
            item,
            (r['position_ms'] as num?)?.toInt() ?? 0,
            (r['duration_ms'] as num?)?.toInt() ?? 0,
            lastStreamUrl: r['last_stream_url'] as String?,
            lastEpisodeUrl: r['last_episode_url'] as String?,
            season: (r['season'] as num?)?.toInt(),
            episode: (r['episode'] as num?)?.toInt(),
            episodeTitle: r['episode_title'] as String?,
            episodePosterUrl: r['episode_poster_url'] as String?,
          );
          changedLocal = true;
        }
      }

      if (changedLocal && !_disposed) {
        ref.read(watchHistoryProvider.notifier).refresh();
      }

      for (final local in localList) {
        final remote = remoteByUrl[local.item.url];
        final remoteUpdated = (remote?['updated_at'] as num?)?.toInt() ?? 0;
        if (remote == null || local.timestamp > remoteUpdated) {
          await _api.upsertWatchHistory(
            baseUrl: state.serverUrl,
            token: token,
            item: local.item,
            positionMs: local.position,
            durationMs: local.duration,
            lastStreamUrl: local.lastStreamUrl,
            lastEpisodeUrl: local.lastEpisodeUrl,
            season: local.season,
            episode: local.episode,
            episodeTitle: local.episodeTitle,
            episodePosterUrl: local.episodePosterUrl,
            updatedAt: local.timestamp,
          );
        }
      }
    } catch (_) {
      // Non-fatal: older servers or offline state shouldn't block social sync.
    }
  }

  Future<void> pushWatchHistoryProgress(
    MultimediaItem item,
    int position,
    int duration, {
    String? lastStreamUrl,
    String? lastEpisodeUrl,
    int? season,
    int? episode,
    String? episodeTitle,
    String? episodePosterUrl,
  }) async {
    final token = await _cache.getToken();
    if (token == null || !state.isLoggedIn || state.serverUrl.trim().isEmpty) {
      return;
    }
    try {
      await _api.upsertWatchHistory(
        baseUrl: state.serverUrl,
        token: token,
        item: item,
        positionMs: position,
        durationMs: duration,
        lastStreamUrl: lastStreamUrl,
        lastEpisodeUrl: lastEpisodeUrl,
        season: season,
        episode: episode,
        episodeTitle: episodeTitle,
        episodePosterUrl: episodePosterUrl,
      );
    } catch (_) {}
  }

  Future<void> deleteCloudWatchHistory({String? itemUrl}) async {
    final token = await _cache.getToken();
    if (token == null || !state.isLoggedIn || state.serverUrl.trim().isEmpty) {
      return;
    }
    try {
      await _api.deleteWatchHistory(
        baseUrl: state.serverUrl,
        token: token,
        itemUrl: itemUrl,
      );
    } catch (_) {}
  }

  // --- Real-Time WebSocket ---

  Future<void> _connectWebSocket(String serverUrl, String token) async {
    _closeSocket();
    try {
      final ws = await _api.connectWebSocket(baseUrl: serverUrl, token: token);
      if (_disposed) {
        await ws.close();
        return;
      }
      _ws = ws;
      state = state.copyWith(isRealtimeConnected: true);

      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        try {
          _ws?.add('ping');
        } catch (_) {}
      });

      _wsSub = ws.listen(
        (raw) {
          final msg = SocialApiClient.parseWsMessage(raw);
          if (msg == null) return;
          final event = msg['event'] as String?;
          if (event == 'playlist_updated' ||
              event == 'playlist_deleted' ||
              event == 'private_bookmark_updated' ||
              event == 'friendship_updated') {
            unawaited(syncAll());
          } else if (event == 'watch_history_updated') {
            unawaited(syncWatchHistory());
          }
        },
        onDone: () => _scheduleReconnect(),
        onError: (_) => _scheduleReconnect(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _pingTimer?.cancel();
    _wsSub?.cancel();
    _ws = null;
    if (mountedCheck()) {
      state = state.copyWith(isRealtimeConnected: false);
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 6), () async {
      if (_disposed || !state.isLoggedIn) return;
      final token = await _cache.getToken();
      if (token != null) {
        unawaited(_connectWebSocket(state.serverUrl, token));
      }
    });
  }

  bool mountedCheck() => !_disposed;

  void _closeSocket() {
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _wsSub?.cancel();
    _ws?.close();
    _ws = null;
  }
}
