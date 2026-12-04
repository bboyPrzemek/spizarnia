import 'package:flutter/material.dart';
import '../../domain/models/stock_status.dart';

@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.green,
    required this.yellow,
    required this.red,
  });

  final Color green;
  final Color yellow;
  final Color red;

  Color of(StockStatus s) => switch (s) {
        StockStatus.green => green,
        StockStatus.yellow => yellow,
        StockStatus.red => red,
      };

  static const light = StatusColors(
    green: Color(0xFF2E7D32),
    yellow: Color(0xFFF9A825),
    red: Color(0xFFC62828),
  );

  static const dark = StatusColors(
    green: Color(0xFF81C784),
    yellow: Color(0xFFFFD54F),
    red: Color(0xFFE57373),
  );

  @override
  StatusColors copyWith({Color? green, Color? yellow, Color? red}) =>
      StatusColors(
        green: green ?? this.green,
        yellow: yellow ?? this.yellow,
        red: red ?? this.red,
      );

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    return StatusColors(
      green: Color.lerp(green, other.green, t)!,
      yellow: Color.lerp(yellow, other.yellow, t)!,
      red: Color.lerp(red, other.red, t)!,
    );
  }
}
