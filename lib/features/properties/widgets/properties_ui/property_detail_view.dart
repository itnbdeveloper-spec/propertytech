import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import '../../../../core/utils/budget_formatter.dart';
import '../../../../features/properties/models/property_model.dart';
import 'properties_tokens.dart';

/// Data model for a single key-value item inside a Property Detail card.
class PdKvData {
  final String label;
  final String value;
  final IconData icon;
  final bool isMutedPlaceholder;
  final VoidCallback? onAddTap;

  const PdKvData({
    required this.label,
    required this.value,
    required this.icon,
    this.isMutedPlaceholder = false,
    this.onAddTap,
  });
}

/// Top breadcrumb and action bar matching `.pd-top` in `property.html`.
class PdTopBar extends StatelessWidget {
  final PropertyModel property;
  final bool showBack;
  final VoidCallback onBack;
  final VoidCallback onPropertiesTap;
  final VoidCallback onSupportTap;
  final VoidCallback onShareTap;
  final VoidCallback onShortlistTap;
  final VoidCallback? onEditTap;
  final bool isShortlisted;

  const PdTopBar({
    super.key,
    required this.property,
    required this.showBack,
    required this.onBack,
    required this.onPropertiesTap,
    required this.onSupportTap,
    required this.onShareTap,
    required this.onShortlistTap,
    this.onEditTap,
    required this.isShortlisted,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.of(context).size.width < 820;
    final listingLabel =
        property.listingTypeName.isNotEmpty ? property.listingTypeName : 'Listing';

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
          children: [
            if (showBack) ...[
              _PdSquareIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back to properties',
                onTap: onBack,
              ),
              const SizedBox(width: 12),
            ],
            InkWell(
              onTap: onPropertiesTap,
              borderRadius: BorderRadius.circular(4),
              child: Text(
                'Properties',
                style: TextStyle(
                  fontSize: 12.5,
                  color: PvTokens.muted(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '›',
                style: TextStyle(fontSize: 13, color: PvTokens.muted(context)),
              ),
            ),
            Text(
              listingLabel,
              style: TextStyle(
                fontSize: 12.5,
                color: PvTokens.muted(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '›',
                style: TextStyle(fontSize: 13, color: PvTokens.muted(context)),
              ),
            ),
            Text(
              property.propertyCode.isNotEmpty ? property.propertyCode : property.id,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PvTokens.isDark(context)
                    ? AppShellTokens.emeraldLightText
                    : const Color(0xFF16A34A),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!isCompact)
              _PdOutlineButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Need help? Chat with support',
                onTap: onSupportTap,
              )
            else
              _PdSquareIconButton(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: 'Need help? Chat with support',
                onTap: onSupportTap,
              ),
            _PdSquareIconButton(
              icon: Icons.share_outlined,
              tooltip: 'Share property link',
              onTap: onShareTap,
            ),
            _PdSquareIconButton(
              icon: isShortlisted
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              tooltip: isShortlisted ? 'Remove from shortlist' : 'Save to shortlist',
              iconColor: isShortlisted ? PvTokens.rose : PvTokens.ink2(context),
              borderColor: isShortlisted
                  ? PvTokens.rose.withValues(alpha: 0.4)
                  : PvTokens.line(context),
              onTap: onShortlistTap,
            ),
            if (onEditTap != null)
              _PdPrimaryButton(
                icon: Icons.edit_outlined,
                label: 'Edit Property',
                onTap: onEditTap!,
              ),
          ],
        ),
      ],
      ),
    );
  }
}

/// Hero header matching `.pd-hd` in `property.html`.
class PdHeroHeader extends StatelessWidget {
  final PropertyModel property;
  final String listedDateLabel;
  final String listedByLabel;

