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

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final dados = await _db.listarContasFixasDoMes(_mesAnoAtual);
    setState(() {
      _contas = dados;
      _carregando = false;
    });
  }

  void _abrirFormulario({ContaFixa? existente}) {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final valorCtrl = TextEditingController(
      text: existente != null ? existente.valor.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    final diaCtrl = TextEditingController(
      text: existente != null ? existente.diaVencimento.toString() : '',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existente == null ? 'Nova Conta Fixa' : 'Editar Conta Fixa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nomeCtrl,
              decoration: const InputDecoration(labelText: 'Nome (ex: Luz, Água)'),
            ),
            TextField(
              controller: valorCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Valor (R\$)'),
            ),
            TextField(
              controller: diaCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Dia do vencimento (1 a 31)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final valor = Formatadores.lerValor(valorCtrl.text);
              final dia = int.tryParse(diaCtrl.text.trim());
              if (nomeCtrl.text.trim().isEmpty || valor == null || dia == null || dia < 1 || dia > 31) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Preencha nome, valor válido e dia entre 1 e 31.')),
                );
                return;
              }

              final conta = ContaFixa(
                id: existente?.id,
                nome: nomeCtrl.text.trim(),
                valor: valor,
                diaVencimento: dia,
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
    );
  }

  Future<void> _abrirPagarConta(ContaFixa c) async {
    final valorCtrl = TextEditingController(
      text: c.valor.toStringAsFixed(2).replaceAll('.', ','),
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
        title: const Text('Apagar conta fixa?'),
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
    final diaHoje = DateTime.now().day;

    return Scaffold(
      appBar: AppBar(title: const Text('Contas Fixas do Mês')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _contas.isEmpty
              ? const Center(
                  child: Text(
                    'Nenhuma conta fixa cadastrada.\nToque no + para adicionar.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _contas.length,
                  itemBuilder: (ctx, i) {
                    final c = _contas[i];
                    final atrasada = !c.pagaNoMes && c.diaVencimento < diaHoje;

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
                        title: Text(
                          c.nome,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Vence dia ${c.diaVencimento}${atrasada ? ' (ATRASADA)' : ''} • ${Formatadores.moeda(c.valor)}',
                          style: TextStyle(color: atrasada ? Colors.red : null),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!c.pagaNoMes)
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