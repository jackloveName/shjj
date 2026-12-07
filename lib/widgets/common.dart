import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';

const _avatarBackgrounds = <Color>[
  Color(0xFFE5EDE7),
  Color(0xFFEFE6D8),
  Color(0xFFE6EBF2),
  Color(0xFFF1E4DE),
  Color(0xFFEDE6F0),
  Color(0xFFE8EBE7),
];

const _avatarForegrounds = <Color>[
  Color(0xFF33624F),
  Color(0xFF8A6A32),
  Color(0xFF3F5B7A),
  Color(0xFFA2543C),
  Color(0xFF6B5480),
  Color(0xFF5C6B5A),
];

ImageProvider<Object> ledgerImageProvider(String path) {
  return path.startsWith('http://') || path.startsWith('https://')
      ? NetworkImage(path)
      : FileImage(File(path));
}

OverlayEntry? _activeTopNotice;

void showNotice(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 2),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  _activeTopNotice?.remove();
  _activeTopNotice = null;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) => _TopNotice(
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
      onFinished: () {
        if (!entry.mounted) return;
        entry.remove();
        if (identical(_activeTopNotice, entry)) {
          _activeTopNotice = null;
        }
      },
    ),
  );
  overlay.insert(entry);
  _activeTopNotice = entry;
}

Future<bool> showLedgerConfirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = '取消',
  bool danger = false,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final accent = danger ? dialogContext.cinnabar : dialogContext.jade;
          final accentSoft = danger
              ? dialogContext.cinnabarSoft
              : dialogContext.jadeSoft;
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 24,
            ),
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              decoration: BoxDecoration(
                color: dialogContext.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: dialogContext.line),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .2),
                    blurRadius: 36,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.serif(
                      fontSize: 20,
                      color: dialogContext.ink,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    message,
                    style: AppTextStyles.sans(
                      fontSize: 12.5,
                      color: dialogContext.ink3,
                      height: 1.75,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: cancelLabel,
                          secondary: true,
                          height: 44,
                          onTap: () => Navigator.pop(dialogContext, false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          style: TextButton.styleFrom(
                            backgroundColor: accentSoft,
                            foregroundColor: accent,
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            confirmLabel,
                            style: AppTextStyles.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ) ??
      false;
}

class _TopNotice extends StatefulWidget {
  const _TopNotice({
    required this.message,
    required this.duration,
    required this.onFinished,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onFinished;

  @override
  State<_TopNotice> createState() => _TopNoticeState();
}

class _TopNoticeState extends State<_TopNotice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 160),
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0, -.28),
    end: Offset.zero,
  ).animate(_opacity);
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _show();
  }

  Future<void> _show() async {
    await _controller.forward();
    if (!mounted) return;
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    _timer?.cancel();
    if (mounted) await _controller.reverse();
    if (mounted) widget.onFinished();
  }

  void _handleAction() {
    widget.onAction?.call();
    unawaited(_dismiss());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 18,
      right: 18,
      child: IgnorePointer(
        ignoring: widget.actionLabel == null,
        child: SlideTransition(
          position: _offset,
          child: FadeTransition(
            opacity: _opacity,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xF21D2822),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .08),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .2),
                          blurRadius: 22,
                          offset: const Offset(0, 9),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.message,
                            style: AppTextStyles.sans(
                              fontSize: 12.5,
                              color: const Color(0xFFF5F1E6),
                              height: 1.45,
                            ),
                          ),
                        ),
                        if (widget.actionLabel != null &&
                            widget.onAction != null)
                          TextButton(
                            onPressed: _handleAction,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF7FD0B6),
                              minimumSize: const Size(44, 34),
                              padding: const EdgeInsets.only(
                                left: 14,
                                right: 2,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: AppTextStyles.sans(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: Text(widget.actionLabel!),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LedgerScaffold extends StatelessWidget {
  const LedgerScaffold({
    super.key,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
  });

  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor ?? Colors.transparent,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: body,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
    );
  }
}

