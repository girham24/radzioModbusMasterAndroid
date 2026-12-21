import 'package:flutter/material.dart';
import '../../services/workspace_store.dart';

/// Save / Load / Delete named local workspaces (connection profile + tabs + row aliases).
Future<void> showWorkspaceDialog({
  required BuildContext context,
  required Future<void> Function(String name) onSave,
  required Future<void> Function(String name) onLoad,
}) async {
  final nameCtrl = TextEditingController();
  var names = await WorkspaceStore.listNames();
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Workspace & Preset'),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Workspace Baru',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      await onSave(name);
                      final refreshed = await WorkspaceStore.listNames();
                      if (ctx.mounted) {
                        setState(() {
                          names = refreshed;
                          nameCtrl.clear();
                        });
                      }
                    },
                    child: const Text('Simpan'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (names.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Belum ada workspace tersimpan.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: names.length,
                    itemBuilder: (_, i) {
                      final name = names[i];
                      return ListTile(
                        dense: true,
                        title: Text(name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () async {
                                await onLoad(name);
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                              child: const Text('Muat'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () async {
                                await WorkspaceStore.deleteWorkspace(name);
                                final refreshed = await WorkspaceStore.listNames();
                                if (ctx.mounted) setState(() => names = refreshed);
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
        ],
      ),
    ),
  );
}
