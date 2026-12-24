import 'package:flutter/material.dart';

import '../../../models/modifier_group.dart';
import '../../../models/modifier_group_selection.dart';

class ModifierGroupChoices extends StatelessWidget {
  const ModifierGroupChoices({
    super.key,
    required this.groups,
    required this.selected,
    required this.onChanged,
  });

  final List<ModifierGroup> groups;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in groups) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  group.name.toUpperCase(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                group.isRequired ? 'REQUIRED' : 'OPTIONAL',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: group.isRequired
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            group.maxSelections == 1
                ? 'Choose up to one'
                : group.maxSelections == null
                ? 'Choose as many as you like'
                : 'Choose up to ${group.maxSelections}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (group.minSelections > 1)
            Text(
              'At least ${group.minSelections} selections required',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in group.options)
                FilterChip(
                  label: Text(option),
                  selected: choicesForGroup(group, selected).contains(option),
                  onSelected: (enabled) {
                    onChanged(
                      toggleGroupChoice(
                        group: group,
                        selected: selected,
                        choice: option,
                        enabled: enabled,
                      ),
                    );
                  },
                ),
            ],
          ),
          if (!group.isValidSelection(choicesForGroup(group, selected)))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Complete this selection to continue.',
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
