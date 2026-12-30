import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/conta_fixa.dart';
import '../utils/formatadores.dart';

class ContasScreen extends StatefulWidget {
  const ContasScreen({super.key});

  @override
  State<ContasScreen> createState() => _ContasScreenState();
}

class _ContasScreenState extends State<ContasScreen> {
  final DbHelper _db = DbHelper();
  List<ContaFixa> _contas = [];
  bool _carregando = true;

  String get _mesAnoAtual => DateFormat('yyyy-MM').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  int _ultimoDiaDoMes(int ano, int mes) {
    return DateTime(ano, mes + 1, 0).day;
  }

  int _diaVencimentoNoMes(ContaFixa c, DateTime ref) {
    final ultimo = _ultimoDiaDoMes(ref.year, ref.month);
    return c.diaVencimento > ultimo ? ultimo : c.diaVencimento;
  }

  int _diferencaMeses(String inicio, String atual) {
    try {
      final p1 = inicio.split('-').map(int.parse).toList();
      final p2 = atual.split('-').map(int.parse).toList();
      return (p2[0] - p1[0]) * 12 + (p2[1] - p1[1]);
    } catch (_) {
      return 0;
    }
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final todas = await _db.listarContasFixasDoMes(_mesAnoAtual);

    // Filtra contas únicas já pagas e parceladas já encerradas
    final filtradas = todas.where((c) {
      if (c.tipo == 'unica' && c.pagaNoMes) return false;
      if (c.tipo == 'parcelada' && c.parcelas != null) {
        final diff = _diferencaMeses(c.inicio, _mesAnoAtual);
        if (diff >= c.parcelas!) return false;
      }
      return true;
    }).toList();

    setState(() {
      _contas = filtradas;
      _carregando = false;
    });
  }

