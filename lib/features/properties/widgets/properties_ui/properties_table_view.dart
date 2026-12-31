import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import '../../../../core/utils/currency.dart';
import '../../models/property_model.dart';
import '../property_notes_button.dart';
import '../property_share_card_toggle.dart';
import 'properties_tokens.dart';
import 'properties_widgets.dart';

/// Compact property table view matching `.pv-tbl` in `properties.html`.
class PvPropertiesTableView extends StatefulWidget {
  final List<PropertyModel> properties;
  final Set<String> selectedIds;
  final Set<String> bookmarkedIds;
  final String? highlightedPropertyId;
  final bool isRent;
  final bool canEdit;
  final bool canShare;
  final bool Function(PropertyModel) hasEditAccess;
  final VoidCallback onToggleSelectAll;
  final ValueChanged<PropertyModel> onToggleSelect;
  final ValueChanged<PropertyModel> onOpenDetails;
  final ValueChanged<PropertyModel> onOpenPortals;
  final void Function(PropertyModel, String) onStatusChanged;
  final ValueChanged<PropertyModel> onToggleBookmark;
  final ValueChanged<PropertyModel> onEdit;
  final ValueChanged<PropertyModel> onShare;
  final ValueChanged<PropertyModel> onZoomImages;
  final Widget Function(PropertyModel) moreMenuBuilder;

  const PvPropertiesTableView({
    super.key,
    required this.properties,
    required this.selectedIds,
    required this.bookmarkedIds,
    required this.highlightedPropertyId,
    required this.isRent,
    required this.canEdit,
    required this.canShare,
    required this.hasEditAccess,
    required this.onToggleSelectAll,
    required this.onToggleSelect,
    required this.onOpenDetails,
    required this.onOpenPortals,
    required this.onStatusChanged,
    required this.onToggleBookmark,
    required this.onEdit,
    required this.onShare,
    required this.onZoomImages,
    required this.moreMenuBuilder,
  });

  @override
  State<PvPropertiesTableView> createState() => _PvPropertiesTableViewState();
}

class _PvPropertiesTableViewState extends State<PvPropertiesTableView> {
  static const double _minTableWidth = 1070.0;
  static final NumberFormat _indianNumber = NumberFormat('#,##,##0', 'en_IN');

  final ScrollController _hScrollController = ScrollController();

  @override
  void dispose() {
    _hScrollController.dispose();
    super.dispose();
  }

  String _titleFor(PropertyModel p) {
    final catLower = p.categoryName.toLowerCase();
    final isCommercialOrLand = catLower.contains('commercial') ||
        catLower.contains('industrial') ||
        catLower.contains('land') ||
        catLower.contains('plot');
    final bhkText = isCommercialOrLand
        ? ((p.propertyTypeName.isNotEmpty && p.propertyTypeName != 'N/A')
            ? p.propertyTypeName
            : p.categoryName)
        : (p.configurationName ?? '${p.bedrooms} BHK');
    return '$bhkText ${p.listingTypeName} in ${p.areaName}';
  }

