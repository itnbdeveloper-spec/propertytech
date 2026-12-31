import 'package:flutter/material.dart';
import '../../dashboard/widgets/stat_card.dart';
import '../models/property_model.dart';
import '../services/property_sharing_controller.dart';
import '../../../core/security/role_guard.dart';

class PropertyKpiSummaryBar extends StatelessWidget {
  final List<PropertyModel> properties;
  final String activeListingTab;
  final ValueChanged<String> onListingTabChanged;
  final bool myAddedOnly;
  final VoidCallback onToggleMyAdded;
  final String? currentUserId;
  final bool isSalesOrTelecaller;

  const PropertyKpiSummaryBar({
    super.key,
    required this.properties,
    required this.activeListingTab,
    required this.onListingTabChanged,
    required this.myAddedOnly,
    required this.onToggleMyAdded,
    this.currentUserId,
    this.isSalesOrTelecaller = false,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));

    int rentCount = 0;
    int resaleCount = 0;
    int newThisWeek = 0;
    int withPhotosCount = 0;
    int myAddedCount = 0;
    int otherAdminRent = 0;
    int otherAdminResale = 0;
    final showOtherAdminProperties = RoleGuard.currentUser?.role == 'Admin';
    final sharing = PropertySharingController.instance;

    for (final p in properties) {
      final statusLower = (p.propertyStatusName).trim().toLowerCase();
      final ltLower = p.listingTypeName.trim().toLowerCase();
      final isAvailable = statusLower == 'available' || statusLower.isEmpty;
      final isRental = ltLower.contains('rent');
      final isResale =
          ltLower.contains('sale') || ltLower.contains('resale') || !isRental;

      if (isAvailable && isRental) rentCount++;
      if (isAvailable && isResale) resaleCount++;
      if (p.createdAt.isAfter(sevenDaysAgo)) newThisWeek++;
      if (p.images.isNotEmpty) withPhotosCount++;

      if (currentUserId != null &&
          currentUserId!.trim().isNotEmpty &&
          p.createdBy.trim().toLowerCase() ==
              currentUserId!.trim().toLowerCase()) {
        myAddedCount++;
      }

      if (showOtherAdminProperties && sharing.isSharedFromOtherAdmin(p)) {
        if (isRental) {
          otherAdminRent++;
        } else {
          otherAdminResale++;
        }
      }
    }

    final totalAvailable = rentCount + resaleCount;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final bool isMobile = screenWidth < 600;
    final bool isTablet = screenWidth >= 600 && screenWidth < 1024;

    final cards = <Widget>[
      StatCard(
        title: 'Available Units',
        value: '$totalAvailable',
        subtitle: '${properties.length} total in portfolio',
        icon: Icons.domain_rounded,
        accentColor: const Color(0xFF10B981),
      ),
      StatCard(
        title: 'Rental Properties',
        value: '$rentCount',
        subtitle: activeListingTab == 'Rent' ? 'Active view' : 'Tap to switch',
        icon: Icons.vpn_key_rounded,
        accentColor: const Color(0xFF0EA5E9),
        onTap: () => onListingTabChanged('Rent'),
      ),
      StatCard(
        title: 'Re-Sale Properties',
        value: '$resaleCount',
        subtitle:
            activeListingTab == 'Re-Sale' ? 'Active view' : 'Tap to switch',
        icon: Icons.sell_rounded,
        accentColor: const Color(0xFF6366F1),
        onTap: () => onListingTabChanged('Re-Sale'),
      ),
      StatCard(
        title: 'Added This Week',
        value: '$newThisWeek',
        subtitle: 'Last 7 days',
        icon: Icons.auto_awesome_rounded,
        accentColor: const Color(0xFFF59E0B),
      ),
      StatCard(
        title: 'Ready with Photos',
        value: '$withPhotosCount',
        subtitle: '${properties.length - withPhotosCount} missing photos',
        icon: Icons.photo_library_rounded,
        accentColor: const Color(0xFF14B8A6),
      ),
      if (showOtherAdminProperties)
        StatCard(
          title: 'Other Admin Properties',
          value: '${otherAdminRent + otherAdminResale}',
          subtitle: 'Rent $otherAdminRent • Resale $otherAdminResale',
          icon: Icons.handshake_rounded,
          accentColor: const Color(0xFF8B5CF6),
        ),
      if (isSalesOrTelecaller || myAddedCount > 0)
        StatCard(
          title: 'My Listings',
          value: '$myAddedCount',
          subtitle: myAddedOnly ? 'Filter active' : 'Tap to toggle',
          icon: Icons.person_pin_rounded,
          accentColor: const Color(0xFFEC4899),
          onTap: onToggleMyAdded,
        ),
    ];

    if (isMobile) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = (constraints.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: cards
                .map((c) => SizedBox(width: itemWidth, child: c))
                .toList(),
          );
        },
      );
    }

    if (isTablet) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = (constraints.maxWidth - 20) / 3;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: cards
                .map((c) => SizedBox(width: itemWidth, child: c))
                .toList(),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        return Row(
          children: cards.map((c) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: c == cards.last ? 0 : spacing,
                ),
                child: c,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
