import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/meta.dart';
import '../utils/formatadores.dart';

class MetasScreen extends StatefulWidget {
  const MetasScreen({super.key});

  @override
  State<MetasScreen> createState() => _MetasScreenState();
}

class _MetasScreenState extends State<MetasScreen> {
  final DbHelper _db = DbHelper();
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
              final objetivo = Formatadores.lerValor(objetivoCtrl.text);
              if (nomeCtrl.text.trim().isEmpty || objetivo == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Preencha o nome e um valor objetivo válido.')),
                );
                return;
              }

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

  void _abrirMovimentarValor(Meta meta, {required bool isGuardar}) {
    final valorCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${isGuardar ? 'Guardar em' : 'Retirar de'} "${meta.nome}"'),
        content: TextField(
          controller: valorCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: isGuardar ? 'Quanto deseja guardar? (R\$)' : 'Quanto deseja retirar? (R\$)',
          ),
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

              await _db.movimentarValorMeta(meta.id!, isGuardar ? valor : -valor);
              if (ctx.mounted) Navigator.pop(ctx);
              _carregar();
            },
            child: Text(isGuardar ? 'Guardar' : 'Retirar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarExclusao(Meta m) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar meta?'),
        content: Text('Deseja apagar "${m.nome}"?'),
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
      await _db.excluirMeta(m.id!);
      _carregar();
    }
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
                              children: [
                                Expanded(
                                  child: Text(
                                    m.nome,
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.grey),
                                  onPressed: () => _confirmarExclusao(m),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${Formatadores.moeda(m.valorAtual)} de ${Formatadores.moeda(m.valorObjetivo)}',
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (m.valorAtual > 0)
                                  TextButton.icon(
                                    onPressed: () => _abrirMovimentarValor(m, isGuardar: false),
                                    icon: const Icon(Icons.remove),
                                    label: const Text('Retirar'),
                                  ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _abrirMovimentarValor(m, isGuardar: true),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Guardar'),
                                ),
                              ],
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