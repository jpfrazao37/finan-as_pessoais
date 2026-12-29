import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/conta_fixa.dart';

class ContasScreen extends StatefulWidget {
  const ContasScreen({super.key});

  @override
  State<ContasScreen> createState() => _ContasScreenState();
}

class _ContasScreenState extends State<ContasScreen> {
  final DbHelper _db = DbHelper();
  final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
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

  void _abrirFormulario() {
    final nomeCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    final diaCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova Conta Fixa'),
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
              final valor = double.tryParse(valorCtrl.text.replaceAll(',', '.')) ?? 0;
              final dia = int.tryParse(diaCtrl.text) ?? 1;
              if (nomeCtrl.text.trim().isEmpty || valor <= 0) return;

              await _db.inserirContaFixa(ContaFixa(
                nome: nomeCtrl.text.trim(),
                valor: valor,
                diaVencimento: dia.clamp(1, 31),
              ));

              if (ctx.mounted) Navigator.pop(ctx);
              _carregar();
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    return Card(
                      color: c.pagaNoMes ? Colors.green.shade50 : null,
                      child: ListTile(
                        leading: Icon(
                          c.pagaNoMes ? Icons.check_circle : Icons.schedule,
                          color: c.pagaNoMes ? Colors.green : Colors.orange,
                          size: 32,
                        ),
                        title: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Vence dia ${c.diaVencimento} • ${_moeda.format(c.valor)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!c.pagaNoMes)
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () async {
                                  final hoje = DateFormat('yyyy-MM-dd').format(DateTime.now());
                                  await _db.confirmarPagamentoConta(c, _mesAnoAtual, hoje);
                                  _carregar();
                                },
                                child: const Text('Pagar'),
                              )
                            else
                              const Text(
                                'Paga',
                                style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.grey),
                              onPressed: () async {
                                await _db.excluirContaFixa(c.id!);
                                _carregar();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirFormulario,
        icon: const Icon(Icons.add),
        label: const Text('Nova Conta'),
      ),
    );
  }
}