  const PdHeroHeader({
    super.key,
    required this.property,
    required this.listedDateLabel,
    required this.listedByLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.of(context).size.width < 820;
    final isRent = property.listingTypeName.toLowerCase() == 'rent';
    final statusStyle = PvTokens.statusColors(
      context,
      property.statusDisplayName,
      isAvailable: property.isStatusAvailable,
    );

    final addrParts = <String>[
      if (property.address.trim().isNotEmpty) property.address.trim(),
      if (property.areaName.trim().isNotEmpty &&
          !property.address.toLowerCase().contains(property.areaName.toLowerCase()))
        property.areaName.trim(),
      if (property.cityName.trim().isNotEmpty &&
          !property.address.toLowerCase().contains(property.cityName.toLowerCase()))
        property.cityName.trim(),
    ];
    final addrText = addrParts.join(', ');

    final areaSq = (property.superBuiltupArea ?? 0) > 0
        ? property.superBuiltupArea!
        : (property.carpetArea ?? 0);

    final List<String> priceSubs = [];
    if (isRent) {
      if (property.deposit > 0) {
        priceSubs.add('Deposit ₹${BudgetFormatter.format(property.deposit)}');
      }
      if (property.maintenance > 0) {
        priceSubs.add('Maintenance ₹${BudgetFormatter.format(property.maintenance)}/mo');
      }
      if (property.brokerage != null && property.brokerage! > 0) {
        priceSubs.add('Brokerage ₹${BudgetFormatter.format(property.brokerage!)}');
      }
    } else if (areaSq > 0 && property.price > 0) {
      final perSqFt = (property.price / areaSq).round();
      priceSubs.add('≈ ₹${BudgetFormatter.format(perSqFt.toDouble())} per sq.ft');
    }

    final leftBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _PdTagPill(
              label: property.propertyCode.isNotEmpty ? property.propertyCode : property.id,
              bg: PvTokens.emeraldPillBg(context),
              fg: PvTokens.emeraldPillText(context),
            ),
            if (property.listingTypeName.isNotEmpty)
              _PdTagPill(
                label: property.listingTypeName,
                bg: PvTokens.isDark(context) ? PvTokens.blueBgDark : PvTokens.blueBg,
                fg: PvTokens.isDark(context) ? const Color(0xFF93C5FD) : PvTokens.blue,
              ),
            _PdTagPill(
              label: property.statusDisplayName,
              icon: Icons.check_circle_outline_rounded,
              bg: statusStyle.bg,
              fg: statusStyle.fg,
            ),
            _PdTagPill(
              label: 'Verified',
              bg: PvTokens.isDark(context) ? PvTokens.violetBgDark : const Color(0xFFF3E8FF),
              fg: PvTokens.isDark(context) ? const Color(0xFFC4B5FD) : const Color(0xFF7E22CE),
            ),
            Text(
              listedByLabel.isNotEmpty
                  ? 'Listed $listedDateLabel by $listedByLabel'
                  : 'Listed $listedDateLabel',
              style: TextStyle(
                fontSize: 11.5,
                color: PvTokens.muted(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          property.title.isNotEmpty ? property.title : property.propertyCode,
          style: TextStyle(
            fontSize: isCompact ? 24 : 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            height: 1.15,
            color: PvTokens.ink(context),
          ),
        ),
        if (addrText.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: PvTokens.ink2(context),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  addrText,
                  style: TextStyle(
                    fontSize: 13,
                    color: PvTokens.ink2(context),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final rightBlock = Column(
      crossAxisAlignment:
          isCompact ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(
          isRent ? 'MONTHLY RENT' : 'PRICE',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: PvTokens.muted(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '₹${BudgetFormatter.format(property.price)}',
          style: TextStyle(
            fontSize: isCompact ? 26 : 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: PvTokens.isDark(context)
                ? AppShellTokens.emeraldLightText
                : const Color(0xFF16A34A),
          ),
        ),
        if (priceSubs.isNotEmpty)
          Text(
            priceSubs.join(' · '),
            style: TextStyle(
              fontSize: 12,
              color: PvTokens.muted(context),
            ),
            textAlign: isCompact ? TextAlign.left : TextAlign.right,
          ),
      ],
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leftBlock,
          const SizedBox(height: 12),
          rightBlock,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: leftBlock),
        const SizedBox(width: 16),
        rightBlock,
      ],
    );
  }
}

/// 5-photo bento gallery matching `.pd-gal` in `property.html`.
class PdBentoGallery extends StatelessWidget {
  final List<String> images;
  final List<String> videos;
  final bool isDownloading;
  final VoidCallback onDownloadAll;
  final ValueChanged<int> onImageTap;
  final VoidCallback? onVideoTap;

  const PdBentoGallery({
    super.key,
    required this.images,
    required this.videos,
    required this.isDownloading,
    required this.onDownloadAll,
    required this.onImageTap,
    this.onVideoTap,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 700;
    final total = images.length;

    if (total == 0) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PvTokens.line(context)),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.photo_library_outlined,
                  size: 42, color: PvTokens.muted(context)),
              const SizedBox(height: 8),
              Text(
                videos.isNotEmpty
                    ? 'Video walkthrough available'
                    : 'No photos uploaded yet',
                style: TextStyle(fontSize: 13, color: PvTokens.muted(context)),
              ),
              if (videos.isNotEmpty && onVideoTap != null) ...[
                const SizedBox(height: 12),
                _PdPrimaryButton(
                  icon: Icons.play_circle_outline_rounded,
                  label: 'Watch Video (${videos.length})',
                  onTap: onVideoTap!,
                ),
              ],
            ],
          ),
        ),
      );
    }

    Widget buildTile(int index, {bool isPrimary = false, bool isLastMore = false}) {
      if (index >= total) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(isPrimary ? 16 : 12),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: PvTokens.isDark(context)
                  ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                  : [const Color(0xFFD1FAE5), const Color(0xFFCBD5E1)],
            ),
          ),
          child: Center(
            child: Icon(
              Icons.image_outlined,
              size: 28,
              color: PvTokens.muted(context).withValues(alpha: 0.6),
            ),
          ),
        );
      }

      final url = images[index];
      final radius = BorderRadius.circular(isPrimary ? 16 : 12);
      final remaining = total - 4;

      return _PdHoverScaleTile(
        borderRadius: radius,
        onTap: () => onImageTap(index),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CrmNetworkImage(
              url: url,
              fit: BoxFit.cover,
              cacheLogicalWidth: isPrimary ? 900 : 450,
              error: (_) => Container(
                color: PvTokens.softBg(context),
                child: Icon(
                  Icons.broken_image_outlined,
                  color: PvTokens.muted(context),
                ),
              ),
            ),
            if (isPrimary) ...[
              Positioned(
                left: 10,
                top: 10,
                child: _PdDarkPill(text: 'Cover photo'),
              ),
              Positioned(
                right: 12,
                top: 12,
                child: GestureDetector(
                  onTap: isDownloading ? null : onDownloadAll,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: PvTokens.panelBg(context),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isDownloading)
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: PvTokens.emeraldPillText(context),
                            ),
                          )
                        else
                          Icon(
                            Icons.download_rounded,
                            size: 15,
                            color: PvTokens.emeraldPillText(context),
                          ),
                        const SizedBox(width: 6),
                        Text(
                          isDownloading ? 'Downloading...' : 'Download all',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: PvTokens.emeraldPillText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PdDarkPill(
                      icon: Icons.photo_library_outlined,
                      text: 'View all $total photos',
                    ),
                    if (videos.isNotEmpty && onVideoTap != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: onVideoTap,
                        child: _PdDarkPill(
                          icon: Icons.play_circle_fill_rounded,
                          text: 'Video (${videos.length})',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (isLastMore && remaining > 1) ...[
              Container(
                color: const Color(0xFF0F172A).withValues(alpha: 0.68),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '+${remaining - 1}',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const Text(
                        'more photos',
                        style: TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              Positioned(
                left: 10,
                bottom: 10,
                child: _PdDarkPill(text: 'Photo ${index + 1}'),
              ),
            ],
          ],
        ),
      );
    }

    if (isMobile) {
      return Column(
        children: [
          SizedBox(
            height: 220,
            width: double.infinity,
            child: buildTile(0, isPrimary: true),
          ),
          if (total > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              child: Row(
                children: [
                  Expanded(child: buildTile(1)),
                  const SizedBox(width: 8),
                  Expanded(child: buildTile(2)),
                ],
              ),
            ),
            if (total > 3) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 120,
                child: Row(
                  children: [
                    Expanded(child: buildTile(3)),
                    const SizedBox(width: 8),
                    Expanded(child: buildTile(4, isLastMore: true)),
                  ],
                ),
              ),
            ],
          ],
        ],
      );
    }

    return SizedBox(
      height: 410,
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: buildTile(0, isPrimary: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 1,
            child: Column(
              children: [
                Expanded(child: buildTile(1)),
                const SizedBox(height: 10),
                Expanded(child: buildTile(3)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 1,
            child: Column(
              children: [
                Expanded(child: buildTile(2)),
                const SizedBox(height: 10),
                Expanded(child: buildTile(4, isLastMore: true)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 6-column quick specs strip matching `.pd-specs` in `property.html`.
class PdSpecsStrip extends StatelessWidget {
  final List<PdKvData> specs;

  const PdSpecsStrip({super.key, required this.specs});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 1150 ? 6 : (w >= 700 ? 3 : 2);
    final rows = (specs.length / cols).ceil();

    return Container(
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Column(
        children: List.generate(rows, (r) {
          final start = r * cols;
          return Container(
            decoration: BoxDecoration(
              border: r > 0
                  ? Border(top: BorderSide(color: PvTokens.line(context)))
                  : null,
            ),
            child: Row(
              children: List.generate(cols, (c) {
                final idx = start + c;
                final item = idx < specs.length ? specs[idx] : null;
                return Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: c > 0
                          ? Border(
                              left: BorderSide(color: PvTokens.line(context)))
                          : null,
                    ),
                    child: item == null
                        ? const SizedBox.shrink()
                        : Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: PvTokens.emeraldPillBg(context),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  item.icon,
                                  size: 16,
                                  color: PvTokens.emeraldPillText(context),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: PvTokens.muted(context),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      item.value,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: PvTokens.ink(context),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }
}

/// Sticky section navigation tabs matching `.pd-tabs` in `property.html`.
class PdSectionTabs extends StatelessWidget {
  final List<({String id, String label})> tabs;
  final String activeId;
  final ValueChanged<String> onSelect;

  const PdSectionTabs({
    super.key,
    required this.tabs,
    required this.activeId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = PvTokens.isDark(context)
        ? AppShellTokens.emeraldLightText
        : const Color(0xFF16A34A);

    return Container(
      width: double.infinity,
      height: 44,
      decoration: BoxDecoration(
        color: PvTokens.pageBg(context),
        border: Border(bottom: BorderSide(color: PvTokens.line(context))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: tabs.map((tab) {
            final isOn = tab.id == activeId;
            return Padding(
              padding: const EdgeInsets.only(right: 22),
              child: InkWell(
                onTap: () => onSelect(tab.id),
                borderRadius: BorderRadius.circular(4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: isOn ? activeColor : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    tab.label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isOn ? FontWeight.w600 : FontWeight.w500,
                      color: isOn ? activeColor : PvTokens.muted(context),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Pinned sliver header delegate so [PdSectionTabs] sticks to the top on scroll
/// and returns to its natural position when scrolling back up.
class PdTabsHeaderDelegate extends SliverPersistentHeaderDelegate {
  final List<({String id, String label})> tabs;
  final String activeId;
  final ValueChanged<String> onSelect;
  final double horizontalPadding;

  const PdTabsHeaderDelegate({
    required this.tabs,
    required this.activeId,
    required this.onSelect,
    required this.horizontalPadding,
  });

  @override
  double get minExtent => 44.0;

  @override
  double get maxExtent => 44.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: PvTokens.pageBg(context),
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1260),
        child: PdSectionTabs(
          tabs: tabs,
          activeId: activeId,
          onSelect: onSelect,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant PdTabsHeaderDelegate oldDelegate) {
    return oldDelegate.activeId != activeId ||
        oldDelegate.tabs != tabs ||
        oldDelegate.horizontalPadding != horizontalPadding;
  }
}

/// Section card wrapper matching `.pd-card` in `property.html`.
class PdSectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  const PdSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final titleCol = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: PvTokens.ink(context),
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: PvTokens.muted(context),
                      ),
                    ),
                  ],
                ],
              );

              if (trailing == null) return titleCol;

              if (constraints.maxWidth < 460) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleCol,
                    const SizedBox(height: 8),
                    trailing!,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: titleCol),
                  const SizedBox(width: 10),
                  trailing!,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Responsive KV grid matching `.pd-kv` in `property.html`.
class PdKvGrid extends StatelessWidget {
  final List<PdKvData> items;
  final int desktopColumns;

  const PdKvGrid({
    super.key,
    required this.items,
    this.desktopColumns = 4,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 620 ? desktopColumns : (w >= 340 ? 2 : 1);
        const gap = 16.0;
        final itemWidth = ((w - (cols - 1) * gap) / cols).floorToDouble();

        return Wrap(
          spacing: gap,
          runSpacing: 16,
          children: items.map((item) {
            return SizedBox(
              width: itemWidth,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: PvTokens.pageBg(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      item.icon,
                      size: 15,
                      color: PvTokens.isDark(context)
                          ? AppShellTokens.emeraldLightText
                          : const Color(0xFF16A34A),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: PvTokens.muted(context),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Tooltip(
                              message: item.value,
                              child: Text(
                                item.value,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: item.isMutedPlaceholder
                                      ? FontWeight.w400
                                      : FontWeight.w700,
                                  fontStyle: item.isMutedPlaceholder
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                  color: item.isMutedPlaceholder
                                      ? PvTokens.muted(context)
                                      : PvTokens.ink(context),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (item.onAddTap != null)
                              InkWell(
                                onTap: item.onAddTap,
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 2, vertical: 1),
                                  child: Text(
                                    '+ Add',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: PvTokens.isDark(context)
                                          ? AppShellTokens.emeraldLightText
                                          : const Color(0xFF16A34A),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

/// Compact embedded map card matching `.pd-map` in `property.html`.
class PdLocationMiniMap extends StatelessWidget {
  final double? latitude;
  final double? longitude;
  final String areaName;

  const PdLocationMiniMap({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.areaName,
  });

  @override
  Widget build(BuildContext context) {
    final hasCoords = latitude != null && longitude != null;
    final center = hasCoords
        ? LatLng(latitude!, longitude!)
        : const LatLng(23.0225, 72.5714);

    if (AppShellTokens.isTestEnvironment) {
      return Container(
        height: 180,
        decoration: BoxDecoration(
          color: PvTokens.softBg(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PvTokens.line(context)),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_rounded,
                  size: 28, color: PvTokens.emeraldPillText(context)),
              const SizedBox(height: 4),
              Text(
                areaName.isNotEmpty ? areaName : 'Map Preview',
                style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PvTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: FlutterMap(
        options: MapOptions(
          initialCenter: center,
          initialZoom: hasCoords ? 14.5 : 12.0,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
            maxNativeZoom: 18,
            userAgentPackageName: 'com.propkart.crm',
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: center,
                width: 32,
                height: 32,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.45),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.home_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PdHoverScaleTile extends StatefulWidget {
  final BorderRadius borderRadius;
  final VoidCallback onTap;
  final Widget child;

  const _PdHoverScaleTile({
    required this.borderRadius,
    required this.onTap,
    required this.child,
  });

  @override
  State<_PdHoverScaleTile> createState() => _PdHoverScaleTileState();
}

class _PdHoverScaleTileState extends State<_PdHoverScaleTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: ClipRRect(
          borderRadius: widget.borderRadius,
          child: AnimatedScale(
            scale: _hovered ? 1.02 : 1.0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _PdDarkPill extends StatelessWidget {
  final IconData? icon;
  final String text;

  const _PdDarkPill({this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PdTagPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color bg;
  final Color fg;

  const _PdTagPill({
    required this.label,
    this.icon,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _PdSquareIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? borderColor;

  const _PdSquareIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor ?? PvTokens.line(context)),
            ),
            child: Icon(
              icon,
              size: 18,
              color: iconColor ?? PvTokens.ink2(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _PdOutlineButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PdOutlineButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PvTokens.panelBg(context),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: PvTokens.line(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: PvTokens.ink2(context)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: PvTokens.ink(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PdPrimaryButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PdPrimaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PvTokens.green,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Collapsible text block that shows a short preview for long descriptions or
/// remarks with a `View` / `Show less` toggle button.
class PdExpandableText extends StatefulWidget {
  final String text;
  final int maxLinesCollapsed;
  final int collapsedCharThreshold;
  final TextStyle? style;

  const PdExpandableText({
    super.key,
    required this.text,
    this.maxLinesCollapsed = 3,
    this.collapsedCharThreshold = 140,
    this.style,
  });

  @override
  State<PdExpandableText> createState() => _PdExpandableTextState();
}

class _PdExpandableTextState extends State<PdExpandableText> {
  bool _expanded = false;

  bool get _isLong {
    final trimmed = widget.text.trim();
    if (trimmed.length > widget.collapsedCharThreshold) return true;
    return '\n'.allMatches(trimmed).length >= widget.maxLinesCollapsed;
  }

  @override
  Widget build(BuildContext context) {
    final isLong = _isLong;
    final textStyle = widget.style ??
        TextStyle(
          fontSize: 13.5,
          height: 1.45,
          color: PvTokens.ink(context),
        );
    final actionColor = PvTokens.emeraldPillText(context);

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.text,
            style: textStyle,
            maxLines: (!isLong || _expanded) ? null : widget.maxLinesCollapsed,
            overflow:
                (!isLong || _expanded) ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          if (isLong) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _expanded ? 'Show less' : 'View',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: actionColor,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: actionColor,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
