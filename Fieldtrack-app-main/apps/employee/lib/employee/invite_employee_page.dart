import 'package:flutter/material.dart';
import 'package:ft_face/ft_face.dart';
import 'package:ft_ui/ft_ui.dart';

class InviteEmployeePage extends StatefulWidget {
  const InviteEmployeePage({super.key, required this.faceApi});

  final FaceApiClient faceApi;

  @override
  State<InviteEmployeePage> createState() => _InviteEmployeePageState();
}

class _InviteEmployeePageState extends State<InviteEmployeePage> {
  final _name = TextEditingController();
  final _employeeCode = TextEditingController();
  final _email = TextEditingController();
  bool _sending = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _name.dispose();
    _employeeCode.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _sendInvitation() async {
    final name = _name.text.trim();
    final code = _employeeCode.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty || code.isEmpty || email.isEmpty) {
      setState(() {
        _error = 'Enter the employee name, ID, and email.';
        _success = null;
      });
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
      _success = null;
    });
    final result = await widget.faceApi.inviteEmployee(
      fullName: name,
      employeeCode: code,
      email: email,
    );
    if (!mounted) return;
    result.when(
      ok: (response) {
        setState(() {
          _sending = false;
          _success = response['message'] as String;
          _name.clear();
          _employeeCode.clear();
          _email.clear();
        });
      },
      err: (message) => setState(() {
        _sending = false;
        _error = message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(title: const Text('Add employee')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Invite an employee',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'The employee receives an email invitation. After accepting '
                  'and signing in, they register their own face; the face profile '
                  'is saved separately to their account.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  enabled: !_sending,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Employee name',
                    hintText: 'Full name',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _employeeCode,
                  enabled: !_sending,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Employee ID',
                    hintText: 'For example, FT-100',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _email,
                  enabled: !_sending,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Employee email',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
                if (_success != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _success!,
                    style: const TextStyle(color: FtTheme.emeraldDark),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _sending ? null : _sendInvitation,
                  icon: _sending
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const FtAppIcon(Icons.person_add_alt_1),
                  label: Text(_sending ? 'Sending invitation…' : 'Send invite'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
