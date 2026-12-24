/// A configurable group of choices attached to a menu item.
///
/// Minimum zero means the entire group is optional.
/// Maximum null means there is no upper selection limit.
class ModifierGroup {
  final String name;
  final List<String> options;
  final int minSelections;
  final int? maxSelections;
  final List<String> defaults;

  ModifierGroup({
    required this.name,
    required this.options,
    this.minSelections = 0,
    this.maxSelections,
    this.defaults = const [],
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError('Group name cannot be empty.');
    }
    if (options.isEmpty ||
        options.any((option) => option.trim().isEmpty) ||
        options.toSet().length != options.length) {
      throw ArgumentError('Options must be nonempty and unique.');
    }
    if (minSelections < 0 ||
        minSelections > options.length ||
        (maxSelections != null &&
            (maxSelections! < minSelections ||
                maxSelections! > options.length))) {
      throw ArgumentError('Invalid selection limits.');
    }
    if (defaults.toSet().length != defaults.length ||
        defaults.any((choice) => !options.contains(choice)) ||
        (maxSelections != null && defaults.length > maxSelections!)) {
      throw ArgumentError('Invalid default selections.');
    }
  }

  bool get isRequired => minSelections > 0;

  bool isValidSelection(List<String> selected) {
    if (selected.toSet().length != selected.length) return false;
    if (selected.any((choice) => !options.contains(choice))) return false;
    if (selected.length < minSelections) return false;
    if (maxSelections != null && selected.length > maxSelections!) {
      return false;
    }
    return true;
  }

  /// Produces readable strings for the existing KDS order format.
  List<String> kitchenModifiers(List<String> selected) {
    if (!isValidSelection(selected)) {
      throw ArgumentError('Invalid selection for $name.');
    }
    return selected.map((choice) => '$name: $choice').toList();
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'options': options,
    'minSelections': minSelections,
    'maxSelections': maxSelections,
    'defaults': defaults,
  };

  factory ModifierGroup.fromJson(Map<String, dynamic> json) {
    return ModifierGroup(
      name: json['name'] as String,
      options: List<String>.from(json['options'] as List),
      minSelections: (json['minSelections'] as num?)?.toInt() ?? 0,
      maxSelections: (json['maxSelections'] as num?)?.toInt(),
      defaults: List<String>.from(json['defaults'] as List? ?? []),
    );
  }
}
