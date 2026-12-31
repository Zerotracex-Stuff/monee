import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import 'rolling_number.dart';

/// Extra scroll clearance for the floating bottom navigation bar.
const double kDockClearance = 112;

// -----------------------------------------------------------------------------
// Icons
// -----------------------------------------------------------------------------

IconData iconFor(String name) {
  switch (name) {
    case 'wallet':
      return Icons.account_balance_wallet_rounded;
    case 'bank':
      return Icons.account_balance_rounded;
    case 'card':
      return Icons.credit_card_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'shopping_cart':
      return Icons.shopping_cart_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_rounded;
    case 'bolt':
      return Icons.bolt_rounded;
    case 'movie':
      return Icons.movie_rounded;
    case 'favorite':
      return Icons.favorite_rounded;
    case 'home':
      return Icons.home_rounded;
    case 'savings':
      return Icons.savings_rounded;
    case 'payments':
      return Icons.payments_rounded;
    case 'currency_exchange':
      return Icons.currency_exchange_rounded;
    case 'category':
      return Icons.category_rounded;
    case 'work':
      return Icons.work_rounded;
    case 'brush':
      return Icons.brush_rounded;
    case 'trending_up':
      return Icons.trending_up_rounded;
    case 'redeem':
      return Icons.redeem_rounded;
    case 'coffee':
      return Icons.coffee_rounded;
    case 'subscriptions':
      return Icons.subscriptions_rounded;
    case 'shield':
      return Icons.shield_rounded;
    case 'sparkles':
      return Icons.auto_awesome_rounded;
    case 'essentials':
      return Icons.checklist_rounded;
    case 'flag':
      return Icons.flag_rounded;
    case 'flight':
      return Icons.flight_rounded;
    case 'receipt':
      return Icons.receipt_long_rounded;
    case 'local_cafe':
      return Icons.local_cafe_rounded;
    case 'fastfood':
      return Icons.fastfood_rounded;
    case 'pets':
      return Icons.pets_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'fitness':
      return Icons.fitness_center_rounded;
    case 'phone':
      return Icons.phone_android_rounded;
    case 'wifi':
      return Icons.wifi_rounded;
    case 'water':
      return Icons.water_drop_rounded;
    case 'fuel':
      return Icons.local_gas_station_rounded;
    case 'party':
      return Icons.celebration_rounded;
    case 'gift':
      return Icons.card_giftcard_rounded;
    case 'business':
      return Icons.business_rounded;
    case 'store':
      return Icons.storefront_rounded;
    case 'money':
      return Icons.attach_money_rounded;
    case 'games':
      return Icons.sports_esports_rounded;
    case 'music':
      return Icons.music_note_rounded;
    case 'health':
      return Icons.health_and_safety_rounded;
    case 'family':
      return Icons.child_care_rounded;
    case 'tools':
      return Icons.build_rounded;
    case 'parking':
      return Icons.local_parking_rounded;
    case 'bus':
      return Icons.directions_bus_rounded;
    case 'train':
      return Icons.train_rounded;
    case 'beach':
      return Icons.beach_access_rounded;
    case 'hotel':
      return Icons.hotel_rounded;
    case 'laptop':
      return Icons.laptop_mac_rounded;
    case 'design':
      return Icons.design_services_rounded;
    case 'campaign':
      return Icons.campaign_rounded;
    case 'rocket':
      return Icons.rocket_launch_rounded;
    case 'diamond':
      return Icons.diamond_rounded;
    case 'premium':
      return Icons.workspace_premium_rounded;
    case 'charity':
      return Icons.volunteer_activism_rounded;
    case 'handshake':
      return Icons.handshake_rounded;
    case 'bill':
      return Icons.request_quote_rounded;
    case 'paid':
      return Icons.paid_rounded;
    case 'percent':
      return Icons.percent_rounded;
    case 'calculate':
      return Icons.calculate_rounded;
    case 'repeat':
      return Icons.event_repeat_rounded;
    case 'autorenew':
      return Icons.autorenew_rounded;
    case 'schedule':
      return Icons.schedule_rounded;
    case 'notifications':
      return Icons.notifications_rounded;
    case 'apps':
      return Icons.apps_rounded;
    case 'tag':
      return Icons.sell_rounded;
    case 'star':
      return Icons.star_rounded;
    case 'securities':
      return Icons.candlestick_chart_rounded;
    default:
      return Icons.category_rounded;
  }
}

