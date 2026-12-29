import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/transacao.dart';
import '../models/conta_fixa.dart';
import '../models/meta.dart';

class DbHelper {
  static final DbHelper _instance = DbHelper._internal();
  factory DbHelper() => _instance;
  DbHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'financas_pessoais.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // 1. Tabela de Entradas e Saídas
        await db.execute('''
          CREATE TABLE transacoes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            titulo TEXT NOT NULL,
            valor REAL NOT NULL,
            tipo TEXT NOT NULL,
            categoria TEXT NOT NULL,
            forma_pagamento TEXT NOT NULL,
            data TEXT NOT NULL
          )
        ''');

        // 2. Tabela de Contas Fixas / Dívidas
        await db.execute('''
          CREATE TABLE contas_fixas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL,
            valor REAL NOT NULL,
            dia_vencimento INTEGER NOT NULL
          )
        ''');

        // 3. Tabela que controla em qual mês cada conta foi paga
        await db.execute('''
          CREATE TABLE pagamentos_contas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            conta_id INTEGER NOT NULL,
            mes_ano TEXT NOT NULL,
            data_pagamento TEXT NOT NULL
          )
        ''');

        // 4. Tabela de Metas e Poupança
        await db.execute('''
          CREATE TABLE metas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL,
            valor_objetivo REAL NOT NULL,
            valor_atual REAL NOT NULL,
            prazo TEXT
          )
        ''');
      },
    );
  }

  // ==================== TRANSAÇÕES ====================

  Future<int> inserirTransacao(Transacao t) async {
    final db = await database;
    return await db.insert('transacoes', t.toMap());
  }

  Future<List<Transacao>> listarTransacoes() async {
    final db = await database;
    final maps = await db.query('transacoes', orderBy: 'data DESC, id DESC');
    return maps.map((m) => Transacao.fromMap(m)).toList();
  }

  Future<int> excluirTransacao(int id) async {
    final db = await database;
    return await db.delete('transacoes', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== CONTAS FIXAS ====================

  Future<int> inserirContaFixa(ContaFixa c) async {
    final db = await database;
    return await db.insert('contas_fixas', c.toMap());
  }

  // Lista as contas e verifica se já foram pagas no mês atual (ex: '2026-12')
  Future<List<ContaFixa>> listarContasFixasDoMes(String mesAno) async {
    final db = await database;
    final contas = await db.query('contas_fixas', orderBy: 'dia_vencimento ASC');
    final pagamentos = await db.query(
      'pagamentos_contas',
      where: 'mes_ano = ?',
      whereArgs: [mesAno],
    );

    final idsPagos = pagamentos.map((p) => p['conta_id'] as int).toSet();

    return contas.map((c) {
      final pago = idsPagos.contains(c['id']);
      return ContaFixa.fromMap(c, pagaNoMes: pago);
    }).toList();
  }

  // Marca a conta como paga no mês E já lança a saída automaticamente
  Future<void> confirmarPagamentoConta(ContaFixa conta, String mesAno, String dataHoje) async {
    final db = await database;
    await db.insert('pagamentos_contas', {
      'conta_id': conta.id,
      'mes_ano': mesAno,
      'data_pagamento': dataHoje,
    });

    await inserirTransacao(Transacao(
      titulo: 'Conta: ${conta.nome}',
      valor: conta.valor,
      tipo: 'saida',
      categoria: 'Contas Fixas',
      formaPagamento: 'Dinheiro/Pix',
      data: dataHoje,
    ));
  }

  Future<int> excluirContaFixa(int id) async {
    final db = await database;
    await db.delete('pagamentos_contas', where: 'conta_id = ?', whereArgs: [id]);
    return await db.delete('contas_fixas', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== METAS ====================

  Future<int> inserirMeta(Meta m) async {
    final db = await database;
    return await db.insert('metas', m.toMap());
  }

  Future<List<Meta>> listarMetas() async {
    final db = await database;
    final maps = await db.query('metas', orderBy: 'id DESC');
    return maps.map((m) => Meta.fromMap(m)).toList();
  }

  Future<void> adicionarValorMeta(int id, double valorAdicional) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE metas SET valor_atual = valor_atual + ? WHERE id = ?',
      [valorAdicional, id],
    );
  }

  Future<int> excluirMeta(int id) async {
    final db = await database;
    return await db.delete('metas', where: 'id = ?', whereArgs: [id]);
  }
}