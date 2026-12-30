import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/conta_fixa.dart';
import '../models/transacao.dart';
import '../utils/formatadores.dart';

class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  final DbHelper _db = DbHelper();

  double _entradasMes = 0;
  double _saidasMes = 0;
  double _saldoTotal = 0;
  double _totalMetas = 0;
  double _contasPendentes = 0;
  int _qtdContasAtrasadas = 0;
  bool _temContasCadastradas = false;
  bool _totalContasIncompleto = false;
  List<ContaFixa> _contasDoMes = [];
  Map<String, double> _gastosPorCategoria = {};
  bool _carregando = true;

  String get _mesAnoAtual => DateFormat('yyyy-MM').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _carregarResumo();
  }

  Future<void> _carregarResumo() async {
    setState(() => _carregando = true);

    final agora = DateTime.now();
    final mesAno = _mesAnoAtual;

    final transacoes = await _db.listarTransacoes();
    final contas = await _db.listarContasFixasDoMes(mesAno);
    final totalMetas = await _db.totalGuardadoEmMetas();

    double entradasTotal = 0;
    double saidasTotal = 0;
    double entradasMes = 0;
    double saidasMes = 0;
    final Map<String, double> categorias = {};

    for (var t in transacoes) {
      if (t.tipo == 'entrada') {
        entradasTotal += t.valor;
        if (t.data.startsWith(mesAno)) entradasMes += t.valor;
      } else {
        saidasTotal += t.valor;
        if (t.data.startsWith(mesAno)) {
          saidasMes += t.valor;
          categorias[t.categoria] = (categorias[t.categoria] ?? 0) + t.valor;
        }
      }
    }

    final categoriasOrdenadas = Map.fromEntries(
      categorias.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );

    double pendentes = 0;
    int atrasadas = 0;
    bool incompleto = false;
    final List<ContaFixa> contasResumo = [];

    for (var c in contas) {
      if (c.tipo == 'unica' && c.pagaNoMes) continue;
      if (c.tipo != 'unica') {
        contasResumo.add(c);
      }

      if (!c.pagaNoMes) {
        if (c.tipo == 'variavel') {
          if (c.valorDoMes != null) {
            pendentes += c.valorDoMes!;
          } else {
            incompleto = true;
          }
        } else {
          pendentes += c.valor;
        }

        if (c.diaVencimento < agora.day) {
          atrasadas++;
        }
      }
    }

    setState(() {
      _entradasMes = entradasMes;
      _saidasMes = saidasMes;
      _saldoTotal = entradasTotal - saidasTotal;
      _totalMetas = totalMetas;
      _contasPendentes = pendentes;
      _qtdContasAtrasadas = atrasadas;
      _temContasCadastradas = contas.isNotEmpty;
      _totalContasIncompleto = incompleto;
      _contasDoMes = contasResumo;
      _gastosPorCategoria = categoriasOrdenadas;
      _carregando = false;
    });
  }

  double get _livreParaGastar => _saldoTotal - _totalMetas;

  Future<void> _informarValorMes(ContaFixa c) async {
    final valorCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Valor de "${c.nome}" neste mês'),
        content: TextField(
          controller: valorCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Valor (R\$)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final valor = Formatadores.lerValor(valorCtrl.text);
              if (valor == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe um valor válido.')),
                );
                return;
              }
              await _db.salvarValorMes(c.id!, _mesAnoAtual, valor);
              if (ctx.mounted) Navigator.pop(ctx);
              _carregarResumo();
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  Future<void> _atalhoRapido({
    required String tituloPadrao,
    required String tipo,
    required String categoria,
    bool pedirDescricao = false,
  }) async {
    final valorCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Lançar $tituloPadrao'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: valorCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Valor (R\$)',
                hintText: 'Ex: 50,00',
              ),
            ),
            if (pedirDescricao) ...[
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                decoration: InputDecoration(
                  labelText: 'Descrição (opcional)',
                  hintText: 'Ex: $tituloPadrao',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final valor = Formatadores.lerValor(valorCtrl.text);
              if (valor == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe um valor válido maior que zero.')),
                );
                return;
              }

              final tituloFinal = pedirDescricao && descCtrl.text.trim().isNotEmpty
                  ? descCtrl.text.trim()
                  : tituloPadrao;

              final hoje = DateFormat('yyyy-MM-dd').format(DateTime.now());
              await _db.inserirTransacao(Transacao(
                titulo: tituloFinal,
                valor: valor,
                tipo: tipo,
                categoria: categoria,
                formaPagamento: 'Dinheiro',
                data: hoje,
              ));

              if (ctx.mounted) Navigator.pop(ctx);
              _carregarResumo();
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diaHoje = DateTime.now().day;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resumo Financeiro'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregarResumo,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _carregarResumo,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: Colors.teal.shade700,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Livre para Gastar',
                            style: TextStyle(color: Colors.white70, fontSize: 16),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            Formatadores.moeda(_livreParaGastar),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Saldo total: ${Formatadores.moeda(_saldoTotal)}  •  Em metas: ${Formatadores.moeda(_totalMetas)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  const Text(
                    'Atalhos Rápidos',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _atalhoRapido(
                          tituloPadrao: 'Entrada',
                          tipo: 'entrada',
                          categoria: 'Trabalho',
                          pedirDescricao: true,
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Entrada'),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade600,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _atalhoRapido(
                          tituloPadrao: 'Saída',
                          tipo: 'saida',
                          categoria: 'Outros',
                          pedirDescricao: true,
                        ),
                        icon: const Icon(Icons.remove, size: 18),
                        label: const Text('Saída'),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepOrange.shade600,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _atalhoRapido(
                          tituloPadrao: 'Mercado',
                          tipo: 'saida',
                          categoria: 'Alimentação',
                        ),
                        icon: const Icon(Icons.shopping_cart, size: 18),
                        label: const Text('Mercado'),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade700,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _atalhoRapido(
                          tituloPadrao: 'Gasolina',
                          tipo: 'saida',
                          categoria: 'Transporte',
                        ),
                        icon: const Icon(Icons.local_gas_station, size: 18),
                        label: const Text('Gasolina'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: Card(
                          color: Colors.green.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Entradas (Mês)', style: TextStyle(color: Colors.green)),
                                const SizedBox(height: 6),
                                Text(
                                  Formatadores.moeda(_entradasMes),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Card(
                          color: Colors.red.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Saídas (Mês)', style: TextStyle(color: Colors.red)),
                                const SizedBox(height: 6),
                                Text(
                                  Formatadores.moeda(_saidasMes),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (_qtdContasAtrasadas > 0) ...[
                    Card(
                      color: Colors.red.shade100,
                      child: ListTile(
                        leading: const Icon(Icons.error, color: Colors.red, size: 34),
                        title: Text(
                          '$_qtdContasAtrasadas conta(s) atrasada(s)!',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                        ),
                        subtitle: const Text('Confira a aba Contas para regularizar.'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  _buildAvisoInteligente(),

                  if (_contasDoMes.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Contas do Mês',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    ..._contasDoMes.map((c) {
                      final atrasada = !c.pagaNoMes && c.diaVencimento < diaHoje;
                      final semValor = c.tipo == 'variavel' && c.valorDoMes == null && !c.pagaNoMes;
                      final valor = c.tipo == 'variavel'
                          ? (c.valorDoMes != null ? Formatadores.moeda(c.valorDoMes!) : 'Sem valor')
                          : Formatadores.moeda(c.valor);
                      final situacao = c.pagaNoMes ? 'Paga' : (atrasada ? 'Atrasada' : 'Pendente');

                      return Card(
                        child: ListTile(
                          leading: Icon(
                            c.pagaNoMes
                                ? Icons.check_circle
                                : (atrasada ? Icons.error : Icons.schedule),
                            color: c.pagaNoMes
                                ? Colors.green
                                : (atrasada ? Colors.red : Colors.orange),
                          ),
                          title: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Dia ${c.diaVencimento} • $situacao • $valor'),
                          trailing: semValor
                              ? OutlinedButton(
                                  onPressed: () => _informarValorMes(c),
                                  child: const Text('Informar valor'),
                                )
                              : null,
                        ),
                      );
                    }),
                  ],

                  if (_gastosPorCategoria.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Gastos por Categoria (Mês)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    ..._gastosPorCategoria.entries.map((e) {
                      final proporcao = _saidasMes > 0 ? (e.value / _saidasMes).clamp(0.0, 1.0) : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(e.key, style: const TextStyle(fontWeight: FontWeight.w500)),
                                Text(Formatadores.moeda(e.value), style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: proporcao,
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(4),
                              color: Colors.teal,
                              backgroundColor: Colors.grey.shade200,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildAvisoInteligente() {
    final sobraMes = _entradasMes - _saidasMes;
    final avisoIncompleto = _totalContasIncompleto
        ? '\n(Total incompleto: informe o valor das contas variáveis)'
        : '';

    if (_contasPendentes > 0 || _totalContasIncompleto) {
      if (_livreParaGastar >= _contasPendentes) {
        return Card(
          color: Colors.green.shade100,
          child: ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green, size: 36),
            title: const Text('Contas do mês cobertas!', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              'Você já tem dinheiro livre suficiente para pagar os ${Formatadores.moeda(_contasPendentes)} de contas pendentes.$avisoIncompleto',
            ),
          ),
        );
      } else {
        final falta = _contasPendentes - _livreParaGastar;
        return Card(
          color: Colors.orange.shade100,
          child: ListTile(
            leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 36),
            title: const Text('Atenção às contas fixas', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              'Faltam ${Formatadores.moeda(falta)} para cobrir os ${Formatadores.moeda(_contasPendentes)} de contas pendentes neste mês.$avisoIncompleto',
            ),
          ),
        );
      }
    } else if (_temContasCadastradas && sobraMes > 0 && _livreParaGastar > 0) {
      return Card(
        color: Colors.blue.shade50,
        child: ListTile(
          leading: const Icon(Icons.savings, color: Colors.blue, size: 36),
          title: const Text('Sobrou dinheiro este mês!', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(
            'Suas contas fixas estão pagas e você teve ${Formatadores.moeda(sobraMes)} de saldo positivo no mês. Que tal guardar uma parte nas Metas?',
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}