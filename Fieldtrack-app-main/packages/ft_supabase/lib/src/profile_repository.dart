import 'package:ft_core/ft_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ft_supabase_client.dart';

class ProfileRepository {
  ProfileRepository({SupabaseClient? client}) : _client = client ?? FtSupabase.client;

  final SupabaseClient _client;

  Future<FtResult<EmployeeProfile>> fetchMine() async {
    final uid = _client.auth.currentUser?.id;
    final email = _client.auth.currentUser?.email ?? '';
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('profiles')
          .select('id, full_name, employee_code, email, location_sharing')
          .eq('id', uid)
          .maybeSingle();
      if (row == null) {
        return FtOk(EmployeeProfile(id: uid, email: email));
      }
      final map = Map<String, dynamic>.from(row as Map);
      map['email'] = (map['email'] as String?)?.isNotEmpty == true
          ? map['email']
          : email;
      return FtOk(EmployeeProfile.fromJson(map));
    } catch (e) {
      return FtErr('Failed to load profile: $e');
    }
  }

  Future<FtResult<EmployeeProfile>> setLocationSharing(bool enabled) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const FtErr('Not signed in');
    try {
      final row = await _client
          .from('profiles')
          .update({'location_sharing': enabled})
          .eq('id', uid)
          .select('id, full_name, employee_code, email, location_sharing')
          .single();
      final map = Map<String, dynamic>.from(row as Map);
      map['email'] ??= _client.auth.currentUser?.email ?? '';
      return FtOk(EmployeeProfile.fromJson(map));
    } catch (e) {
      return FtErr('Could not update location sharing: $e');
    }
  }
}
