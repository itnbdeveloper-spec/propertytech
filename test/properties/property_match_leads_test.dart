import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:propkart/features/properties/models/property_model.dart';
import 'package:propkart/features/properties/widgets/properties_ui/property_match_leads_modal.dart';
import 'package:propkart/features/requirements/models/requirement_model.dart';

PropertyModel _sampleProperty() {
  return PropertyModel(
    id: 'prop-1',
    propertyCode: 'PR-1261',
    title: 'Swati Parisar',
    categoryId: 'cat-res',
    categoryName: 'Residential',
    propertyTypeId: 'type-flat',
    propertyTypeName: 'Flat',
    configurationId: 'cfg-3bhk',
    configurationName: '3 BHK',
    listingTypeId: 'rent',
    listingTypeName: 'Rent',
    propertyStatusId: 'st-avail',
    propertyStatusName: 'Available',
    cityId: 'city-ahm',
    cityName: 'Ahmedabad',
    areaId: 'area-sc',
    areaName: 'Science City',
    address: 'Science City, Ahmedabad',
    pincode: '380060',
    price: 30000,
    deposit: 60000,
    maintenance: 0,
    superBuiltupArea: 1680,
    bedrooms: 3,
    bathrooms: 3,
    balconies: 1,
    parking: 1,
    isVerified: true,
    createdBy: 'u1',
    createdByName: 'Admin',
    ownerName: 'Owner',
    ownerMobile: '9999999999',
    createdAt: DateTime(2026, 10, 15),
    images: const [],
    amenities: const [],
    videos: const [],
  );
}

RequirementModel _req({
  required String id,
  required String name,
  String listingTypeName = 'Rent',
  String categoryName = 'Residential',
  String propertyTypeName = 'Flat',
  String? configurationName = '3 BHK',
  List<String> areaNames = const ['Science City'],
  double minBudget = 25000,
  double maxBudget = 35000,
  String status = 'Interested',
  String? assigneeName = 'Rajan Purani',
  String? leadSource = 'Meta Ads',
}) {
  return RequirementModel(
    id: id,
    clientName: name,
    clientMobile: '9876543210',
    categoryId: categoryName == 'Residential' ? 'cat-res' : 'cat-comm',
    categoryName: categoryName,
    propertyTypeId: 'type-flat',
    propertyTypeName: propertyTypeName,
    configurationId: configurationName == '3 BHK' ? 'cfg-3bhk' : null,
    configurationName: configurationName,
    listingTypeId: listingTypeName.toLowerCase(),
    listingTypeName: listingTypeName,
    minBudget: minBudget,
    maxBudget: maxBudget,
    areaIds: areaNames.contains('Science City') ? ['area-sc'] : [],
    areaNames: areaNames,
    status: status,
    createdAt: DateTime(2026, 10, 15),
    assigneeName: assigneeName,
    leadSource: leadSource,
  );
}

void main() {
  group('PropertyMatchLeadsEvaluator', () {
    test('filters leads strictly by listing type, category, budget, area, and config', () {
      final property = _sampleProperty();
      final reqs = [
        _req(id: 'r1', name: 'Exact Match Client'),
        _req(id: 'r2', name: 'Wrong Area Client', areaNames: ['Bopal']),
        _req(
          id: 'r3',
          name: 'Budget Too Low Client',
          minBudget: 10000,
          maxBudget: 15000,
        ),
        _req(id: 'r4', name: 'Wrong Config Client', configurationName: '1 BHK'),
        _req(id: 'r5', name: 'Wrong Listing Client', listingTypeName: 'Re-sale'),
        _req(id: 'r6', name: 'Wrong Category Client', categoryName: 'Commercial'),
      ];

      final matched = PropertyMatchLeadsEvaluator.evaluate(
        property: property,
        requirements: reqs,
      );

      expect(matched.length, 1);
      expect(matched.first.requirement.clientName, 'Exact Match Client');
      expect(matched.first.budgetBand, 'exact');
      expect(matched.first.exactAreaMatch, isTrue);
      expect(matched.first.stageBucket, 'Interested');
    });
  });

  testWidgets('PropertyMatchLeadsDialog renders wide modal, KPI tiles, filters, and matched row',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final property = _sampleProperty();
    final reqs = [
      _req(id: 'r1', name: 'Seema Thakkar', status: 'Interested'),
      _req(id: 'r2', name: 'Hardik Zala', status: 'New', assigneeName: null),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PropertyMatchLeadsDialog(
            property: property,
            initialRequirements: reqs,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Matched Leads'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    expect(find.text('Seema Thakkar'), findsOneWidget);
    expect(find.text('Hardik Zala'), findsOneWidget);
    expect(find.text('Unassigned'), findsOneWidget);
    expect(find.text('Showing 1–2 of 2 leads'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('Won'), findsNothing);
    expect(find.text('Rejected'), findsNothing);
  });
}
