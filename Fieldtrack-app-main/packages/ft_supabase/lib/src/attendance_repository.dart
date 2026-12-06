import 'package:ft_core/ft_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ft_supabase_client.dart';

class AttendanceRepository {
  AttendanceRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;

  final SupabaseClient _client;

  /// Today's calendar date in Asia/Kolkata (approx via UTC+5:30 offset).
  static String todayWorkDate() {
    final now = DateTime.now().toUtc().add(
          const Duration(hours: 5, minutes: 30),
        );
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<FtResult<DailyAttendance?>> fetchToday() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    final workDate = todayWorkDate();
    try {
      final row = await _client
          .from('attendance')
          .select(
            'id, user_id, work_date, attendance_status, check_in, check_out, '
            'face_verified_at, face_match_distance, check_in_photo, '
            'check_out_work_photo_path',
          )
          .eq('user_id', uid)
          .eq('work_date', workDate)
          .eq('is_daily_record', true)
          .maybeSingle();
      if (row == null) return const FtOk(null);
      return FtOk(
        DailyAttendance.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (e) {
      return FtErr('Failed to load attendance: $e');
    }
  }

  /// Present check-in after a successful face verification recorded by the API.
  Future<FtResult<DailyAttendance>> checkInPresent({
    required double lat,
    required double lng,
    required String faceVerifiedAtIso,
    required double faceMatchDistance,
    required String faceVerifyEventId,
    String workType = 'field_work',
    String? workingArea,
    String? travelMode,
    String dayRemarks = '',
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    final workDate = todayWorkDate();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final normalizedWorkingArea = workingArea?.trim();
    final normalizedTravelMode = travelMode?.trim();
    try {
      final payload = <String, dynamic>{
        'user_id': uid,
        'work_date': workDate,
        'date': workDate,
        'is_daily_record': true,
        'attendance_status': 'present',
        'check_in': nowIso,
        'check_in_lat': lat,
        'check_in_lng': lng,
        'check_in_photo': '',
        'face_verified_at': faceVerifiedAtIso,
        'face_match_distance': faceMatchDistance,
        'face_verify_event_id': faceVerifyEventId,
        'work_type': workType,
        'working_area': normalizedWorkingArea?.isNotEmpty == true
            ? normalizedWorkingArea
            : null,
        'travel_mode': normalizedTravelMode?.isNotEmpty == true
            ? normalizedTravelMode
            : null,
        'day_remarks': dayRemarks,
      };
      Object? response;
      try {
        response =
            await _client.from('attendance').insert(payload).select().single();
      } on PostgrestException catch (e) {
        if (e.code != 'PGRST204' ||
            !e.message.contains("Could not find the 'date' column")) {
          rethrow;
        }
        final workDatePayload = Map<String, dynamic>.from(payload)
          ..remove('date');
        response = await _client
            .from('attendance')
            .insert(workDatePayload)
            .select()
            .single();
      }
      final row = Map<String, dynamic>.from(response as Map);
      return FtOk(DailyAttendance.fromJson(row));
    } catch (e) {
      if (e is PostgrestException &&
          e.code == '23502' &&
          e.message.contains('column "date"')) {
        return const FtErr(
          'Check-in is blocked by the legacy attendance.date constraint. '
          'Apply supabase/migrations/202612010001_legacy_attendance_date_compat.sql '
          'in your Supabase project, then retry.',
        );
      }
      return FtErr('Check-in failed: $e');
    }
  }

  Future<FtResult<DailyAttendance>> checkOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String checkoutPhotoPath,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    try {
      final row = await _client
          .from('attendance')
          .update({
            'check_out': nowIso,
            'check_out_lat': lat,
            'check_out_lng': lng,
            'check_out_work_photo_path': checkoutPhotoPath,
          })
          .eq('id', attendanceId)
          .select()
          .single();
      return FtOk(
        DailyAttendance.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (e) {
      return FtErr('Check-out failed: $e');
    }
  }

  Future<FtResult<List<DailyAttendance>>> history({int limit = 30}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final rows = await _client
          .from('attendance')
          .select(
            'id, user_id, work_date, attendance_status, check_in, check_out, '
            'face_verified_at, face_match_distance, check_in_photo, '
            'check_out_work_photo_path',
          )
          .eq('user_id', uid)
          .eq('is_daily_record', true)
          .order('work_date', ascending: false)
          .limit(limit);
      final list = (rows as List)
          .map(
            (r) =>
                DailyAttendance.fromJson(Map<String, dynamic>.from(r as Map)),
          )
          .toList();
      return FtOk(list);
    } catch (e) {
      return FtErr('Failed to load history: $e');
    }
  }
}
