/// Linear scaling configuration per row: `display = (raw * factor) + offset`.
class ScalingConfig {
  const ScalingConfig({
    this.enabled = false,
    this.factor = 1.0,
    this.offset = 0.0,
    this.decimalPlaces = 2,
    this.unit = '',
  });

  final bool enabled;
  final double factor;
  final double offset;
  final int decimalPlaces;
  final String unit;

  double apply(num raw) {
    if (!enabled) return raw.toDouble();
    return (raw.toDouble() * factor) + offset;
  }

  double invert(double displayValue) {
    if (!enabled || factor == 0) return displayValue;
    return (displayValue - offset) / factor;
  }

  String formatScaled(double value) {
    final formatted = value.toStringAsFixed(decimalPlaces.clamp(0, 8));
    return unit.trim().isEmpty ? formatted : '$formatted ${unit.trim()}';
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'factor': factor,
        'offset': offset,
        'decimalPlaces': decimalPlaces,
        'unit': unit,
      };

  factory ScalingConfig.fromJson(Map<String, dynamic> json) => ScalingConfig(
        enabled: (json['enabled'] as bool?) ?? false,
        factor: (json['factor'] as num?)?.toDouble() ?? 1.0,
        offset: (json['offset'] as num?)?.toDouble() ?? 0.0,
        decimalPlaces: (json['decimalPlaces'] as num?)?.toInt() ?? 2,
        unit: (json['unit'] as String?) ?? '',
      );

  ScalingConfig copyWith({
    bool? enabled,
    double? factor,
    double? offset,
    int? decimalPlaces,
    String? unit,
  }) =>
      ScalingConfig(
        enabled: enabled ?? this.enabled,
        factor: factor ?? this.factor,
        offset: offset ?? this.offset,
        decimalPlaces: decimalPlaces ?? this.decimalPlaces,
        unit: unit ?? this.unit,
      );
}
