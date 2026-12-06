import 'package:ft_core/ft_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ft_supabase_client.dart';

class WorkSiteItem {
  const WorkSiteItem({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.active,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final bool active;

  factory WorkSiteItem.fromJson(Map<String, dynamic> json) => WorkSiteItem(
        id: json['id'] as String,
        name: json['name'] as String,
        address: json['address'] as String? ?? '',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        active: json['active'] as bool? ?? true,
      );
}

class EmployeeWorkSiteAssignment {
  const EmployeeWorkSiteAssignment({
    required this.id,
    required this.name,
    required this.employeeCode,
    this.workSiteId,
  });

  final String id;
  final String name;
  final String employeeCode;
  final String? workSiteId;

  factory EmployeeWorkSiteAssignment.fromJson(Map<String, dynamic> json) =>
      EmployeeWorkSiteAssignment(
        id: json['id'] as String,
        name: (json['full_name'] as String?) ?? '',
        employeeCode: (json['employee_code'] as String?) ?? '',
        workSiteId: json['work_site_id'] as String?,
      );
}

class WorkSitesRepository {
  WorkSitesRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;

  final SupabaseClient _client;

  Future<FtResult<List<WorkSiteItem>>> list() async {
    try {
      final rows = await _client
          .from('work_sites')
          .select('id, name, address, latitude, longitude, active')
          .order('name');
      return FtOk(
        (rows as List)
            .map(
              (row) => WorkSiteItem.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('Could not load worksites: $e');
    }
  }

  Future<FtResult<List<EmployeeWorkSiteAssignment>>> listEmployees() async {
    try {
      final rows = await _client
          .from('profiles')
          .select('id, full_name, employee_code, work_site_id')
          .order('full_name');
      return FtOk(
        (rows as List)
            .map(
              (row) => EmployeeWorkSiteAssignment.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
      );
    } catch (e) {
      return FtErr('Could not load employee worksite assignments: $e');
    }
  }

  Future<FtResult<WorkSiteItem?>> assignedToCurrentEmployee() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final profile = await _client
          .from('profiles')
          .select('work_site_id')
          .eq('id', uid)
          .maybeSingle();
      final workSiteId = profile?['work_site_id'] as String?;
      if (workSiteId == null) return const FtOk(null);

      final row = await _client
          .from('work_sites')
          .select('id, name, address, latitude, longitude, active')
          .eq('id', workSiteId)
          .eq('active', true)
          .maybeSingle();
      if (row == null) return const FtOk(null);
      return FtOk(
        WorkSiteItem.fromJson(Map<String, dynamic>.from(row as Map)),
      );
    } catch (e) {
      return FtErr('Could not load assigned worksite: $e');
    }
  }

  Future<FtResult<WorkSiteItem>> save({
    String? id,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final values = <String, dynamic>{
        'name': name.trim(),
        'address': address.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      final response = id == null
          ? await _client.from('work_sites').insert(values).select().single()
          : await _client
              .from('work_sites')
              .update(values)
              .eq('id', id)
              .select()
              .single();
      return FtOk(WorkSiteItem.fromJson(
        Map<String, dynamic>.from(response as Map),
      ));
    } catch (e) {
      return FtErr('Could not save worksite: $e');
    }
  }

  Future<FtResult<bool>> assignEmployee({
    required String employeeId,
    required String? workSiteId,
  }) async {
    try {
      await _client
          .from('profiles')
          .update({'work_site_id': workSiteId}).eq('id', employeeId);
      return const FtOk(true);
    } catch (e) {
      return FtErr('Could not assign employee worksite: $e');
    }
  }
}
