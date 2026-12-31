import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../screens/support_screen.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

/// Launches external Maps directions to an order's pickup hub or customer drop.
Future<void> openOrderMaps(
  BuildContext context,
  Map<String, dynamic> order, {
  bool toPickup = false,
}) async {
  final pickup = order['pickup'] is Map
      ? Map<String, dynamic>.from(order['pickup'] as Map)
      : const <String, dynamic>{};
  final lat = toPickup ? asDouble(pickup['lat']) : asDouble(order['dropLat']);
  final lng = toPickup ? asDouble(pickup['lng']) : asDouble(order['dropLng']);
  final rawAddress = toPickup
      ? asString(pickup['address'], asString(pickup['name']))
      : asString(order['dropAddress']);
  final cleanAddress = rawAddress
      .replaceAll(RegExp(r'\s*\(trial order\)', caseSensitive: false), '')
      .trim();

  final hasCoords = lat != 0 || lng != 0;
  final destination = hasCoords ? '$lat,$lng' : cleanAddress;
  if (destination.isEmpty) {
    showToast(context, 'Destination address is unavailable for this order.');
    return;
  }

  final directionsUri = Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': destination,
    'travelmode': 'driving',
  });
  final geoUri = hasCoords
      ? Uri.parse(
          'geo:$lat,$lng?q=${Uri.encodeComponent(cleanAddress.isEmpty ? '$lat,$lng' : '$lat,$lng($cleanAddress)')}',
        )
      : Uri.parse('geo:0,0?q=${Uri.encodeComponent(cleanAddress)}');

  try {
    if (await launchUrl(directionsUri, mode: LaunchMode.externalApplication)) {
      return;
    }
    if (await launchUrl(geoUri, mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {
    try {
      if (await launchUrl(geoUri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
  }

  if (context.mounted) {
    showToast(context, 'Could not open Maps');
  }
}

/// Connects to the customer through a masked number without ever showing empty `()`.
Future<void> callMaskedCustomer(
  BuildContext context,
  AppState state,
  Map<String, dynamic> order, {
  bool isDemo = false,
}) async {
  var masked = asString(order['customerPhoneMasked']).trim();
  var dialNumber = asString(
    order['callProxyNumber'] ?? order['maskedCallNumber'],
  ).trim();

  final orderId = asString(order['id']).trim();
  if (!isDemo && orderId.isNotEmpty && !state.api.isLocalSession) {
    try {
      final res = await state.api.post('/v1/orders/$orderId/call');
      if (res is Map) {
        final serverMasked = asString(res['maskedNumber']).trim();
        final serverDial = asString(res['dialNumber']).trim();
        if (serverMasked.isNotEmpty) masked = serverMasked;
        if (serverDial.isNotEmpty) dialNumber = serverDial;
      }
    } catch (e) {
      if (!context.mounted) return;
      final fallbackAllowed = e is ApiException &&
          (e.status == 403 ||
              e.status == 404 ||
              e.status == 405 ||
              e.status == 501);
      if (!fallbackAllowed && e is ApiException) {
        showToast(context, e.message);
        return;
      }
    }
  }

  if (dialNumber.isNotEmpty) {
    final telUri = Uri(scheme: 'tel', path: dialNumber);
    try {
      if (await launchUrl(telUri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
  }

  if (!context.mounted) return;
  if (masked.isNotEmpty) {
    showToast(context, 'Masked calling via $masked is not active on this server yet.');
  } else {
    showToast(context, 'Masked customer calling is not active on this server yet.');
  }
}

/// Opens live support chat pre-scoped to the active order.
void openOrderSupportChat(
  BuildContext context,
  AppState state,
  Map<String, dynamic>? order, {
  String? topic,
}) {
  final code = asString(order?['orderCode']).trim();
  final label = topic ?? (code.isEmpty ? 'Order support' : 'Order #$code');
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SupportChatScreen(
        state: state,
        topic: label,
      ),
    ),
  );
}

/// Opens Help & Support preloaded with the active order context.
void openOrderSupportScreen(
  BuildContext context,
  AppState state,
  Map<String, dynamic>? order,
) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SupportScreen(
        state: state,
        activeOrder: order,
      ),
    ),
  );
}
