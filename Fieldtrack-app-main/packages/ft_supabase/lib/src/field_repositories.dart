import 'package:ft_core/ft_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'attendance_repository.dart';
import 'ft_supabase_client.dart';

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.priority,
    required this.status,
    required this.dueDate,
  });

  final String id;
  final String title;
  final String priority;
  final String status;
  final String dueDate;

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String,
        title: json['title'] as String,
        priority: json['priority'] as String,
        status: json['status'] as String,
        dueDate: json['due_date'] as String,
      );
}

class NotificationItem {
  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final bool isRead;
  final String createdAt;

  factory NotificationItem.fromJson(Map<String, dynamic> json) =>
      NotificationItem(
        id: json['id'] as String,
        title: json['title'] as String,
        body: (json['body'] as String?) ?? '',
        isRead: json['is_read'] as bool? ?? false,
        createdAt: json['created_at'] as String,
      );
}

class DistributorItem {
  DistributorItem({
    required this.id,
    required this.code,
    required this.name,
    required this.mobile,
    required this.address,
    required this.city,
    this.latitude,
    this.longitude,
    this.email = '',
    this.profileImage = '',
    this.additionalInfo = '',
    this.landline = '',
    this.isActive = true,
  });

  final String id;
  final String code;
  final String name;
  final String mobile;
  final String address;
  final String city;
  final double? latitude;
  final double? longitude;
  final String email;
  final String profileImage;
  final String additionalInfo;
  final String landline;
  final bool isActive;

  factory DistributorItem.fromJson(Map<String, dynamic> json) =>
      DistributorItem(
        id: json['id'] as String,
        code: json['distributor_code'] as String,
        name: json['name'] as String,
        mobile: (json['mobile'] as String?) ?? '',
        address: (json['address'] as String?) ?? '',
        city: (json['city'] as String?) ?? '',
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        email: (json['email'] as String?) ?? '',
        profileImage: (json['profile_image'] as String?) ?? '',
        additionalInfo: (json['additional_info'] as String?) ?? '',
        landline: (json['landline'] as String?) ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );
}

class VisitItem {
  VisitItem({
    required this.id,
    required this.distributorId,
    required this.distributorName,
    required this.checkIn,
    this.checkOut,
    this.sitePhotoPath,
    this.attendanceId = '',
    this.remarks = '',
    this.feedback,
    this.fromPlaceName = '',
    this.fromPlaceAddress = '',
    this.fromPlaceLatitude,
    this.fromPlaceLongitude,
    this.toPlaceName = '',
    this.toPlaceAddress = '',
    this.toPlaceLatitude,
    this.toPlaceLongitude,
    this.checkInLat,
    this.checkInLng,
    this.checkOutLat,
    this.checkOutLng,
    this.visitType = 'Demo',
    this.purpose = '',
    this.leadId,
    this.documentPaths = const [],
    this.completionPhotoPaths = const [],
  });

  final String id;
  final String distributorId;
  final String distributorName;
  final String checkIn;
  final String? checkOut;
  final String? sitePhotoPath;
  final String attendanceId;
  final String remarks;
  final String? feedback;
  final String fromPlaceName;
  final String fromPlaceAddress;
  final double? fromPlaceLatitude;
  final double? fromPlaceLongitude;
  final String toPlaceName;
  final String toPlaceAddress;
  final double? toPlaceLatitude;
  final double? toPlaceLongitude;
  final double? checkInLat;
  final double? checkInLng;
  final double? checkOutLat;
  final double? checkOutLng;
  final String visitType;
  final String purpose;
  final String? leadId;
  final List<String> documentPaths;
  final List<String> completionPhotoPaths;

  bool get isOpen => checkOut == null;

  factory VisitItem.fromJson(Map<String, dynamic> json) => VisitItem(
        id: json['id'] as String,
        distributorId: (json['distributor_id'] as String?) ?? '',
        distributorName: json['distributor_name'] as String,
        checkIn: json['check_in'] as String,
        checkOut: json['check_out'] as String?,
        sitePhotoPath: json['site_photo_path'] as String?,
        attendanceId: json['attendance_id'] as String? ?? '',
        remarks: json['remarks'] as String? ?? '',
        feedback: json['feedback'] as String?,
        fromPlaceName: json['from_place_name'] as String? ?? '',
        fromPlaceAddress: json['from_place_address'] as String? ?? '',
        fromPlaceLatitude: (json['from_place_latitude'] as num?)?.toDouble(),
        fromPlaceLongitude: (json['from_place_longitude'] as num?)?.toDouble(),
        toPlaceName: json['to_place_name'] as String? ?? '',
        toPlaceAddress: json['to_place_address'] as String? ?? '',
        toPlaceLatitude: (json['to_place_latitude'] as num?)?.toDouble(),
        toPlaceLongitude: (json['to_place_longitude'] as num?)?.toDouble(),
        checkInLat: (json['check_in_lat'] as num?)?.toDouble(),
        checkInLng: (json['check_in_lng'] as num?)?.toDouble(),
        checkOutLat: (json['check_out_lat'] as num?)?.toDouble(),
        checkOutLng: (json['check_out_lng'] as num?)?.toDouble(),
        visitType: json['visit_type'] as String? ?? 'Demo',
        purpose: json['purpose'] as String? ?? '',
        leadId: json['lead_id'] as String?,
        documentPaths: (json['document_paths'] as List<dynamic>?)
                ?.whereType<String>()
                .toList() ??
            const [],
        completionPhotoPaths: (json['completion_photo_paths'] as List<dynamic>?)
                ?.whereType<String>()
                .toList() ??
            const [],
      );
}

