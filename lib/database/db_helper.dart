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
      version: 4,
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
            dia_vencimento INTEGER NOT NULL,
            tipo TEXT NOT NULL DEFAULT 'fixa',
            inicio TEXT NOT NULL,
            parcelas INTEGER
          )
        ''');

        await db.execute('''
          CREATE TABLE valores_mes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            conta_id INTEGER NOT NULL,
            mes_ano TEXT NOT NULL,
            valor REAL NOT NULL,
            UNIQUE(conta_id, mes_ano)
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

        await db.execute('''
          CREATE TABLE movimentos_metas (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            meta_id INTEGER NOT NULL,
            valor REAL NOT NULL,
            data TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE pagamentos_contas ADD COLUMN transacao_id INTEGER',
          );
        }
        if (oldVersion < 3) {
          final mesAtual =
              '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
          await db.execute(
              "ALTER TABLE contas_fixas ADD COLUMN tipo TEXT NOT NULL DEFAULT 'fixa'");
          await db.execute(
              "ALTER TABLE contas_fixas ADD COLUMN inicio TEXT NOT NULL DEFAULT '$mesAtual'");
          await db.execute(
              'ALTER TABLE contas_fixas ADD COLUMN parcelas INTEGER');

          await db.execute('''
            CREATE TABLE IF NOT EXISTS valores_mes (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              conta_id INTEGER NOT NULL,
              mes_ano TEXT NOT NULL,
              valor REAL NOT NULL,
              UNIQUE(conta_id, mes_ano)
            )
          ''');

          await db.execute('''
            DELETE FROM pagamentos_contas
            WHERE id NOT IN (
              SELECT MIN(id) FROM pagamentos_contas GROUP BY conta_id, mes_ano
            )
          ''');
          await db.execute('''
            CREATE UNIQUE INDEX IF NOT EXISTS idx_pagamentos_conta_mes
            ON pagamentos_contas (conta_id, mes_ano)
          ''');
        }
        if (oldVersion < 4) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS movimentos_metas (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              meta_id INTEGER NOT NULL,
              valor REAL NOT NULL,
              data TEXT NOT NULL
            )
          ''');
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
    final valoresMes = await db.query(
      'valores_mes',
      where: 'mes_ano = ?',
      whereArgs: [mesAno],
    );

    final idsPagos = pagamentos.map((p) => p['conta_id'] as int).toSet();
    final mapValores = {
      for (var v in valoresMes) v['conta_id'] as int: (v['valor'] as num).toDouble(),
    };

    return contas.map((c) {
      final id = c['id'] as int;
      return ContaFixa.fromMap(
        c,
        pagaNoMes: idsPagos.contains(id),
        valorDoMes: mapValores[id],
      );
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

    await db.transaction((txn) async {
      final jaPago = await txn.query(
        'pagamentos_contas',
        where: 'conta_id = ? AND mes_ano = ?',
        whereArgs: [conta.id, mesAno],
      );
      if (jaPago.isNotEmpty) return;

      final valorFinal = valorPago ?? conta.valor;

      final transacaoId = await txn.insert(
        'transacoes',
        Transacao(
          titulo: 'Conta: ${conta.nome}',
          valor: valorFinal,
          tipo: 'saida',
          categoria: 'Contas Fixas',
          formaPagamento: formaPagamento,
          data: dataHoje,
        ).toMap(),
      );

      await txn.insert('pagamentos_contas', {
        'conta_id': conta.id,
        'mes_ano': mesAno,
        'data_pagamento': dataHoje,
        'transacao_id': transacaoId,
      });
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

  Future<void> salvarValorMes(int contaId, String mesAno, double valor) async {
    final db = await database;
    await db.insert(
      'valores_mes',
      {'conta_id': contaId, 'mes_ano': mesAno, 'valor': valor},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==================== METAS ====================

  Future<int> inserirMeta(Meta m) async {
    final db = await database;
    return await db.insert('metas', m.toMap());
  }

  Future<int> atualizarMeta(Meta m) async {
    final db = await database;
    return await db.update(
      'metas',
      m.toMap(),
      where: 'id = ?',
      whereArgs: [m.id],
    );
  }

  Future<List<Meta>> listarMetas() async {
    final db = await database;
    final maps = await db.query('metas', orderBy: 'id DESC');
    return maps.map((m) => Meta.fromMap(m)).toList();
  }

  Future<void> movimentarValorMeta(int id, double valor) async {
    final db = await database;
    final hoje =
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';

    await db.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE metas SET valor_atual = MAX(0, valor_atual + ?) WHERE id = ?',
        [valor, id],
      );
      await txn.insert('movimentos_metas', {
        'meta_id': id,
        'valor': valor,
        'data': hoje,
      });
    });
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