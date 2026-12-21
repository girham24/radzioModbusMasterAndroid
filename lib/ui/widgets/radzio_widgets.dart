import 'package:flutter/material.dart';
import '../theme.dart';

/// Classic Win32 GroupBox with legend text overlapping the top border line.
class RadzioGroupBox extends StatelessWidget {
  const RadzioGroupBox({
    super.key,
    required this.title,
    required this.child,
    this.dark = false,
    this.padding = const EdgeInsets.fromLTRB(8, 12, 8, 7),
  });

  final String title;
  final Widget child;
  final bool dark;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? const Color(0xFF232A34) : AppTheme.winBg;
    final border = dark ? const Color(0xFF45505E) : AppTheme.winBorderMid;
    final titleColor = dark ? Colors.white70 : AppTheme.winText;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: border, width: 1),
          ),
          child: child,
        ),
        Positioned(
          left: 8,
          top: -1,
          child: Container(
            color: bg,
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Text(
              title,
              style: AppTheme.uiText(size: 11, color: titleColor),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact Win32 sunken numeric/text input field matching Radzio's Device ID / Address / Length boxes.
class RadzioNumberField extends StatelessWidget {
  const RadzioNumberField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.width = 44,
    this.dark = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final double width;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 22,
      decoration: AppTheme.sunkenBox(dark: dark),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        onSubmitted: onSubmitted,
        onEditingComplete: () {
          onSubmitted(controller.text);
          FocusScope.of(context).unfocus();
        },
        style: AppTheme.monoStyle.copyWith(
          fontSize: 11.5,
          color: dark ? Colors.white : Colors.black,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        ),
      ),
    );
  }
}

/// Classic compact radio button with accurate disabled gray look.
class RadzioRadio<T> extends StatelessWidget {
  const RadzioRadio({
    super.key,
    required this.value,
    required this.groupValue,
    required this.label,
    required this.enabled,
    required this.onChanged,
    this.dark = false,
  });

  final T value;
  final T? groupValue;
  final String label;
  final bool enabled;
  final ValueChanged<T> onChanged;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    final ringColor = !enabled
        ? (dark ? const Color(0xFF55606E) : const Color(0xFFAEAEAE))
        : (dark ? Colors.white70 : Colors.black87);
    final textColor = !enabled
        ? (dark ? const Color(0xFF6B7785) : AppTheme.winDisabled)
        : (dark ? Colors.white : AppTheme.winText);

    return InkWell(
      onTap: enabled ? () => onChanged(value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: !enabled
                    ? (dark ? const Color(0xFF20262E) : const Color(0xFFF3F3F3))
                    : (dark ? const Color(0xFF14191F) : Colors.white),
                border: Border.all(color: ringColor, width: 1),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: !enabled
                            ? (dark ? const Color(0xFF606C7A) : const Color(0xFFA0A0A0))
                            : (dark ? Colors.lightBlueAccent : Colors.black),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 5),
            Text(label, style: AppTheme.uiText(size: 11, color: textColor)),
          ],
        ),
      ),
    );
  }
}

/// Classic compact toolbar icon button.
class RadzioToolbarButton extends StatelessWidget {
  const RadzioToolbarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.dark = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    final fg = disabled
        ? (dark ? const Color(0xFF55606E) : AppTheme.winDisabled)
        : (color ?? (dark ? Colors.white : const Color(0xFF1A3A6E)));
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          width: 28,
          height: 26,
          alignment: Alignment.center,
          child: Icon(icon, size: 17, color: fg),
        ),
      ),
    );
  }
}

/// Classic vertical separator inside toolbar.
class RadzioToolbarDivider extends StatelessWidget {
  const RadzioToolbarDivider({super.key, this.dark = false});
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      width: 1,
      height: 20,
      color: dark ? const Color(0xFF45505E) : AppTheme.winBorderMid,
    );
  }
}