const List<String> kIconKeys = [
  'category',
  'restaurant',
  'fastfood',
  'local_cafe',
  'coffee',
  'shopping_cart',
  'shopping_bag',
  'store',
  'directions_car',
  'fuel',
  'bus',
  'train',
  'flight',
  'beach',
  'hotel',
  'home',
  'bolt',
  'wifi',
  'phone',
  'water',
  'movie',
  'games',
  'music',
  'party',
  'favorite',
  'health',
  'fitness',
  'savings',
  'payments',
  'bank',
  'card',
  'wallet',
  'money',
  'work',
  'business',
  'brush',
  'design',
  'laptop',
  'trending_up',
  'securities',
  'school',
  'pets',
  'family',
  'gift',
  'redeem',
  'subscriptions',
  'receipt',
  'bill',
  'shield',
  'sparkles',
  'essentials',
  'flag',
  'diamond',
  'premium',
  'charity',
  'handshake',
  'star',
  'tag',
  'repeat',
];

// -----------------------------------------------------------------------------
// Glass surfaces
// -----------------------------------------------------------------------------

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final double blur;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Gradient? gradient;
  final Color? color;
  final Color? borderColor;
  final double? width;
  final double? height;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final bool useGlass;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius = Radii.lg,
    this.blur = 18,
    this.onTap,
    this.onLongPress,
    this.gradient,
    this.color,
    this.borderColor,
    this.width,
    this.height,
    this.border,
    this.boxShadow,
    this.useGlass = true,
  });

  @override
  Widget build(BuildContext context) {
    final glassOn = useGlass && context.select<AppState, bool>((s) => s.settings.glass);
    final dark = context.isDark;
    final borderRadius = BorderRadius.circular(radius);
    final effectiveGradient = gradient ??
        (color != null
            ? LinearGradient(colors: [color!, color!])
            : glassOn
                ? MoneeColors.glassGradient(context)
                : LinearGradient(colors: [context.softSurface, context.softSurface]));
    final effectiveBorder = border ??
        Border.all(
          color: borderColor ??
              (dark ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.75)),
          width: 1,
        );

    Widget content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        gradient: effectiveGradient,
        borderRadius: borderRadius,
        border: effectiveBorder,
        boxShadow: boxShadow,
      ),
      child: child,
    );

    if (onTap != null || onLongPress != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          onLongPress: onLongPress,
          child: content,
        ),
      );
    }

    content = ClipRRect(
      borderRadius: borderRadius,
      child: glassOn
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: content,
            )
          : content,
    );

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }
    return content;
  }
}

class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? background;
  final String? tooltip;
  final bool glass;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.iconSize = 21,
    this.iconColor,
    this.background,
    this.tooltip,
    this.glass = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final button = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap == null
            ? null
            : () {
                Haptics.tap();
                onTap!();
              },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: background ??
                (dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.78)),
            border: Border.all(
              color: dark ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.9),
            ),
          ),
          child: Icon(icon, size: iconSize, color: iconColor ?? context.colors.onSurface),
        ),
      ),
    );
    if (!glass) return button;
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: button,
      ),
    );
  }
}

class MoneeLogo extends StatelessWidget {
  final double size;
  const MoneeLogo({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final accent = context.select<AppState, int>((s) => s.settings.accent);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: MoneeColors.primaryGradient(accent),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: Color(accent).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        'M',
        style: TextStyle(
          fontFamily: 'Sora',
          fontWeight: FontWeight.w800,
          fontSize: size * 0.5,
          height: 1.05,
          color: Colors.white,
        ),
      ),
    );
  }
}

class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;
  final bool loading;
  final Gradient? gradient;

  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 56,
    this.expand = true,
    this.loading = false,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.select<AppState, int>((s) => s.settings.accent);
    final enabled = onPressed != null && !loading;
    final g = gradient ?? MoneeColors.primaryGradient(accent);
    final button = AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1 : 0.45,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(horizontal: expand ? 24 : 22),
        decoration: BoxDecoration(
          gradient: g,
          borderRadius: BorderRadius.circular(18),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: Color(accent).withValues(alpha: 0.32),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            else if (icon != null)
              Icon(icon, color: Colors.white, size: 20),
            if (loading || icon != null) const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled
              ? () {
                  Haptics.medium();
                  onPressed!();
                }
              : null,
          child: button,
        ),
      ),
    );
  }
}

class SoftButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;
  final Color? foreground;
  final bool alignStart;

  const SoftButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 52,
    this.expand = true,
    this.foreground,
    this.alignStart = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed == null
            ? null
            : () {
                Haptics.tap();
                onPressed!();
              },
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: expand ? 18 : 16),
          decoration: BoxDecoration(
            color: dark ? Colors.white.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: dark ? Colors.white.withValues(alpha: 0.10) : Colors.white,
            ),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: alignStart ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: foreground ?? context.colors.onSurface),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.labelLarge?.copyWith(color: foreground ?? context.colors.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Text & headers
// -----------------------------------------------------------------------------

class MoneyText extends StatelessWidget {
  final double amount;
  final TextStyle? style;
  final String? currency;
  final bool signed;
  final bool compact;
  final bool absolute;
  final AlignmentGeometry alignment;
  final Duration duration;

  const MoneyText(
    this.amount, {
    super.key,
    this.style,
    this.currency,
    this.signed = false,
    this.compact = false,
    this.absolute = false,
    this.alignment = Alignment.centerLeft,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    String format(double value) {
      final v = absolute ? value.abs() : value;
      if (compact) return state.compactMoney(v, currency: currency);
      if (signed) return state.signedMoney(v, currency: currency);
      return state.money(v, currency: currency);
    }

    return RollingNumber(
      value: amount,
      formatter: format,
      style: style,
      alignment: alignment,
      duration: duration,
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(4, 24, 4, 12),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.texts.titleLarge),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: context.texts.bodySmall),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: () {
                Haptics.tap();
                onAction!();
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(actionLabel!),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;
  final EdgeInsetsGeometry padding;

  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.color,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final tint = color ?? context.colors.primary;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.pill),
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: padding,
          decoration: BoxDecoration(
            color: selected
                ? tint.withValues(alpha: dark ? 0.24 : 0.16)
                : (dark ? Colors.white.withValues(alpha: 0.055) : Colors.white.withValues(alpha: 0.72)),
            borderRadius: BorderRadius.circular(Radii.pill),
            border: Border.all(
              color: selected
                  ? tint.withValues(alpha: 0.85)
                  : (dark ? Colors.white.withValues(alpha: 0.08) : Colors.white),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? tint : context.colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: context.texts.labelMedium?.copyWith(
                  color: selected ? context.colors.onSurface : context.colors.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TagBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const TagBadge({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.2 : 0.14),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: context.isDark ? color : Color.lerp(color, Colors.black, 0.25),
            ),
          ),
        ],
      ),
    );
  }
}

class CategoryAvatar extends StatelessWidget {
  final String? categoryId;
  final double size;
  final IconData? iconOverride;
  final Color? colorOverride;

  const CategoryAvatar({
    super.key,
    this.categoryId,
    this.size = 44,
    this.iconOverride,
    this.colorOverride,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final category = state.categoryById(categoryId);
    final color = colorOverride ?? Color(category?.color ?? 0xFF94A3B8);
    final icon = iconOverride ?? iconFor(category?.icon ?? 'category');
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.2 : 0.15),
        borderRadius: BorderRadius.circular(size * 0.34),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.48, color: color),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: MoneeColors.mint.withValues(alpha: context.isDark ? 0.12 : 0.14),
                border: Border.all(color: MoneeColors.mint.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, size: 36, color: MoneeColors.mint),
            ),
            const SizedBox(height: Space.lg),
            Text(title, style: context.texts.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: Space.xs),
            Text(message, style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant), textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: Space.lg),
              GradientButton(label: actionLabel!, onPressed: onAction, expand: false, height: 48),
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Sheets & dialogs
// -----------------------------------------------------------------------------