class LedgerSurface extends StatelessWidget {
  const LedgerSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: context.paper2,
              systemNavigationBarIconBrightness: Brightness.light,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: context.paper2,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
      child: ColoredBox(
        color: context.paper,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-.75, -.8),
              radius: 1.15,
              colors: [
                context.jade.withValues(alpha: .09),
                context.paper.withValues(alpha: 0),
              ],
            ),
          ),
          child: ColoredBox(color: context.paper2, child: child),
        ),
      ),
    );
  }
}

class AvatarBadge extends StatelessWidget {
  const AvatarBadge({
    super.key,
    required this.label,
    required this.paletteIndex,
    this.size = 40,
    this.radius = 13,
    this.fontSize = 16,
    this.imagePath,
    this.imageUrl,
    this.fallbackIcon,
  });

  final String label;
  final int paletteIndex;
  final double size;
  final double radius;
  final double fontSize;
  final String? imagePath;
  final String? imageUrl;
  final IconData? fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final index = paletteIndex % _avatarBackgrounds.length;
    final fallback = fallbackIcon == null
        ? Text(
            label,
            style: AppTextStyles.serif(
              fontSize: fontSize,
              color: _avatarForegrounds[index],
              letterSpacing: 0,
            ),
          )
        : Icon(
            fallbackIcon,
            size: fontSize * 1.2,
            color: _avatarForegrounds[index],
          );
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _avatarBackgrounds[index],
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: _avatarForegrounds[index].withValues(alpha: .1),
        ),
      ),
      child: imagePath != null && imagePath!.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius - 1),
              child: Image(
                image: ledgerImageProvider(imagePath!),
                width: size,
                height: size,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => fallback,
              ),
            )
          : imageUrl != null && imageUrl!.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius - 1),
              child: Image.network(
                imageUrl!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => fallback,
              ),
            )
          : fallback,
    );
  }
}

class StatusStamp extends StatelessWidget {
  const StatusStamp({
    super.key,
    required this.label,
    this.tone = StatusTone.quiet,
    this.solid = false,
  });

