import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

typedef SettingsMap = Map<String, String>;
typedef AccountingSummary = Map<String, double>;
typedef DataRowMap = Map<String, dynamic>;

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  static const Map<String, String> defaultSettings = {
    'app_lock_enabled': '0',
    'app_pin': '1234',
    'usd_rate': '1.00',
    'syp_rate': '150',
    'shop_name': 'عالم الصيانة',
    'shop_tagline': 'صيانة وإكسسوارات الجوال',
    'shop_address': 'المقر الرئيسي',
    'print_instructions':
        'يرجى مراجعة الورشة خلال 15 يوماً من تاريخ جاهزية الجهاز.',
  };

  /// تصنيف حالة الدفع الموحّد لأي فاتورة (صيانة / بيع / دين)
  static String getPaymentStatus(double total, double paid) {
    if (total <= 0.009) return 'غير محدد';
    if (paid >= total - 0.009) return 'نقدي';
    if (paid > 0.009) return 'دفعة جزئية';
    return 'دين';
  }

  static double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '0') ?? 0.0;
  }

  static int _toInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '0') ?? 0;
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDB('repair_shop.db');
    return _database!;
  }

  Future<String> getDatabaseFilePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'repair_shop.db');
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 11,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE repairs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        device_model TEXT NOT NULL,
        accessories TEXT NOT NULL DEFAULT '',
        device_condition TEXT NOT NULL DEFAULT 'يعمل',
        issue TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        image_paths TEXT NOT NULL DEFAULT '',
        cost REAL NOT NULL DEFAULT 0,
        price REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'قيد الصيانة',
        rejection_reason TEXT NOT NULL DEFAULT '',
        warranty_days INTEGER NOT NULL DEFAULT 0,
        payment_currency TEXT NOT NULL DEFAULT 'USD',
        delivered_at TEXT NOT NULL DEFAULT '',
        is_returned_to_customer INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await _createDebtTables(db);
    await _createSalesAndProductsTables(db);
    await _createExpensesTable(db);
    await _createSettingsTable(db);
    await _createRepairLogsTable(db);
    await _createSuppliersAndInvoicesTables(db);
    await _createRepairSolutionsTable(db);
    await _createIndexes(db);
  }

  Future<void> _createRepairLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS repair_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        repair_id INTEGER NOT NULL,
        action TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createDebtTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS manual_debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL,
        total_amount REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS debt_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_type TEXT NOT NULL,
        source_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createSalesAndProductsTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        barcode TEXT NOT NULL DEFAULT '',
        item_name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'إكسسوارات',
        quantity INTEGER NOT NULL DEFAULT 1,
        cost_price REAL NOT NULL DEFAULT 0,
        sale_price REAL NOT NULL DEFAULT 0,
        total_price REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        customer_name TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        barcode TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'إكسسوارات',
        cost_price REAL NOT NULL DEFAULT 0,
        sale_price REAL NOT NULL DEFAULT 0,
        stock_qty INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createExpensesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'متفرقات',
        amount REAL NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    for (final entry in defaultSettings.entries) {
      await db.insert(
        'settings',
        {'key': entry.key, 'value': entry.value},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> _createSuppliersAndInvoicesTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier_invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_name TEXT NOT NULL,
        supplier_phone TEXT NOT NULL DEFAULT '',
        invoice_number TEXT NOT NULL DEFAULT '',
        total_amount REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier_invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        barcode TEXT NOT NULL DEFAULT '',
        item_name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'قطع غيار',
        quantity INTEGER NOT NULL DEFAULT 1,
        cost_price REAL NOT NULL DEFAULT 0,
        sale_price REAL NOT NULL DEFAULT 0,
        line_total REAL NOT NULL DEFAULT 0
      )
    ''');
  }

  /// جدول بنك الأعطال والحلول المكتشفة (نص + صور)
  Future<void> _createRepairSolutionsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS repair_solutions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        brand TEXT NOT NULL DEFAULT '',
        device_model TEXT NOT NULL,
        issue TEXT NOT NULL,
        solution TEXT NOT NULL,
        image_paths TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// فهارس تسريع البحث والاستعلامات المحاسبية
  Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_repairs_status ON repairs(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_repairs_created_at ON repairs(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_repair_logs_repair_id ON repair_logs(repair_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_debt_payments_source ON debt_payments(source_type, source_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sales_created_at ON sales(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_expenses_created_at ON expenses(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_supplier_invoices_created_at ON supplier_invoices(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_repair_solutions_model ON repair_solutions(device_model)',
    );
  }

  Future<void> _addColumnIfNotExists(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((col) => col['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
          "ALTER TABLE repairs ADD COLUMN brand TEXT NOT NULL DEFAULT ''");
      await db.execute(
          "ALTER TABLE repairs ADD COLUMN accessories TEXT NOT NULL DEFAULT ''");
      await db.execute(
          "ALTER TABLE repairs ADD COLUMN device_condition TEXT NOT NULL DEFAULT 'يعمل'");
      await db.execute(
          "ALTER TABLE repairs ADD COLUMN price REAL NOT NULL DEFAULT 0");
      await db.execute(
          "ALTER TABLE repairs ADD COLUMN paid_amount REAL NOT NULL DEFAULT 0");
    }
    if (oldVersion < 3) {
      await _createDebtTables(db);
    }
    if (oldVersion < 4) {
      await _createSalesAndProductsTables(db);
    }
    if (oldVersion < 5) {
      await _createExpensesTable(db);
    }
    if (oldVersion < 6) {
      await _createSettingsTable(db);
    }
    if (oldVersion < 7) {
      await _createSettingsTable(db);
    }
    if (oldVersion < 8) {
      await _addColumnIfNotExists(
          db, 'repairs', 'rejection_reason', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(
          db, 'repairs', 'warranty_days', 'INTEGER NOT NULL DEFAULT 0');
      await _addColumnIfNotExists(
          db, 'repairs', 'payment_currency', "TEXT NOT NULL DEFAULT 'USD'");
      await _addColumnIfNotExists(
          db, 'repairs', 'delivered_at', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(db, 'repairs', 'is_returned_to_customer',
          'INTEGER NOT NULL DEFAULT 0');
      await _createRepairLogsTable(db);
    }
    if (oldVersion < 9) {
      await _addColumnIfNotExists(
          db, 'products', 'stock_qty', 'INTEGER NOT NULL DEFAULT 0');
      await _createSuppliersAndInvoicesTables(db);
    }
    if (oldVersion < 10) {
      await _createRepairSolutionsTable(db);
      await _createIndexes(db);
    }
    if (oldVersion < 11) {
      await _addColumnIfNotExists(
          db, 'repairs', 'notes', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(
          db, 'repairs', 'image_paths', "TEXT NOT NULL DEFAULT ''");
    }
  }

  Future<SettingsMap> getSettings() async {
    final db = await instance.database;
    final rows = await db.query('settings');
    final SettingsMap map = Map<String, String>.from(defaultSettings);
    for (final r in rows) {
      map[r['key'].toString()] = r['value'].toString();
    }
    return map;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await instance.database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> insertRepair(Map<String, dynamic> row) async {
    final db = await instance.database;
    final id = await db.insert('repairs', row);
    await addRepairLog(
      repairId: id,
      action: 'تم الاستلام',
      note: 'الحالة الأولية: ${row['status'] ?? 'قيد الصيانة'}',
      amount: (row['paid_amount'] as num?)?.toDouble() ?? 0,
    );
    return id;
  }

  Future<List<dynamic>> getAllRepairs() async {
    final db = await instance.database;
    return await db.query('repairs', orderBy: 'id DESC');
  }

  Future<int> updateStatus(int id, String status) async {
    final db = await instance.database;
    final Map<String, Object?> data = {'status': status};
    if (status == 'تم التسليم' || status == 'مرفوض') {
      data['delivered_at'] = DateTime.now().toIso8601String();
    }
    return await db.update(
      'repairs',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updatePaidAmount(int id, double newPaidAmount) async {
    final db = await instance.database;
    return await db.update(
      'repairs',
      {'paid_amount': newPaidAmount},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateRepair(int id, Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.update(
      'repairs',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteRepair(int id) async {
    final db = await instance.database;
    return await db.delete('repairs', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addRepairLog({
    required int repairId,
    required String action,
    String note = '',
    double amount = 0,
  }) async {
    final db = await instance.database;
    await db.insert('repair_logs', {
      'repair_id': repairId,
      'action': action,
      'note': note,
      'amount': amount,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<dynamic>> getRepairLogs(int repairId) async {
    final db = await instance.database;
    return await db.query(
      'repair_logs',
      where: 'repair_id = ?',
      whereArgs: [repairId],
      orderBy: 'id DESC',
    );
  }

  Future<void> updateRepairWorkflow({
    required int repairId,
    required String newStatus,
    double? cost,
    double? price,
    double? paidAmount,
    String? rejectionReason,
    int? warrantyDays,
    String? paymentCurrency,
    bool? isReturnedToCustomer,
    required String logAction,
    String logNote = '',
    double logAmount = 0,
  }) async {
    final db = await instance.database;
    final Map<String, Object?> updates = {
      'status': newStatus,
    };

    if (cost != null) updates['cost'] = cost;
    if (price != null) updates['price'] = price;
    if (paidAmount != null) updates['paid_amount'] = paidAmount;
    if (rejectionReason != null) {
      updates['rejection_reason'] = rejectionReason;
    }
    if (warrantyDays != null) updates['warranty_days'] = warrantyDays;
    if (paymentCurrency != null) {
      updates['payment_currency'] = paymentCurrency;
    }
    if (isReturnedToCustomer != null) {
      updates['is_returned_to_customer'] = isReturnedToCustomer ? 1 : 0;
    }
    if (newStatus == 'تم التسليم' || newStatus == 'مرفوض') {
      updates['delivered_at'] = DateTime.now().toIso8601String();
    }

    await db.transaction((txn) async {
      await txn.update(
        'repairs',
        updates,
        where: 'id = ?',
        whereArgs: [repairId],
      );

      await txn.insert('repair_logs', {
        'repair_id': repairId,
        'action': logAction,
        'note': logNote,
        'amount': logAmount,
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> deleteRepairCompletely(int repairId) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete(
        'repair_logs',
        where: 'repair_id = ?',
        whereArgs: [repairId],
      );
      await txn.delete(
        'debt_payments',
        where: 'source_type = ? AND source_id = ?',
        whereArgs: ['repair', repairId],
      );
      await txn.delete(
        'repairs',
        where: 'id = ?',
        whereArgs: [repairId],
      );
    });
  }

  // ===================== بنك الأعطال والحلول المكتشفة =====================

  Future<int> insertRepairSolution(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('repair_solutions', row);
  }

  Future<List<dynamic>> getAllRepairSolutions({String query = ''}) async {
    final db = await instance.database;
    final clean = query.trim();
    if (clean.isEmpty) {
      return await db.query('repair_solutions', orderBy: 'id DESC');
    }
    final pattern = '%$clean%';
    return await db.query(
      'repair_solutions',
      where:
          'brand LIKE ? OR device_model LIKE ? OR issue LIKE ? OR solution LIKE ?',
      whereArgs: [pattern, pattern, pattern, pattern],
      orderBy: 'id DESC',
    );
  }

  Future<int> updateRepairSolution(int id, Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.update(
      'repair_solutions',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteRepairSolution(int id) async {
    final db = await instance.database;
    return await db.delete(
      'repair_solutions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ===================== الديون اليدوية والدفعات =====================

  Future<int> insertManualDebt(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('manual_debts', row);
  }

  Future<List<dynamic>> getAllManualDebts() async {
    final db = await instance.database;
    return await db.query('manual_debts', orderBy: 'id DESC');
  }

  Future<int> updateManualDebtPaid(int id, double newPaidAmount) async {
    final db = await instance.database;
    return await db.update(
      'manual_debts',
      {'paid_amount': newPaidAmount},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteManualDebt(int id) async {
    final db = await instance.database;
    return await db.delete('manual_debts', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteManualDebtCompletely(int debtId) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete(
        'debt_payments',
        where: 'source_type = ? AND source_id = ?',
        whereArgs: ['manual', debtId],
      );
      await txn.delete(
        'manual_debts',
        where: 'id = ?',
        whereArgs: [debtId],
      );
    });
  }

  Future<int> insertDebtPayment(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('debt_payments', row);
  }

  Future<List<dynamic>> getDebtPayments(String sourceType, int sourceId) async {
    final db = await instance.database;
    return await db.query(
      'debt_payments',
      where: 'source_type = ? AND source_id = ?',
      whereArgs: [sourceType, sourceId],
      orderBy: 'id DESC',
    );
  }

  Future<List<dynamic>> getAllDebtPayments() async {
    final db = await instance.database;
    return await db.query('debt_payments', orderBy: 'id DESC');
  }

  /// تسديد دفعة دين بشكل آمن وموحّد (صيانة / مبيعات / دين يدوي)
  Future<double> recordDebtPayment({
    required String sourceType,
    required int sourceId,
    required double requestedAmount,
    String note = '',
  }) async {
    if (requestedAmount <= 0) return 0.0;
    final db = await instance.database;
    final nowStr = DateTime.now().toString().substring(0, 16);

    return await db.transaction<double>((txn) async {
      String table;
      String totalCol;

      if (sourceType == 'repair') {
        table = 'repairs';
        totalCol = 'price';
      } else if (sourceType == 'sale') {
        table = 'sales';
        totalCol = 'total_price';
      } else {
        table = 'manual_debts';
        totalCol = 'total_amount';
      }

      final rows = await txn.query(
        table,
        where: 'id = ?',
        whereArgs: [sourceId],
        limit: 1,
      );
      if (rows.isEmpty) return 0.0;

      final row = rows.first;
      final total = _toDouble(row[totalCol]);
      final currentPaid = _toDouble(row['paid_amount']);
      final remaining = total - currentPaid;
      if (remaining <= 0.009) return 0.0;

      final actualPay =
          requestedAmount > remaining ? remaining : requestedAmount;
      final newPaid = currentPaid + actualPay;

      await txn.update(
        table,
        {'paid_amount': newPaid},
        where: 'id = ?',
        whereArgs: [sourceId],
      );

      await txn.insert('debt_payments', {
        'source_type': sourceType,
        'source_id': sourceId,
        'amount': actualPay,
        'note': note.trim(),
        'created_at': nowStr,
      });

      if (sourceType == 'repair') {
        await txn.insert('repair_logs', {
          'repair_id': sourceId,
          'action': 'تسديد دفعة دين',
          'note': note.trim().isEmpty
              ? 'تم تسديد \$${actualPay.toStringAsFixed(2)}'
              : 'تم تسديد \$${actualPay.toStringAsFixed(2)} • ${note.trim()}',
          'amount': actualPay,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      return actualPay;
    });
  }

  Future<int> insertSale(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('sales', row);
  }

  Future<List<dynamic>> getAllSales() async {
    final db = await instance.database;
    return await db.query('sales', orderBy: 'id DESC');
  }

  Future<int> updateSalePaid(int id, double newPaidAmount) async {
    final db = await instance.database;
    return await db.update(
      'sales',
      {'paid_amount': newPaidAmount},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteSale(int id) async {
    final db = await instance.database;
    return await db.delete('sales', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteSaleCompletely(int saleId) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete(
        'debt_payments',
        where: 'source_type = ? AND source_id = ?',
        whereArgs: ['sale', saleId],
      );
      await txn.delete(
        'sales',
        where: 'id = ?',
        whereArgs: [saleId],
      );
    });
  }

  // ===================== المستودع والبضاعة وسحب القطع =====================

  Future<List<dynamic>> getAllProducts() async {
    final db = await instance.database;
    return await db.query('products', orderBy: 'id DESC');
  }

  /// جلب القطع المتوفرة فقط في المستودع (كمية أكبر من 0)
  Future<List<dynamic>> getAvailableProducts() async {
    final db = await instance.database;
    return await db.query(
      'products',
      where: 'stock_qty > 0',
      orderBy: 'name ASC',
    );
  }

  /// سحب قطعة غيار من المستودع وإضافة تكلفتها تلقائياً لتذكرة الصيانة
  Future<bool> consumeProductForRepair({
    required int repairId,
    required int productId,
    int quantity = 1,
  }) async {
    if (quantity <= 0) return false;
    final db = await instance.database;

    return await db.transaction<bool>((txn) async {
      final prodRows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (prodRows.isEmpty) return false;

      final prod = prodRows.first;
      final currentQty = _toInt(prod['stock_qty']);
      if (currentQty < quantity) return false;

      final repairRows = await txn.query(
        'repairs',
        where: 'id = ?',
        whereArgs: [repairId],
        limit: 1,
      );
      if (repairRows.isEmpty) return false;

      final unitCost = _toDouble(prod['cost_price']);
      final addedCost = unitCost * quantity;
      final currentRepairCost = _toDouble(repairRows.first['cost']);

      await txn.update(
        'products',
        {'stock_qty': currentQty - quantity},
        where: 'id = ?',
        whereArgs: [productId],
      );

      await txn.update(
        'repairs',
        {'cost': currentRepairCost + addedCost},
        where: 'id = ?',
        whereArgs: [repairId],
      );

      await txn.insert('repair_logs', {
        'repair_id': repairId,
        'action': 'سحب قطعة من المستودع',
        'note':
            '${prod['name']} (×$quantity) — التكلفة: \$${addedCost.toStringAsFixed(2)}',
        'amount': addedCost,
        'created_at': DateTime.now().toIso8601String(),
      });

      return true;
    });
  }

  Future<int> upsertProduct(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert(
      'products',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateProduct(int id, Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.update(
      'products',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteProduct(int id) async {
    final db = await instance.database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<dynamic> getProductByBarcode(String barcode) async {
    final db = await instance.database;
    final res = await db.query(
      'products',
      where: 'barcode = ?',
      whereArgs: [barcode],
      limit: 1,
    );
    if (res.isEmpty) return null;
    return res.first;
  }

  // ===================== فواتير الموردين =====================

  Future<int> insertSupplierInvoice({
    required String supplierName,
    required String supplierPhone,
    required String invoiceNumber,
    required double totalAmount,
    required double paidAmount,
    required String note,
    required List<dynamic> items,
    required bool addToWarehouse,
  }) async {
    final db = await instance.database;
    final nowStr = DateTime.now().toString().substring(0, 16);

    return await db.transaction((txn) async {
      final invoiceId = await txn.insert('supplier_invoices', {
        'supplier_name': supplierName,
        'supplier_phone': supplierPhone,
        'invoice_number': invoiceNumber,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'note': note,
        'created_at': nowStr,
      });

      for (final item in items) {
        final String rawBarcode = (item['barcode'] ?? '').toString().trim();
        final String itemName = (item['item_name'] ?? '').toString().trim();
        final String category = (item['category'] ?? 'قطع غيار').toString();
        final int qty = (item['quantity'] as num?)?.toInt() ?? 1;
        final double cost = (item['cost_price'] as num?)?.toDouble() ?? 0.0;
        final double sale = (item['sale_price'] as num?)?.toDouble() ?? 0.0;
        final double lineTotal = qty * cost;

        await txn.insert('supplier_invoice_items', {
          'invoice_id': invoiceId,
          'barcode': rawBarcode,
          'item_name': itemName,
          'category': category,
          'quantity': qty,
          'cost_price': cost,
          'sale_price': sale,
          'line_total': lineTotal,
        });

        if (addToWarehouse) {
          final String effectiveBarcode = rawBarcode.isNotEmpty
              ? rawBarcode
              : 'ITEM-${DateTime.now().microsecondsSinceEpoch}';

          List<dynamic> existing = [];
          if (rawBarcode.isNotEmpty) {
            existing = await txn.query(
              'products',
              where: 'barcode = ?',
              whereArgs: [rawBarcode],
              limit: 1,
            );
          }
          if (existing.isEmpty) {
            existing = await txn.query(
              'products',
              where: 'name = ?',
              whereArgs: [itemName],
              limit: 1,
            );
          }

          if (existing.isNotEmpty) {
            final prod = existing.first;
            final currentQty = (prod['stock_qty'] as num?)?.toInt() ?? 0;
            await txn.update(
              'products',
              {
                'stock_qty': currentQty + qty,
                'cost_price': cost,
                if (sale > 0) 'sale_price': sale,
                'category': category,
              },
              where: 'id = ?',
              whereArgs: [prod['id']],
            );
          } else {
            await txn.insert('products', {
              'barcode': effectiveBarcode,
              'name': itemName,
              'category': category,
              'cost_price': cost,
              'sale_price': sale,
              'stock_qty': qty,
              'created_at': nowStr,
            });
          }
        }
      }

      return invoiceId;
    });
  }

  Future<List<dynamic>> getAllSupplierInvoices() async {
    final db = await instance.database;
    return await db.query('supplier_invoices', orderBy: 'id DESC');
  }

  Future<List<dynamic>> getSupplierInvoiceItems(int invoiceId) async {
    final db = await instance.database;
    return await db.query(
      'supplier_invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'id ASC',
    );
  }

  Future<int> updateSupplierInvoicePaid(int id, double newPaidAmount) async {
    final db = await instance.database;
    return await db.update(
      'supplier_invoices',
      {'paid_amount': newPaidAmount},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteSupplierInvoice(int id) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete(
        'supplier_invoice_items',
        where: 'invoice_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'supplier_invoices',
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<int> insertExpense(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('expenses', row);
  }

  Future<List<dynamic>> getAllExpenses() async {
    final db = await instance.database;
    return await db.query('expenses', orderBy: 'id DESC');
  }

  Future<int> deleteExpense(int id) async {
    final db = await instance.database;
    return await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  // ===================== المحرك المحاسبي الموحّد =====================

  bool _matchesPeriod(String? rawDate, int periodMode, {DateTime? targetDate}) {
    if (periodMode == 0) return true; // الكل
    if (rawDate == null || rawDate.trim().isEmpty) return false;

    final ref = targetDate ?? DateTime.now();
    final normalized = rawDate.trim().replaceAll('/', '-');
    final parsed = DateTime.tryParse(normalized);

    if (parsed != null) {
      if (periodMode == 1) {
        return parsed.year == ref.year &&
            parsed.month == ref.month &&
            parsed.day == ref.day;
      }
      return parsed.year == ref.year && parsed.month == ref.month;
    }

    final dayPrefix =
        '${ref.year.toString().padLeft(4, '0')}-${ref.month.toString().padLeft(2, '0')}-${ref.day.toString().padLeft(2, '0')}';
    if (periodMode == 1) return normalized.startsWith(dayPrefix);
    final monthPrefix =
        '${ref.year.toString().padLeft(4, '0')}-${ref.month.toString().padLeft(2, '0')}';
    return normalized.startsWith(monthPrefix);
  }

  /// يحسب ملخص الحسابات بدقة تامة:
  /// periodMode: 0 = الكل، 1 = اليوم (أو targetDate)، 2 = هذا الشهر
  Future<AccountingSummary> getAccountingSummary({
    int periodMode = 0,
    DateTime? targetDate,
  }) async {
    final db = await instance.database;
    final repairs = await db.query('repairs');
    final sales = await db.query('sales');
    final manualDebts = await db.query('manual_debts');
    final debtPayments = await db.query('debt_payments', orderBy: 'id ASC');
    final expenses = await db.query('expenses');
    final supplierInvoices = await db.query('supplier_invoices');

    final Map<String, double> paymentsBySource = {};
    final Map<String, List<dynamic>> paymentsListBySource = {};
    for (final p in debtPayments) {
      final key = '${p['source_type']}_${p['source_id']}';
      paymentsBySource[key] =
          (paymentsBySource[key] ?? 0.0) + _toDouble(p['amount']);
      paymentsListBySource.putIfAbsent(key, () => []).add(p);
    }

    double repairsProfit = 0.0;
    double salesProfit = 0.0;
    double totalCashIn = 0.0;
    double totalDebts = 0.0;

    // 1. الصيانة (استرداد التكلفة أولاً ثم احتساب الربح والصندوق حسب تاريخ القبض الفعلي)
    for (final r in repairs) {
      final id = _toInt(r['id']);
      final status = (r['status'] ?? '').toString().trim();
      final price = _toDouble(r['price']);
      final cost = _toDouble(r['cost']);
      final paid = _toDouble(r['paid_amount']);
      final createdAt = (r['created_at'] ?? '').toString();
      final deliveredAt = (r['delivered_at'] ?? '').toString().trim();
      final repairCashDate = deliveredAt.isNotEmpty ? deliveredAt : createdAt;

      if (status != 'مرفوض' && (price - paid) > 0.009) {
        totalDebts += (price - paid);
      }

      final laterPayments = paymentsBySource['repair_$id'] ?? 0.0;
      final initialPaid =
          (paid - laterPayments) > 0 ? (paid - laterPayments) : 0.0;

      if (status == 'تم التسليم' && price > 0) {
        final repairPayments = paymentsListBySource['repair_$id'] ?? const [];

        double cumulativePaid = 0.0;
        double cumulativeProfit = 0.0;

        void applyPaymentEvent(double amount, String eventDate) {
          if (amount <= 0.009) return;
          cumulativePaid += amount;
          double newCumProfit;
          if (cumulativePaid >= price - 0.009 && price < cost) {
            newCumProfit = price - cost;
          } else {
            newCumProfit =
                (cumulativePaid - cost) > 0 ? (cumulativePaid - cost) : 0.0;
          }
          final deltaProfit = newCumProfit - cumulativeProfit;
          cumulativeProfit = newCumProfit;

          if (deltaProfit.abs() > 0.009 &&
              _matchesPeriod(eventDate, periodMode, targetDate: targetDate)) {
            repairsProfit += deltaProfit;
          }
        }

        applyPaymentEvent(initialPaid, repairCashDate);
        for (final p in repairPayments) {
          applyPaymentEvent(
            _toDouble(p['amount']),
            (p['created_at'] ?? '').toString(),
          );
        }
      }

      if (_matchesPeriod(repairCashDate, periodMode, targetDate: targetDate)) {
        if (periodMode == 0) {
          totalCashIn += paid;
        } else {
          totalCashIn += initialPaid;
        }
      }
    }

    // 2. المبيعات
    for (final s in sales) {
      final id = _toInt(s['id']);
      final qty = _toInt(s['quantity']) > 0 ? _toInt(s['quantity']) : 1;
      final unitCost = _toDouble(s['cost_price']);
      final total = _toDouble(s['total_price']);
      final paid = _toDouble(s['paid_amount']);
      final createdAt = (s['created_at'] ?? '').toString();

      if ((total - paid) > 0.009) {
        totalDebts += (total - paid);
      }

      if (_matchesPeriod(createdAt, periodMode, targetDate: targetDate)) {
        salesProfit += (total - (unitCost * qty));

        if (periodMode == 0) {
          totalCashIn += paid;
        } else {
          final laterPayments = paymentsBySource['sale_$id'] ?? 0.0;
          final initialPaid = (paid - laterPayments) > 0
              ? (paid - laterPayments)
              : 0.0;
          totalCashIn += initialPaid;
        }
      }
    }

    // 3. الديون اليدوية
    for (final d in manualDebts) {
      final id = _toInt(d['id']);
      final total = _toDouble(d['total_amount']);
      final paid = _toDouble(d['paid_amount']);
      final createdAt = (d['created_at'] ?? '').toString();

      if ((total - paid) > 0.009) {
        totalDebts += (total - paid);
      }

      if (_matchesPeriod(createdAt, periodMode, targetDate: targetDate)) {
        if (periodMode == 0) {
          totalCashIn += paid;
        } else {
          final laterPayments = paymentsBySource['manual_$id'] ?? 0.0;
          final initialPaid = (paid - laterPayments) > 0
              ? (paid - laterPayments)
              : 0.0;
          totalCashIn += initialPaid;
        }
      }
    }

    // 4. تسديدات الديون اللاحقة (تُضاف فقط عند التصفية بفترة محددة لمنع التكرار مع الكل)
    if (periodMode != 0) {
      for (final p in debtPayments) {
        final createdAt = (p['created_at'] ?? '').toString();
        if (_matchesPeriod(createdAt, periodMode, targetDate: targetDate)) {
          totalCashIn += _toDouble(p['amount']);
        }
      }
    }

    // 5. المصاريف
    double expensesTotal = 0.0;
    for (final e in expenses) {
      final createdAt = (e['created_at'] ?? '').toString();
      if (_matchesPeriod(createdAt, periodMode, targetDate: targetDate)) {
        expensesTotal += _toDouble(e['amount']);
      }
    }

    // 6. مدفوعات وديون الموردين (الديون التي علينا)
    double suppliersOut = 0.0;
    double supplierDebts = 0.0;
    for (final inv in supplierInvoices) {
      final total = _toDouble(inv['total_amount']);
      final paid = _toDouble(inv['paid_amount']);
      if ((total - paid) > 0.009) {
        supplierDebts += (total - paid);
      }
      final createdAt = (inv['created_at'] ?? '').toString();
      if (_matchesPeriod(createdAt, periodMode, targetDate: targetDate)) {
        suppliersOut += paid;
      }
    }

    final grossProfit = repairsProfit + salesProfit;
    final netProfit = grossProfit - expensesTotal;
    final totalCash = totalCashIn - expensesTotal - suppliersOut;

    return {
      'repairs_profit': repairsProfit,
      'sales_profit': salesProfit,
      'gross_profit': grossProfit,
      'expenses_total': expensesTotal,
      'suppliers_out': suppliersOut,
      'net_profit': netProfit,
      'cash_in': totalCashIn,
      'total_cash': totalCash,
      'total_debts': totalDebts,
      'supplier_debts': supplierDebts,
    };
  }

  /// ملخص اليومية التفصيلي لتاريخ محدد (بدون تكرار بين يوم الاستلام ويوم التسديد)
  Future<DataRowMap> getDailyCashSummary(DateTime date) async {
    final db = await instance.database;
    final repairs = await db.query('repairs', orderBy: 'id DESC');
    final sales = await db.query('sales', orderBy: 'id DESC');
    final manualDebts = await db.query('manual_debts', orderBy: 'id DESC');
    final debtPayments = await db.query('debt_payments', orderBy: 'id DESC');
    final expenses = await db.query('expenses', orderBy: 'id DESC');
    final invoices = await db.query('supplier_invoices', orderBy: 'id DESC');

    final Map<String, double> paymentsBySource = {};
    for (final p in debtPayments) {
      final key = '${p['source_type']}_${p['source_id']}';
      paymentsBySource[key] =
          (paymentsBySource[key] ?? 0.0) + _toDouble(p['amount']);
    }

    final List<DataRowMap> dayRepairs = [];
    double repairsIncome = 0.0;
    for (final r in repairs) {
      final createdAt = (r['created_at'] ?? '').toString();
      final deliveredAt = (r['delivered_at'] ?? '').toString().trim();
      final repairCashDate = deliveredAt.isNotEmpty ? deliveredAt : createdAt;

      if (_matchesPeriod(repairCashDate, 1, targetDate: date)) {
        final id = _toInt(r['id']);
        final paid = _toDouble(r['paid_amount']);
        final laterPayments = paymentsBySource['repair_$id'] ?? 0.0;
        final initialPaid =
            (paid - laterPayments) > 0 ? (paid - laterPayments) : 0.0;
        repairsIncome += initialPaid;
        dayRepairs.add({
          ...r,
          'day_cash_in': initialPaid,
        });
      }
    }

    final List<DataRowMap> daySales = [];
    double salesIncome = 0.0;
    for (final s in sales) {
      if (_matchesPeriod(s['created_at']?.toString(), 1, targetDate: date)) {
        final id = _toInt(s['id']);
        final paid = _toDouble(s['paid_amount']);
        final laterPayments = paymentsBySource['sale_$id'] ?? 0.0;
        final initialPaid =
            (paid - laterPayments) > 0 ? (paid - laterPayments) : 0.0;
        salesIncome += initialPaid;
        daySales.add({
          ...s,
          'day_cash_in': initialPaid,
        });
      }
    }

    final List<DataRowMap> dayDebtCollections = [];
    double debtCollectionsIncome = 0.0;

    for (final d in manualDebts) {
      if (_matchesPeriod(d['created_at']?.toString(), 1, targetDate: date)) {
        final id = _toInt(d['id']);
        final paid = _toDouble(d['paid_amount']);
        final laterPayments = paymentsBySource['manual_$id'] ?? 0.0;
        final initialPaid =
            (paid - laterPayments) > 0 ? (paid - laterPayments) : 0.0;
        if (initialPaid > 0.009) {
          debtCollectionsIncome += initialPaid;
          dayDebtCollections.add({
            'title': '${d['customer_name']} (${d['description']})',
            'subtitle': 'دفعة أولى - دين يدوي',
            'amount': initialPaid,
            'created_at': d['created_at'],
          });
        }
      }
    }

    for (final p in debtPayments) {
      if (_matchesPeriod(p['created_at']?.toString(), 1, targetDate: date)) {
        final amt = _toDouble(p['amount']);
        final type = (p['source_type'] ?? '').toString();
        final typeLabel = type == 'repair'
            ? 'تسديد دين صيانة #${p['source_id']}'
            : type == 'sale'
                ? 'تسديد دين مبيعات #${p['source_id']}'
                : 'تسديد دين يدوي #${p['source_id']}';
        final note = (p['note'] ?? '').toString().trim();
        debtCollectionsIncome += amt;
        dayDebtCollections.add({
          'title': typeLabel,
          'subtitle': note.isEmpty ? 'دفعة دين' : note,
          'amount': amt,
          'created_at': p['created_at'],
        });
      }
    }

    final dayExpenses = expenses
        .where((e) =>
            _matchesPeriod(e['created_at']?.toString(), 1, targetDate: date))
        .toList();
    double expensesOut = 0.0;
    for (final e in dayExpenses) {
      expensesOut += _toDouble(e['amount']);
    }

    final dayInvoices = invoices
        .where((i) =>
            _matchesPeriod(i['created_at']?.toString(), 1, targetDate: date))
        .toList();
    double suppliersOut = 0.0;
    for (final i in dayInvoices) {
      suppliersOut += _toDouble(i['paid_amount']);
    }

    return {
      'day_repairs': dayRepairs,
      'day_sales': daySales,
      'day_debt_collections': dayDebtCollections,
      'day_expenses': dayExpenses,
      'day_supplier_invoices': dayInvoices,
      'repairs_income': repairsIncome,
      'sales_income': salesIncome,
      'debt_collections_income': debtCollectionsIncome,
      'expenses_out': expensesOut,
      'suppliers_out': suppliersOut,
    };
  }

  /// إعادة ضبط المصنع المضمونة 100%: تفريغ جميع الجداول وتصفير العدادات وإعادة الإعدادات الافتراضية
  Future<void> factoryResetDatabase() async {
    final db = await instance.database;

    await db.transaction((txn) async {
      await txn.delete('repair_logs');
      await txn.delete('debt_payments');
      await txn.delete('repairs');
      await txn.delete('manual_debts');
      await txn.delete('sales');
      await txn.delete('products');
      await txn.delete('expenses');
      await txn.delete('supplier_invoice_items');
      await txn.delete('supplier_invoices');
      await txn.delete('repair_solutions');
      await txn.delete('settings');

      try {
        await txn.execute('DELETE FROM sqlite_sequence');
      } catch (_) {}

      for (final entry in defaultSettings.entries) {
        await txn.insert(
          'settings',
          {'key': entry.key, 'value': entry.value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}