Future<T?> showGlassSheet<T>(
  BuildContext context,
  WidgetBuilder builder,
) {
  Haptics.tap();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.58),
    builder: (sheetContext) {
      final dark = sheetContext.isDark;
      final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.9;
      final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF111C30), Color(0xFF0B1322)]
                  : const [Color(0xFFFFFFFF), Color(0xFFF4F7FC)],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.xl)),
            border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.10 : 0.8)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, -8)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: sheetContext.colors.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.paddingOf(sheetContext).bottom),
                  child: Builder(builder: builder),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class SheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SheetHeader({super.key, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.texts.headlineSmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: context.texts.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(message, style: dialogContext.texts.bodyMedium?.copyWith(color: dialogContext.colors.onSurfaceVariant)),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(cancelLabel, style: dialogContext.texts.labelLarge?.copyWith(color: dialogContext.colors.onSurfaceVariant)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: danger ? MoneeColors.coral : dialogContext.colors.primary,
              minimumSize: const Size(88, 44),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: () {
              Haptics.medium();
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

void showMoneeSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  bool error = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: Duration(seconds: actionLabel != null ? 5 : 3),
      content: Row(
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            size: 18,
            color: error ? MoneeColors.coral : MoneeColors.mint,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: MoneeColors.mint,
              onPressed: onAction,
            )
          : null,
    ),
  );
}

// -----------------------------------------------------------------------------
// Pickers & form helpers
// -----------------------------------------------------------------------------

class ColorPickerRow extends StatelessWidget {
  final List<Color> colors;
  final int selectedValue;
  final ValueChanged<int> onSelected;

  const ColorPickerRow({
    super.key,
    this.colors = MoneeColors.palette,
    required this.selectedValue,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final color in colors)
          GestureDetector(
            onTap: () {
              Haptics.tap();
              onSelected(color.toARGB32());
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(
                  color: color.toARGB32() == selectedValue
                      ? (context.isDark ? Colors.white : const Color(0xFF0B1220))
                      : Colors.transparent,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3)),
                ],
              ),
              child: color.toARGB32() == selectedValue
                  ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
                  : null,
            ),
          ),
      ],
    );
  }
}

class IconPickerGrid extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  final Color? color;
  final List<String>? icons;

  const IconPickerGrid({super.key, required this.selected, required this.onSelected, this.color, this.icons});

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.primary;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 6,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: (icons ?? kIconKeys).length,
      itemBuilder: (context, index) {
        final key = (icons ?? kIconKeys)[index];
        final active = key == selected;
        return GestureDetector(
          onTap: () {
            Haptics.tap();
            onSelected(key);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: active
                  ? tint.withValues(alpha: 0.22)
                  : (context.isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.7)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? tint : context.colors.outline.withValues(alpha: 0.3),
                width: active ? 1.5 : 1,
              ),
            ),
            child: Icon(iconFor(key), size: 21, color: active ? tint : context.colors.onSurfaceVariant),
          ),
        );
      },
    );
  }
}

class MoneeTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? Function(String?)? validator;
  final int maxLines;
  final int? maxLength;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final Widget? suffix;
  final TextCapitalization textCapitalization;
  final List<String>? autofillHints;

  const MoneeTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.icon,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.maxLines = 1,
    this.maxLength,
    this.textInputAction,
    this.autofocus = false,
    this.suffix,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      maxLines: maxLines,
      maxLength: maxLength,
      textInputAction: textInputAction,
      autofocus: autofocus,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      style: context.texts.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon != null ? Icon(icon, size: 20) : null,
        suffixIcon: suffix,
        counterText: '',
      ),
    );
  }
}

class FormSectionLabel extends StatelessWidget {
  final String text;
  const FormSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Space.lg, bottom: Space.xs),
      child: Text(
        text.toUpperCase(),
        style: context.texts.labelSmall?.copyWith(
          letterSpacing: 0.9,
          color: context.colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Compact setting switch tile used in settings sheets.
class SettingTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  const SettingTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? MoneeColors.coral : (iconColor ?? context.colors.onSurface);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onTap == null
            ? null
            : () {
                Haptics.tap();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: context.isDark ? 0.14 : 0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 19, color: destructive ? MoneeColors.coral : (iconColor ?? context.colors.primary)),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.texts.titleSmall?.copyWith(color: destructive ? MoneeColors.coral : null),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: context.texts.bodySmall),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

class TxTypeBadge extends StatelessWidget {
  final TxType type;
  const TxTypeBadge(this.type, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      TxType.expense => MoneeColors.coral,
      TxType.income => MoneeColors.mint,
      TxType.upcoming => MoneeColors.amber,
      TxType.subscription => MoneeColors.indigo,
      TxType.repetitive => MoneeColors.sky,
      TxType.credit => MoneeColors.pink,
      TxType.debt => MoneeColors.amber,
      TxType.transfer => MoneeColors.sky,
    };
    final icon = switch (type) {
      TxType.expense => Icons.arrow_upward_rounded,
      TxType.income => Icons.arrow_downward_rounded,
      TxType.upcoming => Icons.schedule_rounded,
      TxType.subscription => Icons.autorenew_rounded,
      TxType.repetitive => Icons.event_repeat_rounded,
      TxType.credit => Icons.handshake_rounded,
      TxType.debt => Icons.request_quote_rounded,
      TxType.transfer => Icons.swap_horiz_rounded,
    };
    return TagBadge(label: type.label, color: color, icon: icon);
  }
}

