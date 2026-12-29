import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/meta.dart';

class MetasScreen extends StatefulWidget {
  const MetasScreen({super.key});

  @override
  State<MetasScreen> createState() => _MetasScreenState();
}

class _MetasScreenState extends State<MetasScreen> {
  final DbHelper _db = DbHelper();
  final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  List<Meta> _metas = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final dados = await _db.listarMetas();
    setState(() {
      _metas = dados;
      _carregando = false;
    });
  }

  void _abrirNovaMeta() {
    final nomeCtrl = TextEditingController();
    final objetivoCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova Meta / Poupança'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nomeCtrl,
              decoration: const InputDecoration(labelText: 'Nome da Meta (ex: Reserva)'),
            ),
            TextField(
              controller: objetivoCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Valor Objetivo (R\$)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final objetivo = double.tryParse(objetivoCtrl.text.replaceAll(',', '.')) ?? 0;
              if (nomeCtrl.text.trim().isEmpty || objetivo <= 0) return;

              await _db.inserirMeta(Meta(
                nome: nomeCtrl.text.trim(),
                valorObjetivo: objetivo,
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

  void _abrirGuardarValor(Meta meta) {
    final valorCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Guardar em "${meta.nome}"'),
        content: TextField(
          controller: valorCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Quanto deseja guardar? (R\$)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final valor = double.tryParse(valorCtrl.text.replaceAll(',', '.')) ?? 0;
              if (valor <= 0) return;

              await _db.adicionarValorMeta(meta.id!, valor);
              if (ctx.mounted) Navigator.pop(ctx);
              _carregar();
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Metas e Poupança')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _metas.isEmpty
              ? const Center(
                  child: Text(
                    'Nenhuma meta criada ainda.\nToque no + para começar.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _metas.length,
                  itemBuilder: (ctx, i) {
                    final m = _metas[i];
                    final progresso = (m.valorAtual / m.valorObjetivo).clamp(0.0, 1.0);
                    final concluida = m.valorAtual >= m.valorObjetivo;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  m.nome,
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.grey),
                                  onPressed: () async {
                                    await _db.excluirMeta(m.id!);
                                    _carregar();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_moeda.format(m.valorAtual)} de ${_moeda.format(m.valorObjetivo)}',
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: progresso,
                              minHeight: 10,
                              borderRadius: BorderRadius.circular(5),
                              color: concluida ? Colors.green : Colors.teal,
                              backgroundColor: Colors.grey.shade200,
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ElevatedButton.icon(
                                onPressed: () => _abrirGuardarValor(m),
                                icon: const Icon(Icons.add),
                                label: const Text('Guardar'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirNovaMeta,
        icon: const Icon(Icons.add),
        label: const Text('Nova Meta'),
      ),
    );
  }
}