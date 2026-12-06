class EmployeeProfile {
  const EmployeeProfile({
    required this.id,
    required this.email,
    this.fullName,
    this.employeeCode,
    this.locationSharing = true,
  });

  final String id;
  final String email;
  final String? fullName;
  final String? employeeCode;
  final bool locationSharing;

  EmployeeProfile copyWith({bool? locationSharing}) {
    return EmployeeProfile(
      id: id,
      email: email,
      fullName: fullName,
      employeeCode: employeeCode,
      locationSharing: locationSharing ?? this.locationSharing,
    );
  }

  factory EmployeeProfile.fromJson(Map<String, dynamic> json) {
    return EmployeeProfile(
      id: json['id'] as String,
      email: (json['email'] as String?) ?? '',
      fullName: json['full_name'] as String?,
      employeeCode: json['employee_code'] as String?,
      locationSharing: json['location_sharing'] as bool? ?? true,
    );
  }
}

class LocationPing {
  const LocationPing({
    required this.id,
    required this.userId,
    required this.lat,
    required this.lng,
    required this.label,
    required this.address,
    required this.sharedAt,
  });

  final String id;
  final String userId;
  final double lat;
  final double lng;
  final String label;
  final String address;
  final String sharedAt;

  bool get isLive => label == 'Live' || address == 'Live location';

  factory LocationPing.fromJson(Map<String, dynamic> json) {
    return LocationPing(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      label: (json['label'] as String?) ?? 'You are here',
      address: (json['address'] as String?) ?? '',
      sharedAt: json['shared_at'] as String,
    );
  }
}

class LiveEmployeeLocation {
  const LiveEmployeeLocation({
    required this.userId,
    required this.employeeName,
    required this.employeeCode,
    required this.lat,
    required this.lng,
    required this.sharedAt,
  });

  final String userId;
  final String employeeName;
  final String employeeCode;
  final double lat;
  final double lng;
  final DateTime sharedAt;

  factory LiveEmployeeLocation.fromJson(Map<String, dynamic> json) {
    return LiveEmployeeLocation(
      userId: json['user_id'] as String,
      employeeName: json['employee_name'] as String,
      employeeCode: json['employee_code'] as String,
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      sharedAt: DateTime.parse(json['shared_at'] as String).toLocal(),
    );
  }
}

class DailyAttendance {
  const DailyAttendance({
    required this.id,
    required this.userId,
    required this.workDate,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.faceVerifiedAt,
    this.faceMatchDistance,
    this.checkInPhoto,
    this.checkOutWorkPhotoPath,
  });

  final String id;
  final String userId;
  final String workDate;
  final String status;
  final String? checkIn;
  final String? checkOut;
  final String? faceVerifiedAt;
  final double? faceMatchDistance;
  final String? checkInPhoto;
  final String? checkOutWorkPhotoPath;

  bool get isPresent => status == 'present';
  bool get isCheckedIn => checkIn != null && checkOut == null;
  bool get isCheckedOut => checkOut != null;
  bool get isActivePresent => isPresent && isCheckedIn;

  factory DailyAttendance.fromJson(Map<String, dynamic> json) {
    return DailyAttendance(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      workDate: json['work_date'] as String,
      status: (json['attendance_status'] as String?) ?? 'present',
      checkIn: json['check_in'] as String?,
      checkOut: json['check_out'] as String?,
      faceVerifiedAt: json['face_verified_at'] as String?,
      faceMatchDistance: (json['face_match_distance'] as num?)?.toDouble(),
      checkInPhoto: json['check_in_photo'] as String?,
      checkOutWorkPhotoPath: json['check_out_work_photo_path'] as String?,
    );
  }
}

class FaceStatus {
  const FaceStatus({
    required this.enrolled,
    required this.sampleCount,
    required this.matchThreshold,
    required this.requireBlinkDefault,
    this.requireBlinkForEnrollment = false,
    this.consentAt,
    this.consentVersion,
    this.modelId,
    this.revoked = false,
  });

  final bool enrolled;
  final int sampleCount;
  final double matchThreshold;
  final bool requireBlinkDefault;
  final bool requireBlinkForEnrollment;
  final String? consentAt;
  final String? consentVersion;
  final String? modelId;
  final bool revoked;

  factory FaceStatus.fromJson(Map<String, dynamic> json) {
    return FaceStatus(
      enrolled: json['enrolled'] as bool? ?? false,
      sampleCount: json['sample_count'] as int? ?? 0,
      matchThreshold: (json['match_threshold'] as num?)?.toDouble() ?? 0.55,
      requireBlinkDefault: json['require_blink_default'] as bool? ?? true,
      requireBlinkForEnrollment:
          json['require_blink_for_enrollment'] as bool? ?? false,
      consentAt: json['consent_at'] as String?,
      consentVersion: json['consent_version'] as String?,
      modelId: json['model_id'] as String?,
      revoked: json['revoked'] as bool? ?? false,
    );
  }
}

class FaceVerifyResult {
  const FaceVerifyResult({
    required this.status,
    required this.matched,
    required this.threshold,
    required this.message,
    this.distance,
    this.eventId,
    this.employeeName,
    this.employeeId,
    this.employeeCode,
  });

  final String status;
  final bool matched;
  final double threshold;
  final String message;
  final double? distance;
  final String? eventId;

  /// Optional display name; account ownership is verified by employeeId.
  final String? employeeName;
  final String? employeeId;
  final String? employeeCode;

  factory FaceVerifyResult.fromJson(Map<String, dynamic> json) {
    return FaceVerifyResult(
      status: json['status'] as String? ?? 'error',
      matched: json['matched'] as bool? ?? false,
      threshold: (json['threshold'] as num?)?.toDouble() ?? 0.55,
      message: json['message'] as String? ?? '',
      distance: (json['distance'] as num?)?.toDouble(),
      eventId: json['event_id'] as String?,
      employeeName: json['employee_name'] as String?,
      employeeId: json['employee_id'] as String?,
      employeeCode: json['employee_code'] as String?,
    );
  }
}
