import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaz_takip/core/utils/qr_parser.dart';
import 'package:gaz_takip/main.dart';
import 'package:gaz_takip/models/cylinder.dart';
import 'package:gaz_takip/services/cloudflare_service.dart';
import 'package:gaz_takip/services/local_storage_service.dart';
import 'package:gaz_takip/services/sync_manager.dart';
import 'package:gaz_takip/state/app_controller.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  group('QrParser Tests', () {
    test('extracts display serial from plain and URL QR codes', () {
      expect(QrParser.extractDisplaySerial('OX-2025-00101'), 'OX-2025-00101');
      expect(
        QrParser.extractDisplaySerial('https://gaz.firma.com/t/OX-2025-00102'),
        'OX-2025-00102',
      );
      expect(
        QrParser.extractDisplaySerial(
          'https://qr.endustrigaz.tr/id=CO2-40-00301',
        ),
        'CO2-40-00301',
      );
      expect(QrParser.isUrl('https://gaz.firma.com/t/OX-2025-00102'), isTrue);
      expect(QrParser.isUrl('OX-2025-00101'), isFalse);
    });
  });

  group('AppController End-to-End Field Operations', () {
    late Directory tempDir;
    late AppController controller;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('gaz_takip_test_');
      final storage = LocalStorageService();
      final cloudflare = CloudflareService();
      final sync = SyncManager(
        localStorage: storage,
        cloudflareService: cloudflare,
      );
      controller = AppController(
        localStorage: storage,
        cloudflareService: cloudflare,
        syncManager: sync,
      );
      await controller.initialize(
        customHivePath: tempDir.path,
        autoConnectCloud: false,
      );
    });

    tearDown(() async {
      controller.dispose();
      await Hive.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('supports staff/admin login, 4 handheld operations, and CSV import',
        () async {
      // 1. Login as Admin
      final badLogin = await controller.login(
        identifier: 'admin',
        pinOrPassword: '9999',
      );
      expect(badLogin, isNotNull);

      final okLogin = await controller.login(
        identifier: 'admin',
        pinOrPassword: '1234',
      );
      expect(okLogin, isNull);
      expect(controller.isAdmin, isTrue);

      // 2. First-scan registration of an unknown URL QR
      const newUrlQr = 'https://firma.example.com/cylinder/TEST-9901';
      expect(controller.findCylinderByRawQr(newUrlQr), isNull);

      final registered = await controller.registerNewCylinder(
        rawQrValue: newUrlQr,
        gasType: 'Argon',
        volumeLiters: 50,
        initialStatus: CylinderStatus.empty,
      );
      expect(registered.rawQrValue, newUrlQr);
      expect(registered.status, CylinderStatus.empty);
      expect(controller.pendingSyncCount, greaterThanOrEqualTo(2));

      // 3. Refill Complete (Boş -> Dolu)
      await controller.markRefillComplete(targets: [registered]);
      final refilled = controller.findCylinderByRawQr(newUrlQr)!;
      expect(refilled.status, CylinderStatus.full);
      expect(refilled.locationType, CylinderLocationType.warehouse);

      // 4. Customer Delivery (Depodan Çıkış -> Müşteride Zimmetli)
      final customer = controller.customers.first;
      await controller.deliverToCustomer(
        targets: [refilled],
        customer: customer,
      );
      final delivered = controller.findCylinderByRawQr(newUrlQr)!;
      expect(delivered.status, CylinderStatus.customerCustody);
      expect(delivered.locationType, CylinderLocationType.customer);
      expect(delivered.customerId, customer.id);

      // 5. Empty Return to Employee Vehicle (Müşteriden Boş İade -> Araçta)
      await controller.returnEmptyFromCustomer(
        targets: [delivered],
        toVehicle: true,
      );
      final returnedToVehicle = controller.findCylinderByRawQr(newUrlQr)!;
      expect(returnedToVehicle.status, CylinderStatus.empty);
      expect(returnedToVehicle.locationType, CylinderLocationType.vehicle);
      expect(returnedToVehicle.customerId, isNull);
      expect(returnedToVehicle.holderUserId, controller.currentUser!.id);

      // 6. Warehouse Entry (Depoya Giriş -> Dolu)
      await controller.warehouseEntry(
        targets: [returnedToVehicle],
        isFull: true,
      );
      final backInWarehouse = controller.findCylinderByRawQr(newUrlQr)!;
      expect(backInWarehouse.status, CylinderStatus.full);
      expect(backInWarehouse.locationType, CylinderLocationType.warehouse);

      // Verify full history recorded with employee identity
      final history = controller.transactionsForCylinder(backInWarehouse.id);
      expect(history.length, 5);
      expect(
        history.every((t) => t.userId == controller.currentUser!.id),
        isTrue,
      );

      // 7. Combined 4-way customer exchange (Dolu/Boş Verilen & Dolu/Boş Alınan)
      final fullWarehouseCyl = controller.cylinders.firstWhere(
        (c) =>
            c.status == CylinderStatus.full &&
            c.locationType == CylinderLocationType.warehouse,
      );
      final emptyWarehouseCyl = controller.cylinders.firstWhere(
        (c) =>
            c.status == CylinderStatus.empty &&
            c.locationType == CylinderLocationType.warehouse,
      );
      final custodyCyl1 = controller.cylinders.firstWhere(
        (c) => c.status == CylinderStatus.customerCustody,
      );
      final custodyCyl2 = controller.cylinders.lastWhere(
        (c) =>
            c.status == CylinderStatus.customerCustody &&
            c.id != custodyCyl1.id,
      );

      final exchangeCount = await controller.processCustomerExchange(
        customer: customer,
        fullGiven: [fullWarehouseCyl],
        emptyGiven: [emptyWarehouseCyl],
        fullReceived: [custodyCyl1],
        emptyReceived: [custodyCyl2],
        receiveToVehicle: true,
        notes: '4-lu teslim-tesellum testi',
      );
      expect(exchangeCount, 4);

      expect(
        controller.findCylinderById(fullWarehouseCyl.id)!.status,
        CylinderStatus.customerCustody,
      );
      expect(
        controller.findCylinderById(emptyWarehouseCyl.id)!.customerId,
        customer.id,
      );
      expect(
        controller.findCylinderById(custodyCyl1.id)!.status,
        CylinderStatus.full,
      );
      expect(
        controller.findCylinderById(custodyCyl1.id)!.locationType,
        CylinderLocationType.vehicle,
      );
      expect(
        controller.findCylinderById(custodyCyl2.id)!.status,
        CylinderStatus.empty,
      );
      expect(
        controller.findCylinderById(custodyCyl2.id)!.customerId,
        isNull,
      );

      // 8. CSV Bulk Import (comma & semicolon + duplicate skipping)
      final importRes = await controller.importCylindersFromCsv(
        'raw_qr_value;gas_type;volume_liters;status;notes\n'
        'CSV-001;Oksijen;50;full;Test 1\n'
        'https://gaz.firma.com/t/CSV-002;Helyum;40;empty;Test 2\n'
        '$newUrlQr;Argon;50;full;Duplicate\n',
      );
      expect(importRes.importedCount, 2);
      expect(importRes.duplicateCount, 1);
      expect(importRes.errorCount, 0);
      expect(controller.findCylinderByRawQr('CSV-001'), isNotNull);
      expect(controller.findGasTypeByName('Helyum'), isNotNull);
    });

    testWidgets('renders LoginScreen and 4-tab HomeShell after login',
        (WidgetTester tester) async {
      await tester.pumpWidget(GazTakipApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('Personel Girişi'), findsOneWidget);

      // Login via controller and verify 4 NavigationBar destinations
      await tester.runAsync(
        () => controller.login(identifier: 'mehmet', pinOrPassword: '1111'),
      );
      await tester.pumpAndSettle();

      expect(find.text('QR KOD OKUT'), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(4));
      expect(find.text('Tara'), findsOneWidget);
      expect(find.text('Depo Stoğu'), findsOneWidget);
      expect(find.text('Müşteriler'), findsOneWidget);
      expect(find.text('Hareketler'), findsOneWidget);

      // Navigate across all 4 tabs cleanly
      await tester.tap(find.text('Depo Stoğu'));
      await tester.pumpAndSettle();
      expect(find.text('Canlı Depo Özeti'), findsOneWidget);

      await tester.tap(find.text('Müşteriler'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kayıtlı Müşteri'), findsOneWidget);

      await tester.tap(find.text('Hareketler'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Günlük İşlem Özeti'), findsOneWidget);

      // Navigate back to Tara tab and open Customer Delivery Exchange Screen
      await tester.tap(find.text('Tara'));
      await tester.pumpAndSettle();
      final deliveryFinder = find.textContaining('Müşteriye Teslim');
      await tester.ensureVisible(deliveryFinder);
      await tester.pumpAndSettle();
      await tester.tap(deliveryFinder);
      await tester.pumpAndSettle();

      expect(find.text('Müşteriye Teslim / Alım'), findsOneWidget);
      expect(find.text('Dolu Verilen'), findsOneWidget);
      expect(find.text('Boş Verilen'), findsOneWidget);
      expect(find.text('Dolu Alınan'), findsOneWidget);
      expect(find.text('Boş Alınan'), findsOneWidget);

      // Verify switching across all 4 buckets without overflow
      await tester.tap(find.text('Boş Verilen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dolu Alınan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Boş Alınan'));
      await tester.pumpAndSettle();
    });
  });
}
