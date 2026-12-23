import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vibration/vibration.dart';

class DeliveryOrderRequest {
  DeliveryOrderRequest({
    required this.id,
    required this.orderId,
    required this.sellerName,
    required this.sellerPhone,
    required this.sellerAddress,
    required this.pickupType,
    required this.raw,
  });

  final int id;
  final String orderId;
  final String sellerName;
  final String sellerPhone;
  final String sellerAddress;
  final String pickupType;
  final Map<String, dynamic> raw;

  factory DeliveryOrderRequest.fromMap(Map<String, dynamic> m) {
    return DeliveryOrderRequest(
      id: (m['id'] as num?)?.toInt() ?? 0,
      orderId: (m['order_id'] ?? '').toString(),
      sellerName: (m['seller_name'] ?? '').toString(),
      sellerPhone: (m['seller_phone'] ?? '').toString(),
      sellerAddress: (m['seller_address'] ?? '').toString(),
      pickupType: (m['pickup_type'] ?? '').toString(),
      raw: m,
    );
  }
}

class DeliveryOrderListener {
  DeliveryOrderListener._();
  static final DeliveryOrderListener instance = DeliveryOrderListener._();

  // Plugin instances are created lazily so constructing the singleton (and
  // clearing a session in tests or headless code) does not require a Flutter
  // binding or platform channels.
  FlutterLocalNotificationsPlugin? _notificationsInstance;
  FlutterLocalNotificationsPlugin get _notifications =>
      _notificationsInstance ??= FlutterLocalNotificationsPlugin();
  AudioPlayer? _playerInstance;
  AudioPlayer get _player => _playerInstance ??= AudioPlayer();
  RealtimeChannel? _channel;
  Timer? _pollTimer;
  bool _started = false;
  bool _online = false;
  String _partnerId = '';
  final Set<int> _seenIds = <int>{};
  // Bumped whenever the listener is stopped. Work that was already in flight
  // checks it after every await so a logged-out account can never deliver an
  // order (or repopulate state) afterwards.
  int _generation = 0;
  bool _disposed = false;

  final StreamController<DeliveryOrderRequest> _controller =
      StreamController<DeliveryOrderRequest>.broadcast();
  Stream<DeliveryOrderRequest> get stream => _controller.stream;

