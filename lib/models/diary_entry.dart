class DiaryEntry {
  final String id;
  final String imagePath;
  final String caption;
  final double latitude;
  final double longitude;
  final double altitude;
  final double accuracy;
  final DateTime timestamp;

  const DiaryEntry({
    required this.id,
    required this.imagePath,
    required this.caption,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.accuracy,
    required this.timestamp,
  });

  String get shortCoordinates => formatCoordinates(latitude, longitude, decimals: 4);

  String get formattedTime => formatDateTime(timestamp);

  Map<String, dynamic> toJson() => {
        'id': id,
        'imagePath': imagePath,
        'caption': caption,
        'latitude': latitude,
        'longitude': longitude,
        'altitude': altitude,
        'accuracy': accuracy,
        'timestamp': timestamp.toIso8601String(),
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) => v is num ? v.toDouble() : 0.0;

    return DiaryEntry(
      id: json['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      imagePath: json['imagePath']?.toString() ?? '',
      caption: json['caption']?.toString() ?? 'Untitled moment',
      latitude: toDouble(json['latitude']),
      longitude: toDouble(json['longitude']),
      altitude: toDouble(json['altitude']),
      accuracy: toDouble(json['accuracy']),
      timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

String formatDateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

String formatCoordinates(double lat, double lng, {int decimals = 4}) {
  final latText = '${lat.abs().toStringAsFixed(decimals)}° ${lat >= 0 ? 'N' : 'S'}';
  final lngText = '${lng.abs().toStringAsFixed(decimals)}° ${lng >= 0 ? 'E' : 'W'}';
  return '$latText, $lngText';
}
