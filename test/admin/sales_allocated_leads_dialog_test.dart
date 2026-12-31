import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:propkart/core/api/dio_client.dart';
import 'package:propkart/features/admin/widgets/telecaller_detail_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final mockSalesData = {
    'status': 'success',
    'data': {
      'profile': {
        'name': 'Viral Jadeja',
        'email': 'viral.jadeja465@gmail.com',
        'phone': '9016134878',
        'availability': 'ACTIVE',
        'heartbeatFresh': true,
        'isManuallyOff': false,
        'remainingOffSeconds': 0,
      },
      'workload': {
        'capacity': 50,
        'currentWorkload': 2,
        'availableSlots': 48,
        'staleCount': 0,
      },
      'outcomes': {
        'cnr': 0,
        'callbacks': 0,
        'salesHandoffs': 0,
      },
      'campaignAllocations': [
        {
          'campaignId': 'housing',
          'campaignName': 'Housing',
          'totalLeads': 2,
          'categories': [
            {
              'categoryName': 'Commercial',
              'leadCount': 2,
              'leads': [
                {'id': 'prop-1'},
                {'id': 'req-1'},
              ],
            },
          ],
        },
      ],
      'propertyListingLeads': [
        {
          'id': 'prop-1',
          'source': 'HOUSING',
          'status': 'Interested',
          'clientName': 'Nidhi Solanki (Owner)',
          'phone': '9803013226',
          'transferLeads': 'Viral Jadeja',
          'receivedOn': '2026-11-18T11:15:00.000Z',
          'campaign': 'Housing Commercial',
          'category': 'Commercial',
          'propertyType': 'Commercial Office',
          'expectedRent': '₹45,000',
          'propertyLocation': 'Sindhu Bhavan Road',
          'city': 'Ahmedabad',
          'email': 'nidhi@example.com',
          'notes': 'Corner frontage office space',
          'rawJson': {
            'furnishing_status': 'Fully Furnished',
          },
        },
      ],
      'requirementLeads': [
        {
          'id': 'req-1',
          'source': 'META',
          'status': 'Assigned to Sales',
          'clientName': 'Karan Patel',
          'phone': '9825011223',
          'assignedSalesperson': 'Viral Jadeja',
          'receivedOn': '2026-11-19T09:30:00.000Z',
          'campaign': 'Meta Ads Commercial',
          'category': 'Commercial',
          'config': 'Showroom',
          'budget': '₹1.5 Cr',
          'preferredArea': 'SG Highway',
          'city': 'Ahmedabad',
          'email': 'karan@example.com',
        },
      ],
      'currentLeads': const [],
      'history': const [],
    },
  };

  late Interceptor testInterceptor;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    testInterceptor = InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(
          Response(
            requestOptions: options,
            data: mockSalesData,
            statusCode: 200,
          ),
        );
      },
    );
    DioClient.dio.interceptors.insert(0, testInterceptor);
  });

  tearDown(() {
    DioClient.dio.interceptors.remove(testInterceptor);
  });

  Widget buildSalesDialog() {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: TelecallerDetailDialog(
            telecallerId: 'sales-1',
            telecallerName: 'Viral Jadeja',
            isSales: true,
            allTelecallers: const [
              {
                'id': 'sales-2',
                'name': 'Rajan Purani',
                'status': 'ACTIVE',
                'currentWorkload': 5,
                'maxCapacity': 50,
              },
            ],
          ),
        ),
      ),
    );
  }

  testWidgets(
    'Desktop Salesperson Allocated Leads shows only 5 fields with mobile below client name and opens detailed view on click',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildSalesDialog());
      await tester.pumpAndSettle();

      // Simplified table headers only
      expect(find.text('#'), findsOneWidget);
      expect(find.text('Source'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Client / Owner Name'), findsOneWidget);
      expect(find.text('Property Type'), findsOneWidget);
      expect(find.text('Received On'), findsOneWidget);

      // Extra columns must NOT be shown in simplified list
      expect(find.text('Transfer Leads'), findsNothing);
      expect(find.text('Phone Number'), findsNothing);
      expect(find.text('Expected Rent'), findsNothing);
      expect(find.text('Property Location'), findsNothing);
      expect(find.text('City'), findsNothing);
      expect(find.text('Email ID'), findsNothing);
      expect(find.text('nidhi@example.com'), findsNothing);
      expect(find.text('Sindhu Bhavan Road'), findsNothing);

      // Required client row values shown
      expect(
        find.descendant(
          of: find.byType(DataTable),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(find.text('Interested'), findsOneWidget);
      expect(find.text('Commercial Office'), findsOneWidget);
      expect(find.textContaining('18 Nov'), findsOneWidget);
      final nameFinder = find.text('Nidhi Solanki (Owner)');
      final phoneFinder = find.text('9803013226');
      expect(nameFinder, findsOneWidget);
      expect(phoneFinder, findsOneWidget);

      // Mobile number displayed directly below client name
      final nameTopLeft = tester.getTopLeft(nameFinder);
      final phoneTopLeft = tester.getTopLeft(phoneFinder);
      expect(phoneTopLeft.dy, greaterThan(nameTopLeft.dy));
      expect((phoneTopLeft.dx - nameTopLeft.dx).abs(), lessThan(2.0));

      // Click the client to open separate detailed view with remaining lead details
      await tester.ensureVisible(nameFinder);
      await tester.pumpAndSettle();
      await tester.tap(nameFinder);
      await tester.pumpAndSettle();

      expect(find.text('Mobile Number'), findsOneWidget);
      expect(find.text('Assigned To'), findsOneWidget);
      expect(find.text('Reassign'), findsOneWidget);
      expect(find.text('Received On'), findsWidgets);
      expect(find.text('Property Type'), findsWidgets);
      expect(find.text('Commercial Office'), findsWidgets);
      expect(find.text('Expected Rent'), findsOneWidget);
      expect(find.text('₹45,000'), findsOneWidget);
      expect(find.text('Property Location'), findsOneWidget);
      expect(find.text('Sindhu Bhavan Road'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);
      expect(find.text('Ahmedabad'), findsOneWidget);
      expect(find.text('Email ID'), findsOneWidget);
      expect(find.text('nidhi@example.com'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Corner frontage office space'), findsOneWidget);
      expect(find.text('Fully Furnished'), findsOneWidget);

      // Close detail view and verify Requirement Leads tab also shows simplified row + detail view
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Requirement Leads').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Requirement Leads').last);
      await tester.pumpAndSettle();

      expect(find.text('Assigned to Sales'), findsOneWidget);
      expect(find.text('Karan Patel'), findsOneWidget);
      expect(find.text('9825011223'), findsOneWidget);
      expect(find.text('Showroom'), findsOneWidget);
      expect(find.textContaining('19 Nov'), findsOneWidget);
      expect(find.text('₹1.5 Cr'), findsNothing);
      expect(find.text('SG Highway'), findsNothing);

      await tester.tap(find.text('Karan Patel'));
      await tester.pumpAndSettle();

      expect(find.text('Budget'), findsOneWidget);
      expect(find.text('₹1.5 Cr'), findsOneWidget);
      expect(find.text('Preferred Area'), findsOneWidget);
      expect(find.text('SG Highway'), findsOneWidget);
      expect(find.text('karan@example.com'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobile Salesperson Allocated Leads renders simplified card and opens detailed view on tap',
    (tester) async {
      tester.view.physicalSize = const Size(540, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildSalesDialog());
      await tester.pumpAndSettle();

      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Nidhi Solanki (Owner)'), findsOneWidget);
      expect(find.text('9803013226'), findsOneWidget);
      expect(find.text('Commercial Office'), findsOneWidget);
      expect(find.textContaining('18 Nov'), findsOneWidget);
      expect(find.text('Sindhu Bhavan Road'), findsNothing);

      await tester.ensureVisible(find.text('Nidhi Solanki (Owner)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nidhi Solanki (Owner)'));
      await tester.pumpAndSettle();

      expect(find.text('Sindhu Bhavan Road'), findsOneWidget);
      expect(find.text('₹45,000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