  String _areaSpecFor(PropertyModel p) {
    if (p.superBuiltupArea != null && p.superBuiltupArea! > 0) {
      return '${_indianNumber.format(p.superBuiltupArea!.round())} sq.ft';
    }
    if (p.carpetArea != null && p.carpetArea! > 0) {
      return '${_indianNumber.format(p.carpetArea!.round())} sq.ft';
    }
    if (p.plotArea != null && p.plotArea! > 0) {
      return '${_indianNumber.format(p.plotArea!.round())} sq.ft';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.properties.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        decoration: BoxDecoration(
          color: PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PvTokens.line(context)),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.table_rows_outlined,
                size: 36,
                color: PvTokens.muted(context).withValues(alpha: 0.6),
              ),
              const SizedBox(height: 8),
              Text(
                'No properties match',
                style: AppShellTokens.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: PvTokens.ink(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Try clearing a filter or switching categories.',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  color: PvTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PvTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = math.max(constraints.maxWidth, _minTableWidth);
          return Scrollbar(
            controller: _hScrollController,
            thumbVisibility: constraints.maxWidth < _minTableWidth,
            child: SingleChildScrollView(
              controller: _hScrollController,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header row matching `.tbl th` & `#pvBody .tbl th`
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 11),
                      decoration: BoxDecoration(
                        color: PvTokens.softBg(context),
                        border: Border(
                          bottom: BorderSide(color: PvTokens.line(context)),
                        ),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 44),
                          const Expanded(
                            flex: 33,
                            child: _HeaderCell('PROPERTY'),
                          ),
                          Expanded(
                            flex: 12,
                            child: _HeaderCell(
                              widget.isRent ? 'RENT / MONTH' : 'RE-SALE PRICE',
                            ),
                          ),
                          const Expanded(
                            flex: 13,
                            child: _HeaderCell('FURNISHING'),
                          ),
                          const Expanded(
                            flex: 14,
                            child: _HeaderCell('STATUS'),
                          ),
                          const Expanded(
                            flex: 17,
                            child: _HeaderCell('OWNER · LISTED BY'),
                          ),
                          const SizedBox(
                            width: 275,
                            child: _HeaderCell('ACTIONS', alignRight: true),
                          ),
                        ],
                      ),
                    ),
                    // Data rows
                    for (int i = 0; i < widget.properties.length; i++)
                      _PvTableRow(
                        property: widget.properties[i],
                        titleText: _titleFor(widget.properties[i]),
                        areaSpecText: _areaSpecFor(widget.properties[i]),
                        isRentView: widget.isRent,
                        isSelected:
                            widget.selectedIds.contains(widget.properties[i].id),
                        isHighlighted: widget.properties[i].id ==
                            widget.highlightedPropertyId,
                        isBookmarked: widget.bookmarkedIds
                            .contains(widget.properties[i].id),
                        isMine: widget.hasEditAccess(widget.properties[i]),
                        canEdit: widget.canEdit,
                        canShare: widget.canShare,
                        isLast: i == widget.properties.length - 1,
                        onToggleSelect: () =>
                            widget.onToggleSelect(widget.properties[i]),
                        onOpenDetails: () =>
                            widget.onOpenDetails(widget.properties[i]),
                        onOpenPortals: () =>
                            widget.onOpenPortals(widget.properties[i]),
                        onStatusChanged: (statusName) => widget
                            .onStatusChanged(widget.properties[i], statusName),
                        onToggleBookmark: () =>
                            widget.onToggleBookmark(widget.properties[i]),
                        onEdit: () => widget.onEdit(widget.properties[i]),
                        onShare: () => widget.onShare(widget.properties[i]),
                        onZoomImages: () =>
                            widget.onZoomImages(widget.properties[i]),
                        moreMenu: widget.moreMenuBuilder(widget.properties[i]),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PvTableRow extends StatefulWidget {
  final PropertyModel property;
  final String titleText;
  final String areaSpecText;
  final bool isRentView;
  final bool isSelected;
  final bool isHighlighted;
  final bool isBookmarked;
  final bool isMine;
  final bool canEdit;
  final bool canShare;
  final bool isLast;
  final VoidCallback onToggleSelect;
  final VoidCallback onOpenDetails;
  final VoidCallback onOpenPortals;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onToggleBookmark;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onZoomImages;
  final Widget moreMenu;

  const _PvTableRow({
    required this.property,
    required this.titleText,
    required this.areaSpecText,
    required this.isRentView,
    required this.isSelected,
    required this.isHighlighted,
    required this.isBookmarked,
    required this.isMine,
    required this.canEdit,
    required this.canShare,
    required this.isLast,
    required this.onToggleSelect,
    required this.onOpenDetails,
    required this.onOpenPortals,
    required this.onStatusChanged,
    required this.onToggleBookmark,
    required this.onEdit,
    required this.onShare,
    required this.onZoomImages,
    required this.moreMenu,
  });

  @override
  State<_PvTableRow> createState() => _PvTableRowState();
}

class _PvTableRowState extends State<_PvTableRow> {
  bool _rowHovered = false;
  bool _titleHovered = false;
  bool _portalHovered = false;

  String _canonicalStatusValue(String raw, bool isRent) {
    final norm = raw.trim().toLowerCase();
    if (norm.contains('to be available')) return 'To Be Available';
    if (norm.contains('rented')) return 'Rented Out';
    if (norm.contains('sold')) return 'Sold Out';
    if (norm == 'available') return 'Available';
    return isRent ? 'Available' : 'Available';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    final dark = PvTokens.isDark(context);
    final isRent = p.listingTypeName.toLowerCase().contains('rent');
    final listedDate = DateFormat('d MMM').format(p.createdAt);
    final hasPortals = p.portalStatus != null &&
        p.portalStatus!.trim().isNotEmpty &&
        p.portalStatus!.toLowerCase() != 'none';
    final priceText = isRent || widget.isRentView
        ? CRMCurrencyFormatter.format(p.price)
        : CRMCurrencyFormatter.formatShort(p.price);

    final Color rowBg;
    if (widget.isSelected || widget.isHighlighted) {
      rowBg = PvTokens.selectedCardBg(context);
    } else if (_rowHovered) {
      rowBg = dark
          ? Colors.white.withValues(alpha: 0.03)
          : const Color(0xFFFAFAFA);
    } else {
      rowBg = Colors.transparent;
    }

    final borderBottomColor = dark
        ? PvTokens.line(context)
        : const Color(0xFFF3F4F6);

    return MouseRegion(
      onEnter: (_) => setState(() => _rowHovered = true),
      onExit: (_) => setState(() => _rowHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        decoration: BoxDecoration(
          color: rowBg,
          border: widget.isLast
              ? null
              : Border(bottom: BorderSide(color: borderBottomColor)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Checkbox cell (`width: 44` centered, 16px box)
            SizedBox(
              width: 44,
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: Checkbox(
                    value: widget.isSelected,
                    activeColor: AppShellTokens.emerald,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    side: BorderSide(
                      color: dark
                          ? const Color(0xFF475569)
                          : const Color(0xFFD1D5DB),
                      width: 1.5,
                    ),
                    onChanged: (_) => widget.onToggleSelect(),
                  ),
                ),
              ),
            ),
            // Column 1: Property cell (`.pv-row`)
            Expanded(
              flex: 33,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => p.images.isNotEmpty
                          ? widget.onZoomImages()
                          : widget.onOpenDetails(),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Container(
                          width: 58,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: p.images.isEmpty
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: dark
                                        ? const [
                                            Color(0xFF334155),
                                            Color(0xFF1E293B),
                                          ]
                                        : const [
                                            Color(0xFFE2E8F0),
                                            Color(0xFFCBD5E1),
                                          ],
                                  )
                                : null,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (p.images.isNotEmpty)
                                CrmNetworkImage(
                                  url: p.images.first,
                                  variant: CrmImageVariant.thumbnail,
                                  fit: BoxFit.cover,
                                  cacheLogicalWidth: 116,
                                  cacheLogicalHeight: 88,
                                  error: (_) => Icon(
                                    Icons.broken_image_outlined,
                                    size: 16,
                                    color: PvTokens.muted(context),
                                  ),
                                )
                              else if (p.videos.isNotEmpty)
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xBF0F172A),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 11,
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          'Video',
                                          style: AppShellTokens.inter(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              else
                                Center(
                                  child: Text(
                                    'No photo',
                                    style: AppShellTokens.inter(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: PvTokens.ink2(context),
                                    ),
                                  ),
                                ),
                              if (p.images.length > 1)
                                Positioned(
                                  left: 4,
                                  bottom: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 0.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.62),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '1/${p.images.length}',
                                      style: AppShellTokens.inter(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onEnter: (_) => setState(() => _titleHovered = true),
                            onExit: (_) => setState(() => _titleHovered = false),
                            child: GestureDetector(
                              onTap: widget.onOpenDetails,
                              child: Text(
                                widget.titleText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppShellTokens.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: _titleHovered
                                      ? PvTokens.emeraldPillText(context)
                                      : PvTokens.ink(context),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${p.title.isNotEmpty ? "${p.title}, " : ""}${p.areaName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 11.5,
                              color: PvTokens.muted(context),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${p.propertyCode}${widget.areaSpecText.isNotEmpty ? " · ${widget.areaSpecText}" : ""} · $listedDate',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              color: PvTokens.muted(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onEnter: (_) =>
                                setState(() => _portalHovered = true),
                            onExit: (_) =>
                                setState(() => _portalHovered = false),
                            child: GestureDetector(
                              onTap: widget.onOpenPortals,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 120),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _portalHovered
                                      ? PvTokens.emeraldPillBg(context)
                                      : PvTokens.softBg(context),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  hasPortals
                                      ? '🌐 ${p.portalStatus}'
                                      : '🌐 Not on portals',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: _portalHovered
                                        ? PvTokens.emeraldPillText(context)
                                        : PvTokens.ink2(context),
                                  ),
                                ),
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
            // Column 2: Price
            Expanded(
              flex: 12,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  priceText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: PvTokens.ink(context),
                  ),
                ),
              ),
            ),
            // Column 3: Furnishing
            Expanded(
              flex: 13,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  p.furnishingTypeName?.isNotEmpty == true
                      ? p.furnishingTypeName!
                      : '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: PvTokens.ink(context),
                  ),
                ),
              ),
            ),
            // Column 4: Status dropdown (matching Cards view status pill colors)
            Expanded(
              flex: 14,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Builder(
                    builder: (context) {
                      final dark = PvTokens.isDark(context);
                      final rawStatus = p.statusDisplayName.trim();
                      final norm = rawStatus.toLowerCase();
                      final isAvail = p.isStatusAvailable || norm == 'available';
                      final isToBe = norm.contains('to be');

                      final Color bg;
                      final Color border;
                      final Color fg;
                      if (isAvail) {
                        bg = dark
                            ? const Color(0xFF1F6E4A)
                            : const Color(0xFF2F6B4F);
                        border = bg;
                        fg = Colors.white;
                      } else if (isToBe) {
                        bg = dark
                            ? PvTokens.amberBgDark
                            : const Color(0xFFFFFBEB);
                        border = dark
                            ? PvTokens.amberBorder
                            : const Color(0xFFFDE68A);
                        fg = dark
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFFB45309);
                      } else {
                        bg = dark
                            ? const Color(0xFF3D2C10)
                            : const Color(0xFFFEF3C7);
                        border = dark
                            ? PvTokens.amberBorder
                            : const Color(0xFFF59E0B);
                        fg = dark
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFF92400E);
                      }

                      final dateMatch = RegExp(
                        r'^(To Be Available)\s*\(([^)]+)\)$',
                        caseSensitive: false,
                      ).firstMatch(rawStatus);
                      final hasTwoLines = dateMatch != null;

                      return PvFilterSelect<String>(
                        value: _canonicalStatusValue(p.statusDisplayName, isRent),
                        displayText: p.statusDisplayName,
                        height: 30,
                        menuMinWidth: 180,
                        soloCompact: true,
                        accentWhenNonNull: false,
                        triggerBuilder: (ctx, isOpen, isHovered) {
                          final effectiveBg = isAvail && isHovered && !isOpen
                              ? (dark
                                  ? const Color(0xFF18583B)
                                  : const Color(0xFF265740))
                              : bg;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeOutCubic,
                            constraints: const BoxConstraints(minHeight: 30),
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: hasTwoLines ? 4 : 5,
                            ),
                            decoration: BoxDecoration(
                              color: effectiveBg,
                              borderRadius:
                                  BorderRadius.circular(hasTwoLines ? 10 : 999),
                              border: Border.all(
                                color: isOpen ? AppShellTokens.emerald : border,
                                width: isOpen ? 1.3 : 1,
                              ),
                              boxShadow: isOpen
                                  ? [
                                      BoxShadow(
                                        color: PvTokens.greenBright
                                            .withValues(alpha: 0.22),
                                        spreadRadius: 3,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasTwoLines)
                                  Flexible(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          dateMatch.group(1)!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppShellTokens.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: fg,
                                            height: 1.15,
                                          ),
                                        ),
                                        Text(
                                          dateMatch.group(2)!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppShellTokens.inter(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                            color: fg.withValues(alpha: 0.88),
                                            height: 1.15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  Flexible(
                                    child: Text(
                                      rawStatus,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppShellTokens.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                AnimatedRotation(
                                  turns: isOpen ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 140),
                                  child: Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 15,
                                    color: fg,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        options: [
                          const PvSelectOption(
                            value: 'Available',
                            label: 'Available',
                          ),
                          const PvSelectOption(
                            value: 'To Be Available',
                            label: 'To Be Available',
                          ),
                          if (isRent)
                            const PvSelectOption(
                              value: 'Rented Out',
                              label: 'Rented Out',
                            )
                          else
                            const PvSelectOption(
                              value: 'Sold Out',
                              label: 'Sold Out',
                            ),
                        ],
                        onChanged: widget.onStatusChanged,
                      );
                    },
                  ),
                ),
              ),
            ),
            // Column 5: Owner · listed by
            Expanded(
              flex: 17,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.ownerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: PvTokens.ink(context),
                      ),
                    ),
                    Text(
                      p.showsAddedBy
                          ? 'by ${p.createdByName}'
                          : p.ownerMobile,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Column 6: Actions (`.pv-lact` 2-row right-aligned column)
            SizedBox(
              width: 275,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 255),
                      child: PropertyShareCardToggle(
                        property: p,
                        bottomSpacing: 8,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                        PvCardIconAction(
                          icon: widget.isBookmarked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          tooltip: widget.isBookmarked
                              ? 'Remove from shortlist'
                              : 'Add to shortlist',
                          active: widget.isBookmarked,
                          activeColor: PvTokens.rose,
                          activeBg: dark
                              ? PvTokens.redBgDark
                              : const Color(0xFFFFF1F2),
                          activeBorder: PvTokens.rose.withValues(alpha: 0.45),
                          onTap: widget.onToggleBookmark,
                        ),
                        const SizedBox(width: 5),
                        PvCardIconAction(
                          icon: Icons.visibility_outlined,
                          tooltip: 'View property',
                          onTap: widget.onOpenDetails,
                        ),
                        if (widget.isMine && widget.canEdit) ...[
                          const SizedBox(width: 5),
                          PvCardIconAction(
                            icon: Icons.edit_outlined,
                            tooltip: 'Edit property',
                            onTap: widget.onEdit,
                          ),
                        ],
                        if (widget.canShare) ...[
                          const SizedBox(width: 5),
                          PvCardIconAction(
                            icon: Icons.share_outlined,
                            tooltip: 'Share',
                            onTap: widget.onShare,
                          ),
                        ],
                        const SizedBox(width: 5),
                        PropertyNotesButton(
                          property: p,
                          compactIcon: true,
                          trailingSpacing: 5,
                        ),
                        widget.moreMenu,
                      ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  final String text;
  final bool alignRight;

  const _HeaderCell(
    this.text, {
    this.alignRight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        text,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppShellTokens.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: PvTokens.muted(context),
        ),
      ),
    );
  }
}
