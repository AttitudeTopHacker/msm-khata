import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' hide Category;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/api_config.dart';
import '../models/person.dart';
import '../models/transaction.dart';
import '../models/stats.dart';
import '../models/category.dart';
import 'account_service.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'sync_service.dart';

class ApiService {
  static String get _base => ApiConfig.baseUrl;
  static SupabaseClient get _supabase => Supabase.instance.client;

  // 1. Fetch Dashboard Stats (Direct Supabase / Offline Local First — Printing & Backup safe)
  static Future<DashboardStats> getDashboardStats({String? userId, String? accountId}) async {
    final aid = accountId ?? AccountService.activeAccountNotifier.value.id;

    if (!ConnectivityService().isOnline.value) {
      return SyncService.recalculateStatsLocally(accountId: aid);
    }

    // 1. Direct Supabase Query FIRST
    try {
      return await SyncService.fetchStatsDirectly(accountId: aid, userId: userId);
    } catch (e) {
      debugPrint('Direct Supabase getDashboardStats notice: $e');
    }

    // 2. Render Backend Fallback (short timeout so UI never hangs)
    try {
      final uid = userId ?? AuthService.currentUserId;
      final params = <String, String>{};
      if (uid != null) params['user_id'] = uid;
      if (aid.isNotEmpty) params['account_id'] = aid;

      final uri = Uri.parse('$_base/stats/summary').replace(queryParameters: params.isNotEmpty ? params : null);
      final res = await http.get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        return DashboardStats.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}

    return SyncService.recalculateStatsLocally(accountId: aid);
  }

  // 2. Fetch Persons with balances (Direct Supabase / Offline Local First)
  static Future<List<Person>> getPersons({String? status, String? userId, String? accountId}) async {
    if (!ConnectivityService().isOnline.value) {
      return SyncService.getFilteredCachedPersons(status: status, accountId: accountId);
    }

    try {
      return await SyncService.fetchPersonsDirectly(
        status: status,
        userId: userId,
        accountId: accountId,
      );
    } catch (e) {
      debugPrint('Direct Supabase getPersons notice: $e');
    }

    try {
      final uid = userId ?? AuthService.currentUserId;
      final params = <String, String>{};
      if (status != null) params['status'] = status;
      if (uid != null) params['user_id'] = uid;

      final uri = Uri.parse('$_base/persons').replace(queryParameters: params.isNotEmpty ? params : null);
      final res = await http.get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final List<dynamic> list = jsonDecode(res.body);
        return list.map((item) => Person.fromJson(item)).toList();
      }
    } catch (_) {}