  final String label;
  final StatusTone tone;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final resolvedTone = label == '漂流中' ? StatusTone.info : tone;
    final resolvedSolid = label == '漂流中' ? false : solid;
    final (foreground, background) = switch (resolvedTone) {
      StatusTone.due => (context.cinnabar, context.cinnabarSoft),
      StatusTone.today => (context.gamboge, context.gambogeSoft),
      StatusTone.ok => (context.jade, context.jadeSoft),
      StatusTone.info => (context.indigo, context.indigoSoft),
      StatusTone.quiet => (context.ink3, context.card2),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: resolvedSolid ? foreground : background,
        borderRadius: BorderRadius.circular(6),
        border: resolvedSolid
            ? null
            : Border.all(color: foreground.withValues(alpha: .22)),
      ),
      child: Text(
        label,
        style: AppTextStyles.serif(
          fontSize: 10.5,
          color: resolvedSolid ? context.paper2 : foreground,
          letterSpacing: .06,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class RelationStamp extends StatelessWidget {
  const RelationStamp({super.key, required this.relation});

  final String relation;

  static const relations = <String>[
    '朋友',
    '同学',
    '同事',
    '家人',
    '发小',
    '室友',
    '邻里',
    '亲戚',
    '伴侣',
    '老师',
    '学生',
    '合作伙伴',
    '客户',
    '网友',
    '球友',
    '书友',
    '其他',
  ];

  static const _colors = <String, Color>{
    '朋友': Color(0xFF2C7A66),
    '同学': Color(0xFF3B5978),
    '同事': Color(0xFFA6771B),
    '家人': Color(0xFFBB442F),
    '发小': Color(0xFFB26A3C),
    '室友': Color(0xFF5F7D73),
    '邻里': Color(0xFF7B5B8E),
    '亲戚': Color(0xFF8A5A32),
    '伴侣': Color(0xFFB04F70),
    '老师': Color(0xFF6D5B86),
    '学生': Color(0xFF3F7C85),
    '合作伙伴': Color(0xFF4F6F8F),
    '客户': Color(0xFF886C3E),
    '网友': Color(0xFF5A6E9A),
    '球友': Color(0xFF9A5A45),
    '书友': Color(0xFF537A5A),
    '其他': Color(0xFF6F7772),
  };

  static Color colorFor(BuildContext context, String relation) {
    final base = _colors[relation] ?? const Color(0xFF6F7772);
    return context.isDark ? Color.lerp(base, Colors.white, .28)! : base;
  }

  @override
  Widget build(BuildContext context) {
    final foreground = colorFor(context, relation);
    final background = Color.alphaBlend(
      foreground.withValues(alpha: context.isDark ? .16 : .11),
      context.card,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: foreground.withValues(alpha: .22)),
      ),
      child: Text(
        relation,
        style: AppTextStyles.serif(
          fontSize: 10.5,
          color: foreground,
          letterSpacing: .06,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class LedgerDatePickerSheet extends StatefulWidget {
  const LedgerDatePickerSheet({
    super.key,
    required this.title,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  final String title;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<LedgerDatePickerSheet> createState() => _LedgerDatePickerSheetState();
}

class _LedgerDatePickerSheetState extends State<LedgerDatePickerSheet> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .72,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTextStyles.serif(
                        fontSize: 20,
                        color: context.ink,
                      ),
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    framed: false,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 340,
                child: CalendarDatePicker(
                  initialDate: _selectedDate,
                  firstDate: widget.firstDate,
                  lastDate: widget.lastDate,
                  onDateChanged: (date) {
                    setState(() => _selectedDate = date);
                  },
                ),
              ),
              PrimaryButton(
                label: '确定',
                height: 48,
                onTap: () => Navigator.pop(context, _selectedDate),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTrailingTap,
    this.top = 20,
    this.showRule = false,
    this.showTrailingChevron = true,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;
  final double top;
  final bool showRule;
  final bool showTrailingChevron;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 2.5,
            height: 14,
            decoration: BoxDecoration(
              color: context.jade,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            title,
            style: AppTextStyles.serif(
              fontSize: 13.5,
              color: context.ink2,
              letterSpacing: .12,
            ),
          ),
          const SizedBox(width: 10),
          if (showRule)
            Expanded(child: Container(height: 1, color: context.line))
          else
            const Spacer(),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onTrailingTap,
              behavior: HitTestBehavior.opaque,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trailing!,
                    style: AppTextStyles.sans(
                      fontSize: 11.5,
                      color: onTrailingTap == null
                          ? context.ink4
                          : context.jade,
                    ),
                  ),
                  if (onTrailingTap != null && showTrailingChevron)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 15,
                      color: context.jade,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class BrandSectionHeader extends StatelessWidget {
  const BrandSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTrailingTap,
    this.top = 20,
    this.showRule = false,
    this.showTrailingChevron = true,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;
  final double top;
  final bool showRule;
  final bool showTrailingChevron;

  @override
  Widget build(BuildContext context) {
    return SectionHeader(
      title: title,
      trailing: trailing,
      onTrailingTap: onTrailingTap,
      top: top,
      showRule: showRule,
      showTrailingChevron: showTrailingChevron,
    );
  }
}

class BrandSignoff extends StatelessWidget {
  const BrandSignoff({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 4),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.local_florist_outlined,
              size: 15,
              color: context.jade.withValues(alpha: .6),
            ),
            const SizedBox(height: 4),
            Text(
              '拾花借记 · 一页一往来',
              style: AppTextStyles.sans(
                fontSize: 9,
                color: context.ink4,
                letterSpacing: .08,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.framed = true,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool framed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: 44,
      height: 44,
      child: Center(
        child: Material(
          color: framed ? context.card : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: framed ? BorderSide(color: context.line) : BorderSide.none,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(icon, size: 18, color: context.ink2),
            ),
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.onMore,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          AppIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: onBack,
            framed: false,
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.serif(
                fontSize: 16.5,
                color: context.ink,
                letterSpacing: .08,
              ),
            ),
          ),
          if (onMore != null)
            AppIconButton(
              icon: Icons.more_horiz_rounded,
              onTap: onMore!,
              framed: false,
            )
          else
            const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.secondary = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool secondary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final foreground = secondary ? context.ink2 : const Color(0xFFF6FBF9);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: secondary ? context.card : context.jade,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: secondary ? BorderSide(color: context.line) : BorderSide.none,
        ),
        shadowColor: context.jade.withValues(alpha: .35),
        elevation: secondary ? 0 : 7,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: AppTextStyles.sans(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                  letterSpacing: .04,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BottomActionBar extends StatelessWidget {
  const BottomActionBar({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 10, 18, 12),
    this.borderColor,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.paper2,
        border: Border(top: BorderSide(color: borderColor ?? context.line)),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .04),
                  blurRadius: 18,
                  offset: const Offset(0, -6),
                ),
              ]
            : null,
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

class SelectionChip extends StatelessWidget {
  const SelectionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? context.jadeSoft : context.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected
                ? context.jade.withValues(alpha: .55)
                : context.line,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: AppTextStyles.sans(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? context.jade : context.ink3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: AppTextStyles.sans(fontSize: 12.8, color: context.ink),
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: context.card2,
          prefixIcon: Icon(Icons.search_rounded, size: 18, color: context.ink4),
          prefixIconConstraints: const BoxConstraints(minWidth: 42),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: context.line2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: context.jade),
          ),
        ),
      ),
    );
  }
}

class FormFieldBox extends StatelessWidget {
  const FormFieldBox({
    super.key,
    required this.label,
    required this.child,
    this.prefix,
    this.action,
    this.onAction,
    this.focus = false,
  });

  final String label;
  final Widget child;
  final String? prefix;
  final String? action;
  final VoidCallback? onAction;
  final bool focus;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(
              label,
              style: AppTextStyles.sans(
                fontSize: 11,
                color: context.ink3,
                letterSpacing: .1,
              ),
            ),
          ),
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: focus ? context.jade : context.line),
              boxShadow: focus
                  ? [
                      BoxShadow(
                        color: context.jade.withValues(alpha: .1),
                        blurRadius: 0,
                        spreadRadius: 3,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                if (prefix != null) ...[
                  Text(
                    prefix!,
                    style: AppTextStyles.sans(
                      fontSize: 14,
                      color: context.ink3,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 11),
                    color: context.line2,
                  ),
                ],
                Expanded(child: child),
                if (action != null) ...[
                  Container(width: 1, height: 20, color: context.line2),
                  const SizedBox(width: 11),
                  GestureDetector(
                    onTap: onAction,
                    child: Text(
                      action!,
                      style: AppTextStyles.sans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: action!.contains('识别')
                            ? context.jade
                            : context.ink4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: highlight ? context.cinnabarSoft : context.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlight
                ? context.cinnabar.withValues(alpha: .22)
                : context.line,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: AppTextStyles.serif(
                fontSize: 21,
                color: highlight ? context.cinnabar : context.ink,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.sans(
                fontSize: 10,
                color: context.ink3,
                letterSpacing: .04,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MetricColumn extends StatelessWidget {
  const MetricColumn({
    super.key,
    required this.label,
    required this.value,
    this.expanded = true,
    this.labelColor,
    this.valueColor,
    this.labelSize = 10,
    this.valueSize = 13,
    this.valueWeight = FontWeight.w400,
    this.spacing = 3,
  });

  final String label;
  final String value;
  final bool expanded;
  final Color? labelColor;
  final Color? valueColor;
  final double labelSize;
  final double valueSize;
  final FontWeight valueWeight;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.sans(
            fontSize: labelSize,
            color: labelColor ?? context.ink4,
          ),
        ),
        SizedBox(height: spacing),
        Text(
          value,
          style: AppTextStyles.mono(
            fontSize: valueSize,
            fontWeight: valueWeight,
            color: valueColor ?? context.ink,
          ),
        ),
      ],
    );
    return expanded ? Expanded(child: column) : column;
  }
}

class RecordRow extends StatelessWidget {
  const RecordRow({
    super.key,
    required this.record,
    required this.onTap,
    this.contact,
    this.showContactAvatar = false,
  });

  final BorrowRecord record;
  final VoidCallback onTap;
  final ContactRecord? contact;
  final bool showContactAvatar;

  @override
  Widget build(BuildContext context) {
    final (mark, markColor, markBackground) = switch (record.kind) {
      AssetKind.item => ('物', const Color(0xFF7A5C33), const Color(0xFFF2EAD9)),
      AssetKind.money => (
        '金',
        const Color(0xFF33624F),
        const Color(0xFFE4EFE9),
      ),
      AssetKind.human => (
        '人',
        const Color(0xFF3F5B7A),
        const Color(0xFFE7EDF4),
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 13, 11),
            child: Row(
              children: [
                if (showContactAvatar)
                  AvatarBadge(
                    label: contact?.initial ?? record.initial,
                    paletteIndex: contact?.avatarIndex ?? record.avatarIndex,
                    size: 38,
                    radius: 12,
                    fontSize: 14,
                    imagePath: contact?.avatarPath,
                    fallbackIcon: Icons.person_outline_rounded,
                  )
                else
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: context.isDark ? context.card2 : markBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: context.isDark
                            ? context.line
                            : markColor.withValues(alpha: .12),
                      ),
                    ),
                    child: Text(
                      mark,
                      style: AppTextStyles.serif(
                        fontSize: 14,
                        color: context.isDark ? context.ink2 : markColor,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          RelationStamp(relation: record.relation),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              record.who,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.sans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: context.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${record.title} · ${record.meta}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.sans(
                          fontSize: 10.8,
                          color: context.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (record.kind == AssetKind.money) ...[
                      Text(
                        record.amount,
                        style: AppTextStyles.mono(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: record.direction == RecordDirection.out
                              ? context.jade
                              : context.cinnabar,
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    StatusStamp(label: record.state, tone: record.tone),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ContactRow extends StatelessWidget {
  const ContactRow({
    super.key,
    required this.contact,
    required this.onTap,
    this.borrowCount = 0,
  });

  final ContactRecord contact;
  final VoidCallback onTap;
  final int borrowCount;

  @override
  Widget build(BuildContext context) {
    final subtitle = contact.subtitle
        .replaceAll('已结清', '')
        .replaceAll('已两清', '')
        .replaceAll(RegExp(r'^\s*·\s*|\s*·\s*$'), '')
        .trim();

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.line2)),
        ),
        child: Row(
          children: [
            AvatarBadge(
              label: contact.initial,
              paletteIndex: contact.avatarIndex,
              imagePath: contact.avatarPath,
              fallbackIcon: Icons.person_outline_rounded,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      RelationStamp(relation: contact.relation),
                      const SizedBox(width: 7),
                      Text(
                        contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.sans(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: context.ink,
                        ),
                      ),
                    ],
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sans(
                        fontSize: 11.5,
                        color: context.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '借过 $borrowCount 次',
              style: AppTextStyles.mono(fontSize: 11, color: context.ink3),
            ),
          ],
        ),
      ),
    );
  }
}

class ItemArt extends StatelessWidget {
  const ItemArt({super.key, required this.artIndex, this.size = 52});

  final int artIndex;
  final double size;

  static const _icons = <IconData>[
    Icons.menu_book_rounded,
    Icons.light_rounded,
    Icons.camera_alt_rounded,
    Icons.coffee_maker_rounded,
    Icons.park_rounded,
    Icons.soup_kitchen_rounded,
    Icons.auto_awesome_rounded,
    Icons.music_note_rounded,
    Icons.sports_esports_rounded,
    Icons.backpack_rounded,
    Icons.watch_rounded,
    Icons.headphones_rounded,
    Icons.sports_basketball_rounded,
    Icons.home_work_rounded,
    Icons.pets_rounded,
    Icons.umbrella_rounded,
    Icons.inventory_2_rounded,
  ];

  static const genericIndex = 16;

  static const _colors = <Color>[
    Color(0xFF8A6A32),
    Color(0xFF8A6A32),
    Color(0xFF3F5B7A),
    Color(0xFF33624F),
    Color(0xFFA2543C),
    Color(0xFFA2543C),
    Color(0xFF3F5B7A),
    Color(0xFF6B5480),
    Color(0xFF33624F),
    Color(0xFF8A6A32),
    Color(0xFF3F5B7A),
    Color(0xFFA2543C),
    Color(0xFF33624F),
    Color(0xFF6B5480),
    Color(0xFF8A6A32),
    Color(0xFF3F5B7A),
    Color(0xFF6B716C),
  ];

  static int get iconCount => _icons.length;

  @override
  Widget build(BuildContext context) {
    final index = artIndex % _icons.length;
    return Icon(
      _icons[index],
      size: size,
      color: context.isDark ? context.ink2 : _colors[index],
    );
  }
}

class ItemVisual extends StatelessWidget {
  const ItemVisual({
    super.key,
    required this.item,
    required this.size,
    this.radius = 13,
  });

  final LibraryItem item;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final imagePath = item.imagePath;
    final fallback = ItemArt(artIndex: item.artIndex, size: size * .5);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.card2,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: imagePath == null || imagePath.isEmpty
          ? fallback
          : Image(
              image: ledgerImageProvider(imagePath),
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

class BottomDock extends StatelessWidget {
  const BottomDock({super.key, required this.selected, required this.onTab});

  final MainTab selected;
  final ValueChanged<MainTab> onTab;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 76,
        child: Container(
          decoration: BoxDecoration(
            color: context.paper2.withValues(alpha: .97),
            border: Border(top: BorderSide(color: context.line)),
          ),
          child: Row(
            children: [
              _DockTab(
                label: '首页',
                icon: Icons.account_balance_wallet_outlined,
                selected: selected == MainTab.home,
                onTap: () => onTab(MainTab.home),
              ),
              _DockTab(
                label: '物品库',
                icon: Icons.inventory_2_outlined,
                selected: selected == MainTab.items,
                onTap: () => onTab(MainTab.items),
              ),
              _DockTab(
                label: '我的',
                icon: Icons.person_outline_rounded,
                selected: selected == MainTab.mine,
                onTap: () => onTab(MainTab.mine),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.jade : context.ink4;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 76,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                Positioned(
                  top: 0,
                  child: Container(
                    width: 20,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: context.jade,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 11),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 21, color: color),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      style: AppTextStyles.sans(
                        fontSize: 10.5,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: color,
                        letterSpacing: .03,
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

class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          _SettingsIcon(icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: context.ink,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: AppTextStyles.sans(
                      fontSize: 10.3,
                      color: context.ink4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch.adaptive(
            key: ValueKey('settings-switch-$title'),
            value: value,
            activeTrackColor: context.jade,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class SettingsActionRow extends StatelessWidget {
  const SettingsActionRow({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.value,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? description;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _SettingsIcon(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: context.ink,
                    ),
                  ),
                  if (description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      description!,
                      style: AppTextStyles.sans(
                        fontSize: 10.3,
                        color: context.ink4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: AppTextStyles.sans(fontSize: 11.5, color: context.ink4),
              ),
            if (onTap != null) ...[
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 17, color: context.ink4),
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.card2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 16, color: context.ink3),
    );
  }
}
