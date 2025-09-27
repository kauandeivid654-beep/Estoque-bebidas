// Flutter app (single-file starter) para "Estoque de Bebidas"
// Dependências (adicione no pubspec.yaml):
//   sqflite: ^2.2.8+4
//   path_provider: ^2.0.15
//   intl: ^0.18.0
//   cupertino_icons: ^1.0.5

import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:async';
import 'dart:io';
import 'package:intl/intl.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.init();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Estoque Bebidas',
      theme: ThemeData(primarySwatch: Colors.teal),
      home: ProductListPage(),
    );
  }
}

// -------------------- Models --------------------
class Product {
  int? id;
  String name;
  String category;
  double costPrice;
  double sellPrice;
  int quantity;
  int minQuantity; // estoque mínimo

  Product({
    this.id,
    required this.name,
    required this.category,
    required this.costPrice,
    required this.sellPrice,
    required this.quantity,
    required this.minQuantity,
  });

  factory Product.fromMap(Map<String, dynamic> m) => Product(
        id: m['id'],
        name: m['name'],
        category: m['category'],
        costPrice: m['costPrice'],
        sellPrice: m['sellPrice'],
        quantity: m['quantity'],
        minQuantity: m['minQuantity'],
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'costPrice': costPrice,
        'sellPrice': sellPrice,
        'quantity': quantity,
        'minQuantity': minQuantity,
      };
}

class Movement {
  int? id;
  int productId;
  int delta; // positivo = entrada, negativo = saída
  String note;
  String date; // string ISO

  Movement({
    this.id,
    required this.productId,
    required this.delta,
    required this.note,
    required this.date,
  });

  factory Movement.fromMap(Map<String, dynamic> m) => Movement(
        id: m['id'],
        productId: m['productId'],
        delta: m['delta'],
        note: m['note'],
        date: m['date'],
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'productId': productId,
        'delta': delta,
        'note': note,
        'date': date,
      };
}

