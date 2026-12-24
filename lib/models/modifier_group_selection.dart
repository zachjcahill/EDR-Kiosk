import 'dart:convert';

import 'modifier_group.dart';

/// Reads the structured groups stored with a menu item.
List<ModifierGroup> decodeModifierGroups(String source) {
  final decoded = jsonDecode(source) as List;
  return decoded
      .map(
        (raw) => ModifierGroup.fromJson(Map<String, dynamic>.from(raw as Map)),
      )
      .toList();
}

/// Starts a new item with its configured defaults.
///
/// When editing an existing ticket item, use its actual selections instead.
/// Never reapply defaults while editing.
List<String> initialModifierSelections(
  List<ModifierGroup> groups, {
  List<String>? existingSelections,
}) {
  if (existingSelections != null) {
    return List<String>.of(existingSelections);
  }

  return [
    for (final group in groups)
      for (final choice in group.defaults) '${group.name}: $choice',
  ];
}

/// Extracts one group's selected choices from the existing ticket format.
List<String> choicesForGroup(ModifierGroup group, List<String> selected) {
  final prefix = '${group.name}: ';

  return [
    for (final value in selected)
      if (value.startsWith(prefix)) value.substring(prefix.length),
  ];
}

/// Every structured group must meet its own selection limits.
bool modifierGroupsSatisfied(
  List<ModifierGroup> groups,
  List<String> selected,
) {
  return groups.every(
    (group) => group.isValidSelection(choicesForGroup(group, selected)),
  );
}

/// Changes one choice without disturbing unrelated groups or legacy modifiers.
///
/// A single-choice group replaces its previous selection.
/// Multi-choice groups reject additions beyond their maximum.
List<String> toggleGroupChoice({
  required ModifierGroup group,
  required List<String> selected,
  required String choice,
  required bool enabled,
}) {
  if (!group.options.contains(choice)) {
    throw ArgumentError('Unknown choice for ${group.name}: $choice');
  }

  final prefix = '${group.name}: ';
  final current = choicesForGroup(group, selected);
  final otherModifiers = selected
      .where((value) => !value.startsWith(prefix))
      .toList();

  if (enabled) {
    if (group.maxSelections == 1) {
      current
        ..clear()
        ..add(choice);
    } else if (!current.contains(choice)) {
      if (group.maxSelections != null &&
          current.length >= group.maxSelections!) {
        return List<String>.of(selected);
      }
      current.add(choice);
    }
  } else {
    current.remove(choice);
  }

  return [
    ...otherModifiers,
    for (final value in current) '${group.name}: $value',
  ];
}
