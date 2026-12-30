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
      version: 2,
      onCreate: (db, version) async {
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

        await db.execute('''
          CREATE TABLE contas_fixas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL,
            valor REAL NOT NULL,
            dia_vencimento INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE pagamentos_contas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            conta_id INTEGER NOT NULL,
            mes_ano TEXT NOT NULL,
            data_pagamento TEXT NOT NULL,
            transacao_id INTEGER,
            UNIQUE(conta_id, mes_ano)
          )
        ''');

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
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE pagamentos_contas ADD COLUMN transacao_id INTEGER',
          );
        }
      },
    );
  }

  // ==================== TRANSAÇÕES ====================

  Future<int> inserirTransacao(Transacao t) async {
    final db = await database;
    return await db.insert('transacoes', t.toMap());
  }

  Future<int> atualizarTransacao(Transacao t) async {
    final db = await database;
    return await db.update(
      'transacoes',
      t.toMap(),
      where: 'id = ?',
      whereArgs: [t.id],
    );
  }

  Future<List<Transacao>> listarTransacoes() async {
    final db = await database;
    final maps = await db.query('transacoes', orderBy: 'data DESC, id DESC');
    return maps.map((m) => Transacao.fromMap(m)).toList();
  }

  Future<int> excluirTransacao(int id) async {
    final db = await database;
    // Se essa saída veio de uma conta fixa, desmarca o pagamento dela
    await db.delete(
      'pagamentos_contas',
      where: 'transacao_id = ?',
      whereArgs: [id],
    );
    return await db.delete('transacoes', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== CONTAS FIXAS ====================

  Future<int> inserirContaFixa(ContaFixa c) async {
    final db = await database;
    return await db.insert('contas_fixas', c.toMap());
  }

  Future<int> atualizarContaFixa(ContaFixa c) async {
    final db = await database;
    return await db.update(
      'contas_fixas',
      c.toMap(),
      where: 'id = ?',
      whereArgs: [c.id],
    );
  }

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

  Future<void> confirmarPagamentoConta(
    ContaFixa conta,
    String mesAno,
    String dataHoje, {
    double? valorPago,
    String formaPagamento = 'Pix',
  }) async {
    final db = await database;

    // Impede pagamento duplicado no mesmo mês
    final jaPago = await db.query(
      'pagamentos_contas',
      where: 'conta_id = ? AND mes_ano = ?',
      whereArgs: [conta.id, mesAno],
    );
    if (jaPago.isNotEmpty) return;

    final valorFinal = valorPago ?? conta.valor;

    final transacaoId = await inserirTransacao(Transacao(
      titulo: 'Conta: ${conta.nome}',
      valor: valorFinal,
      tipo: 'saida',
      categoria: 'Contas Fixas',
      formaPagamento: formaPagamento,
      data: dataHoje,
    ));

    await db.insert('pagamentos_contas', {
      'conta_id': conta.id,
      'mes_ano': mesAno,
      'data_pagamento': dataHoje,
      'transacao_id': transacaoId,
    });
  }

  Future<void> desfazerPagamentoConta(int contaId, String mesAno) async {
    final db = await database;
    final pagamentos = await db.query(
      'pagamentos_contas',
      where: 'conta_id = ? AND mes_ano = ?',
      whereArgs: [contaId, mesAno],
    );

    for (var p in pagamentos) {
      final transacaoId = p['transacao_id'] as int?;
      if (transacaoId != null) {
        await db.delete('transacoes', where: 'id = ?', whereArgs: [transacaoId]);
      }
    }

    await db.delete(
      'pagamentos_contas',
      where: 'conta_id = ? AND mes_ano = ?',
      whereArgs: [contaId, mesAno],
    );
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

  /// Aceita valor positivo (guardar) ou negativo (retirar), sem deixar ficar menor que 0
  Future<void> movimentarValorMeta(int id, double valor) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE metas SET valor_atual = MAX(0, valor_atual + ?) WHERE id = ?',
      [valor, id],
    );
  }

  Future<double> totalGuardadoEmMetas() async {
    final db = await database;
    final res = await db.rawQuery('SELECT SUM(valor_atual) as total FROM metas');
    final total = res.first['total'];
    if (total == null) return 0.0;
    return (total as num).toDouble();
  }

  Future<int> excluirMeta(int id) async {
    final db = await database;
    return await db.delete('metas', where: 'id = ?', whereArgs: [id]);
  }
}