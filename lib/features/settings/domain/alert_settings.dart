class AlertSettings {
  const AlertSettings({
    this.destinationRadiusMeters = 500,
    this.deviationThresholdMeters = 150,
    this.consecutiveDeviationReadings = 3,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
  });

  final int destinationRadiusMeters;
  final int deviationThresholdMeters;
  final int consecutiveDeviationReadings;
  final bool soundEnabled;
  final bool vibrationEnabled;

  factory AlertSettings.fromMap(Map<String, dynamic> data) {
    final destinationRadius = data['destinationRadiusMeters'];
    final deviationThreshold = data['deviationThresholdMeters'];
    final consecutiveReadings = data['consecutiveDeviationReadings'];
    final sound = data['soundEnabled'];
    final vibration = data['vibrationEnabled'];
    if (destinationRadius is! num ||
        deviationThreshold is! num ||
        consecutiveReadings is! num ||
        sound is! bool ||
        vibration is! bool) {
      throw const FormatException('Alert settings are invalid.');
    }

    return AlertSettings(
      destinationRadiusMeters: destinationRadius.round(),
      deviationThresholdMeters: deviationThreshold.round(),
      consecutiveDeviationReadings: consecutiveReadings.round(),
      soundEnabled: sound,
      vibrationEnabled: vibration,
    );
  }

  Map<String, Object> toMap() => {
    'destinationRadiusMeters': destinationRadiusMeters,
    'deviationThresholdMeters': deviationThresholdMeters,
    'consecutiveDeviationReadings': consecutiveDeviationReadings,
    'soundEnabled': soundEnabled,
    'vibrationEnabled': vibrationEnabled,
  };
}
