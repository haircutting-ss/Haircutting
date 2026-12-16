import 'package:flutter/material.dart';

/// Shared shell chrome, written for Haircutting's own charcoal / gold /
/// cream identity: a dark branded header with a round profile button in
/// the right corner, a text-only bottom bar whose selected tab sits on a
/// sliding soft pill, and the grouped white-card menu / section-card /
/// label-above-input pieces the profile and list-your-salon screens use.
///
/// Kept in its own file (material only, no store/screens import) so
/// main.dart, screens.dart and directions.dart can all use it without a
/// circular import. Colours are prefixed so they never clash with the
/// palette constants in screens.dart.
const shellInk = Color(0xFF1B1F1E);
const shellCharcoal = Color(0xFF232927);
const shellGold = Color(0xFFC9A227);
const shellGoldLight = Color(0xFFE8C877);
const shellCopper = Color(0xFF8F5E33);
const shellCream = Color(0xFFF7F1E7);

/// Deep charcoal panel gradient (header, location panel accents).
const LinearGradient shellCharcoalGradient = LinearGradient(
  colors: [Color(0xFF232927), Color(0xFF1B1F1E), Color(0xFF332619)],
  stops: [0, 0.55, 1],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// "Sat Patel" -> "SP", "Royal" -> "R", "" -> "" (avatar shows an icon).
String initialsFor(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '';
  final first = String.fromCharCode(parts.first.runes.first).toUpperCase();
  if (parts.length == 1) return first;
  return '$first${String.fromCharCode(parts.last.runes.first).toUpperCase()}';
}

/// Round profile button for the header's right corner: the customer's
/// initials when we know their name, a person icon until then.
class ProfileAvatarButton extends StatelessWidget {
  const ProfileAvatarButton({
    super.key,
    required this.initials,
    required this.onTap,
    this.hindi = false,
    this.size = 40,
  });

  final String initials;
  final VoidCallback onTap;
  final bool hindi;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: hindi ? 'प्रोफ़ाइल खोलो' : 'Open profile',
      child: Tooltip(
        message: hindi ? 'प्रोफ़ाइल' : 'Profile',
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [shellGold, shellGoldLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.65),
                width: 1.4,
              ),
            ),
            alignment: Alignment.center,
            child: initials.isEmpty
                ? Icon(
                    Icons.person_outline,
                    size: size * 0.58,
                    color: shellInk,
                  )
                : Text(
                    initials,
                    maxLines: 1,
                    style: TextStyle(
                      color: shellInk,
                      fontSize: size * 0.36,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Dark branded header used on every screen: logo + app name on the
/// left, round profile button in the right corner. A back arrow appears
/// on pushed screens ([showBack] and something to pop to).
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.initials,
    required this.onProfileTap,
    this.hindi = false,
    this.title = 'Haircutting',
    this.showBack = false,
  });

  final String initials;
  final VoidCallback onProfileTap;
  final bool hindi;
  final String title;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && Navigator.of(context).canPop();
    return AppBar(
      toolbarHeight: 62,
      backgroundColor: shellInk,
      foregroundColor: shellCream,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      titleSpacing: canPop ? 0 : 16,
      flexibleSpace: const DecoratedBox(
        decoration: BoxDecoration(gradient: shellCharcoalGradient),
      ),
      shape: Border(
        bottom: BorderSide(color: shellGold.withValues(alpha: 0.45)),
      ),
      leading: canPop
          ? IconButton(
              tooltip: hindi ? 'पीछे' : 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back, color: shellCream),
            )
          : null,
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: shellGold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: shellGold.withValues(alpha: 0.65)),
            ),
            child: const Icon(
              Icons.content_cut,
              color: shellGoldLight,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: shellCream,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Center(
            child: ProfileAvatarButton(
              initials: initials,
              onTap: onProfileTap,
              hindi: hindi,
            ),
          ),
        ),
      ],
    );
  }
}

/// Text-only bottom bar on a plain surface: no icons, the selected tab
/// label sits on a soft pill that slides behind it when the tab changes.
/// Reduced-motion users get an instant jump instead of the slide.
class TextPillBottomNav extends StatelessWidget {
  const TextPillBottomNav({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onTap,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final selected = selectedIndex.clamp(0, labels.length - 1).toInt();
    return Container(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1B1511) : Colors.white,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth = constraints.maxWidth / labels.length;
              return SizedBox(
                height: 46,
                child: Stack(
                  children: [
                    AnimatedPositioned(
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      left: selected * tabWidth + 3,
                      top: 3,
                      bottom: 3,
                      width: tabWidth - 6,
                      child: Container(
                        decoration: BoxDecoration(
                          color: shellGold.withValues(alpha: dark ? 0.26 : 0.30),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: shellGold.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < labels.length; i++)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: i == selected,
                              label: labels[i],
                              child: InkWell(
                                onTap: () => onTap(i),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: AnimatedDefaultTextStyle(
                                    duration: reduce
                                        ? Duration.zero
                                        : const Duration(milliseconds: 220),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      height: 1.15,
                                      fontWeight: i == selected
                                          ? FontWeight.w900
                                          : FontWeight.w600,
                                      color: i == selected
                                          ? (dark
                                                ? shellGoldLight
                                                : shellCopper)
                                          : theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                    ),
                                    child: Text(
                                      labels[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One grouped white card holding menu rows, hairline dividers between
/// them (the profile menu look). Rows are [MenuRow]s.
class MenuGroup extends StatelessWidget {
  const MenuGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2A1E05).withValues(
              alpha: theme.brightness == Brightness.dark ? 0.35 : 0.08,
            ),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 68,
                color: theme.colorScheme.outlineVariant,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Menu row: round icon, title, subtitle under it, chevron (or a custom
/// [trailing] control such as a language switch) on the right.
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: shellGold.withValues(alpha: dark ? 0.20 : 0.18),
                border: Border.all(
                  color: shellGold.withValues(alpha: 0.45),
                ),
              ),
              child: Icon(
                icon,
                size: 20,
                color: dark ? shellGoldLight : shellCopper,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
          ],
        ),
      ),
    );
  }
}

/// Form section card: icon + title (+ optional subtitle), then fields.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2A1E05).withValues(
              alpha: dark ? 0.35 : 0.08,
            ),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: shellGold.withValues(alpha: dark ? 0.20 : 0.18),
                    border: Border.all(
                      color: shellGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: dark ? shellGoldLight : shellCopper,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Input with its label above the box (never floating inside it), the
/// form pattern used by the list-your-salon and profile-edit forms.
class LabelledField extends StatelessWidget {
  const LabelledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.keyboardType,
    this.obscureText = false,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
    this.suffixIcon,
    this.prefixIcon,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final TextInputType? keyboardType;
  final bool obscureText;
  final int maxLines;
  final TextCapitalization textCapitalization;
  final Widget? suffixIcon;
  final Widget? prefixIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscureText,
            maxLines: obscureText ? 1 : maxLines,
            textCapitalization: textCapitalization,
            decoration: InputDecoration(
              hintText: hint,
              helperText: helper,
              helperMaxLines: 3,
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
