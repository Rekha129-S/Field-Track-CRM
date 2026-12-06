import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:permission_handler/permission_handler.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.profile,
    required this.face,
    required this.onOpenLiveTracking,
    required this.onReplaceFace,
    required this.onSignOut,
    required this.onOpenNotifications,
  });

  final EmployeeProfile? profile;
  final FaceStatus? face;
  final VoidCallback onOpenLiveTracking;
  final VoidCallback onReplaceFace;
  final VoidCallback onSignOut;
  final VoidCallback onOpenNotifications;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _privacyExpanded = false;

  String _metadataValue(String key, {String fallback = 'Not provided'}) {
    final value = FtSupabase.user?.userMetadata?[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : fallback;
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final user = FtSupabase.user;
    final name = (profile?.fullName?.trim().isNotEmpty ?? false)
        ? profile!.fullName!.trim()
        : (profile?.email ?? user?.email ?? 'Employee');
    final email = (profile?.email ?? user?.email ?? '').trim();
    final employeeId = profile?.employeeCode?.trim();
    final phone = (user?.phone ?? _metadataValue('phone', fallback: '')).trim();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final jobTitle = _metadataValue('job_title', fallback: 'Employee');
    final company =
        _metadataValue('company_name', fallback: 'Company not provided');

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        toolbarHeight: 68,
        automaticallyImplyLeading: false,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFB7C9F0), Color(0xFF0754D8)],
            ),
          ),
        ),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xDFFFFFFF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Color(0xFF1454D1),
            ),
          ),
        ),
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fildo',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
            Text(
              'by OnTym',
              style: TextStyle(fontSize: 10, height: .9),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: widget.onOpenNotifications,
            icon: const Icon(Icons.notifications_rounded, size: 25),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 19,
              backgroundColor: Colors.white,
              child: Text(
                initial,
                style: const TextStyle(
                  color: Color(0xFF1454D1),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: [
          _ProfileIdentityCard(
            name: name,
            jobTitle: jobTitle,
            company: company,
            initial: initial,
          ),
          const SizedBox(height: 10),
          _ProfileSectionCard(
            title: 'Account Information',
            icon: Icons.settings_rounded,
            children: [
              _ProfileInfoRow(
                icon: Icons.email_rounded,
                value: email.isEmpty ? 'Not provided' : email,
              ),
              _ProfileInfoRow(
                icon: Icons.call_rounded,
                value: phone.isEmpty ? 'Not provided' : phone,
              ),
              _ProfileInfoRow(
                icon: Icons.location_on_rounded,
                value: _metadataValue('location'),
              ),
              const Divider(height: 12, color: Color(0xFFDCE6FB)),
              _ProfileLabelValue(
                label: 'Employee ID',
                value: employeeId?.isNotEmpty == true
                    ? employeeId!
                    : 'Not assigned',
              ),
              _ProfileLabelValue(
                label: 'Reporting Manager',
                value: _metadataValue('reporting_manager'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ProfileSectionCard(
            title: 'App Settings',
            icon: Icons.tune_rounded,
            children: [
              _ProfileSettingsRow(
                icon: Icons.notifications_rounded,
                title: 'Notifications',
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF1454D1),
                ),
                onTap: widget.onOpenNotifications,
              ),
              const _ProfileSettingsRow(
                icon: Icons.language_rounded,
                title: 'Language',
                trailing: _SettingValue(value: 'English'),
              ),
              const _ProfileSettingsRow(
                icon: Icons.palette_rounded,
                title: 'Theme',
                trailing: _SettingValue(
                  value: 'Light',
                  icon: Icons.wb_sunny_rounded,
                  iconColor: Color(0xFFFFA51F),
                ),
              ),
              _ProfileSettingsRow(
                icon: Icons.shield_rounded,
                title: 'Privacy & Security',
                trailing: Icon(
                  _privacyExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.chevron_right_rounded,
                  color: const Color(0xFF1454D1),
                ),
                onTap: () =>
                    setState(() => _privacyExpanded = !_privacyExpanded),
              ),
              if (_privacyExpanded) ...[
                const Divider(height: 1, color: Color(0xFFDCE6FB)),
                _PrivacyAndSecurityDetails(
                  profile: profile,
                  face: widget.face,
                  onReplaceFace: widget.onReplaceFace,
                  onOpenLiveTracking: widget.onOpenLiveTracking,
                ),
              ],
              _ProfileSettingsRow(
                icon: Icons.info_rounded,
                title: 'About',
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF1454D1),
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
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFC51F36),
                backgroundColor: const Color(0xFFFCE9EF),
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

class _ProfileIdentityCard extends StatelessWidget {
  const _ProfileIdentityCard({
    required this.name,
    required this.jobTitle,
    required this.company,
    required this.initial,
  });

  final String name;
  final String jobTitle;
  final String company;
  final String initial;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(15, 11, 12, 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFDCE6FB)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10173DB5),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFDCE6FB),
                      width: 2,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 43,
                    backgroundColor: const Color(0xFFE7F0FF),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Color(0xFF1454D1),
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: 1,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0756E8),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.white,
                      size: 17,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF091D69),
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    jobTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F0FF),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.business_center_rounded,
                          color: Color(0xFF1454D1),
                          size: 17,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            company,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF173DB5),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFDCE6FB)),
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
                Icon(icon, color: const Color(0xFF0756E8), size: 23),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const Divider(height: 13, color: Color(0xFFDCE6FB)),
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
            Icon(icon, color: const Color(0xFF0756E8), size: 21),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10214A),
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
                label,
                style: const TextStyle(
                  color: Color(0xFF344A77),
                  fontSize: 13,
                ),
              ),
            ),
            const Text(
              ':',
              style: TextStyle(color: Color(0xFF344A77), fontSize: 13),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 7,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10214A),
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
                Icon(icon, color: const Color(0xFF0756E8), size: 21),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF10214A),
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
            Icon(icon, color: iconColor, size: 17),
            const SizedBox(width: 5),
          ],
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF10214A),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF10214A),
            size: 20,
          ),
        ],
      );
}