// -------------------- Database Helper --------------------
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    await init();
    return _database!;
  }

  Future<void> init() async {
    if (_database != null) return;
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, 'estoque_bebidas.db');
    _database = await openDatabase(
      path,
      version: 1,
      onCreate: _createDb,
    );
  }

  FutureOr<void> _createDb(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        category TEXT,
        costPrice REAL,
        sellPrice REAL,
        quantity INTEGER,
        minQuantity INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE movements(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        productId INTEGER,
        delta INTEGER,
        note TEXT,
        date TEXT
      )
    ''');
  }

  // CRUD de produtos
  Future<int> insertProduct(Product p) async {
    final db = await database;
    return await db.insert('products', p.toMap());
  }

  Future<List<Product>> getAllProducts() async {
    final db = await database;
    final rows = await db.query('products', orderBy: 'name');
    return rows.map((r) => Product.fromMap(r)).toList();
  }

  Future<int> updateProduct(Product p) async {
    final db = await database;
    return await db.update('products', p.toMap(),
        where: 'id = ?', whereArgs: [p.id]);
  }

  Future<int> deleteProduct(int id) async {
    final db = await database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  // Movimentações
  Future<int> insertMovement(Movement m) async {
    final db = await database;
    return await db.insert('movements', m.toMap());
  }

  Future<List<Movement>> getMovementsForProduct(int productId) async {
    final db = await database;
    final rows = await db.query('movements',
        where: 'productId = ?',
        whereArgs: [productId],
        orderBy: 'date DESC');
    return rows.map((r) => Movement.fromMap(r)).toList();
  }
}

// -------------------- UI --------------------
class ProductListPage extends StatefulWidget {
  @override
  _ProductListPageState createState() => _ProductListPageState();
}

class _ProductListPageState extends State<ProductListPage> {
  List<Product> products = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    products = await DatabaseHelper.instance.getAllProducts();
    setState(() => loading = false);
  }

  void _openAdd() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ProductFormPage()));
    await _load();
  }

  void _openDetail(Product p) async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ProductDetailPage(product: p)));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Estoque de Bebidas'),
        actions: [
          IconButton(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => ReportPage())),
              icon: Icon(Icons.bar_chart)),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAdd,
        child: Icon(Icons.add),
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                itemCount: products.length,
                itemBuilder: (context, i) {
                  final p = products[i];
                  final low = p.quantity <= p.minQuantity;
                  return ListTile(
                    title: Text(p.name),
                    subtitle: Text('${p.category} — Qtde: ${p.quantity}'),
                    trailing: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(NumberFormat.simpleCurrency(locale: 'pt_BR')
                            .format(p.sellPrice)),
                        if (low)
                          Text('Baixo',
                              style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold)),
                      ],
                    ),
                    onTap: () => _openDetail(p),
                  );
                },
              ),
            ),
    );
  }
}

class ProductFormPage extends StatefulWidget {
  final Product? product;
  ProductFormPage({this.product});
  @override
  _ProductFormPageState createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtl = TextEditingController();
  final _categoryCtl = TextEditingController();
  final _costCtl = TextEditingController();
  final _sellCtl = TextEditingController();
  final _qtyCtl = TextEditingController();
  final _minCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.product != null) {
      final p = widget.product!;
      _nameCtl.text = p.name;
      _categoryCtl.text = p.category;
      _costCtl.text = p.costPrice.toString();
      _sellCtl.text = p.sellPrice.toString();
      _qtyCtl.text = p.quantity.toString();
      _minCtl.text = p.minQuantity.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.product != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Editar Produto' : 'Novo Produto')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                  controller: _nameCtl,
                  decoration: InputDecoration(labelText: 'Nome'),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Obrigatório' : null),
              TextFormField(
                  controller: _categoryCtl,
                  decoration: InputDecoration(labelText: 'Categoria')),
              TextFormField(
                  controller: _costCtl,
                  decoration: InputDecoration(labelText: 'Preço de compra'),
                  keyboardType:
                      TextInputType.numberWithOptions(decimal: true)),
              TextFormField(
                  controller: _sellCtl,
                  decoration: InputDecoration(labelText: 'Preço de venda'),
                  keyboardType:
                      TextInputType.numberWithOptions(decimal: true)),
              TextFormField(
                  controller: _qtyCtl,
                  decoration: InputDecoration(labelText: 'Quantidade'),
                  keyboardType: TextInputType.number),
              TextFormField(
                  controller: _minCtl,
                  decoration:
                      InputDecoration(labelText: 'Quantidade mínima (alerta)'),
                  keyboardType: TextInputType.number),
              SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final p = Product(
                    id: widget.product?.id,
                    name: _nameCtl.text,
                    category: _categoryCtl.text,
                    costPrice: double.tryParse(_costCtl.text) ?? 0.0,
                    sellPrice: double.tryParse(_sellCtl.text) ?? 0.0,
                    quantity: int.tryParse(_qtyCtl.text) ?? 0,
                    minQuantity: int.tryParse(_minCtl.text) ?? 0,
                  );
                  if (isEdit) {
                    await DatabaseHelper.instance.updateProduct(p);
                  } else {
                    await DatabaseHelper.instance.insertProduct(p);
                  }
                  Navigator.of(context).pop();
                },
                child: Text('Salvar'),
              )
            ],
          ),
        ),
      ),
    );
  }
}

class ProductDetailPage extends StatefulWidget {
  final Product product;
  ProductDetailPage({required this.product});
  @override
  _ProductDetailPageState createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late Product p;
  List<Movement> movements = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    p = widget.product;
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final fresh = await DatabaseHelper.instance.getAllProducts();
    p = fresh.firstWhere((e) => e.id == p.id, orElse: () => p);
    movements = await DatabaseHelper.instance.getMovementsForProduct(p.id!);
    setState(() => loading = false);
  }

  Future<void> _changeQuantity(int delta, String note) async {
    p.quantity += delta;
    await DatabaseHelper.instance.updateProduct(p);
    final m = Movement(
        productId: p.id!,
        delta: delta,
        note: note,
        date: DateTime.now().toIso8601String());
    await DatabaseHelper.instance.insertMovement(m);
    await _load();
  }

  void _showAdjustDialog(bool entrada) {
    final _qtyCtl = TextEditingController();
    final _noteCtl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(entrada ? 'Registrar entrada' : 'Registrar saída'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _qtyCtl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Quantidade')),
            TextField(
                controller: _noteCtl,
                decoration: InputDecoration(labelText: 'Observação (opcional)')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final q = int.tryParse(_qtyCtl.text) ?? 0;
              if (q <= 0) return;
              final delta = entrada ? q : -q;
              await _changeQuantity(delta, _noteCtl.text);
              Navigator.of(context).pop();
            },
            child: Text('OK'),
          )
        ],
      ),
    );
  }

  void _editProduct() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ProductFormPage(product: p)));
    await _load();
  }

  void _deleteProduct() async {
    if (p.id == null) return;
    await DatabaseHelper.instance.deleteProduct(p.id!);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final low = p.quantity <= p.minQuantity;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          IconButton(onPressed: _editProduct, icon: Icon(Icons.edit)),
          IconButton(onPressed: _deleteProduct, icon: Icon(Icons.delete)),
        ],
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.category, style: TextStyle(fontSize: 16)),
                  SizedBox(height: 8),
                  Text('Quantidade: ${p.quantity}',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: low ? Colors.red : null)),
                  SizedBox(height: 8),
                  Text(
                      'Preço venda: ${NumberFormat.simpleCurrency(locale: 'pt_BR').format(p.sellPrice)}'),
                  SizedBox(height: 12),
                  Row(children: [
                    ElevatedButton.icon(
                        onPressed: () => _showAdjustDialog(true),
                        icon: Icon(Icons.arrow_downward),
                        label: Text('Entrada')),
                    SizedBox(width: 8),
                    ElevatedButton.icon(
                        onPressed: () => _showAdjustDialog(false),
                        icon: Icon(Icons.arrow_upward),
                        label: Text('Saída')),
                  ]),
                  SizedBox(height: 16),
                  Text('Movimentações',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: movements.isEmpty
                        ? Center(child: Text('Sem movimentações'))
                        : ListView.builder(
                            itemCount: movements.length,
                            itemBuilder: (context, i) {
                              final m = movements[i];
                              final dt = DateTime.parse(m.date);
                              final s =
                                  '${m.delta > 0 ? '+' : ''}${m.delta} — ${DateFormat('dd/MM/yyyy HH:mm').format(dt)}';
                              return ListTile(
                                  title: Text(s), subtitle: Text(m.note));
                            },
                          ),
                  )
                ],
              ),
            ),
    );
  }
}

class ReportPage extends StatelessWidget {
  Future<List<Product>> _lowStock() async {
    final all = await DatabaseHelper.instance.getAllProducts();
    return all.where((p) => p.quantity <= p.minQuantity).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Relatórios')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Produtos com estoque baixo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            FutureBuilder<List<Product>>(
              future: _lowStock(),
              builder: (context, snap) {
                if (!snap.hasData) return CircularProgressIndicator();
                final list = snap.data!;
                if (list.isEmpty) return Text('Nenhum item com estoque baixo');
                return Expanded(
                  child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final p = list[i];
                      return ListTile(
                          title: Text(p.name),
                          subtitle: Text(
                              'Qtde: ${p.quantity} (mín ${p.minQuantity})'));
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
