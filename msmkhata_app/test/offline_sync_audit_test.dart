import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:msmkhata_app/models/category.dart';
import 'package:msmkhata_app/models/transaction.dart';
import 'package:msmkhata_app/services/account_service.dart';
import 'package:msmkhata_app/services/connectivity_service.dart';
import 'package:msmkhata_app/services/grocery_service.dart';
import 'package:msmkhata_app/services/routine_service.dart';
import 'package:msmkhata_app/services/sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ConnectivityService().probeOverride = null;
    ConnectivityService().onStatusChanged = null;
    ConnectivityService().isOnline.value = false;
    await SyncService.clearCache();
    await GroceryService.clearAllData();
    await RoutineService.clearAllData();
    await AccountService.resetToDefault();
  });

  test('TransactionItem.copyWith clears nullable fields explicitly', () {
    final original = TransactionItem(
      id: 'tx-1',
      type: 'GIVEN',
      amount: 500,
      dueDate: '2026-12-31',
      notes: 'Loan note',
      personId: 'p-1',
      personName: 'Jeeshan',
      categoryId: 'cat-1',
      categoryName: 'Personal',
      categoryColor: '#3B82F6',
    );

    final cleared = original.copyWith(
      type: 'EXPENSE',
      clearNotes: true,
      clearDueDate: true,
      clearPerson: true,
    );

    expect(cleared.type, 'EXPENSE');
    expect(cleared.notes, isNull);
    expect(cleared.dueDate, isNull);
    expect(cleared.personId, isNull);
    expect(cleared.personName, isNull);
    expect(cleared.categoryId, 'cat-1');

    final clearedCat = cleared.copyWith(type: 'GIVEN', clearCategory: true);
    expect(clearedCat.categoryId, isNull);
    expect(clearedCat.categoryName, isNull);
    expect(clearedCat.categoryColor, isNull);
  });

  test('Book isolation separates stats, transactions, contacts, and settled entries', () async {
    SyncService.cachedTransactions = [
      TransactionItem(
        id: 't1',
        type: 'GIVEN',
        amount: 3000,
        personId: 'p1',
        personName: 'Jeeshan',
        accountId: 'main',
        accountName: 'Main Account (Book 1)',
        transactionDate: '2026-12-01',
      ),
      TransactionItem(
        id: 't2',
        type: 'TAKEN',
        amount: 2000,
        personId: 'p1',
        personName: 'Jeeshan',
        accountId: 'main',
        accountName: 'Main Account (Book 1)',
        transactionDate: '2026-12-02',
      ),
      TransactionItem(
        id: 't3',
        type: 'GIVEN',
        amount: 500,
        personId: 'p2',
        personName: 'Settled User',
        isSettled: true,
        accountId: 'main',
        accountName: 'Main Account (Book 1)',
        transactionDate: '2026-12-03',
      ),
      TransactionItem(
        id: 't4',
        type: 'EXPENSE',
        amount: 450,
        categoryName: 'Diesel & Fuel',
        accountId: 'book_2',
        accountName: 'Book 2',
        transactionDate: '2026-12-04',
      ),
      TransactionItem(
        id: 't5',
        type: 'GIVEN',
        amount: 1200,
        personId: 'p3',
        personName: 'Alkab',
        accountId: 'book_2',
        accountName: 'Book 2',
        transactionDate: '2026-12-04',
      ),
    ];

    final book1Stats = SyncService.recalculateStatsLocally(accountId: 'main');
    expect(book1Stats.totalReceivable, 1000.0);
    expect(book1Stats.totalPayable, 0.0);
    expect(book1Stats.totalExpense, 0.0);
    expect(book1Stats.categoryBreakdown, isEmpty);

    final book1Persons = SyncService.getFilteredCachedPersons(accountId: 'main');
    expect(book1Persons.map((p) => p.name).toSet(), {'Jeeshan', 'Settled User'});
    final settledPerson = book1Persons.firstWhere((p) => p.name == 'Settled User');
    expect(settledPerson.netBalance, 0.0);
    expect(settledPerson.status, 'SETTLED');
    expect(settledPerson.transactionCount, 1);

    final book2Stats = SyncService.recalculateStatsLocally(accountId: 'book_2');
    expect(book2Stats.totalExpense, 450.0);
    expect(book2Stats.totalReceivable, 1200.0);

    final book2Txs = SyncService.getFilteredCachedTransactions(accountId: 'book_2');
    expect(book2Txs.length, 2);

    // Deleting transactions resets categoryBreakdown & debtors instead of holding stale cache
    SyncService.cachedTransactions = [];
    final emptyStats = SyncService.recalculateStatsLocally(accountId: 'book_2');
    expect(emptyStats.categoryBreakdown, isEmpty);
    expect(emptyStats.topDebtors, isEmpty);
    expect(emptyStats.monthlyTrends, isEmpty);
  });

  test('Offline category queue create/rename/delete deduplicate cleanly and purge on clearCache', () async {
    final c1 = Category(id: 'cat-uuid-1', name: 'Seeds', type: 'EXPENSE', color: '#10B981');
    await SyncService.queuePendingCategory(c1);
    await SyncService.upsertCategoryInLocalCache(c1);

    final renamed = Category(id: 'cat-uuid-1', name: 'Hybrid Seeds', type: 'EXPENSE', color: '#F59E0B');
    await SyncService.queuePendingCategoryUpdate(renamed);
    await SyncService.upsertCategoryInLocalCache(renamed);

    final overlaid = await SyncService.overlayPendingCategories([]);
    expect(overlaid.length, 1);
    expect(overlaid.first.name, 'Hybrid Seeds');

    await SyncService.queuePendingCategoryDelete('cat-uuid-1');
    await SyncService.removeCategoryFromLocalCache('cat-uuid-1');
    final afterDelete = await SyncService.overlayPendingCategories([]);
    expect(afterDelete, isEmpty);

    // clearCache removes pending persons as well
    await SyncService.recordTransaction(
      type: 'GIVEN',
      amount: 250,
      paymentMode: 'CASH',
      personName: 'Offline Contact',
      accountId: 'main',
      accountName: 'Main Account (Book 1)',
    );
    expect(SyncService.pendingCountNotifier.value, greaterThan(0));

    await SyncService.clearCache();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('msm_cache_pending_persons'), isNull);
    expect(prefs.getStringList('msm_cache_pending_transactions'), isNull);
    expect(SyncService.pendingCountNotifier.value, 0);
  });

  test('Offline Grocery & Routine delete removes unsynced creates from pending queue', () async {
    final store = await GroceryService.createStore(name: 'Test Dukaan');
    final entry = await GroceryService.addEntry(
      storeId: store.id,
      type: 'UDHAAR',
      amount: 300,
      itemsDescription: 'Sugar',
    );
    await GroceryService.updateEntry(
      existingEntry: entry,
      type: 'UDHAAR',
      amount: 450,
      itemsDescription: 'Sugar & Tea',
      entryDate: entry.entryDate,
    );

    final prefsBefore = await SharedPreferences.getInstance();
    expect((prefsBefore.getStringList('msm_cache_grocery_pending_entries') ?? []).length, 1);

    await GroceryService.deleteEntry(entry.id, store.id);
    expect(prefsBefore.getStringList('msm_cache_grocery_pending_entries') ?? [], isEmpty);
    expect(prefsBefore.getStringList('msm_cache_grocery_pending_deletes') ?? [], isEmpty);

    await GroceryService.deleteStore(store.id);
    expect(prefsBefore.getStringList('msm_cache_grocery_pending_stores') ?? [], isEmpty);

    // Routine offline deduplication & delete cleanup
    final r = await RoutineService.addEntry(
      title: 'Kheti check',
      categoryId: 'agriculture',
      categoryName: 'Agriculture & Kheti',
      date: DateTime(2026, 12, 30),
    );
    await RoutineService.updateEntry(r.copyWith(title: 'Kheti updated'));
    await RoutineService.updateEntry(r.copyWith(title: 'Kheti updated twice'));

    final rawPending = prefsBefore.getStringList('msm_cache_pending_routine_entries') ?? [];
    expect(rawPending.length, 1);
    expect(jsonDecode(rawPending.first)['title'], 'Kheti updated twice');

    await RoutineService.deleteEntry(r.id);
    expect(prefsBefore.getStringList('msm_cache_pending_routine_entries') ?? [], isEmpty);
    expect(prefsBefore.getStringList('msm_cache_pending_routine_deletes') ?? [], isEmpty);
  });

  test('ConnectivityService deduplicates probes and fires onStatusChanged only on transitions', () async {
    final svc = ConnectivityService();
    int probeCalls = 0;
    bool probeResult = false;
    final events = <bool>[];

    svc.onStatusChanged = (online) => events.add(online);
    svc.probeOverride = () async {
      probeCalls++;
      await Future.delayed(const Duration(milliseconds: 20));
      return probeResult;
    };

    // Concurrent checks share one in-flight probe and stay offline when probe fails
    final r1 = await Future.wait([svc.checkActualInternet(), svc.checkActualInternet()]);
    expect(r1, [false, false]);
    expect(probeCalls, 1);
    expect(svc.isOnline.value, false);
    expect(events, isEmpty);

    // Transition offline -> online fires callback once
    probeResult = true;
    final wentOnline = await ConnectivityService.checkNow();
    expect(wentOnline, true);
    expect(svc.isOnline.value, true);
    expect(events, [true]);

    // Transition online -> offline fires callback once
    probeResult = false;
    final wentOffline = await ConnectivityService.checkNow();
    expect(wentOffline, false);
    expect(svc.isOnline.value, false);
    expect(events, [true, false]);

    svc.probeOverride = null;
    svc.onStatusChanged = null;
  });
}