  Future<void> init() async {
    if (_started) return;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _notifications.initialize(initSettings);
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'delivery_new_orders',
        'New delivery orders',
        description: 'Alerts when a new delivery order is available',
        importance: Importance.max,
        playSound: true,
      );
      await _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
      _started = true;
    } catch (e) {
      debugPrint('[DeliveryOrderListener] init failed: $e');
    }
  }

  SupabaseClient? get _supabaseClientOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> setOnline(bool online, {required String partnerId}) async {
    // A different account must not inherit the previous account's seen-order
    // set, otherwise it would silently ignore orders it has never seen.
    if (partnerId != _partnerId) _seenIds.clear();
    _online = online;
    _partnerId = partnerId;
    if (!online) {
      _partnerId = '';
      await stop();
      return;
    }
    try {
      await init();
      final client = _supabaseClientOrNull;
      if (client == null) {
        debugPrint('[DeliveryOrderListener] Supabase not initialized yet; will retry after init.');
        return;
      }
      await _subscribe(client);
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(const Duration(seconds: 10), (_) => _poll());
      await _poll();
    } catch (e) {
      debugPrint('[DeliveryOrderListener] setOnline failed: $e');
    }
  }

  Future<void> stop() async {
    _generation++;
    _pollTimer?.cancel();
    _pollTimer = null;
    try {
      await _channel?.unsubscribe();
    } catch (_) {}
    _channel = null;
    _seenIds.clear();
  }

  Future<void> _subscribe(SupabaseClient client) async {
    try {
      _channel?.unsubscribe();
      _channel = client.channel('delivery_order_requests_channel');
      _channel!.onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'delivery_order_requests',
        callback: (payload) {
          final m = payload.newRecord;
          if (m.isNotEmpty) {
            _handleCandidate(
              DeliveryOrderRequest.fromMap(Map<String, dynamic>.from(m)),
            );
          }
        },
      );
      _channel!.subscribe();
    } catch (e) {
      debugPrint('[DeliveryOrderListener] subscribe failed: $e');
    }
  }

  Future<void> _poll() async {
    if (!_online) return;
    final client = _supabaseClientOrNull;
    if (client == null) return;
    final generation = _generation;
    try {
      final rows = await client
          .from('delivery_order_requests')
          .select()
          .eq('status', 'pending')
          .order('created_at', ascending: true)
          .limit(10);
      if (generation != _generation || !_online) return;
      for (final row in (rows as List)) {
        if (generation != _generation || !_online) return;
        if (row is Map) {
          await _handleCandidate(
            DeliveryOrderRequest.fromMap(Map<String, dynamic>.from(row)),
          );
        }
      }
    } catch (e) {
      debugPrint('[DeliveryOrderListener] poll failed: $e');
    }
  }

  Future<void> _handleCandidate(DeliveryOrderRequest req) async {
    if (!_online || _disposed) return;
    if (req.id == 0 || _seenIds.contains(req.id)) return;
    final client = _supabaseClientOrNull;
    if (client == null) return;
    final generation = _generation;
    // Claim the order atomically so only one online partner gets it.
    try {
      final updated = await client
          .from('delivery_order_requests')
          .update({
            'status': 'assigned',
            'assigned_partner_id': _partnerId,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', req.id)
          .eq('status', 'pending')
          .select()
          .maybeSingle();
      // The account logged out (or the listener restarted) while claiming.
      if (generation != _generation || !_online || _disposed) return;
      if (updated == null) return; // someone else took it / not pending
      _seenIds.add(req.id);
      final claimed = DeliveryOrderRequest.fromMap(
        Map<String, dynamic>.from(updated),
      );
      await _alert(claimed);
      if (generation != _generation || !_online || _disposed) return;
      _controller.add(claimed);
    } catch (e) {
      debugPrint('[DeliveryOrderListener] claim failed: $e');
    }
  }

  Future<void> _alert(DeliveryOrderRequest req) async {
    await playAlertSoundAndVibration();

    try {
      const androidDetails = AndroidNotificationDetails(
        'delivery_new_orders',
        'New delivery orders',
        channelDescription: 'Alerts when a new delivery order is available',
        importance: Importance.max,
        priority: Priority.high,
        fullScreenIntent: true,
        category: AndroidNotificationCategory.call,
        visibility: NotificationVisibility.public,
      );
      const details = NotificationDetails(android: androidDetails);
      await _notifications.show(
        req.id,
        'New order received',
        'Order ${req.orderId} • ${req.sellerName.isNotEmpty ? req.sellerName : 'Seller'}',
        details,
        payload: jsonEncode(req.raw),
      );
    } catch (e) {
      debugPrint('[DeliveryOrderListener] notification failed: $e');
    }
  }

  /// Plays the new-order tune in a loop and vibrates in a repeating pattern
  /// until [stopAlert] is called (e.g. when the user accepts the order).
  Future<void> playAlertSoundAndVibration() async {
    await stopAlert();
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        // Repeat the pattern from index 0 until cancel() is called.
        await Vibration.vibrate(
          pattern: [0, 800, 400, 800, 400, 1200],
          intensities: [0, 255, 0, 255, 0, 255],
          repeat: 0,
        );
      }
    } catch (e) {
      debugPrint('[DeliveryOrderListener] vibrate failed: $e');
    }
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(AssetSource('audio/neworder.mp3'), volume: 1.0);
    } catch (e) {
      debugPrint('[DeliveryOrderListener] audio failed: $e');
    }
  }

  Future<void> stopAlert() async {
    try {
      await _playerInstance?.stop();
    } catch (_) {}
    try {
      await Vibration.cancel();
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    stop();
    _controller.close();
    _playerInstance?.dispose();
  }
}
