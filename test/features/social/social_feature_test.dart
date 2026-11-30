import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freeflix/core/domain/entity/multimedia_item.dart';
import 'package:freeflix/features/social/data/social_local_cache.dart';
import 'package:freeflix/features/social/domain/social_models.dart';
import 'package:freeflix/features/social/presentation/social_provider.dart';

class _InMemorySocialCache extends SocialLocalCache {
  String _serverUrl = 'https://sync.example.com';
  String? _token;
  SocialUser? _user;
  List<SharedPlaylist> _ownedPlaylists = const [];
  List<SharedPlaylist> _sharedPlaylists = const [];
  List<PrivateBookmark> _ownedPrivate = const [];
  List<PrivateBookmark> _sharedPrivate = const [];
  List<FriendEntry> _outgoing = const [];
  List<FriendEntry> _incoming = const [];

  @override
  Future<String> getServerUrl() async => _serverUrl;
  @override
  Future<void> setServerUrl(String url) async => _serverUrl = url;
  @override
  Future<String?> getToken() async => _token;
  @override
  Future<void> saveToken(String? token) async => _token = token;
  @override
  Future<SocialUser?> getUser() async => _user;
  @override
  Future<void> saveUser(SocialUser? user) async => _user = user;
  @override
  Future<List<SharedPlaylist>> getOwnedPlaylists() async => _ownedPlaylists;
  @override
  Future<void> saveOwnedPlaylists(List<SharedPlaylist> items) async =>
      _ownedPlaylists = List.of(items);
  @override
  Future<List<SharedPlaylist>> getSharedPlaylists() async => _sharedPlaylists;
  @override
  Future<void> saveSharedPlaylists(List<SharedPlaylist> items) async =>
      _sharedPlaylists = List.of(items);
  @override
  Future<List<PrivateBookmark>> getOwnedPrivateBookmarks() async =>
      _ownedPrivate;
  @override
  Future<void> saveOwnedPrivateBookmarks(List<PrivateBookmark> items) async =>
      _ownedPrivate = List.of(items);
  @override
  Future<List<PrivateBookmark>> getSharedPrivateBookmarks() async =>
      _sharedPrivate;
  @override
  Future<void> saveSharedPrivateBookmarks(List<PrivateBookmark> items) async =>
      _sharedPrivate = List.of(items);
  @override
  Future<List<FriendEntry>> getOutgoingFriends() async => _outgoing;
  @override
  Future<void> saveOutgoingFriends(List<FriendEntry> items) async =>
      _outgoing = List.of(items);
  @override
  Future<List<FriendEntry>> getIncomingFriends() async => _incoming;
  @override
  Future<void> saveIncomingFriends(List<FriendEntry> items) async =>
      _incoming = List.of(items);
  @override
  Future<void> clearAccountData() async {
    _token = null;
    _user = null;
    _ownedPlaylists = const [];
    _sharedPlaylists = const [];
    _ownedPrivate = const [];
    _sharedPrivate = const [];
    _outgoing = const [];
    _incoming = const [];
  }
}