class ScheduledVisitItem {
  const ScheduledVisitItem({
    required this.id,
    required this.distributorId,
    required this.distributorName,
    required this.scheduledAt,
    required this.locationName,
    required this.locationAddress,
    required this.locationLatitude,
    required this.locationLongitude,
    required this.purpose,
    required this.remarks,
  });

  final String id;
  final String distributorId;
  final String distributorName;
  final String scheduledAt;
  final String locationName;
  final String locationAddress;
  final double locationLatitude;
  final double locationLongitude;
  final String purpose;
  final String remarks;

  factory ScheduledVisitItem.fromJson(Map<String, dynamic> json) =>
      ScheduledVisitItem(
        id: json['id'] as String,
        distributorId: json['distributor_id'] as String,
        distributorName: json['distributor_name'] as String,
        scheduledAt: json['scheduled_at'] as String,
        locationName: json['location_name'] as String,
        locationAddress: json['location_address'] as String? ?? '',
        locationLatitude: (json['location_latitude'] as num).toDouble(),
        locationLongitude: (json['location_longitude'] as num).toDouble(),
        purpose: json['purpose'] as String,
        remarks: json['remarks'] as String? ?? '',
      );
}

class ExpenseItem {
  ExpenseItem({
    required this.id,
    required this.category,
    required this.amount,
    required this.description,
    required this.expenseDate,
    this.receiptPath = '',
    this.approvalStatus = 'pending',
  });

  final String id;
  final String category;
  final double amount;
  final String description;
  final String expenseDate;
  final String receiptPath;
  final String approvalStatus;

  factory ExpenseItem.fromJson(Map<String, dynamic> json) => ExpenseItem(
        id: json['id'] as String,
        category: json['category'] as String,
        amount: (json['amount'] as num).toDouble(),
        description: json['description'] as String,
        expenseDate: json['expense_date'] as String,
        receiptPath: (json['receipt_url'] as String?) ?? '',
        approvalStatus: (json['approval_status'] as String?) ?? 'pending',
      );
}

class QuotationLine {
  const QuotationLine({
    required this.description,
    required this.quantity,
    required this.unitPrice,
    this.discountPercent = 0,
  });

  final String description;
  final double quantity;
  final double unitPrice;
  final double discountPercent;

  double get total => quantity * unitPrice * (1 - discountPercent / 100);

  Map<String, dynamic> toJson() => {
        'description': description,
        'quantity': quantity,
        'unit_price': unitPrice,
        'discount_percent': discountPercent,
        'total': total,
      };

  factory QuotationLine.fromJson(Map<String, dynamic> json) => QuotationLine(
        description: json['description'] as String,
        quantity: (json['quantity'] as num).toDouble(),
        unitPrice: (json['unit_price'] as num).toDouble(),
        discountPercent: (json['discount_percent'] as num?)?.toDouble() ?? 0,
      );
}

class QuotationItem {
  const QuotationItem({
    required this.id,
    required this.customerName,
    required this.title,
    required this.lines,
    required this.total,
    required this.status,
    required this.createdAt,
    this.description = '',
    this.gstPercent = 18,
  });

  final String id;
  final String customerName;
  final String title;
  final List<QuotationLine> lines;
  final double total;
  final String status;
  final String createdAt;
  final String description;
  final double gstPercent;

  factory QuotationItem.fromJson(Map<String, dynamic> json) {
    final rawLines = json['line_items'] as List? ?? const [];
    return QuotationItem(
      id: json['id'] as String,
      customerName: json['customer_name'] as String,
      title: json['title'] as String,
      lines: rawLines
          .map(
            (line) =>
                QuotationLine.fromJson(Map<String, dynamic>.from(line as Map)),
          )
          .toList(),
      total: (json['total'] as num).toDouble(),
      status: json['status'] as String,
      createdAt: json['created_at'] as String,
      description: json['description'] as String? ?? '',
      gstPercent: (json['gst_percent'] as num?)?.toDouble() ?? 18,
    );
  }
}

class LeaveItem {
  LeaveItem({
    required this.id,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
  });

  final String id;
  final String leaveType;
  final String startDate;
  final String endDate;
  final String reason;
  final String status;

  factory LeaveItem.fromJson(Map<String, dynamic> json) => LeaveItem(
        id: json['id'] as String,
        leaveType: json['leave_type'] as String,
        startDate: json['start_date'] as String,
        endDate: json['end_date'] as String,
        reason: (json['reason'] as String?) ?? '',
        status: json['status'] as String,
      );
}

class ReportItem {
  ReportItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String summary;
  final String createdAt;

  factory ReportItem.fromJson(Map<String, dynamic> json) => ReportItem(
        id: json['id'] as String,
        title: json['title'] as String,
        summary: json['summary'] as String,
        createdAt: json['created_at'] as String,
      );
}

