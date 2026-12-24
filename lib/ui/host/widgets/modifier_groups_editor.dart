import 'package:flutter/material.dart';

import '../../../models/modifier_group.dart';

/// Reusable management editor for one menu item's structured choices.
///
/// The parent owns [groups] and saves them with the menu item.
/// This widget never writes to the database itself.
class ModifierGroupsEditor extends StatelessWidget {
  const ModifierGroupsEditor({
    super.key,
    required this.groups,
    required this.onChanged,
  });

  final List<ModifierGroup> groups;
  final ValueChanged<List<ModifierGroup>> onChanged;

  void _replace(int index, ModifierGroup group) {
    final updated = List<ModifierGroup>.of(groups);
    updated[index] = group;
    onChanged(updated);
  }

  void _remove(int index) {
    final updated = List<ModifierGroup>.of(groups)..removeAt(index);
    onChanged(updated);
  }

  void _move(int index, int destination) {
    if (destination < 0 || destination >= groups.length) return;
    final updated = List<ModifierGroup>.of(groups);
    final group = updated.removeAt(index);
    updated.insert(destination, group);
    onChanged(updated);
  }

  Future<void> _openEditor(BuildContext context, {int? index}) async {
    final existing = index == null ? null : groups[index];

    var name = existing?.name ?? '';
    var options = existing?.options.join(', ') ?? '';
    var minimum = existing?.minSelections.toString() ?? '0';
    var maximum = existing?.maxSelections?.toString() ?? '1';
    var defaults = existing?.defaults.join(', ') ?? '';
    String? error;

    final result = await showDialog<ModifierGroup>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'ADD MODIFIER GROUP' : 'EDIT MODIFIER GROUP',
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(
                      labelText: 'Group name',
                      hintText: 'Side Choice',
                    ),
                    onChanged: (value) => name = value,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: options,
                    decoration: const InputDecoration(
                      labelText: 'Options (comma-separated)',
                      hintText: 'Fries, Onion Rings, Mixed Vegetables',
                    ),
                    maxLines: 2,
                    onChanged: (value) => options = value,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: minimum,
                    decoration: const InputDecoration(
                      labelText: 'Minimum selections',
                      helperText: '0 means optional',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (value) => minimum = value,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: maximum,
                    decoration: const InputDecoration(
                      labelText: 'Maximum selections',
                      helperText: 'Leave blank for no maximum',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (value) => maximum = value,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: defaults,
                    decoration: const InputDecoration(
                      labelText: 'Default choices (comma-separated)',
                      helperText: 'Leave blank for no defaults',
                    ),
                    onChanged: (value) => defaults = value,
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(dialogContext).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () {
                final parsedOptions = options
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();

                final parsedDefaults = defaults
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();

                final min = int.tryParse(minimum.trim());
                final max = maximum.trim().isEmpty
                    ? null
                    : int.tryParse(maximum.trim());

                if (min == null || (maximum.trim().isNotEmpty && max == null)) {
                  setDialogState(() {
                    error = 'Selection limits must be whole numbers.';
                  });
                  return;
                }

                try {
                  final group = ModifierGroup(
                    name: name.trim(),
                    options: parsedOptions,
                    minSelections: min,
                    maxSelections: max,
                    defaults: parsedDefaults,
                  );

                  Navigator.pop(dialogContext, group);
                } on ArgumentError catch (e) {
                  setDialogState(() => error = e.message.toString());
                }
              },
              child: const Text('SAVE GROUP'),
            ),
          ],
        ),
      ),
    );

    if (result == null || !context.mounted) return;

    if (index == null) {
      onChanged([...groups, result]);
    } else {
      _replace(index, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('MODIFIER GROUPS', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        const Text(
          'Configure choices such as sides, proteins, sauces, and toppings. '
          'A minimum of zero makes a group optional.',
        ),
        const SizedBox(height: 8),
        for (var index = 0; index < groups.length; index++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    groups[index].name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(groups[index].options.join(', ')),
                  Text(
                    'Choose ${groups[index].minSelections}–'
                    '${groups[index].maxSelections?.toString() ?? "any"}'
                    '  |  Default: '
                    '${groups[index].defaults.isEmpty ? "None" : groups[index].defaults.join(", ")}',
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: 'Move group up',
                        onPressed: index == 0
                            ? null
                            : () => _move(index, index - 1),
                        icon: const Icon(Icons.arrow_upward),
                      ),
                      IconButton(
                        tooltip: 'Move group down',
                        onPressed: index == groups.length - 1
                            ? null
                            : () => _move(index, index + 1),
                        icon: const Icon(Icons.arrow_downward),
                      ),
                      IconButton(
                        tooltip: 'Edit group',
                        onPressed: () => _openEditor(context, index: index),
                        icon: const Icon(Icons.edit),
                      ),
                      IconButton(
                        tooltip: 'Remove group',
                        onPressed: () => _remove(index),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _openEditor(context),
          icon: const Icon(Icons.add),
          label: const Text('ADD MODIFIER GROUP'),
        ),
      ],
    );
  }
}