void main() {
  group('SocialNotifier offline logic', () {
    test('creates offline playlists and private bookmarks, wipes on logout',
        () async {
      final cache = _InMemorySocialCache();
      final container = ProviderContainer(
        overrides: [socialLocalCacheProvider.overrideWithValue(cache)],
      );
      addTearDown(container.dispose);

      // Let bootstrap microtask complete
      container.read(socialProvider);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(socialProvider.notifier);

      // Create playlist
      final pl = await notifier.createPlaylist(
        name: 'Weekend Watch',
        visibility: PlaylistVisibility.closeFriends,
      );
      expect(container.read(socialProvider).ownedPlaylists, hasLength(1));
      expect(pl.name, 'Weekend Watch');
      expect(pl.visibility, PlaylistVisibility.closeFriends);

      // Add an item to the playlist
      final movie = MultimediaItem(
        title: 'Inception',
        url: 'tmdb://movie/27205',
        posterUrl: '',
        contentType: MultimediaContentType.movie,
      );
      await notifier.addItemToPlaylist(pl.id, movie);
      expect(
        container.read(socialProvider).isInPlaylist(pl.id, movie.url),
        true,
      );

      // Toggle private bookmark on
      await notifier.togglePrivateBookmark(movie);
      expect(
        container.read(socialProvider).isPrivatelyBookmarked(movie.url),
        true,
      );
      expect(container.read(socialProvider).ownedPrivateBookmarks, hasLength(1));

      // Toggle private bookmark off
      await notifier.togglePrivateBookmark(movie);
      expect(
        container.read(socialProvider).isPrivatelyBookmarked(movie.url),
        false,
      );

      // Add back for logout test
      await notifier.togglePrivateBookmark(movie);
      expect(container.read(socialProvider).ownedPrivateBookmarks, hasLength(1));

      // Logout wipes all cached data
      await notifier.logout();
      expect(container.read(socialProvider).ownedPlaylists, isEmpty);
      expect(container.read(socialProvider).ownedPrivateBookmarks, isEmpty);
      expect(container.read(socialProvider).sharedPlaylists, isEmpty);
      expect(container.read(socialProvider).sharedPrivateBookmarks, isEmpty);
      expect(container.read(socialProvider).outgoingFriends, isEmpty);
      expect(container.read(socialProvider).incomingFriends, isEmpty);
      expect(container.read(socialProvider).isLoggedIn, false);

      // Underlying Hive cache also cleared
      expect(await cache.getOwnedPrivateBookmarks(), isEmpty);
      expect(await cache.getOwnedPlaylists(), isEmpty);
      expect(await cache.getToken(), isNull);
    });

    test('duplicate add to playlist is idempotent', () async {
      final cache = _InMemorySocialCache();
      final container = ProviderContainer(
        overrides: [socialLocalCacheProvider.overrideWithValue(cache)],
      );
      addTearDown(container.dispose);
      container.read(socialProvider);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(socialProvider.notifier);
      final pl = await notifier.createPlaylist(name: 'Dupes');
      final movie = MultimediaItem(
        title: 'Dune',
        url: 'tmdb://movie/438631',
        posterUrl: '',
        contentType: MultimediaContentType.movie,
      );
      await notifier.addItemToPlaylist(pl.id, movie);
      await notifier.addItemToPlaylist(pl.id, movie);
      expect(
        container
            .read(socialProvider)
            .ownedPlaylists
            .first
            .items,
        hasLength(1),
      );
    });

    test('delete playlist removes it from owned list', () async {
      final cache = _InMemorySocialCache();
      final container = ProviderContainer(
        overrides: [socialLocalCacheProvider.overrideWithValue(cache)],
      );
      addTearDown(container.dispose);
      container.read(socialProvider);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(socialProvider.notifier);
      final pl = await notifier.createPlaylist(name: 'Temp');
      expect(container.read(socialProvider).ownedPlaylists, hasLength(1));

      await notifier.deletePlaylist(pl.id);
      expect(container.read(socialProvider).ownedPlaylists, isEmpty);
    });

    test('update playlist changes name and visibility', () async {
      final cache = _InMemorySocialCache();
      final container = ProviderContainer(
        overrides: [socialLocalCacheProvider.overrideWithValue(cache)],
      );
      addTearDown(container.dispose);
      container.read(socialProvider);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(socialProvider.notifier);
      final pl = await notifier.createPlaylist(
        name: 'Old Name',
        visibility: PlaylistVisibility.closeFriends,
      );

      await notifier.updatePlaylist(
        playlistId: pl.id,
        name: 'New Name',
        visibility: PlaylistVisibility.private,
      );

      final updated = container.read(socialProvider).ownedPlaylists.first;
      expect(updated.name, 'New Name');
      expect(updated.visibility, PlaylistVisibility.private);
    });

    test('remove item from playlist', () async {
      final cache = _InMemorySocialCache();
      final container = ProviderContainer(
        overrides: [socialLocalCacheProvider.overrideWithValue(cache)],
      );
      addTearDown(container.dispose);
      container.read(socialProvider);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(socialProvider.notifier);
      final pl = await notifier.createPlaylist(name: 'Removals');
      final movie = MultimediaItem(
        title: 'Movie',
        url: 'tmdb://1',
        posterUrl: '',
        contentType: MultimediaContentType.movie,
      );
      await notifier.addItemToPlaylist(pl.id, movie);
      final itemId =
          container.read(socialProvider).ownedPlaylists.first.items.first.id;

      await notifier.removeItemFromPlaylist(pl.id, itemId);
      expect(
        container.read(socialProvider).ownedPlaylists.first.items,
        isEmpty,
      );
    });
  });

  group('SocialState helpers', () {
    test('isPrivatelyBookmarked matches by URL', () {
      const state = SocialState(
        ownedPrivateBookmarks: [
          PrivateBookmark(
            id: 'b1',
            ownerId: 'u1',
            ownerUsername: 'alice',
            ownerDisplayName: 'Alice',
            itemUrl: 'tmdb://movie/100',
            title: 'Secret',
            posterUrl: '',
          ),
        ],
      );
      expect(state.isPrivatelyBookmarked('tmdb://movie/100'), true);
      expect(state.isPrivatelyBookmarked('tmdb://movie/999'), false);
    });

    test('isInPlaylist checks specific playlist', () {
      const state = SocialState(
        ownedPlaylists: [
          SharedPlaylist(
            id: 'pl1',
            ownerId: 'u1',
            ownerUsername: 'alice',
            ownerDisplayName: 'Alice',
            name: 'List',
            items: [
              PlaylistItemEntry(
                id: 'i1',
                playlistId: 'pl1',
                itemUrl: 'tmdb://movie/200',
                title: 'Item',
                posterUrl: '',
              ),
            ],
          ),
        ],
      );
      expect(state.isInPlaylist('pl1', 'tmdb://movie/200'), true);
      expect(state.isInPlaylist('pl1', 'tmdb://movie/999'), false);
      expect(state.isInPlaylist('nonexistent', 'tmdb://movie/200'), false);
    });
  });

  group('Model serialization', () {
    test('SharedPlaylist round-trips through JSON', () {
      const original = SharedPlaylist(
        id: 'pl1',
        ownerId: 'u1',
        ownerUsername: 'alice',
        ownerDisplayName: 'Alice',
        name: 'My Playlist',
        description: 'Test',
        visibility: PlaylistVisibility.friends,
        isOwner: true,
        items: [
          PlaylistItemEntry(
            id: 'i1',
            playlistId: 'pl1',
            itemUrl: 'url://1',
            title: 'Title',
            posterUrl: 'img://1',
            contentType: 'movie',
            position: 0,
          ),
        ],
        createdAt: 1700000000,
        updatedAt: 1700000000,
      );
      final json = original.toJson();
      final restored = SharedPlaylist.fromJson(json);
      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.visibility, PlaylistVisibility.friends);
      expect(restored.items.length, 1);
      expect(restored.items.first.itemUrl, 'url://1');
    });

    test('PrivateBookmark round-trips through JSON', () {
      const original = PrivateBookmark(
        id: 'pb1',
        ownerId: 'u1',
        ownerUsername: 'alice',
        ownerDisplayName: 'Alice',
        itemUrl: 'url://1',
        title: 'Secret',
        posterUrl: '',
        note: 'Must watch!',
      );
      final json = original.toJson();
      final restored = PrivateBookmark.fromJson(json);
      expect(restored.id, original.id);
      expect(restored.note, 'Must watch!');
      expect(restored.isOwner, true);
    });

    test('FriendEntry round-trips through JSON', () {
      const original = FriendEntry(
        user: SocialUser(
          id: 'u2',
          username: 'bob',
          displayName: 'Bob',
        ),
        tier: FriendTier.closeFriend,
        reverseTier: FriendTier.closeFriend,
        isMutualCloseFriend: true,
        updatedAt: 1700000000,
      );
      final json = original.toJson();
      final restored = FriendEntry.fromJson(json);
      expect(restored.tier, FriendTier.closeFriend);
      expect(restored.isMutualCloseFriend, true);
      expect(restored.user.username, 'bob');
    });
  });
}
