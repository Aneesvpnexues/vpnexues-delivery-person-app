import 'package:flutter/material.dart' hide Text;
import '../i18n/tr_text.dart';

import '../core/delivery_order_listener.dart';
import '../ui/design.dart';

class NewOrderAlertScreen extends StatelessWidget {
  const NewOrderAlertScreen({super.key, required this.request});
  final DeliveryOrderRequest request;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          await DeliveryOrderListener.instance.stopAlert();
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF101418),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.delivery_dining, color: Color(0xFF2FB463), size: 72),
              const SizedBox(height: 16),
              const Text(
                'New Order Received',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Inter', fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row('Order ID', request.orderId),
                    const SizedBox(height: 10),
                    _row('Seller', request.sellerName.isEmpty ? '-' : request.sellerName),
                    const SizedBox(height: 10),
                    _row('Phone', request.sellerPhone.isEmpty ? '-' : request.sellerPhone),
                    const SizedBox(height: 10),
                    _row('Pickup address', request.sellerAddress.isEmpty ? '-' : request.sellerAddress),
                    const SizedBox(height: 10),
                    _row('Pickup type', request.pickupType.isEmpty ? '-' : request.pickupType),
                  ],
                ),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: () async {
                  await DeliveryOrderListener.instance.stopAlert();
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2FB463),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('ACCEPT / VIEW', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () async {
                  await DeliveryOrderListener.instance.stopAlert();
                  if (context.mounted) Navigator.of(context).pop(false);
                },
                child: const Text('Dismiss', style: TextStyle(color: Colors.white70)),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6B7A70))),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
      ],
    );
  }
}