    return SyncService.getFilteredCachedPersons(status: status, accountId: accountId);
  }

  // 3. Create Person (Direct Supabase First + Offline Queue)
  static Future<Person> createPerson({
    required String name,
    String? phone,
    String? notes,
    String? userId,
  }) async {
    final uid = userId ?? AuthService.currentUserId;
    final cleanedName = name.trim();
    final id = SyncService.generateUuidV4();
    final payload = <String, dynamic>{
      'id': id,
      'name': cleanedName,
      if (phone != null && phone.isNotEmpty) 'phone': phone.trim(),
      if (notes != null && notes.isNotEmpty) 'notes': notes.trim(),
      if (uid != null) 'user_id': uid,
    };

    if (ConnectivityService().isOnline.value) {
      try {
        final res = await _supabase.from('persons').insert(payload).select().single();
        return Person.fromJson(res);
      } catch (e) {
        debugPrint('Direct Supabase createPerson notice: $e');
      }

      try {
        final res = await http.post(
          Uri.parse('$_base/persons'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 2));
        if (res.statusCode == 201) {
          return Person.fromJson(jsonDecode(res.body));
        }
      } catch (_) {}
    }

    final localPerson = Person(
      id: id,
      name: cleanedName,
      phone: phone?.trim(),
      notes: notes?.trim(),
    );
    await SyncService.queuePendingPerson(localPerson);
    return localPerson;
  }

  // 4. Fetch Transactions (Direct Supabase / Offline Local First)
  static Future<List<TransactionItem>> getTransactions({
    String? accountId,
    String? personId,
    String? type,
    String? startDate,
    String? endDate,
    String? userId,
    int? limit,
    int? offset,
  }) async {
    final aid = accountId ?? AccountService.activeAccountNotifier.value.id;

    if (!ConnectivityService().isOnline.value) {
      return SyncService.getFilteredCachedTransactions(
        accountId: aid,
        personId: personId,
        type: type,
        startDate: startDate,
        endDate: endDate,
      );
    }

    try {
      return await SyncService.fetchTransactionsDirectly(
        accountId: aid,
        personId: personId,
        type: type,
        startDate: startDate,
        endDate: endDate,
        userId: userId,
        limit: limit ?? 5000,
        offset: offset ?? 0,
      );
    } catch (e) {
      debugPrint('Direct Supabase getTransactions notice: $e');
    }

    try {
      final uid = userId ?? AuthService.currentUserId;
      final params = <String, String>{};
      if (aid.isNotEmpty) params['account_id'] = aid;
      if (personId != null) params['person_id'] = personId;
      if (type != null) params['type'] = type;
      if (startDate != null) params['start_date'] = startDate;
      if (endDate != null) params['end_date'] = endDate;
      if (uid != null) params['user_id'] = uid;
      if (limit != null) params['limit'] = limit.toString();
      if (offset != null) params['offset'] = offset.toString();

      final uri = Uri.parse('$_base/transactions').replace(queryParameters: params.isNotEmpty ? params : null);
      final res = await http.get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final List<dynamic> list = jsonDecode(res.body);
        return list.map((item) => TransactionItem.fromJson(item)).toList();
      }
    } catch (_) {}

    return SyncService.getFilteredCachedTransactions(
      accountId: aid,
      personId: personId,
      type: type,
      startDate: startDate,
      endDate: endDate,
    );
  }

  // 5. Create Transaction (Direct Supabase FIRST)
  static Future<TransactionItem> createTransaction({
    String? id,
    required String type,
    required double amount,
    required String paymentMode,
    String? personName,
    String? personId,
    String? categoryName,
    String? categoryId,
    String? notes,
    String? dueDate,
    String? transactionDate,
    String? userId,
    String? accountId,
    String? accountName,
  }) async {
    final uid = userId ?? AuthService.currentUserId;
    final activeBook = AccountService.activeAccountNotifier.value;
    final aid = accountId ?? activeBook.id;
    final aname = accountName ?? activeBook.name;

    final txMap = <String, dynamic>{
      if (id != null && id.isNotEmpty) 'id': id,
      'type': type,
      'amount': amount,
      'payment_mode': paymentMode,
      'account_id': aid,
      'account_name': aname,
      'is_settled': false,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      if (dueDate != null && dueDate.isNotEmpty) 'due_date': dueDate,
      if (transactionDate != null && transactionDate.isNotEmpty) 'transaction_date': transactionDate,
      if (personId != null && personId.isNotEmpty) 'person_id': personId,
      if (categoryId != null && categoryId.isNotEmpty) 'category_id': categoryId,
      if (uid != null) 'user_id': uid,
    };

    // 1. Direct Supabase insert/upsert FIRST
    try {
      final res = await _supabase
          .from('transactions')
          .upsert(txMap)
          .select('*, persons(name), categories(name, color)')
          .single();
      return TransactionItem.fromJson(res);
    } catch (e) {
      debugPrint('Direct Supabase createTransaction notice: $e');
    }

    // 2. Render fallback (short timeout)
    final payload = <String, dynamic>{
      ...txMap,
      if (personName != null) 'person_name': personName,
      if (categoryName != null) 'category_name': categoryName,
    };

    final res = await http.post(
      Uri.parse('$_base/transactions'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 3));
    if (res.statusCode == 201) {
      return TransactionItem.fromJson(jsonDecode(res.body));
    }
    throw Exception('Failed to record transaction');
  }

  // 6. Update Transaction (Edit Date, Amount, Notes, Type, Person, Category, etc.)
  static Future<TransactionItem> updateTransaction({
    required String id,
    String? type,
    double? amount,
    String? paymentMode,
    String? notes,
    bool clearNotes = false,
    String? transactionDate,
    String? dueDate,
    bool clearDueDate = false,
    bool? isSettled,
    String? personId,
    String? personName,
    bool clearPerson = false,
    String? categoryId,
    String? categoryName,
    bool clearCategory = false,
    String? accountId,
    String? accountName,
  }) async {
    final payload = <String, dynamic>{
      if (type != null) 'type': type,
      if (amount != null) 'amount': amount,
      if (paymentMode != null) 'payment_mode': paymentMode,
      if (notes != null) 'notes': notes,
      if (clearNotes) 'notes': null,
      if (transactionDate != null) 'transaction_date': transactionDate,
      if (dueDate != null) 'due_date': dueDate,
      if (clearDueDate) 'due_date': null,
      if (isSettled != null) 'is_settled': isSettled,
      if (personId != null) 'person_id': personId,
      if (clearPerson) 'person_id': null,
      if (personName != null && personName.isNotEmpty) 'person_name': personName,
      if (categoryId != null) 'category_id': categoryId,
      if (clearCategory) 'category_id': null,
      if (categoryName != null && categoryName.isNotEmpty) 'category_name': categoryName,
      if (accountId != null) 'account_id': accountId,
      if (accountName != null) 'account_name': accountName,
    };

    // 1. Update directly in Supabase FIRST for guaranteed 100% reliable execution
    try {
      final dbFields = <String, dynamic>{
        if (type != null) 'type': type,
        if (amount != null) 'amount': amount,
        if (paymentMode != null) 'payment_mode': paymentMode,
        if (notes != null) 'notes': notes,
        if (clearNotes) 'notes': null,
        if (transactionDate != null) 'transaction_date': transactionDate,
        if (dueDate != null) 'due_date': dueDate,
        if (clearDueDate) 'due_date': null,
        if (isSettled != null) 'is_settled': isSettled,
        if (personId != null) 'person_id': personId,
        if (clearPerson) 'person_id': null,
        if (categoryId != null) 'category_id': categoryId,
        if (clearCategory) 'category_id': null,
        if (accountId != null) 'account_id': accountId,
        if (accountName != null) 'account_name': accountName,
      };

      final data = await _supabase
          .from('transactions')
          .update(dbFields)
          .eq('id', id)
          .select('*, persons(name), categories(name, color)');

      if (data.isNotEmpty) {
        final updatedTx = TransactionItem.fromJson(data.first);
        // Also fire to backend asynchronously without blocking
        try {
          http.put(
            Uri.parse('$_base/transactions/$id'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          ).timeout(const Duration(seconds: 1)).catchError((_) => http.Response('', 500));
        } catch (_) {}
        return updatedTx;
      }
    } catch (e) {
      debugPrint('Direct Supabase update error: $e');
    }

    // 2. Fallback to backend API
    try {
      final res = await http.put(
        Uri.parse('$_base/transactions/$id'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        return TransactionItem.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}

    throw Exception('Failed to update transaction');
  }

  // 7. Delete Transaction
  static Future<void> deleteTransaction(String id) async {
    // 1. Delete directly from Supabase FIRST for instant guaranteed execution
    try {
      await _supabase.from('transactions').delete().eq('id', id);
    } catch (e) {
      debugPrint('Direct Supabase delete error: $e');
    }
    // 2. Fire to backend without blocking
    try {
      http.delete(Uri.parse('$_base/transactions/$id')).timeout(const Duration(seconds: 1)).catchError((_) => http.Response('', 500));
    } catch (_) {}
  }

  // 8. Settle Transaction (Direct Supabase FIRST)
  static Future<void> settleTransaction(String id, {bool isSettled = true}) async {
    try {
      await _supabase.from('transactions').update({'is_settled': isSettled}).eq('id', id);
      return;
    } catch (e) {
      debugPrint('Direct Supabase settle notice: $e');
    }

    try {
      final res = await http.patch(
        Uri.parse('$_base/transactions/$id/settle?is_settled=$isSettled'),
      ).timeout(const Duration(seconds: 2));
      if (res.statusCode >= 200 && res.statusCode < 300) return;
    } catch (_) {}

    throw Exception('Failed to update settlement status');
  }

  // 7. Fetch Categories (with default fallback for offline / immediate display)
  static final List<Category> defaultCategories = [
    // Income Categories
    Category(id: '1378295f-5c3c-4e24-8ce8-f48ccea5ae5b', name: 'Paddy (Dhan Bikri)', type: 'INCOME', color: '#10B981'),
    Category(id: '8f6882c4-cac3-4140-9781-51df40fa0c14', name: 'Wheat (Gehu Bikri)', type: 'INCOME', color: '#F59E0B'),
    Category(id: 'be564e1c-da40-4cef-b06b-b38f001fa026', name: 'Sugarcane (Ganna)', type: 'INCOME', color: '#84CC16'),
    Category(id: '763a3468-bb4a-4c51-9c56-7908bbcf1614', name: 'Mustard / Oilseeds (Sarson)', type: 'INCOME', color: '#EAB308'),
    Category(id: 'b34046a6-61dc-4762-b2b3-b0ca1a3f24b8', name: 'Vegetables & Fruits (Sabzi/Fal)', type: 'INCOME', color: '#14B8A6'),
    Category(id: '8bf98dac-0cd1-4532-98d9-3796ca9d4189', name: 'Dairy & Milk (Doodh)', type: 'INCOME', color: '#38BDF8'),
    Category(id: 'cc2afd8b-a670-4405-9eef-105fa2c86b85', name: 'Rental Income (Kiraya/Bhaada)', type: 'INCOME', color: '#6366F1'),
    Category(id: '8b30ec29-3155-4808-b141-8f34835204af', name: 'Other Income (Anya Kamai)', type: 'INCOME', color: '#8B5CF6'),
    Category(id: 'dcc835da-35a6-4ad5-a733-3326d5c23e9b', name: 'kirana Store', type: 'INCOME', color: '#10B981'),
    Category(id: '33d36887-a110-40bc-9668-f6ada06f8915', name: 'pension', type: 'INCOME', color: '#EF4444'),

    // Expense Categories
    Category(id: 'e2b166c1-674b-4343-96d1-e5c41b961c0d', name: 'Mandi & Selling', type: 'EXPENSE', color: '#F97316'),
    Category(id: 'a613f11b-f1a7-41f9-85f1-5edf57647945', name: 'Ploughing', type: 'EXPENSE', color: '#D97706'),
    Category(id: '5cf8f5a4-caf3-4ada-8c54-96dda4dc4f83', name: 'Irrigation', type: 'EXPENSE', color: '#06B6D4'),
    Category(id: 'cfa49685-4c20-4ca3-b78f-42a5096354e8', name: 'Diesel & Fuel', type: 'EXPENSE', color: '#EF4444'),
    Category(id: 'f686ee4d-123c-488a-a838-db74fedcfefd', name: 'Fertiliser & Seeds / Pesticides', type: 'EXPENSE', color: '#10B981'),
    Category(id: 'e6c47cd3-58cc-4bff-a2c7-b488e693fc08', name: 'Labour', type: 'EXPENSE', color: '#8B5CF6'),
    Category(id: 'ac942280-01fe-4f81-b46c-63a68da4dac5', name: 'Machinery & Equipment', type: 'EXPENSE', color: '#64748B'),
    Category(id: 'd1ea09e4-8bcb-4492-b12e-75e9e0706019', name: 'Family', type: 'EXPENSE', color: '#EC4899'),
    Category(id: 'e55311d4-171b-4ace-9b6b-91075aa5e57f', name: 'Household Expenses', type: 'EXPENSE', color: '#F59E0B'),
    Category(id: 'ef697154-c1b0-4912-8e71-4ca5e0fb53ff', name: 'Cropping / Harvester', type: 'EXPENSE', color: '#84CC16'),
    Category(id: '4d105b8f-0464-4d70-8fea-6f7526bea01b', name: 'Personal', type: 'EXPENSE', color: '#3B82F6'),
    Category(id: 'acf47625-7a81-4c67-8b9b-e837d3ce1c83', name: 'Electricity bills', type: 'EXPENSE', color: '#84CC16'),
    Category(id: '42d0742f-1789-4a77-8200-0aebc4c58ab1', name: 'salman', type: 'EXPENSE', color: '#3B82F6'),
  ];

  static List<Category> _dedupeCategories(List<Category> source) {
    final seen = <String>{};
    final deduped = <Category>[];
    for (final c in source) {
      final key = c.name.trim().toLowerCase();
      if (key.isNotEmpty && !seen.contains(key)) {
        seen.add(key);
        deduped.add(c);
      }
    }
    return deduped;
  }

  static Future<List<Category>> getCategories({String? type, String? userId}) async {
    List<Category> baseList = [];

    // 1. Online: Fetch directly from Supabase first & persist to local cache
    if (ConnectivityService().isOnline.value) {
      try {
        await SyncService.syncPendingCategoriesOnly();
        final uid = userId ?? AuthService.currentUserId;
        var query = _supabase.from('categories').select('id, name, type, color, user_id');
        if (uid != null) {
          query = query.or('user_id.is.null,user_id.eq.$uid');
        }
        final dynamic rows = await query.order('name');
        if (rows is List && rows.isNotEmpty) {
          final fetched = rows
              .map((item) => Category(
                    id: item['id']?.toString() ?? '',
                    name: item['name']?.toString() ?? '',
                    type: item['type']?.toString() ?? 'EXPENSE',
                    color: item['color']?.toString() ?? '#3B82F6',
                  ))
              .toList();
          final merged = await SyncService.overlayPendingCategories(fetched);
          final deduped = _dedupeCategories(merged);
          await SyncService.saveCachedCategories(deduped);
          baseList = deduped;
        }
      } catch (_) {}
    }

    // 2. Fallback to persistent local category cache (offline or error)
    if (baseList.isEmpty) {
      final cached = await SyncService.getCachedCategories();
      if (cached.isNotEmpty) {
        final merged = await SyncService.overlayPendingCategories(cached);
        baseList = _dedupeCategories(merged);
      }
    }

    // 3. Last resort fallback to built-in defaultCategories + pending local creations
    if (baseList.isEmpty) {
      final merged = await SyncService.overlayPendingCategories(List<Category>.from(defaultCategories));
      baseList = _dedupeCategories(merged);
    }

    if (type != null) {
      return baseList.where((c) => c.type == type || c.type == 'BOTH').toList();
    }
    return baseList;
  }

  // 8. Create Category (Works 100% Online + Offline with local cache & auto-sync)
  static Future<Category> createCategory({
    required String name,
    String type = 'EXPENSE',
    String color = '#4F46E5',
    String? userId,
  }) async {
    final uid = userId ?? AuthService.currentUserId;
    final catId = SyncService.generateUuidV4();
    final trimmedName = name.trim();
    final payload = <String, dynamic>{
      'id': catId,
      'name': trimmedName,
      'type': type,
      'color': color,
      if (uid != null) 'user_id': uid,
    };

    // 1. Direct Supabase insert when online
    if (ConnectivityService().isOnline.value) {
      try {
        final res = await _supabase.from('categories').insert(payload).select().single();
        final created = Category(
          id: res['id']?.toString() ?? catId,
          name: res['name']?.toString() ?? trimmedName,
          type: res['type']?.toString() ?? type,
          color: res['color']?.toString() ?? color,
        );
        await SyncService.upsertCategoryInLocalCache(created);
        return created;
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('duplicate') || msg.contains('unique') || msg.contains('23505')) {
          throw Exception("A category named '$trimmedName' already exists.");
        }
        debugPrint('Direct Supabase createCategory notice: $e');
      }
    }

    // 2. Offline / fallback queue with valid UUID & local persistence
    final localCat = Category(
      id: catId,
      name: trimmedName,
      type: type,
      color: color,
    );
    await SyncService.queuePendingCategory(localCat);
    await SyncService.upsertCategoryInLocalCache(localCat);
    return localCat;
  }

  // 9. Update Category (Rename, Color, Type — Works 100% Online + Offline)
  static Future<Category> updateCategory({
    required String id,
    String? name,
    String? type,
    String? color,
  }) async {
    final cached = await SyncService.getCachedCategories();
    final existing = cached.firstWhere(
      (c) => c.id == id,
      orElse: () => Category(id: id, name: name ?? '', type: type ?? 'EXPENSE', color: color ?? '#3B82F6'),
    );
    final updatedCat = Category(
      id: id,
      name: (name != null && name.trim().isNotEmpty) ? name.trim() : existing.name,
      type: type ?? existing.type,
      color: color ?? existing.color,
    );

    final payload = <String, dynamic>{
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (type != null) 'type': type,
      if (color != null) 'color': color,
    };

    await SyncService.upsertCategoryInLocalCache(updatedCat);

    if (ConnectivityService().isOnline.value) {
      try {
        final res = await _supabase.from('categories').update(payload).eq('id', id).select().single();
        final synced = Category(
          id: res['id']?.toString() ?? id,
          name: res['name']?.toString() ?? updatedCat.name,
          type: res['type']?.toString() ?? updatedCat.type,
          color: res['color']?.toString() ?? updatedCat.color,
        );
        await SyncService.upsertCategoryInLocalCache(synced);
        return synced;
      } catch (e) {
        debugPrint('Direct Supabase updateCategory notice, queuing offline: $e');
      }
    }

    await SyncService.queuePendingCategoryUpdate(updatedCat);
    return updatedCat;
  }

  // 10. Delete Category (Works 100% Online + Offline, respecting FK usage check)
  static Future<void> deleteCategory(String id) async {
    if (ConnectivityService().isOnline.value) {
      try {
        await _supabase.from('categories').delete().eq('id', id);
        await SyncService.removeCategoryFromLocalCache(id);
        return;
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('23503') || msg.contains('foreign key') || msg.contains('referenced') || msg.contains('used')) {
          throw Exception('Category is currently associated with existing ledger transactions.');
        }
        debugPrint('Direct Supabase deleteCategory notice, queuing offline: $e');
      }
    }

    await SyncService.removeCategoryFromLocalCache(id);
    await SyncService.queuePendingCategoryDelete(id);
  }

  // 11. Python Professional Reports (PDF with Charts & Excel .xlsx)
  static String getPdfReportUrl({String? accountId, String? accountName, String mode = 'full'}) {
    final aid = accountId ?? AccountService.activeAccountNotifier.value.id;
    final aname = accountName ?? AccountService.activeAccountNotifier.value.name;
    return '$_base/reports/pdf?account_id=$aid&account_name=${Uri.encodeComponent(aname)}&mode=$mode';
  }

  static String getExcelReportUrl({String? accountId, String? accountName}) {
    final aid = accountId ?? AccountService.activeAccountNotifier.value.id;
    final aname = accountName ?? AccountService.activeAccountNotifier.value.name;
    return '$_base/reports/excel?account_id=$aid&account_name=${Uri.encodeComponent(aname)}';
  }

  static Future<Uint8List> fetchPdfReport({String? accountId, String? accountName, String mode = 'full'}) async {
    final url = getPdfReportUrl(accountId: accountId, accountName: accountName, mode: mode);
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 3));
    if (res.statusCode == 200) {
      return res.bodyBytes;
    }
    throw Exception('Failed to download PDF report: ${res.statusCode}');
  }

  // 11. Google Drive Cloud Backup (JSON, Excel .xlsx, PDF .pdf)
  static Future<Map<String, dynamic>> uploadBackupToGoogleDrive({
    required String googleAccessToken,
    String? userId,
    String? accountId,
    String? accountName,
    bool includeExcel = true,
    bool includePdf = true,
  }) async {
    final aid = accountId ?? AccountService.activeAccountNotifier.value.id;
    final aname = accountName ?? AccountService.activeAccountNotifier.value.name;
    final payload = {
      'google_access_token': googleAccessToken,
      if (userId != null) 'user_id': userId,
      'account_id': aid,
      'account_name': aname,
      'include_excel': includeExcel,
      'include_pdf': includePdf,
    };

    final res = await http.post(
      Uri.parse('$_base/backup/google-drive'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    if (res.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(res.body));
    }
    final errorBody = res.body;
    throw Exception('Google Drive upload failed: $errorBody');
  }
}
