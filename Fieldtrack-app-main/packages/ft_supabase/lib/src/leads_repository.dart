import 'package:ft_core/ft_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ft_supabase_client.dart';

class LeadItem {
  const LeadItem({
    required this.id,
    required this.companyName,
    required this.contactName,
    required this.status,
    required this.source,
    required this.notes,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.email,
    this.phone,
    this.assignedTo,
    this.nextFollowUpAt,
  });

  final String id;
  final String companyName;
  final String contactName;
  final String status;
  final String source;
  final String notes;
  final String createdBy;
  final String createdAt;
  final String updatedAt;
  final String? email;
  final String? phone;
  final String? assignedTo;
  final String? nextFollowUpAt;

  factory LeadItem.fromJson(Map<String, dynamic> json) => LeadItem(
        id: json['id'] as String,
        companyName: json['company_name'] as String? ?? '',
        contactName: json['contact_name'] as String? ?? '',
        status: json['status'] as String? ?? 'new',
        source: json['source'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        createdBy: json['created_by'] as String? ?? '',
        createdAt: json['created_at'] as String? ?? '',
        updatedAt: json['updated_at'] as String? ?? '',
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        assignedTo: json['assigned_to'] as String?,
        nextFollowUpAt: json['next_follow_up_at'] as String?,
      );
}

class LeadEmployee {
  const LeadEmployee({
    required this.id,
    required this.fullName,
    required this.employeeCode,
    required this.email,
  });

  final String id;
  final String fullName;
  final String employeeCode;
  final String email;

  String get label => fullName.isEmpty
      ? email
      : '$fullName${employeeCode.isEmpty ? '' : ' · $employeeCode'}';

  factory LeadEmployee.fromJson(Map<String, dynamic> json) => LeadEmployee(
        id: json['id'] as String,
        fullName: json['full_name'] as String? ?? '',
        employeeCode: json['employee_code'] as String? ?? '',
        email: json['email'] as String? ?? '',
      );
}

class LeadFollowUpItem {
  const LeadFollowUpItem({
    required this.id,
    required this.createdBy,
    required this.activityType,
    required this.notes,
    required this.createdAt,
    this.nextFollowUpAt,
  });

  final String id;
  final String createdBy;
  final String activityType;
  final String notes;
  final String createdAt;
  final String? nextFollowUpAt;

  factory LeadFollowUpItem.fromJson(Map<String, dynamic> json) =>
      LeadFollowUpItem(
        id: json['id'] as String,
        createdBy: json['created_by'] as String,
        activityType: json['activity_type'] as String,
        notes: json['notes'] as String,
        createdAt: json['created_at'] as String,
        nextFollowUpAt: json['next_follow_up_at'] as String?,
      );
}

class LeadsRepository {
  LeadsRepository({SupabaseClient? client})
      : _client = client ?? FtSupabase.client;

  final SupabaseClient _client;

  Future<FtResult<List<LeadItem>>> list() async {
    try {
      final rows = await _client
          .from('leads')
          .select()
          .order('updated_at', ascending: false)
          .limit(200);
      return FtOk(
        (rows as List)
            .map((row) => LeadItem.fromJson(
                  Map<String, dynamic>.from(row as Map),
                ))
            .toList(),
      );
    } catch (e) {
      return FtErr('Could not load leads: $e');
    }
  }

  Future<FtResult<List<LeadEmployee>>> listEmployees() async {
    try {
      final rows = await _client
          .from('profiles')
          .select('id, full_name, employee_code, email')
          .order('full_name');
      return FtOk(
        (rows as List)
            .map((row) => LeadEmployee.fromJson(
                  Map<String, dynamic>.from(row as Map),
                ))
            .toList(),
      );
    } catch (e) {
      return FtErr('Could not load employees for lead assignment: $e');
    }
  }

  Future<FtResult<LeadItem>> save({
    String? id,
    required String companyName,
    required String contactName,
    required String email,
    required String phone,
    required String status,
    required String source,
    required String notes,
    required String? assignedTo,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const FtErr('Not signed in');

    final values = <String, dynamic>{
      'company_name': companyName.trim(),
      'customer_name': companyName.trim(),
      'contact_name': contactName.trim(),
      'email': email.trim().isEmpty ? null : email.trim(),
      'phone': phone.trim().isEmpty ? null : phone.trim(),
      'status': status,
      'source': source.trim(),
      'notes': notes.trim(),
      'assigned_to': assignedTo ?? userId,
    };
    try {
      final row = id == null
          ? await _client
              .from('leads')
              .insert({...values, 'created_by': userId})
              .select()
              .single()
          : await _client
              .from('leads')
              .update(values)
              .eq('id', id)
              .select()
              .single();
      return FtOk(LeadItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('Could not save lead: $e');
    }
  }

  Future<FtResult<LeadItem>> updateStatus({
    required String id,
    required String status,
  }) async {
    try {
      final row = await _client
          .from('leads')
          .update({
            'status': status,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .select()
          .single();
      return FtOk(LeadItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('Could not update lead status: $e');
    }
  }

  Future<FtResult<LeadItem>> assign({
    required String id,
    required String? employeeId,
  }) async {
    try {
      final row = await _client
          .from('leads')
          .update({'assigned_to': employeeId})
          .eq('id', id)
          .select()
          .single();
      return FtOk(LeadItem.fromJson(Map<String, dynamic>.from(row as Map)));
    } catch (e) {
      return FtErr('Could not assign lead: $e');
    }
  }

  Future<FtResult<List<LeadFollowUpItem>>> followUps(String leadId) async {
    try {
      final rows = await _client
          .from('lead_follow_ups')
          .select()
          .eq('lead_id', leadId)
          .order('created_at', ascending: false)
          .limit(100);
      return FtOk(
        (rows as List)
            .map((row) => LeadFollowUpItem.fromJson(
                  Map<String, dynamic>.from(row as Map),
                ))
            .toList(),
      );
    } catch (e) {
      return FtErr('Could not load lead follow-ups: $e');
    }
  }

  Future<FtResult<LeadFollowUpItem>> addFollowUp({
    required String leadId,
    required String activityType,
    required String notes,
    DateTime? nextFollowUpAt,
  }) async {
    try {
      final row = await _client.rpc(
        'create_lead_follow_up',
        params: {
          'p_lead_id': leadId,
          'p_activity_type': activityType,
          'p_notes': notes.trim(),
          'p_next_follow_up_at': nextFollowUpAt?.toUtc().toIso8601String(),
        },
      );
      if (row is Map) {
        return FtOk(
          LeadFollowUpItem.fromJson(Map<String, dynamic>.from(row)),
        );
      }
      if (row is List && row.isNotEmpty && row.first is Map) {
        return FtOk(LeadFollowUpItem.fromJson(
          Map<String, dynamic>.from(row.first as Map),
        ));
      }
      return const FtErr('The server returned an invalid follow-up response.');
    } catch (e) {
      return FtErr('Could not save lead follow-up: $e');
    }
  }
}
