// Flow: Store-compliant modal paywall sheet with live pricing, Restore, and Terms/Privacy links.
// Public: PaywallSheet
// Depends: package:material_ui/material_ui.dart, ../iap_service.dart, paywall_product_card.dart
// CalledBy: flutter_monetization_kit.dart, IapProvider.showPaywall, tests

import 'package:material_ui/material_ui.dart';

import '../iap_service.dart';
import 'paywall_product_card.dart';

/// Ready-to-ship paywall modal displaying IAP products, Restore Purchases, and legal actions.
class PaywallSheet extends StatefulWidget {
  const PaywallSheet({
    super.key,
    required this.iap,
    this.copy = const PaywallCopy(),
    this.onTermsTap,
    this.onPrivacyTap,
  });

  final IapProvider iap;
  final PaywallCopy copy;
  final VoidCallback? onTermsTap;
  final VoidCallback? onPrivacyTap;

  /// Presents the modal paywall and resolves `true` when purchase/restore unlocks entitlement.
  static Future<bool> show(
    BuildContext context, {
    required IapProvider iap,
    PaywallCopy? copy,
    VoidCallback? onTermsTap,
    VoidCallback? onPrivacyTap,
    ValueChanged<bool>? onVisibilityChanged,
  }) async {
    onVisibilityChanged?.call(true);
    try {
      final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => PaywallSheet(
          iap: iap,
          copy: copy ?? const PaywallCopy(),
          onTermsTap: onTermsTap,
          onPrivacyTap: onPrivacyTap,
        ),
      );
      return result ?? false;
    } finally {
      onVisibilityChanged?.call(false);
    }
  }

  @override
  State<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends State<PaywallSheet> {
  String? _selectedProductId;
  bool _busy = false;
  String? _feedbackMessage;

  @override
  void initState() {
    super.initState();
    final items = widget.iap.products.value;
    if (items.isNotEmpty) _selectedProductId = items.first.id;
  }

  Future<void> _handlePurchase() async {
    final productId = _selectedProductId;
    if (productId == null || _busy) return;
    setState(() {
      _busy = true;
      _feedbackMessage = null;
    });
    final result = await widget.iap.purchase(productId);
    if (!mounted) return;
    if (result.didUnlock ||
        result.status == IapPurchaseStatus.purchased ||
        result.status == IapPurchaseStatus.restored) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _feedbackMessage = result.status == IapPurchaseStatus.canceled
          ? 'Purchase canceled.'
          : (result.message ?? 'Could not complete purchase.');
    });
  }

  Future<void> _handleRestore() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _feedbackMessage = null;
    });
    final result = await widget.iap.restorePurchases();
    if (!mounted) return;
    if (result.didUnlock || result.status == IapPurchaseStatus.restored) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _feedbackMessage = result.message ?? 'No previous purchases found.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ValueListenableBuilder<List<IapProduct>>(
        valueListenable: widget.iap.products,
        builder: (context, products, _) {
          final selectedId = _selectedProductId ??
              (products.isNotEmpty ? products.first.id : null);

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.workspace_premium, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.copy.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('paywall_close_button'),
                      onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Text(
                  widget.copy.subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                for (final feature in widget.copy.features)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, size: 18, color: colors.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(feature)),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                for (final product in products)
                  PaywallProductCard(
                    product: product,
                    selected: product.id == selectedId,
                    onTap: _busy
                        ? null
                        : () => setState(() => _selectedProductId = product.id),
                  ),
                if (_feedbackMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _feedbackMessage!,
                    key: const Key('paywall_feedback_text'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('paywall_purchase_button'),
                  onPressed: (_busy || selectedId == null) ? null : _handlePurchase,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: _busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(widget.copy.ctaLabel),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    TextButton(
                      key: const Key('paywall_restore_button'),
                      onPressed: _busy ? null : _handleRestore,
                      child: Text(widget.copy.restoreLabel),
                    ),
                    TextButton(
                      key: const Key('paywall_terms_button'),
                      onPressed: _busy ? null : widget.onTermsTap,
                      child: Text(widget.copy.termsLabel),
                    ),
                    TextButton(
                      key: const Key('paywall_privacy_button'),
                      onPressed: _busy ? null : widget.onPrivacyTap,
                      child: Text(widget.copy.privacyLabel),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
