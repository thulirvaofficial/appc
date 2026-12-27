import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/service_provider.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: svc.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          svc.aboutTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: svc.textPrimary,
          ),
        ),
        backgroundColor: svc.headerColor,
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          children: [
            // Crisp, High-Resolution Logo Card
            Container(
              width: 100,
              height: 100,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isKc ? const Color(0xFFD6A85F) : const Color(0xFFE5EDE2),
                  width: 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isKc ? Colors.black : AppColors.forestGreen).withValues(alpha: isKc ? 0.45 : 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  svc.logoAsset,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Center(
                    child: Icon(
                      isKc ? Icons.set_meal_rounded : Icons.eco,
                      color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              svc.brandWordmark,
              style: AppTypography.displayMedium.copyWith(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: svc.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              svc.brandTagline,
              style: TextStyle(
                letterSpacing: 3,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isKc ? const Color(0xFFD6A85F) : AppColors.naturalGreen,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isKc ? 'Custom Cuts. Hygienically Cleaned. Scheduled Fresh.' : 'Pure by Nature, Made for You!',
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: svc.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 24),

            // Story Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: svc.cardColor,
                borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                border: Border.all(color: svc.borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: (isKc ? Colors.black : AppColors.forestGreen).withValues(alpha: isKc ? 0.35 : 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isKc ? Icons.verified_rounded : Icons.eco,
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isKc ? 'Our Quality Promise' : 'Our Farm Heritage',
                        style: AppTypography.titleMedium.copyWith(
                          color: svc.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isKc
                        ? 'Kari & Catch delivers antibiotic-free chicken, tender goat mutton, fresh coastal fish, prawns, and marinated ready-to-cook packs.\n\nEvery order is freshly cut and hygienically cleaned to your preference strictly for your scheduled pre-order delivery slot — never frozen or stockpiled.'
                        : 'At THULIRVA, we believe pure milk and wholesome dairy products should be accessible to every family without shortcuts, artificial hormones, or chemical additives.\n\nOur healthy pasture-grazing cows feed on fresh green pastures in Tamil Nadu. Every morning, fresh milk is bottled within hours and delivered straight to your doorstep before 7:00 AM.',
                    style: AppTypography.bodyMedium.copyWith(
                      height: 1.6,
                      fontSize: 13,
                      color: svc.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Divider(color: svc.borderColor),
                  const SizedBox(height: 14),

                  _buildInfoRow(
                    svc,
                    Icons.storefront_outlined,
                    isKc ? 'Processing Hub & Pickup:' : 'Farm Store & Pickup:',
                    'No 1, Mayana Salai, Thimmarajampettai, Kanchipuram - 631601, Tamil Nadu',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoRow(
                    svc,
                    Icons.access_time_outlined,
                    isKc ? 'Pre-Order Slot Hours:' : 'Store Timings:',
                    '7:00 AM – 8:00 PM (All 7 Days)',
                  ),
                  const SizedBox(height: 12),
                  _buildClickableRow(
                    context,
                    svc,
                    Icons.phone_outlined,
                    'Customer Care:',
                    '+91 93606 71533',
                    'tel:+919360671533',
                  ),
                  const SizedBox(height: 12),
                  _buildClickableRow(
                    context,
                    svc,
                    Icons.email_outlined,
                    'Email Support:',
                    'support@thulirva.com',
                    'mailto:support@thulirva.com',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClickableRow(BuildContext context, ThulirvaService svc, IconData icon, String title, String value, String urlString) {
    final accent = svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    return InkWell(
      onTap: () async {
        final uri = Uri.parse(urlString);
        try {
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            await launchUrl(uri);
          }
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not open: $value')),
            );
          }
        }
      },
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: accent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: svc.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: accent,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.open_in_new, size: 13, color: accent),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(ThulirvaService svc, IconData icon, String title, String value) {
    final accent = svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: accent, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: svc.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(fontSize: 12.5, color: svc.textSecondary, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