  void _abrirFormulario({ContaFixa? existente}) {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final valorCtrl = TextEditingController(
      text: existente != null && existente.valor > 0
          ? existente.valor.toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );
    final diaCtrl = TextEditingController(
      text: existente != null ? existente.diaVencimento.toString() : '',
    );
    final parcelasCtrl = TextEditingController(
      text: existente?.parcelas?.toString() ?? '',
    );
    String tipo = existente?.tipo ?? 'fixa';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existente == null ? 'Nova Conta' : 'Editar Conta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: tipo,
                  decoration: const InputDecoration(labelText: 'Como se repete?'),
                  items: const [
                    DropdownMenuItem(value: 'fixa', child: Text('Todo mês, mesmo valor')),
                    DropdownMenuItem(value: 'variavel', child: Text('Todo mês, valor muda')),
                    DropdownMenuItem(value: 'parcelada', child: Text('Parcelada')),
                    DropdownMenuItem(value: 'unica', child: Text('Não se repete')),
                  ],
                  onChanged: (v) => setDialogState(() => tipo = v!),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(labelText: 'Nome (ex: Luz, Internet)'),
                ),
                if (tipo != 'variavel')
                  TextField(
                    controller: valorCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: tipo == 'parcelada' ? 'Valor da parcela (R\$)' : 'Valor (R\$)',
                    ),
                  ),
                TextField(
                  controller: diaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Dia do vencimento (1 a 31)'),
                ),
                if (tipo == 'parcelada')
                  TextField(
                    controller: parcelasCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Total de parcelas'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                final dia = int.tryParse(diaCtrl.text.trim());
                double valor = 0;
                if (tipo != 'variavel') {
                  final v = Formatadores.lerValor(valorCtrl.text);
                  if (v == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Informe um valor válido.')),
                    );
                    return;
                  }
                  valor = v;
                }

                int? totalParcelas;
                if (tipo == 'parcelada') {
                  totalParcelas = int.tryParse(parcelasCtrl.text.trim());
                  if (totalParcelas == null || totalParcelas < 1) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Informe o total de parcelas.')),
                    );
                    return;
                  }
                }

                if (nomeCtrl.text.trim().isEmpty || dia == null || dia < 1 || dia > 31) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Preencha nome e dia entre 1 e 31.')),
                  );
                  return;
                }

                final conta = ContaFixa(
                  id: existente?.id,
                  nome: nomeCtrl.text.trim(),
                  valor: valor,
                  diaVencimento: dia,
                  tipo: tipo,
                  inicio: existente?.inicio ?? _mesAnoAtual,
                  parcelas: totalParcelas,
                );

                if (existente == null) {
                  await _db.inserirContaFixa(conta);
                } else {
                  await _db.atualizarContaFixa(conta);
                }

                if (ctx.mounted) Navigator.pop(ctx);
                _carregar();
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _informarValorMes(ContaFixa c) async {
    final valorCtrl = TextEditingController(
      text: c.valorDoMes != null ? c.valorDoMes!.toStringAsFixed(2).replaceAll('.', ',') : '',
    );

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
              _carregar();
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirPagarConta(ContaFixa c) async {
    final valorInicial = c.tipo == 'variavel' ? (c.valorDoMes ?? 0) : c.valor;
    final valorCtrl = TextEditingController(
      text: valorInicial > 0 ? valorInicial.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    String formaPagamento = 'Pix';
    final formas = ['Pix', 'Dinheiro', 'Cartão'];
    bool salvando = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Pagar "${c.nome}"'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: valorCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor pago (R\$)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: formaPagamento,
                decoration: const InputDecoration(labelText: 'Forma de Pagamento'),
                items: formas.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                onChanged: (v) => setDialogState(() => formaPagamento = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              onPressed: salvando
                  ? null
                  : () async {
                      final valorPago = Formatadores.lerValor(valorCtrl.text);
                      if (valorPago == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Informe um valor válido.')),
                        );
                        return;
                      }

                      setDialogState(() => salvando = true);
                      final hoje = DateFormat('yyyy-MM-dd').format(DateTime.now());
                      await _db.confirmarPagamentoConta(
                        c,
                        _mesAnoAtual,
                        hoje,
                        valorPago: valorPago,
                        formaPagamento: formaPagamento,
                      );

                      if (ctx.mounted) Navigator.pop(ctx);
                      _carregar();
                    },
              child: Text(salvando ? 'Salvando...' : 'Confirmar Pagamento'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmarExclusao(ContaFixa c) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar conta?'),
        content: Text('Deseja apagar "${c.nome}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await _db.excluirContaFixa(c.id!);
      _carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final agora = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Contas do Mês')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _contas.isEmpty
              ? const Center(
                  child: Text(
                    'Nenhuma conta cadastrada.\nToque no + para adicionar.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _contas.length,
                  itemBuilder: (ctx, i) {
                    final c = _contas[i];
                    final diaVenc = _diaVencimentoNoMes(c, agora);
                    final atrasada = !c.pagaNoMes && diaVenc < agora.day;
                    final semValorVariavel = c.tipo == 'variavel' && c.valorDoMes == null && !c.pagaNoMes;

                    String infoParcela = '';
                    if (c.tipo == 'parcelada' && c.parcelas != null) {
                      final atual = (_diferencaMeses(c.inicio, _mesAnoAtual) + 1).clamp(1, c.parcelas!);
                      infoParcela = ' • Parcela $atual de ${c.parcelas}';
                    }

                    final valorExibido = c.tipo == 'variavel'
                        ? (c.valorDoMes != null ? Formatadores.moeda(c.valorDoMes!) : 'Valor não informado')
                        : Formatadores.moeda(c.valor);

                    return Card(
                      color: c.pagaNoMes
                          ? Colors.green.shade50
                          : (atrasada ? Colors.red.shade50 : null),
                      child: ListTile(
                        onTap: () => _abrirFormulario(existente: c),
                        leading: Icon(
                          c.pagaNoMes
                              ? Icons.check_circle
                              : (atrasada ? Icons.error : Icons.schedule),
                          color: c.pagaNoMes
                              ? Colors.green
                              : (atrasada ? Colors.red : Colors.orange),
                          size: 32,
                        ),
                        title: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          'Vence dia $diaVenc${atrasada ? ' (ATRASADA)' : ''}$infoParcela • $valorExibido',
                          style: TextStyle(color: atrasada ? Colors.red : null),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (semValorVariavel)
                              OutlinedButton(
                                onPressed: () => _informarValorMes(c),
                                child: const Text('Informar valor'),
                              )
                            else if (!c.pagaNoMes)
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _abrirPagarConta(c),
                                child: const Text('Pagar'),
                              )
                            else
                              TextButton(
                                onPressed: () async {
                                  await _db.desfazerPagamentoConta(c.id!, _mesAnoAtual);
                                  _carregar();
                                },
                                child: const Text('Desfazer', style: TextStyle(color: Colors.green)),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.grey),
                              onPressed: () => _confirmarExclusao(c),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.add),
        label: const Text('Nova Conta'),
      ),
    );
  }
}