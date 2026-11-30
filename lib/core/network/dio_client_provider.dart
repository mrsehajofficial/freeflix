import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'clearance/clearance.dart';
import 'doh_service.dart';
import 'http_defaults.dart';

part 'dio_client_provider.g.dart';

/// The connect budget the app advertises on every request.
const Duration kDioConnectTimeout = Duration(seconds: 15);

/// Upper bound on how long one connection may wait for a DoH answer before
/// giving up and letting the system resolver handle it.
///
/// This sits *outside* dio's [kDioConnectTimeout]: dart:io applies the client's
/// connection timeout to the socket only after the `connectionFactory` future
/// resolves, so whatever we wait here is added to the advertised budget, not
/// deducted from it. It must therefore stay a fraction of it — a blocked DoH
/// endpoint used to double every request's worst case from 15 s to 30 s.
///
/// It is a backstop, not the primary bound: [DohService.kResolveTimeout] caps
/// the lookup one second earlier, and the negative cache plus circuit breaker
/// mean a blocked endpoint is paid for at most a handful of times, not once
/// per request.
const Duration kDohResolveGuard = Duration(seconds: 6);

// keepAlive, and honestly so: twelve keepAlive providers watch this, which
// already pinned it for the process lifetime. Declared autoDispose it was a
// lie the analyzer kept flagging, and the `ref.read` callers (nuvio_repository,
// player_settings_provider) could in principle have rebuilt a fresh Dio --
// and with it a cold connection pool -- between reads.
@Riverpod(keepAlive: true)
Dio dioClient(Ref ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: kDioConnectTimeout,
      receiveTimeout: const Duration(seconds: 15),
      // Default to a real browser UA so resolution presents the same
      // identity the player will use during playback. Per-request headers
      // from plugins still override this. See http_defaults.dart.
      headers: const {'User-Agent': kDefaultBrowserUserAgent},
    ),
  );

  // Instead of an interceptor (which mangles the URL/Host headers for HTTPS/SNI),
  // we intercept at the socket level. This intercepts socket creation right
  // before the TLS handshake, preserving the original URI host for SNI verification.
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient();
      client.idleTimeout = const Duration(minutes: 5);
      client.maxConnectionsPerHost = 10;
      client.connectionFactory = (Uri uri, String? proxyHost, int? proxyPort) async {
        final host = uri.host;

        // Helper to upgrade the socket to TLS if the scheme is https
        Future<ConnectionTask<Socket>> connectWithTlsUpgrade(
          Future<ConnectionTask<Socket>> taskFuture,
        ) {
          if (uri.scheme == 'https') {
            return taskFuture.then((task) {
              return ConnectionTask.fromSocket(
                task.socket.then((socket) {
                  return SecureSocket.secure(socket, host: uri.host);
                }),
                task.cancel,
              );
            });
          }
          return taskFuture;
        }

        // Optionally skip if DoH is disabled
        if (!DohService.instance.enabled) {
          return connectWithTlsUpgrade(
            Socket.startConnect(
              host,
              uri.port,
            ).timeout(const Duration(seconds: 10)),
          );
        }

        final ip = await DohService.instance
            .resolve(host)
            .timeout(kDohResolveGuard, onTimeout: () => null);
        if (ip != null) {
          if (kDebugMode) {
            debugPrint(
              '[IOHttpClientAdapter] Connecting $host via DoH resolved IP: $ip',
            );
          }
          // Connect to the resolved IP but preserve the original uri properties for SNI
          return connectWithTlsUpgrade(
            Socket.startConnect(
              ip,
              uri.port,
            ).timeout(const Duration(seconds: 10)),
          );
        }

        // Fallback to normal DNS
        return connectWithTlsUpgrade(
          Socket.startConnect(
            host,
            uri.port,
          ).timeout(const Duration(seconds: 10)),
        );
      };
      return client;
    },
  );

  // CDNs and WAFs (CloudFront / TMDB) reset connections if GET/HEAD requests
  // carry an empty-body content-type header.
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if ((options.method == 'GET' || options.method == 'HEAD') &&
            options.data == null) {
          options.headers.remove(Headers.contentTypeHeader);
          options.contentType = null;
        }
        handler.next(options);
      },
      onError: (err, handler) async {
        final options = err.requestOptions;
        final retries = (options.extra['kNetworkRetries'] as int?) ?? 0;
        final isConnectionReset =
            err.type == DioExceptionType.connectionError ||
            err.type == DioExceptionType.connectionTimeout ||
            err.error is SocketException ||
            (err.error?.toString().contains('Connection reset by peer') ?? false) ||
            (err.message?.contains('Connection reset by peer') ?? false);

        if (isConnectionReset && retries < 3 && options.method == 'GET') {
          options.extra['kNetworkRetries'] = retries + 1;
          final delayMs = 150 * (1 << retries); // 150ms, 300ms, 600ms backoff
          await Future<void>.delayed(Duration(milliseconds: delayMs));
          try {
            final response = await dio.fetch<dynamic>(options);
            return handler.resolve(response);
          } catch (e) {
            if (e is DioException) {
              return handler.next(e);
            }
            return handler.next(
              DioException(requestOptions: options, error: e),
            );
          }
        }
        handler.next(err);
      },
    ),
  );

  // Bot checks (Cloudflare, DDoS-Guard): a cleared site's requests carry its
  // clearance, and a check is solved and the request sent again. See
  // clearance/clearance.dart.
  final clearance = Clearance.instance.interceptorFor(dio);
  if (clearance != null) dio.interceptors.add(clearance);

  return dio;
}
