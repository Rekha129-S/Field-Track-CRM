import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../localization/employee_strings.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.profile,
    required this.face,
    required this.onOpenLiveTracking,
    required this.onSignOut,
    required this.onOpenNotifications,
    required this.onThemePreferenceChanged,
    required this.onLanguagePreferenceChanged,
  });

  final EmployeeProfile? profile;
  final FaceStatus? face;
  final VoidCallback onOpenLiveTracking;
  final VoidCallback onSignOut;
  final VoidCallback onOpenNotifications;
  final ValueChanged<String> onThemePreferenceChanged;
  final ValueChanged<String> onLanguagePreferenceChanged;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _privacyExpanded = false;
  bool _workExpanded = false;
  bool _bankExpanded = false;
  bool _emergencyExpanded = false;
  bool _salaryExpanded = false;
  bool _payrollExpanded = false;
  bool _savingPreference = false;
  bool _savingProfileDetails = false;
  String? _themePreference;
  String? _languagePreference;

  String _metadataValue(String key, {String fallback = 'Not provided'}) {
    final value = FtSupabase.user?.userMetadata?[key];
    return value is String && value.trim().isNotEmpty
        ? value.trim()
        : employeeText(context, fallback);
  }

  String _storedMetadataValue(String key) {
    final value = FtSupabase.user?.userMetadata?[key];
    return value is String ? value.trim() : '';
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final user = FtSupabase.user;
    final name = _metadataValue(
      'full_name',
      fallback: (profile?.fullName?.trim().isNotEmpty ?? false)
          ? profile!.fullName!.trim()
          : (profile?.email ??
              user?.email ??
              employeeText(context, 'Employee')),
    );
    final email = _metadataValue(
      'contact_email',
      fallback: (profile?.email ?? user?.email ?? '').trim(),
    );
    final employeeId = profile?.employeeCode?.trim();
    final phone = _metadataValue(
      'phone',
      fallback: (user?.phone ?? '').trim(),
    );
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final jobTitle = _metadataValue('job_title',
        fallback: employeeText(context, 'Employee'));
    final department = _metadataValue(
      'department',
      fallback: _metadataValue(
        'team',
        fallback: employeeText(context, 'Not provided'),
      ),
    );
    final company = _metadataValue(
      'company_name',
      fallback: employeeText(context, 'Not provided'),
    );
    final themePreference = _themePreference ??
        _metadataValue('theme_preference', fallback: 'Light');
    final languagePreference = _languagePreference ??
        _metadataValue('language_preference', fallback: 'English');
    final nameParts = name.split(RegExp(r'\s+'));
    final firstName = _metadataValue('first_name', fallback: nameParts.first);
    final lastName = _metadataValue(
      'last_name',
      fallback: nameParts.length > 1 ? nameParts.skip(1).join(' ') : '',
    );

    return Scaffold(
      backgroundColor: FtTheme.canvas(context),
      appBar: AppBar(
        toolbarHeight: 58,
        centerTitle: true,
        foregroundColor: FtTheme.primaryText(context),
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: PopupMenuButton<String>(
          tooltip: employeeText(context, 'Menu'),
          icon: const Icon(Icons.menu_rounded, size: 25),
          onSelected: (value) {
            switch (value) {
              case 'notifications':
                widget.onOpenNotifications();
                break;
              case 'tracking':
                widget.onOpenLiveTracking();
                break;
              case 'sign_out':
                widget.onSignOut();
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'notifications',
              child: ListTile(
                leading: Icon(Icons.notifications_outlined),
                title: Text(employeeText(context, 'Notifications')),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'tracking',
              child: ListTile(
                leading: Icon(Icons.my_location_outlined),
                title: Text(employeeText(context, 'Live tracking')),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'sign_out',
              child: ListTile(
                leading: Icon(Icons.logout_rounded),
                title: Text(employeeText(context, 'Sign out')),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_on_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
            SizedBox(width: 4),
            Flexible(
              child: Text(
                'FieldTrack',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: widget.onOpenNotifications,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded, size: 26),
                Positioned(
                  right: -1,
                  top: -1,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF3340),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFF168DF4),
              child: Icon(Icons.person_rounded, color: Colors.white, size: 21),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: employeeText(context, 'Back'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded, size: 24),
              ),
              Expanded(
                child: Text(
                  employeeText(context, 'Employee Profile'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: FtTheme.primaryText(context),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _ProfileIdentityCard(
            name: name,
            jobTitle: jobTitle,
            department: department,
            employeeId: employeeId?.isNotEmpty == true
                ? employeeId!
                : employeeText(context, 'Not assigned'),
            dateOfJoining: _metadataValue('date_of_joining'),
            email:
                email.isEmpty ? employeeText(context, 'Not provided') : email,
            phone:
                phone.isEmpty ? employeeText(context, 'Not provided') : phone,
            location: _metadataValue('location'),
            initial: initial,
          ),
          const SizedBox(height: 12),
          _ProfileBasicInformationCard(
            onEdit: _savingProfileDetails
                ? null
                : () => _editProfileFields(
                      title: 'Basic Information',
                      fields: [
                        _EditableProfileField(
                          'first_name',
                          'First Name',
                          _storedMetadataValue('first_name').isNotEmpty
                              ? _storedMetadataValue('first_name')
                              : firstName,
                        ),
                        _EditableProfileField(
                          'last_name',
                          'Last Name',
                          _storedMetadataValue('last_name').isNotEmpty
                              ? _storedMetadataValue('last_name')
                              : lastName,
                        ),
                        _EditableProfileField(
                          'contact_email',
                          'Contact Email',
                          _storedMetadataValue('contact_email').isNotEmpty
                              ? _storedMetadataValue('contact_email')
                              : email,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        _EditableProfileField(
                          'phone',
                          'Mobile Number',
                          _storedMetadataValue('phone').isNotEmpty
                              ? _storedMetadataValue('phone')
                              : phone,
                          keyboardType: TextInputType.phone,
                        ),
                        _EditableProfileField(
                          'date_of_birth',
                          'Date of Birth',
                          _storedMetadataValue('date_of_birth'),
                        ),
                        _EditableProfileField(
                          'gender',
                          'Gender',
                          _storedMetadataValue('gender'),
                        ),
                        _EditableProfileField(
                          'address_line_1',
                          'Address Line 1',
                          _storedMetadataValue('address_line_1'),
                        ),
                        _EditableProfileField(
                          'address_line_2',
                          'Address Line 2',
                          _storedMetadataValue('address_line_2'),
                        ),
                        _EditableProfileField(
                          'city',
                          'City',
                          _storedMetadataValue('city'),
                        ),
                        _EditableProfileField(
                          'state',
                          'State',
                          _storedMetadataValue('state'),
                        ),
                        _EditableProfileField(
                          'country',
                          'Country',
                          _storedMetadataValue('country'),
                        ),
                      ],
                    ),
            firstName: firstName,
            lastName: lastName,
            email:
                email.isEmpty ? employeeText(context, 'Not provided') : email,
            phone:
                phone.isEmpty ? employeeText(context, 'Not provided') : phone,
            dateOfBirth: _metadataValue('date_of_birth'),
            gender: _metadataValue('gender'),
            addressLine1: _metadataValue('address_line_1'),
            addressLine2: _metadataValue('address_line_2'),
            city: _metadataValue('city'),
            state: _metadataValue('state'),
            country: _metadataValue('country'),
          ),
          const SizedBox(height: 10),
          _ProfileWorkInformationCard(
            expanded: _workExpanded,
            onTap: () => setState(() => _workExpanded = !_workExpanded),
            onEdit: _savingProfileDetails
                ? null
                : () => _editProfileFields(
                      title: 'Work Information',
                      fields: [
                        _EditableProfileField(
                          'company_name',
                          'Company',
                          _storedMetadataValue('company_name'),
                        ),
                        _EditableProfileField(
                          'job_title',
                          'Job Title',
                          _storedMetadataValue('job_title'),
                        ),
                        _EditableProfileField(
                          'department',
                          'Department',
                          _storedMetadataValue('department'),
                        ),
                        _EditableProfileField(
                          'reporting_manager',
                          'Reporting Manager',
                          _storedMetadataValue('reporting_manager'),
                        ),
                        _EditableProfileField(
                          'date_of_joining',
                          'Date of Joining',
                          _storedMetadataValue('date_of_joining'),
                        ),
                      ],
                    ),
            company: company,
            jobTitle: jobTitle,
            department: department,
            employeeId: employeeId?.isNotEmpty == true
                ? employeeId!
                : employeeText(context, 'Not assigned'),
            dateOfJoining: _metadataValue('date_of_joining'),
            manager: _metadataValue('reporting_manager'),
          ),
          const SizedBox(height: 10),
          _ProfileOptionSection(
            title: employeeText(context, 'Bank Details'),
            icon: Icons.account_balance_outlined,
            subtitle: employeeText(
              context,
              'Bank account and payment information.',
            ),
            expanded: _bankExpanded,
            onTap: () => setState(() => _bankExpanded = !_bankExpanded),
            onEdit: _savingProfileDetails
                ? null
                : () => _editProfileFields(
                      title: 'Bank Details',
                      fields: [
                        _EditableProfileField(
                          'bank_account_holder',
                          'Account Holder',
                          _storedMetadataValue('bank_account_holder'),
                        ),
                        _EditableProfileField(
                          'bank_name',
                          'Bank Name',
                          _storedMetadataValue('bank_name'),
                        ),
                        _EditableProfileField(
                          'bank_account_number',
                          'Account Number',
                          _storedMetadataValue('bank_account_number'),
                          keyboardType: TextInputType.number,
                        ),
                        _EditableProfileField(
                          'ifsc_code',
                          'IFSC Code',
                          _storedMetadataValue('ifsc_code'),
                        ),
                      ],
                    ),
            children: [
              _ProfileLabelValue(
                label: employeeText(context, 'Account Holder'),
                value: _metadataValue('bank_account_holder'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Bank Name'),
                value: _metadataValue('bank_name'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Account Number'),
                value: _metadataValue('bank_account_number'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'IFSC Code'),
                value: _metadataValue('ifsc_code'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ProfileOptionSection(
            title: employeeText(context, 'Emergency Contact'),
            icon: Icons.emergency_outlined,
            subtitle: employeeText(
              context,
              'Person to contact in an emergency.',
            ),
            expanded: _emergencyExpanded,
            onTap: () => setState(
              () => _emergencyExpanded = !_emergencyExpanded,
            ),
            onEdit: _savingProfileDetails
                ? null
                : () => _editProfileFields(
                      title: 'Emergency Contact',
                      fields: [
                        _EditableProfileField(
                          'emergency_contact_name',
                          'Name',
                          _storedMetadataValue('emergency_contact_name'),
                        ),
                        _EditableProfileField(
                          'emergency_contact_relationship',
                          'Relationship',
                          _storedMetadataValue(
                            'emergency_contact_relationship',
                          ),
                        ),
                        _EditableProfileField(
                          'emergency_contact_phone',
                          'Mobile Number',
                          _storedMetadataValue('emergency_contact_phone'),
                          keyboardType: TextInputType.phone,
                        ),
                      ],
                    ),
            children: [
              _ProfileLabelValue(
                label: employeeText(context, 'Name'),
                value: _metadataValue('emergency_contact_name'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Relationship'),
                value: _metadataValue('emergency_contact_relationship'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Mobile Number'),
                value: _metadataValue('emergency_contact_phone'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ProfileOptionSection(
            title: employeeText(context, 'Salary'),
            icon: Icons.payments_outlined,
            subtitle: employeeText(
              context,
              'Salary details provided by your employer.',
            ),
            expanded: _salaryExpanded,
            onTap: () => setState(() => _salaryExpanded = !_salaryExpanded),
            onEdit: _savingProfileDetails
                ? null
                : () => _editProfileFields(
                      title: 'Salary',
                      fields: [
                        _EditableProfileField(
                          'basic_salary',
                          'Basic Salary',
                          _storedMetadataValue('basic_salary'),
                          keyboardType: TextInputType.number,
                        ),
                        _EditableProfileField(
                          'salary_allowances',
                          'Allowances',
                          _storedMetadataValue('salary_allowances'),
                          keyboardType: TextInputType.number,
                        ),
                        _EditableProfileField(
                          'salary_deductions',
                          'Deductions',
                          _storedMetadataValue('salary_deductions'),
                          keyboardType: TextInputType.number,
                        ),
                        _EditableProfileField(
                          'net_salary',
                          'Net Salary',
                          _storedMetadataValue('net_salary'),
                          keyboardType: TextInputType.number,
                        ),
                      ],
                    ),
            children: [
              _ProfileLabelValue(
                label: employeeText(context, 'Basic Salary'),
                value: _metadataValue('basic_salary'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Allowances'),
                value: _metadataValue('salary_allowances'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Deductions'),
                value: _metadataValue('salary_deductions'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Net Salary'),
                value: _metadataValue('net_salary'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ProfileOptionSection(
            title: employeeText(context, 'Payroll'),
            icon: Icons.receipt_long_outlined,
            subtitle: employeeText(context, 'Payslip and payment status.'),
            expanded: _payrollExpanded,
            onTap: () => setState(() => _payrollExpanded = !_payrollExpanded),
            onEdit: _savingProfileDetails
                ? null
                : () => _editProfileFields(
                      title: 'Payroll',
                      fields: [
                        _EditableProfileField(
                          'payroll_status',
                          'Payroll Status',
                          _storedMetadataValue('payroll_status'),
                        ),
                        _EditableProfileField(
                          'pay_period',
                          'Pay Period',
                          _storedMetadataValue('pay_period'),
                        ),
                        _EditableProfileField(
                          'payment_date',
                          'Payment Date',
                          _storedMetadataValue('payment_date'),
                        ),
                      ],
                    ),
            children: [
              _ProfileLabelValue(
                label: employeeText(context, 'Payroll Status'),
                value: _metadataValue(
                  'payroll_status',
                  fallback: employeeText(context, 'Not connected'),
                ),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Pay Period'),
                value: _metadataValue('pay_period'),
              ),
              _ProfileLabelValue(
                label: employeeText(context, 'Payment Date'),
                value: _metadataValue('payment_date'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ProfileSectionCard(
            title: employeeText(context, 'App Settings'),
            icon: Icons.tune_rounded,
            children: [
              _ProfileSettingsRow(
                icon: Icons.notifications_rounded,
                title: employeeText(context, 'Notifications'),
                trailing: FtAppIcon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onTap: widget.onOpenNotifications,
              ),
              _ProfileSettingsRow(
                icon: Icons.language_rounded,
                title: employeeText(context, 'Language'),
                trailing: _SettingValue(value: languagePreference),
                onTap: _savingPreference
                    ? null
                    : () => _choosePreference(
                          title: 'Language',
                          key: 'language_preference',
                          current: languagePreference,
                          options: const [
                            'English',
                            'Hindi',
                            'Kannada',
                            'Tamil',
                          ],
                        ),
              ),
              _ProfileSettingsRow(
                icon: Icons.palette_rounded,
                title: employeeText(context, 'Theme'),
                trailing: _SettingValue(
                  value: themePreference,
                  icon: themePreference == 'Dark'
                      ? Icons.dark_mode_rounded
                      : Icons.wb_sunny_rounded,
                  iconColor: themePreference == 'Dark'
                      ? Theme.of(context).colorScheme.primary
                      : const Color(0xFFFFA51F),
                ),
                onTap: _savingPreference
                    ? null
                    : () => _choosePreference(
                          title: 'Theme',
                          key: 'theme_preference',
                          current: themePreference,
                          options: const ['Light', 'Dark'],
                        ),
              ),
              _ProfileSettingsRow(
                icon: Icons.shield_rounded,
                title: employeeText(context, 'Privacy & Security'),
                trailing: FtAppIcon(
                  _privacyExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.chevron_right_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onTap: () =>
                    setState(() => _privacyExpanded = !_privacyExpanded),
              ),
              if (_privacyExpanded) ...[
                Divider(height: 1, color: FtTheme.outline(context)),
                _PrivacyAndSecurityDetails(
                  profile: profile,
                  face: widget.face,
                  onOpenLiveTracking: widget.onOpenLiveTracking,
                ),
              ],
              _ProfileSettingsRow(
                icon: Icons.info_rounded,
                title: employeeText(context, 'About'),
                trailing: FtAppIcon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onTap: _showAbout,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: widget.onSignOut,
              icon: const FtAppIcon(Icons.logout_rounded),
              label: Text(employeeText(context, 'Logout')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFC51F36),
                backgroundColor: FtTheme.isDark(context)
                    ? const Color(0xFF3B202B)
                    : const Color(0xFFFCE9EF),
                side: const BorderSide(color: Color(0xFFF2AFC1)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editProfileFields({
    required String title,
    required List<_EditableProfileField> fields,
  }) async {
    final controllers = {
      for (final field in fields)
        field.key: TextEditingController(text: field.value),
    };
    try {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(employeeText(dialogContext, title)),
          content: SizedBox(
            width: double.maxFinite,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final field in fields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                          controller: controllers[field.key],
                          keyboardType: field.keyboardType,
                          decoration: InputDecoration(
                            labelText: employeeText(dialogContext, field.label),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(employeeText(dialogContext, 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(employeeText(dialogContext, 'Save')),
            ),
          ],
        ),
      );
      if (shouldSave != true || !mounted) return;

      final user = FtSupabase.user;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(employeeText(context, 'Sign in to save changes.'))),
        );
        return;
      }

      final updates = {
        for (final field in fields)
          field.key: controllers[field.key]!.text.trim(),
      };
      final firstName =
          updates['first_name'] ?? _storedMetadataValue('first_name');
      final lastName =
          updates['last_name'] ?? _storedMetadataValue('last_name');
      if (updates.containsKey('first_name') ||
          updates.containsKey('last_name')) {
        updates['full_name'] = [firstName, lastName]
            .where((part) => part.trim().isNotEmpty)
            .join(' ')
            .trim();
      }

      setState(() => _savingProfileDetails = true);
      final metadata = Map<String, dynamic>.from(user.userMetadata ?? {})
        ..addAll(updates);
      await FtSupabase.client.auth.updateUser(UserAttributes(data: metadata));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(employeeText(context, 'Profile updated.'))),
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${employeeText(context, 'Could not update profile')}: ${error.message}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingProfileDetails = false);
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  Future<void> _choosePreference({
    required String title,
    required String key,
    required String current,
    required List<String> options,
  }) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: FtTheme.outline(context),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${employeeText(context, 'Choose')} ${employeeText(context, title)}',
                style: TextStyle(
                  color: FtTheme.primaryText(context),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              for (final option in options)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(employeeText(context, option)),
                  trailing: option == current
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(option),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null || selected == current) return;

    final user = FtSupabase.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save this preference.')),
      );
      return;
    }

    setState(() => _savingPreference = true);
    final userMetadata = Map<String, dynamic>.from(user.userMetadata ?? {})
      ..[key] = selected;
    try {
      await FtSupabase.client.auth.updateUser(
        UserAttributes(data: userMetadata),
      );
      if (!mounted) return;
      setState(() {
        if (key == 'theme_preference') {
          _themePreference = selected;
        } else {
          _languagePreference = selected;
        }
      });
      if (key == 'theme_preference') {
        widget.onThemePreferenceChanged(selected);
      } else {
        widget.onLanguagePreferenceChanged(selected);
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save $title: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save $title: $error')),
      );
    } finally {
      if (mounted) setState(() => _savingPreference = false);
    }
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Fildo',
      applicationLegalese: 'by OnTym',
      children: const [
        Text('Employee workspace for FieldTrack.'),
      ],
    );
  }
}

class _EditableProfileField {
  const _EditableProfileField(
    this.key,
    this.label,
    this.value, {
    this.keyboardType,
  });

  final String key;
  final String label;
  final String value;
  final TextInputType? keyboardType;
}

class _ProfileIdentityCard extends StatelessWidget {
  const _ProfileIdentityCard({
    required this.name,
    required this.jobTitle,
    required this.department,
    required this.employeeId,
    required this.dateOfJoining,
    required this.email,
    required this.phone,
    required this.location,
    required this.initial,
  });

  final String name;
  final String jobTitle;
  final String department;
  final String employeeId;
  final String dateOfJoining;
  final String email;
  final String phone;
  final String location;
  final String initial;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FtTheme.outline(context)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: FtTheme.raisedSurface(context),
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: Color(0xFF168DF4),
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: FtTheme.primaryText(context),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF218343),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              employeeText(context, 'Active'),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      _ProfileMetaRow(
                        icon: Icons.work_outline_rounded,
                        value: jobTitle,
                      ),
                      const SizedBox(height: 3),
                      _ProfileMetaRow(
                        icon: Icons.groups_2_outlined,
                        value: department,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(height: 18, color: FtTheme.outline(context)),
            LayoutBuilder(
              builder: (context, constraints) {
                final left = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ProfileSummaryLine(
                      icon: Icons.badge_outlined,
                      label: employeeText(context, 'Employee ID'),
                      value: employeeId,
                    ),
                    const SizedBox(height: 9),
                    _ProfileSummaryLine(
                      icon: Icons.calendar_month_outlined,
                      label: employeeText(context, 'Date of Joining'),
                      value: dateOfJoining,
                    ),
                  ],
                );
                final right = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employeeText(context, 'Contact Information'),
                      style: TextStyle(
                        color: FtTheme.primaryText(context),
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    _ProfileInfoRow(icon: Icons.call_outlined, value: phone),
                    _ProfileInfoRow(icon: Icons.mail_outline, value: email),
                    _ProfileInfoRow(
                      icon: Icons.location_on_outlined,
                      value: location,
                    ),
                  ],
                );
                if (constraints.maxWidth < 320) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      left,
                      Divider(height: 18, color: FtTheme.outline(context)),
                      right,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: left),
                    SizedBox(
                      height: 94,
                      child: VerticalDivider(
                        width: 20,
                        color: FtTheme.outline(context),
                      ),
                    ),
                    Expanded(child: right),
                  ],
                );
              },
            ),
          ],
        ),
      );
}

class _ProfileMetaRow extends StatelessWidget {
  const _ProfileMetaRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 17, color: FtTheme.primaryText(context)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: FtTheme.primaryText(context),
                fontSize: 13,
              ),
            ),
          ),
        ],
      );
}

class _ProfileSummaryLine extends StatelessWidget {
  const _ProfileSummaryLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: FtTheme.secondaryText(context)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: FtTheme.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: FtTheme.primaryText(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

class _ProfileBasicInformationCard extends StatelessWidget {
  const _ProfileBasicInformationCard({
    required this.onEdit,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.dateOfBirth,
    required this.gender,
    required this.addressLine1,
    required this.addressLine2,
    required this.city,
    required this.state,
    required this.country,
  });

  final VoidCallback? onEdit;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String dateOfBirth;
  final String gender;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String state;
  final String country;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FtTheme.outline(context)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  color: FtTheme.primaryText(context),
                  size: 29,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employeeText(context, 'Basic Information'),
                        style: TextStyle(
                          color: FtTheme.primaryText(context),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        employeeText(
                          context,
                          'Personal details, contact information and home address.',
                        ),
                        maxLines: 2,
                        style: TextStyle(
                          color: FtTheme.secondaryText(context),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(employeeText(context, 'Edit')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    side: const BorderSide(color: Color(0xFF93C5FD)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 10.0;
                final halfWidth = (constraints.maxWidth - gap) / 2;
                final thirdWidth = (constraints.maxWidth - gap * 2) / 3;
                Widget field(
                  String label,
                  String value, {
                  required double width,
                  bool required = false,
                }) =>
                    SizedBox(
                      width: width,
                      child: _ProfileDisplayField(
                        label: label,
                        value: value,
                        required: required,
                      ),
                    );
                Widget pair(
                  Widget first,
                  Widget second,
                ) =>
                    Row(
                      children: [
                        first,
                        const SizedBox(width: gap),
                        second,
                      ],
                    );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    pair(
                      field('First Name', firstName,
                          width: halfWidth, required: true),
                      field('Last Name', lastName, width: halfWidth),
                    ),
                    const SizedBox(height: 7),
                    field('Email', email,
                        width: constraints.maxWidth, required: true),
                    const SizedBox(height: 7),
                    pair(
                      field('Mobile Number', phone,
                          width: halfWidth, required: true),
                      field('Date of Birth', dateOfBirth,
                          width: halfWidth, required: true),
                    ),
                    const SizedBox(height: 7),
                    field('Gender', gender, width: halfWidth, required: true),
                    const SizedBox(height: 7),
                    pair(
                      field('Address Line 1', addressLine1,
                          width: halfWidth, required: true),
                      field('Address Line 2', addressLine2, width: halfWidth),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        field('City', city, width: thirdWidth, required: true),
                        const SizedBox(width: gap),
                        field('State', state,
                            width: thirdWidth, required: true),
                        const SizedBox(width: gap),
                        field('Country', country,
                            width: thirdWidth, required: true),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );
}

class _ProfileDisplayField extends StatelessWidget {
  const _ProfileDisplayField({
    required this.label,
    required this.value,
    required this.required,
  });

  final String label;
  final String value;
  final bool required;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              text: label,
              style: TextStyle(
                color: FtTheme.primaryText(context),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              children: [
                if (required)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: Color(0xFFDC2626)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Container(
            height: 34,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: FtTheme.raisedSurface(context),
              border: Border.all(color: FtTheme.outline(context)),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: FtTheme.primaryText(context),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
}

class _ProfileWorkInformationCard extends StatelessWidget {
  const _ProfileWorkInformationCard({
    required this.expanded,
    required this.onTap,
    required this.onEdit,
    required this.company,
    required this.jobTitle,
    required this.department,
    required this.employeeId,
    required this.dateOfJoining,
    required this.manager,
  });

  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final String company;
  final String jobTitle;
  final String department;
  final String employeeId;
  final String dateOfJoining;
  final String manager;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FtTheme.outline(context)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.work_outline_rounded,
                      color: FtTheme.primaryText(context),
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            employeeText(context, 'Work Information'),
                            style: TextStyle(
                              color: FtTheme.primaryText(context),
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            employeeText(
                              context,
                              'Employment, department and reporting details.',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: FtTheme.secondaryText(context),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 25,
                      color: FtTheme.primaryText(context),
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              Divider(height: 1, color: FtTheme.outline(context)),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: Column(
                  children: [
                    _ProfileLabelValue(
                        label: employeeText(context, 'Company'),
                        value: company),
                    _ProfileLabelValue(
                        label: employeeText(context, 'Job Title'),
                        value: jobTitle),
                    _ProfileLabelValue(
                        label: employeeText(context, 'Department'),
                        value: department),
                    _ProfileLabelValue(
                        label: employeeText(context, 'Employee ID'),
                        value: employeeId),
                    _ProfileLabelValue(
                        label: employeeText(context, 'Date of Joining'),
                        value: dateOfJoining),
                    _ProfileLabelValue(
                        label: employeeText(context, 'Reporting Manager'),
                        value: manager),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: Text(employeeText(context, 'Edit')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
}

class _ProfileOptionSection extends StatelessWidget {
  const _ProfileOptionSection({
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.expanded,
    required this.onTap,
    required this.children,
    this.onEdit,
  });

  final String title;
  final IconData icon;
  final String subtitle;
  final bool expanded;
  final VoidCallback onTap;
  final List<Widget> children;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FtTheme.outline(context)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      color: FtTheme.primaryText(context),
                      size: 27,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: FtTheme.primaryText(context),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: FtTheme.secondaryText(context),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 25,
                      color: FtTheme.primaryText(context),
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              Divider(height: 1, color: FtTheme.outline(context)),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: Column(
                  children: [
                    ...children,
                    if (onEdit != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: Text(employeeText(context, 'Edit')),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
}

class _ProfileSectionCard extends StatelessWidget {
  const _ProfileSectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(15, 12, 15, 10),
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FtTheme.outline(context)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B173DB5),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                FtAppIcon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 23,
                ),
                const SizedBox(width: 10),
                Text(
                  employeeText(context, title),
                  style: TextStyle(
                    color: FtTheme.primaryText(context),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            Divider(height: 13, color: FtTheme.outline(context)),
            ...children,
          ],
        ),
      );
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            FtAppIcon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 21,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: FtTheme.primaryText(context),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
}

class _ProfileLabelValue extends StatelessWidget {
  const _ProfileLabelValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Text(
                employeeText(context, label),
                style: TextStyle(
                  color: FtTheme.secondaryText(context),
                  fontSize: 13,
                ),
              ),
            ),
            Text(
              ':',
              style: TextStyle(
                color: FtTheme.secondaryText(context),
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 7,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: FtTheme.primaryText(context),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
}

class _ProfileSettingsRow extends StatelessWidget {
  const _ProfileSettingsRow({
    required this.icon,
    required this.title,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                FtAppIcon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 21,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    employeeText(context, title),
                    style: TextStyle(
                      color: FtTheme.primaryText(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ),
      );
}

class _SettingValue extends StatelessWidget {
  const _SettingValue({
    required this.value,
    this.icon,
    this.iconColor,
  });

  final String value;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            FtAppIcon(icon, color: iconColor, size: 17),
            const SizedBox(width: 5),
          ],
          Text(
            employeeText(context, value),
            style: TextStyle(
              color: FtTheme.primaryText(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          FtAppIcon(
            Icons.keyboard_arrow_down_rounded,
            color: FtTheme.primaryText(context),
            size: 20,
          ),
        ],
      );
}

class _PrivacyAndSecurityDetails extends StatelessWidget {
  const _PrivacyAndSecurityDetails({
    required this.profile,
    required this.face,
    required this.onOpenLiveTracking,
  });

  final EmployeeProfile? profile;
  final FaceStatus? face;
  final VoidCallback onOpenLiveTracking;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 10, 2, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    employeeText(context, 'Face registration'),
                    style: TextStyle(
                      color: FtTheme.primaryText(context),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FtStatusChip(
                  label: face == null
                      ? employeeText(context, 'Unknown')
                      : face!.enrolled
                          ? employeeText(context, 'Registered')
                          : employeeText(context, 'Not registered'),
                  ok: face?.enrolled == true,
                ),
              ],
            ),
            if (face == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  employeeText(
                    context,
                    'Face registration status could not be loaded.',
                  ),
                  style: TextStyle(
                    color: FtTheme.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ),
            Divider(height: 12, color: FtTheme.outline(context)),
            Text(
              (profile?.locationSharing ?? true)
                  ? employeeText(
                      context, 'Location sharing is on during your shift.')
                  : employeeText(context, 'Location sharing is off.'),
              style: TextStyle(
                color: FtTheme.secondaryText(context),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onOpenLiveTracking,
              icon: const FtAppIcon(Icons.my_location_rounded),
              label: Text(employeeText(context, 'Open live tracking')),
            ),
            OutlinedButton.icon(
              onPressed: openAppSettings,
              icon: const FtAppIcon(Icons.settings_rounded),
              label:
                  Text(employeeText(context, 'Camera / location permissions')),
            ),
            const SizedBox(height: 4),
            Text(
              employeeText(
                context,
                'On Samsung phones, set FieldTrack battery use to Unrestricted '
                'so live tracking can continue when the screen is off.',
              ),
              style: TextStyle(
                color: FtTheme.secondaryText(context),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
}