class TasksRepository {
  TasksRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<TaskItem>>> listMine() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('tasks')
          .select('id, title, priority, status, due_date')
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);
      return FtOk(
        (rows as List)
            .map((r) => TaskItem.fromJson(Map<String, dynamic>.from(r as Map)))
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<TaskItem>> create({
    required String title,
    required String priority,
    required String dueDate,
    String notes = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) return const FtErr('Task title is required');
    if (!const {'high', 'medium', 'low'}.contains(priority)) {
      return const FtErr('Choose a valid task priority');
    }
    if (DateTime.tryParse(dueDate) == null) {
      return const FtErr('Choose a valid due date');
    }
    try {
      final row = await _client
          .from('tasks')
          .insert({
            'user_id': uid,
            'title': normalizedTitle,
            'priority': priority,
            'status': 'pending',
            'due_date': dueDate,
            'notes': notes.trim(),
          })
          .select('id, title, priority, status, due_date')
          .single();
      return FtOk(TaskItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<bool>> updateStatus(String id, String status) async {
    try {
      await _client.from('tasks').update({'status': status}).eq('id', id);
      return const FtOk(true);
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class NotificationsRepository {
  NotificationsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<NotificationItem>>> listMine() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('notifications')
          .select('id, title, body, is_read, created_at')
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);
      return FtOk(
        (rows as List)
            .map(
              (r) => NotificationItem.fromJson(
                Map<String, dynamic>.from(r as Map),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<bool>> markRead(String id) async {
    try {
      await _client
          .from('notifications')
          .update({'is_read': true}).eq('id', id);
      return const FtOk(true);
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<bool>> markAllRead() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
      return const FtOk(true);
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class DistributorsRepository {
  DistributorsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<DistributorItem>>> listMine() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('distributors')
          .select(
            'id, distributor_code, name, mobile, landline, address, city, email, profile_image, additional_info, latitude, longitude, is_active',
          )
          .eq('user_id', uid)
          .order('name');
      return FtOk(
        (rows as List)
            .map(
              (r) =>
                  DistributorItem.fromJson(Map<String, dynamic>.from(r as Map)),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<DistributorItem>> create({
    required String code,
    required String name,
    required String mobile,
    required String address,
    required String city,
    required double latitude,
    required double longitude,
    String email = '',
    String additionalInfo = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('distributors')
          .insert({
            'user_id': uid,
            'distributor_code': code.trim(),
            'name': name.trim(),
            'mobile': mobile.trim(),
            'address': address.trim(),
            'city': city.trim(),
            'latitude': latitude,
            'longitude': longitude,
            'email': email.trim(),
            'additional_info': additionalInfo.trim(),
            'is_active': true,
          })
          .select(
            'id, distributor_code, name, mobile, landline, address, city, email, profile_image, additional_info, latitude, longitude, is_active',
          )
          .single();
      return FtOk(
        DistributorItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<DistributorItem>> updateStatus({
    required String distributorId,
    required bool isActive,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('distributors')
          .update({'is_active': isActive})
          .eq('id', distributorId)
          .eq('user_id', uid)
          .select(
            'id, distributor_code, name, mobile, landline, address, city, email, profile_image, additional_info, latitude, longitude, is_active',
          )
          .single();
      return FtOk(
        DistributorItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (e) {
      return FtErr('Could not update client status: $e');
    }
  }

  Future<FtResult<DistributorItem>> updateLocation({
    required String distributorId,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final row = await _client
          .from('distributors')
          .update({'latitude': latitude, 'longitude': longitude})
          .eq('id', distributorId)
          .select(
            'id, distributor_code, name, mobile, landline, address, city, email, profile_image, additional_info, latitude, longitude, is_active',
          )
          .single();
      return FtOk(
        DistributorItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (e) {
      return FtErr('Could not save customer coordinates: $e');
    }
  }
}

class VisitsRepository {
  VisitsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  static const _visitColumns =
      'id, attendance_id, distributor_id, distributor_name, check_in, check_out, site_photo_path, remarks, feedback, from_place_name, from_place_address, from_place_latitude, from_place_longitude, to_place_name, to_place_address, to_place_latitude, to_place_longitude, check_in_lat, check_in_lng, check_out_lat, check_out_lng, visit_type, purpose';
  static const _placeVisitColumns =
      'id, attendance_id, distributor_id, distributor_name, check_in, check_out, site_photo_path, remarks, feedback, from_place_name, from_place_address, from_place_latitude, from_place_longitude, to_place_name, check_in_lat, check_in_lng, check_out_lat, check_out_lng';
  static const _legacyVisitColumns =
      'id, attendance_id, distributor_id, distributor_name, check_in, check_out, site_photo_path, remarks, feedback, check_in_lat, check_in_lng, check_out_lat, check_out_lng';
  static const _activeVisitColumns = '$_visitColumns, lead_id, document_paths';

  String _activeVisitMigrationError(Object error) {
    final message = '$error';
    if (message.contains('visit_type') ||
        message.contains('purpose') ||
        message.contains('document_paths') ||
        message.contains('lead_id')) {
      return 'Active Visit fields are missing from Supabase. Apply '
          'supabase/migrations/202612060001_active_visit_screen.sql and retry.';
    }
    return 'Could not load active visit details: $message';
  }

  Future<FtResult<VisitItem>> getActiveVisit(String visitId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('customer_visits')
          .select(_activeVisitColumns)
          .eq('id', visitId)
          .eq('user_id', uid)
          .maybeSingle();
      if (row == null) return const FtErr('This visit is no longer available.');
      final visit = VisitItem.fromJson(Map<String, dynamic>.from(row as Map));
      if (!visit.isOpen) {
        return const FtErr('This visit has already ended.');
      }
      return FtOk(visit);
    } catch (error) {
      return FtErr(_activeVisitMigrationError(error));
    }
  }

  Future<FtResult<VisitItem>> updateActiveVisit({
    required String visitId,
    required String visitType,
    required String purpose,
    required String remarks,
    required String? sitePhotoPath,
    required String? leadId,
    required List<String> documentPaths,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('customer_visits')
          .update({
            'visit_type': visitType.trim(),
            'purpose': purpose.trim(),
            'remarks': remarks.trim(),
            'site_photo_path': sitePhotoPath,
            'lead_id': leadId,
            'document_paths': documentPaths,
          })
          .eq('id', visitId)
          .eq('user_id', uid)
          .isFilter('check_out', null)
          .select(_activeVisitColumns)
          .maybeSingle();
      if (row == null) {
        return const FtErr('This visit has ended and can no longer be edited.');
      }
      return FtOk(VisitItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (error) {
      return FtErr(_activeVisitMigrationError(error));
    }
  }

  Future<FtResult<VisitItem>> updateVisitCompletion({
    required String visitId,
    required String outcome,
    required String remarks,
    required String? sitePhotoPath,
    required List<String> completionPhotoPaths,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('customer_visits')
          .update({
            'feedback': outcome.toLowerCase(),
            'remarks': remarks.trim(),
            'site_photo_path': sitePhotoPath,
            'completion_photo_paths': completionPhotoPaths,
          })
          .eq('id', visitId)
          .eq('user_id', uid)
          .select(_visitColumns)
          .maybeSingle();
      if (row == null) {
        return const FtErr('This visit is no longer available.');
      }
      return FtOk(VisitItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (error) {
      return FtErr('Could not save visit completion: $error');
    }
  }

  bool _isMissingPlaceMetadataColumns(PostgrestException error) {
    final missingPlaceData = error.message.contains('from_place_name') ||
        error.message.contains('from_place_address') ||
        error.message.contains('from_place_latitude') ||
        error.message.contains('from_place_longitude') ||
        error.message.contains('to_place_name') ||
        error.message.contains('to_place_address') ||
        error.message.contains('to_place_latitude') ||
        error.message.contains('to_place_longitude');
    return missingPlaceData &&
        (error.code == '42703' || error.code == 'PGRST204');
  }

  bool _isMissingDestinationPlaceColumns(PostgrestException error) =>
      error.message.contains('to_place_address') ||
      error.message.contains('to_place_latitude') ||
      error.message.contains('to_place_longitude');

  Future<FtResult<List<VisitItem>>> listMine({
    DateTime? fromDate,
    DateTime? toDate,
    int limit = 200,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    Future<List<dynamic>> loadRows(String columns) async {
      var query =
          _client.from('customer_visits').select(columns).eq('user_id', uid);
      if (fromDate != null) {
        final start = DateTime(
          fromDate.year,
          fromDate.month,
          fromDate.day,
        ).toUtc();
        query = query.gte('check_in', start.toIso8601String());
      }
      if (toDate != null) {
        final endExclusive = DateTime(
          toDate.year,
          toDate.month,
          toDate.day + 1,
        ).toUtc();
        query = query.lt('check_in', endExclusive.toIso8601String());
      }
      return await query.order('check_in', ascending: false).limit(limit)
          as List<dynamic>;
    }

    List<VisitItem> parseRows(List<dynamic> rows) => rows
        .map((row) => VisitItem.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();

    try {
      return FtOk(parseRows(await loadRows(_visitColumns)));
    } on PostgrestException catch (error) {
      if (!_isMissingPlaceMetadataColumns(error)) return FtErr('$error');
      try {
        return FtOk(parseRows(await loadRows(_placeVisitColumns)));
      } on PostgrestException catch (placeError) {
        if (!_isMissingPlaceMetadataColumns(placeError)) {
          return FtErr('$placeError');
        }
        try {
          return FtOk(parseRows(await loadRows(_legacyVisitColumns)));
        } catch (fallbackError) {
          return FtErr('Could not load legacy visit history: $fallbackError');
        }
      }
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<List<VisitItem>>> listForAttendance(
    String attendanceId,
  ) async {
    Future<List<dynamic>> loadRows(String columns) async {
      final rows = await _client
          .from('customer_visits')
          .select(columns)
          .eq('attendance_id', attendanceId)
          .order('check_in', ascending: false);
      return rows as List<dynamic>;
    }

    List<VisitItem> parseRows(List<dynamic> rows) => rows
        .map((row) => VisitItem.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();

    try {
      return FtOk(parseRows(await loadRows(_visitColumns)));
    } on PostgrestException catch (error) {
      if (!_isMissingPlaceMetadataColumns(error)) return FtErr('$error');
      try {
        return FtOk(parseRows(await loadRows(_placeVisitColumns)));
      } on PostgrestException catch (placeError) {
        if (!_isMissingPlaceMetadataColumns(placeError)) {
          return FtErr('$placeError');
        }
        try {
          return FtOk(parseRows(await loadRows(_legacyVisitColumns)));
        } catch (fallbackError) {
          return FtErr(
            'Could not load legacy attendance visits: $fallbackError',
          );
        }
      }
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<int>> countForAttendance(String attendanceId) async {
    try {
      final rows = await _client
          .from('customer_visits')
          .select('id')
          .eq('attendance_id', attendanceId);
      return FtOk((rows as List).length);
    } catch (e) {
      return FtErr('$e');
    }
  }

  /// Start a visit. SQL enforces Present open attendance, max 5/day, one open visit,
  /// Repeat customer visits are allowed until the attendance visit limit.
  Future<FtResult<VisitItem>> startVisit({
    required String attendanceId,
    required String distributorId,
    required String distributorName,
    required double lat,
    required double lng,
    required String fromPlaceName,
    required String fromPlaceAddress,
    required double fromPlaceLatitude,
    required double fromPlaceLongitude,
    required String toPlaceName,
    required String toPlaceAddress,
    required double toPlaceLatitude,
    required double toPlaceLongitude,
    String remarks = '',
    String purpose = 'Product Demo',
    String? sitePhotoPath,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      String? attendanceReadError;
      final todayResult =
          await AttendanceRepository(client: _client).fetchToday();
      final todayAttendance = todayResult.when(
        ok: (attendance) => attendance,
        err: (message) {
          attendanceReadError = message;
          return null;
        },
      );
      if (attendanceReadError != null) {
        return FtErr(
          "Could not verify today's attendance: $attendanceReadError",
        );
      }
      if (todayAttendance == null ||
          !todayAttendance.isActivePresent ||
          todayAttendance.id != attendanceId) {
        return const FtErr(
          'Check in to Present attendance before starting a customer visit.',
        );
      }

      final count = await countForAttendance(attendanceId);
      final n = count.when(ok: (c) => c, err: (_) => -1);
      if (n >= FtConstants.maxVisitsPerDay) {
        return const FtErr('Daily visit limit reached (max 5).');
      }
      final row = await _client
          .from('customer_visits')
          .insert({
            'user_id': uid,
            'attendance_id': attendanceId,
            'distributor_id': distributorId,
            'distributor_name': distributorName,
            'from_place_name': fromPlaceName.trim(),
            'from_place_address': fromPlaceAddress.trim(),
            'from_place_latitude': fromPlaceLatitude,
            'from_place_longitude': fromPlaceLongitude,
            'to_place_name': toPlaceName.trim(),
            'to_place_address': toPlaceAddress.trim(),
            'to_place_latitude': toPlaceLatitude,
            'to_place_longitude': toPlaceLongitude,
            'check_in_lat': lat,
            'check_in_lng': lng,
            'purpose': purpose.trim(),
            'remarks': remarks,
            'site_photo_path': sitePhotoPath,
          })
          .select(_visitColumns)
          .single();
      return FtOk(VisitItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } on PostgrestException catch (error) {
      if (_isMissingDestinationPlaceColumns(error)) {
        return const FtErr(
          'Destination place columns are missing from Supabase. Apply '
          'supabase/migrations/202612040013_visit_destination_geocoding.sql, '
          'then retry.',
        );
      }
      if (_isMissingPlaceMetadataColumns(error)) {
        return const FtErr(
          'Origin place columns are missing from Supabase. Apply '
          'supabase/migrations/202612040012_visit_origin_geocoding.sql, then retry.',
        );
      }
      return FtErr('$error');
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<VisitItem>> checkOutVisit({
    required String visitId,
    required String attendanceId,
    required double lat,
    required double lng,
    String? feedback,
    String remarks = '',
  }) async {
    try {
      final attendanceResult =
          await AttendanceRepository(client: _client).fetchToday();
      String? attendanceError;
      final attendance = attendanceResult.when(
        ok: (value) => value,
        err: (message) {
          attendanceError = message;
          return null;
        },
      );
      if (attendanceError != null) {
        return FtErr(
          'Could not verify the active work shift: $attendanceError',
        );
      }
      if (attendance == null ||
          !attendance.isActivePresent ||
          attendance.id != attendanceId) {
        return const FtErr(
          'A customer visit can be ended only during its active checked-in shift.',
        );
      }
      final payload = <String, dynamic>{
        'check_out': DateTime.now().toUtc().toIso8601String(),
        'check_out_lat': lat,
        'check_out_lng': lng,
      };
      if (feedback != null && feedback.isNotEmpty) {
        payload['feedback'] = feedback;
      }
      if (remarks.isNotEmpty) {
        payload['remarks'] = remarks;
      }
      final row = await _client
          .from('customer_visits')
          .update(payload)
          .eq('id', visitId)
          .select(
            'id, attendance_id, distributor_id, distributor_name, check_in, check_out, site_photo_path, remarks, feedback, check_in_lat, check_in_lng, check_out_lat, check_out_lng',
          )
          .single();
      return FtOk(VisitItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class ScheduledVisitsRepository {
  ScheduledVisitsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;

  final SupabaseClient _client;

  static const _columns =
      'id, user_id, distributor_id, distributor_name, scheduled_at, location_name, location_address, location_latitude, location_longitude, purpose, remarks, status, started_visit_id, created_at, updated_at';

  String _migrationError(Object error) {
    final message = '$error';
    if (message.contains('customer_visit_schedules') ||
        message.contains('start_scheduled_customer_visit')) {
      return 'Visit scheduling is not enabled on Supabase yet. Apply '
          'supabase/migrations/202612100001_scheduled_customer_visits.sql '
          'and retry.';
    }
    return 'Could not save visit schedule: $message';
  }

  Future<FtResult<ScheduledVisitItem>> create({
    required String distributorId,
    required String distributorName,
    required DateTime scheduledAt,
    required String locationName,
    required String locationAddress,
    required double locationLatitude,
    required double locationLongitude,
    required String purpose,
    required String remarks,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('customer_visit_schedules')
          .insert({
            'user_id': uid,
            'distributor_id': distributorId,
            'distributor_name': distributorName.trim(),
            'scheduled_at': scheduledAt.toUtc().toIso8601String(),
            'location_name': locationName.trim(),
            'location_address': locationAddress.trim(),
            'location_latitude': locationLatitude,
            'location_longitude': locationLongitude,
            'purpose': purpose.trim(),
            'remarks': remarks.trim(),
          })
          .select(_columns)
          .single();
      return FtOk(
        ScheduledVisitItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (error) {
      return FtErr(_migrationError(error));
    }
  }

  Future<FtResult<List<ScheduledVisitItem>>> listMine({int limit = 200}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('customer_visit_schedules')
          .select(_columns)
          .eq('user_id', uid)
          .eq('status', 'scheduled')
          .order('scheduled_at')
          .limit(limit);
      return FtOk(
        (rows as List)
            .map(
              (row) => ScheduledVisitItem.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
      );
    } catch (error) {
      return FtErr(_migrationError(error));
    }
  }

  Future<FtResult<void>> cancel(String scheduleId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('customer_visit_schedules')
          .update({'status': 'cancelled'})
          .eq('id', scheduleId)
          .eq('user_id', uid)
          .eq('status', 'scheduled')
          .select('id')
          .maybeSingle();
      if (row == null) {
        return const FtErr('This visit schedule is no longer available.');
      }
      return const FtOk(null);
    } catch (error) {
      return FtErr(_migrationError(error));
    }
  }

  Future<FtResult<VisitItem>> start({
    required ScheduledVisitItem schedule,
    required String attendanceId,
    required double checkInLatitude,
    required double checkInLongitude,
    required String fromPlaceName,
    required String fromPlaceAddress,
    required double fromPlaceLatitude,
    required double fromPlaceLongitude,
    String? sitePhotoPath,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final result = await _client.rpc(
        'start_scheduled_customer_visit',
        params: {
          'p_schedule_id': schedule.id,
          'p_attendance_id': attendanceId,
          'p_check_in_lat': checkInLatitude,
          'p_check_in_lng': checkInLongitude,
          'p_from_place_name': fromPlaceName.trim(),
          'p_from_place_address': fromPlaceAddress.trim(),
          'p_from_place_latitude': fromPlaceLatitude,
          'p_from_place_longitude': fromPlaceLongitude,
          'p_site_photo_path': sitePhotoPath,
        },
      );
      final rows = result as List;
      if (rows.isEmpty) {
        return const FtErr('The started visit was not returned by Supabase.');
      }
      return FtOk(
        VisitItem.fromJson(Map<String, dynamic>.from(rows.single as Map)),
      );
    } catch (error) {
      return FtErr(_migrationError(error));
    }
  }
}

class ExpensesRepository {
  ExpensesRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<ExpenseItem>>> listMine({int limit = 30}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('expenses')
          .select(
            'id, category, amount, description, expense_date, receipt_url, approval_status',
          )
          .eq('user_id', uid)
          .order('expense_date', ascending: false)
          .limit(limit);
      return FtOk(
        (rows as List)
            .map(
              (r) => ExpenseItem.fromJson(Map<String, dynamic>.from(r as Map)),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  /// Create expense against today's Present attendance.
  /// Travel: amount = km × rate (server also recomputes). Default rate ₹2/km.
  Future<FtResult<ExpenseItem>> create({
    required String attendanceId,
    required String expenseDate,
    required String category,
    required String description,
    double amount = 0,
    String? travelMode,
    String startLocation = '',
    String destination = '',
    double kilometers = 0,
    double ratePerKm = 2.0,
    String receiptPath = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final isTravel = category == 'travel';
      final computedAmount = isTravel
          ? double.parse((kilometers * ratePerKm).toStringAsFixed(2))
          : amount;
      if (computedAmount <= 0) {
        return const FtErr('Amount must be greater than zero.');
      }
      final row = await _client
          .from('expenses')
          .insert({
            'user_id': uid,
            'attendance_id': attendanceId,
            'expense_date': expenseDate,
            'category': category,
            'travel_mode': isTravel ? travelMode : null,
            'start_location': isTravel ? startLocation : '',
            'destination': isTravel ? destination : '',
            'kilometers': isTravel ? kilometers : 0,
            'rate_per_km': isTravel ? ratePerKm : 0,
            'amount': computedAmount,
            'description': description.trim(),
            'receipt_url': receiptPath,
          })
          .select(
            'id, category, amount, description, expense_date, receipt_url, approval_status',
          )
          .single();
      return FtOk(ExpenseItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class QuotationsRepository {
  QuotationsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<QuotationItem>>> listMine({int limit = 50}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('quotations')
          .select(
            'id, customer_name, title, description, gst_percent, line_items, total, status, created_at',
          )
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(limit);
      return FtOk(
        (rows as List)
            .map(
              (row) =>
                  QuotationItem.fromJson(Map<String, dynamic>.from(row as Map)),
            )
            .toList(),
      );
    } on PostgrestException catch (e) {
      return FtErr(_quotationError(e));
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<QuotationItem>> create({
    required String customerName,
    required String title,
    required List<QuotationLine> lines,
    String description = '',
    double gstPercent = 18,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    if (customerName.trim().isEmpty || title.trim().isEmpty) {
      return const FtErr('Customer name and quotation title are required.');
    }
    if (lines.isEmpty) return const FtErr('Add at least one quotation item.');
    if (lines.any(
      (line) =>
          line.description.trim().isEmpty ||
          !line.quantity.isFinite ||
          line.quantity <= 0 ||
          !line.unitPrice.isFinite ||
          line.unitPrice < 0,
    )) {
      return const FtErr('Check each item description, quantity, and price.');
    }
    final total = lines.fold<double>(0, (sum, line) => sum + line.total);
    if (!total.isFinite) return const FtErr('Quotation total is invalid.');
    try {
      final row = await _client
          .from('quotations')
          .insert({
            'user_id': uid,
            'customer_name': customerName.trim(),
            'title': title.trim(),
            'line_items': lines.map((line) => line.toJson()).toList(),
            'total': double.parse(
              (total * (1 + gstPercent / 100)).toStringAsFixed(2),
            ),
            'description': description.trim(),
            'gst_percent': gstPercent,
            'status': 'draft',
          })
          .select(
            'id, customer_name, title, description, gst_percent, line_items, total, status, created_at',
          )
          .single();
      return FtOk(
        QuotationItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } on PostgrestException catch (e) {
      return FtErr(_quotationError(e));
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<QuotationItem>> send(String quotationId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('quotations')
          .update({'status': 'sent'})
          .eq('id', quotationId)
          .eq('user_id', uid)
          .select(
            'id, customer_name, title, description, gst_percent, line_items, total, status, created_at',
          )
          .single();
      return FtOk(
        QuotationItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } on PostgrestException catch (e) {
      return FtErr(_quotationError(e));
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<QuotationItem>> updateDraft({
    required String quotationId,
    required String customerName,
    required String title,
    required List<QuotationLine> lines,
    required String description,
    required double gstPercent,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    if (customerName.trim().isEmpty || title.trim().isEmpty) {
      return const FtErr('Customer name and quotation title are required.');
    }
    if (lines.isEmpty) return const FtErr('Add at least one quotation item.');
    if (lines.any(
      (line) =>
          line.description.trim().isEmpty ||
          !line.quantity.isFinite ||
          line.quantity <= 0 ||
          !line.unitPrice.isFinite ||
          line.unitPrice < 0 ||
          !line.discountPercent.isFinite ||
          line.discountPercent < 0 ||
          line.discountPercent > 100,
    )) {
      return const FtErr('Check each item description, quantity, and price.');
    }
    final total = lines.fold<double>(0, (sum, line) => sum + line.total);
    if (!total.isFinite ||
        !gstPercent.isFinite ||
        gstPercent < 0 ||
        gstPercent > 100) {
      return const FtErr('Quotation total or tax rate is invalid.');
    }
    try {
      final row = await _client
          .from('quotations')
          .update({
            'customer_name': customerName.trim(),
            'title': title.trim(),
            'line_items': lines.map((line) => line.toJson()).toList(),
            'total': double.parse(
              (total * (1 + gstPercent / 100)).toStringAsFixed(2),
            ),
            'description': description.trim(),
            'gst_percent': gstPercent,
          })
          .eq('id', quotationId)
          .eq('user_id', uid)
          .eq('status', 'draft')
          .select(
            'id, customer_name, title, description, gst_percent, line_items, total, status, created_at',
          )
          .maybeSingle();
      if (row == null) {
        return const FtErr('This quotation is no longer an editable draft.');
      }
      return FtOk(
        QuotationItem.fromJson(Map<String, dynamic>.from(row)),
      );
    } on PostgrestException catch (e) {
      return FtErr(_quotationError(e));
    } catch (e) {
      return FtErr('$e');
    }
  }

  String _quotationError(PostgrestException error) {
    if (error.code == '42501') {
      return 'Quotation permission denied. Apply '
          'supabase/migrations/202612060007_quotation_permissions.sql '
          'in Supabase, then retry.';
    }
    if (error.code == 'PGRST205' || error.code == 'PGRST204') {
      return 'Quotations are not set up in Supabase yet. Apply '
          'supabase/migrations/202612040008_quotations_and_expense_approval.sql '
          'in the Supabase SQL Editor, then try again. Details: ${error.message}';
    }
    return error.toString();
  }
}

class FieldOrderItem {
  const FieldOrderItem({
    required this.id,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.notes,
  });

  final String id;
  final String itemName;
  final double quantity;
  final String unit;
  final String notes;

  factory FieldOrderItem.fromJson(Map<String, dynamic> json) => FieldOrderItem(
        id: json['id'] as String,
        itemName: json['item_name'] as String,
        quantity: (json['quantity'] as num).toDouble(),
        unit: json['unit'] as String,
        notes: (json['notes'] as String?) ?? '',
      );
}

class CustomerPaymentItem {
  const CustomerPaymentItem({
    required this.id,
    required this.paymentMethod,
    required this.amount,
    required this.chequeNumber,
    required this.bankName,
    required this.notes,
  });

  final String id;
  final String paymentMethod;
  final double amount;
  final String? chequeNumber;
  final String bankName;
  final String notes;

  factory CustomerPaymentItem.fromJson(Map<String, dynamic> json) =>
      CustomerPaymentItem(
        id: json['id'] as String,
        paymentMethod: json['payment_method'] as String,
        amount: (json['amount'] as num).toDouble(),
        chequeNumber: json['cheque_number'] as String?,
        bankName: (json['bank_name'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
      );
}

class VisitTransactionsRepository {
  VisitTransactionsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<FieldOrderItem>>> listOrders(String visitId) async {
    try {
      final rows = await _client
          .from('ad_hoc_orders')
          .select('id, item_name, quantity, unit, notes')
          .eq('visit_id', visitId)
          .order('created_at', ascending: false);
      return FtOk(
        (rows as List)
            .map(
              (row) => FieldOrderItem.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<FieldOrderItem>> createOrder({
    required VisitItem visit,
    required String itemName,
    required double quantity,
    required String unit,
    String notes = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    if (itemName.trim().isEmpty || unit.trim().isEmpty || quantity <= 0) {
      return const FtErr('Item, unit and a positive quantity are required.');
    }
    try {
      final row = await _client
          .from('ad_hoc_orders')
          .insert({
            'user_id': uid,
            'attendance_id': visit.attendanceId,
            'visit_id': visit.id,
            'distributor_id': visit.distributorId,
            'item_name': itemName.trim(),
            'quantity': quantity,
            'unit': unit.trim(),
            'notes': notes.trim(),
          })
          .select('id, item_name, quantity, unit, notes')
          .single();
      return FtOk(FieldOrderItem.fromJson(Map<String, dynamic>.from(row)));
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<List<CustomerPaymentItem>>> listPayments(
    String visitId,
  ) async {
    try {
      final rows = await _client
          .from('customer_payments')
          .select('id, payment_method, amount, cheque_number, bank_name, notes')
          .eq('visit_id', visitId)
          .order('created_at', ascending: false);
      return FtOk(
        (rows as List)
            .map(
              (row) => CustomerPaymentItem.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<CustomerPaymentItem>> createPayment({
    required VisitItem visit,
    required String paymentMethod,
    required double amount,
    String chequeNumber = '',
    String bankName = '',
    String notes = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    if (amount <= 0) return const FtErr('Amount must be greater than zero.');
    if (paymentMethod == 'cheque' && chequeNumber.trim().isEmpty) {
      return const FtErr('Cheque number is required.');
    }
    try {
      final row = await _client
          .from('customer_payments')
          .insert({
            'user_id': uid,
            'attendance_id': visit.attendanceId,
            'visit_id': visit.id,
            'distributor_id': visit.distributorId,
            'payment_method': paymentMethod,
            'amount': amount,
            'cheque_number':
                paymentMethod == 'cheque' ? chequeNumber.trim() : null,
            'bank_name': paymentMethod == 'cheque' ? bankName.trim() : '',
            'notes': notes.trim(),
          })
          .select('id, payment_method, amount, cheque_number, bank_name, notes')
          .single();
      return FtOk(CustomerPaymentItem.fromJson(Map<String, dynamic>.from(row)));
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class LeaveRepository {
  LeaveRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<LeaveItem>>> listMine() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('leave_requests')
          .select('id, leave_type, start_date, end_date, reason, status')
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);
      return FtOk(
        (rows as List)
            .map((r) => LeaveItem.fromJson(Map<String, dynamic>.from(r as Map)))
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<LeaveItem>> create({
    required String leaveType,
    required String startDate,
    required String endDate,
    String reason = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('leave_requests')
          .insert({
            'user_id': uid,
            'leave_type': leaveType,
            'start_date': startDate,
            'end_date': endDate,
            'reason': reason,
            'status': 'pending',
          })
          .select('id, leave_type, start_date, end_date, reason, status')
          .single();
      return FtOk(LeaveItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class ReportsRepository {
  ReportsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<ReportItem>>> listMine() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('reports')
          .select('id, title, summary, created_at')
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);
      return FtOk(
        (rows as List)
            .map(
              (r) => ReportItem.fromJson(Map<String, dynamic>.from(r as Map)),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<ReportItem>> create({
    required String title,
    required String summary,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('reports')
          .insert({
            'user_id': uid,
            'title': title.trim(),
            'summary': summary.trim(),
          })
          .select('id, title, summary, created_at')
          .single();
      return FtOk(ReportItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('$e');
    }
  }
}

class LocationsRepository {
  LocationsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;
  final SupabaseClient _client;

  Future<FtResult<List<LocationPing>>> listMine({int limit = 50}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('locations')
          .select('id, user_id, lat, lng, label, address, shared_at')
          .eq('user_id', uid)
          .order('shared_at', ascending: false)
          .limit(limit);
      return FtOk(
        (rows as List)
            .map(
              (r) => LocationPing.fromJson(Map<String, dynamic>.from(r as Map)),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('$e');
    }
  }

  Future<FtResult<List<LiveEmployeeLocation>>> listLiveEmployees({
    int activeWithinMinutes = 2,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return const FtErr('Not signed in');
    final role = user.appMetadata['fieldtrack_role'];
    if (role != 'manager' && role != 'admin') {
      return const FtErr(
        'Manager access is required to view employee locations.',
      );
    }

    try {
      final rows = await _client.rpc(
        'get_live_employee_locations',
        params: {'p_active_within_minutes': activeWithinMinutes},
      );
      return FtOk(
        (rows as List)
            .map(
              (row) => LiveEmployeeLocation.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('Unable to load live employee locations: $e');
    }
  }

  /// Matches Next portal `shareLocation(loc, live)` insert shape.
  Future<FtResult<LocationPing>> share({
    required double lat,
    required double lng,
    bool live = true,
    DateTime? sharedAt,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('locations')
          .insert({
            'user_id': uid,
            'lat': lat,
            'lng': lng,
            'label': live ? 'Live' : 'You are here',
            'address': live ? 'Live location' : 'You are here',
            'shared_at': (sharedAt ?? DateTime.now()).toUtc().toIso8601String(),
          })
          .select('id, user_id, lat, lng, label, address, shared_at')
          .single();
      return FtOk(LocationPing.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('$e');
    }
  }

  /// Backward-compatible one-shot ping used by older UI.
  Future<FtResult<bool>> ping({
    required double lat,
    required double lng,
    String label = 'Live',
  }) async {
    final live = label == 'Live';
    final r = await share(lat: lat, lng: lng, live: live);
    return r.when(ok: (_) => const FtOk(true), err: FtErr.new);
  }
}

/// Helper: resolve today's Present attendance id for create flows.
Future<FtResult<DailyAttendance>> requireTodayPresent() async {
  final today = await AttendanceRepository().fetchToday();
  return today.when(
    ok: (a) {
      if (a == null || !a.isActivePresent) {
        return const FtErr(
          'Check in to Present attendance before this action.',
        );
      }
      return FtOk(a);
    },
    err: FtErr.new,
  );
}
