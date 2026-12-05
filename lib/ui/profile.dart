import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/api.dart';
import 'common.dart';

class ProfilePage extends StatefulWidget {
  final CampusApi api;
  const ProfilePage({super.key, required this.api});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool busy = false;
  Future<void> logout() async {
    setState(() => busy = true);
    try {
      await widget.api.logout();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.api.user!;
    final staff = widget.api.isStaff;
    final universityId = (u['university_id'] ?? '').toString().trim();
    final hasUniversityId =
        universityId.isNotEmpty &&
        !universityId.toUpperCase().startsWith('GOOGLE:');
    final initials = u['name']
        .toString()
        .split(' ')
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0])
        .join();
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Row(
          children: [
            const BrandIcon(),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    staff ? 'Staff Profile' : 'My Profile',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    staff ? 'Maintenance Staff Account' : 'Student account',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => EditProfile(api: widget.api),
                ),
              ),
              child: const Text('Edit'),
            ),
          ],
        ),
        gap(22),
        Panel(
          color: const Color(0xFFF2F7FF),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 35,
                  backgroundColor: brand,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                gap(15),
                Text(u['name'], style: const TextStyle(fontSize: 20)),
                gap(5),
                Text(
                  staff ? u['department'] : 'Student',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        gap(),
        Panel(
          child: Column(
            children: [
              if (hasUniversityId) ...[
                infoRow(staff ? 'Staff ID' : 'Student ID', universityId),
                const Divider(height: 1),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Email Address',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy email address',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.copy_outlined, size: 18),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: u['email']),
                            );
                            if (context.mounted)
                              showSuccess(context, 'Email address copied.');
                          },
                        ),
                      ],
                    ),
                    SelectableText(
                      u['email'],
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              infoRow(
                'Phone Number',
                u['phone'].toString().isEmpty ? 'Not provided' : u['phone'],
              ),
              const Divider(height: 1),
              infoRow(
                staff ? 'Department' : 'Account Type',
                staff ? u['department'] : 'Student Account',
              ),
            ],
          ),
        ),
        gap(),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ChangePassword(api: widget.api),
            ),
          ),
          icon: const Icon(Icons.lock_outline, size: 18),
          label: const Text('Change Password'),
        ),
        gap(14),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            side: const BorderSide(color: Color(0xFFFFC6CA)),
          ),
          onPressed: busy ? null : logout,
          icon: const Icon(Icons.logout, size: 18),
          label: const Text('Logout'),
        ),
      ],
    );
  }
}

class EditProfile extends StatefulWidget {
  final CampusApi api;
  const EditProfile({super.key, required this.api});
  @override
  State<EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfile> {
  late final TextEditingController name, phone;
  bool busy = false;
  final form = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.api.user!['name']);
    phone = TextEditingController(text: widget.api.user!['phone']);
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.api.patch('/me', {'name': name.text, 'phone': phone.text});
      await widget.api.refreshUser();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit Profile')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Form(
        key: form,
        child: Column(
          children: [
            const Panel(
              color: Color(0xFFF2F7FF),
              child: Row(
                children: [
                  Icon(Icons.person_outline, color: brand),
                  SizedBox(width: 12),
                  Text('Edit Personal Information'),
                ],
              ),
            ),
            gap(24),
            labeled(
              'Full Name',
              TextFormField(
                controller: name,
                maxLength: 100,
                validator: (v) =>
                    (v?.trim().length ?? 0) < 2 ? 'Enter your full name' : null,
              ),
            ),
            labeled(
              'Registered Email',
              TextFormField(
                initialValue: widget.api.user!['email'],
                readOnly: true,
              ),
            ),
            labeled(
              'Contact Number',
              TextFormField(
                controller: phone,
                maxLength: 30,
                keyboardType: TextInputType.phone,
              ),
            ),
            if (widget.api.isStaff)
              labeled(
                'Maintenance Department',
                TextFormField(
                  initialValue: widget.api.user!['department'],
                  readOnly: true,
                ),
              ),
            const Text(
              'Your university manages your registered email, ID and department.',
              style: TextStyle(color: muted, fontSize: 11),
            ),
            gap(),
            busyButton(busy, 'Save Profile', save),
            gap(12),
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
}

class ChangePassword extends StatefulWidget {
  final CampusApi api;
  const ChangePassword({super.key, required this.api});
  @override
  State<ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<ChangePassword> {
  final current = TextEditingController(),
      next = TextEditingController(),
      confirm = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false;
  @override
  void dispose() {
    current.dispose();
    next.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.api.post('/me/password', {
        'current_password': current.text,
        'new_password': next.text,
      });
      if (mounted) {
        Navigator.popUntil(context, (r) => r.isFirst);
        showSuccess(context, 'Password changed. Please sign in again.');
      }
      await widget.api.clearSession();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change Password')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Form(
        key: form,
        child: Column(
          children: [
            const Panel(
              color: Color(0xFFF2F7FF),
              child: Text(
                'Create a secure password with at least 8 characters.',
                style: TextStyle(color: brand, fontSize: 12),
              ),
            ),
            gap(24),
            labeled(
              'Current Password',
              TextFormField(
                controller: current,
                obscureText: true,
                validator: (v) =>
                    (v?.isEmpty ?? true) ? 'Enter your current password' : null,
              ),
            ),
            labeled(
              'New Password',
              TextFormField(
                controller: next,
                obscureText: true,
                maxLength: 200,
                validator: (v) =>
                    (v?.length ?? 0) < 8 ? 'Use at least 8 characters' : null,
              ),
            ),
            labeled(
              'Confirm New Password',
              TextFormField(
                controller: confirm,
                obscureText: true,
                validator: (v) =>
                    v != next.text ? 'Passwords do not match' : null,
              ),
            ),
            busyButton(busy, 'Change Password', save),
            gap(12),
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
}
