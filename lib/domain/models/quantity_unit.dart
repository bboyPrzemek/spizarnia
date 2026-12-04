enum QuantityUnit {
  pcs('szt.', 1),
  g('g', 50),
  kg('kg', 0.1),
  ml('ml', 50),
  l('l', 0.1),
  pack('opak.', 1),
  roll('rolki', 1);

  const QuantityUnit(this.label, this.defaultStep);
  final String label;

  /// Domyślny krok suwaka dla danej jednostki.
  final double defaultStep;
}
