/// FieldTrack face / attendance constants (aligned with FaceAttend + plan).
class FtConstants {
  static const String appName = 'FieldTrack';
  static const String consentVersion = 'fieldtrack-face-v1';
  static const String faceModelId = 'face-api-recognition-net-1.7.13';
  static const int enrollSampleTarget = 4;
  static const int enrollSampleMin = 4;
  // FaceAttend default 0.55; slightly looser for webcam lighting variance in DEMO/field.
  static const double defaultMatchThreshold = 0.6;
  static const int maxVisitsPerDay = 5;
  static const double geofenceRadiusMeters = 50;
  static const String timezone = 'Asia/Kolkata';
}