class _PrivacyAndSecurityDetails extends StatelessWidget {
  const _PrivacyAndSecurityDetails({
    required this.profile,
    required this.face,
    required this.onReplaceFace,
    required this.onOpenLiveTracking,
  });

  final EmployeeProfile? profile;
  final FaceStatus? face;
  final VoidCallback onReplaceFace;
  final VoidCallback onOpenLiveTracking;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 10, 2, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Face registration',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FtStatusChip(
                  label: face == null
                      ? 'Unknown'
                      : face!.enrolled
                          ? 'Registered'
                          : 'Not registered',
                  ok: face?.enrolled == true,
                ),
              ],
            ),
            if (face == null)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Face registration status could not be loaded.',
                  style: TextStyle(color: Color(0xFF60708E), fontSize: 12),
                ),
              ),
            if (face?.enrolled == true)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onReplaceFace,
                  icon: const Icon(Icons.face_retouching_natural),
                  label: const Text('Replace face registration'),
                ),
              ),
            const Divider(height: 12, color: Color(0xFFDCE6FB)),
            Text(
              (profile?.locationSharing ?? true)
                  ? 'Location sharing is on during your shift.'
                  : 'Location sharing is off.',
              style: const TextStyle(color: Color(0xFF60708E), fontSize: 12),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onOpenLiveTracking,
              icon: const Icon(Icons.my_location_rounded),
              label: const Text('Open live tracking'),
            ),
            OutlinedButton.icon(
              onPressed: openAppSettings,
              icon: const Icon(Icons.settings_rounded),
              label: const Text('Camera / location permissions'),
            ),
            const SizedBox(height: 4),
            const Text(
              'On Samsung phones, set FieldTrack battery use to Unrestricted '
              'so live tracking can continue when the screen is off.',
              style: TextStyle(
                color: Color(0xFF60708E),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
}
