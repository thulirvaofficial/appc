import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/order_model.dart';
import '../main_wrapper.dart';
import '../orders/order_details_screen.dart';

class OrderSuccessScreen extends StatelessWidget {
  final OrderModel order;

  const OrderSuccessScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final isKc = order.isKcOrder;
    final isCod = order.paymentMethod.toUpperCase().contains('COD') || order.paymentMethod.toLowerCase().contains('cash');
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final bgColor = isKc ? const Color(0xFF101010) : Colors.white;
    final textPrimary = isKc ? const Color(0xFFF8F4E9) : AppColors.textDark;
    final textMuted = isKc ? const Color(0xFFBDB8AC) : AppColors.textMuted;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const MainWrapper()),
            (route) => false,
          );
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 10,
                right: 12,
                child: IconButton(
                  icon: Icon(Icons.close, color: textPrimary, size: 24),
                  onPressed: () {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const MainWrapper()),
                      (route) => false,
                    );
                  },
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(),

                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.naturalGreen,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check,
                        color: isKc ? const Color(0xFF101010) : Colors.white,
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                      isKc ? 'Pre-Order Confirmed!' : 'Order Placed\nSuccessfully!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    Text(
                      'Order ID: ${order.formattedOrderId}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isKc ? const Color(0xFF222222) : const Color(0xFFEDF7EB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isKc ? const Color(0xFF65512C) : const Color(0xFFC8DBBF)),
                      ),
                      child: Text(
                        isCod
                            ? (isKc
                                ? 'Cash on Delivery selected. Please keep the total ready for your scheduled Kari & Catch slot.'
                                : 'Cash on Delivery selected. Please keep the total ready at your doorstep.')
                            : (isKc
                                ? 'Payment reference submitted successfully.\nAwaiting verification by Kari & Catch team.'
                                : 'Payment details submitted successfully.\nYour payment is awaiting verification by our operations team.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Total: ₹${order.totalPrice.toStringAsFixed(0)} • Method: ${order.paymentMethod}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textMid,
                        fontSize: 12.5,
                      ),
                    ),

                    const Spacer(),

                    // View Order Details Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => OrderDetailsScreen(order: order),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.forestGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'View Order Details',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Continue Shopping Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const MainWrapper()),
                            (route) => false,
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.border, width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Continue Shopping',
                          style: TextStyle(color: AppColors.textDark, fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
