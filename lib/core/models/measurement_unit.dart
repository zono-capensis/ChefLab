/// Preferred unit system for displaying ingredient quantities and step temperatures.
enum MeasurementUnit {
  cups,
  metric,
  imperial;

  String get label => switch (this) {
    MeasurementUnit.cups => 'Tazas y cdas',
    MeasurementUnit.metric => 'Gramos y ml (°C)',
    MeasurementUnit.imperial => 'Imperial (oz / °F)',
  };

  String get shortLabel => switch (this) {
    MeasurementUnit.cups => 'Tazas',
    MeasurementUnit.metric => 'g / ml',
    MeasurementUnit.imperial => 'oz / °F',
  };
}
