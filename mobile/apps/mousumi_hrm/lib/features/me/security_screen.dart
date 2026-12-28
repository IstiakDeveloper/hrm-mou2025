import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:resource_kit/resource_kit.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _lock = false;
  bool _lockAvailable = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final enabled = await ServiceLocator.sessionStore.biometricEnabled();
    final available = await LocalAuthentication().isDeviceSupported();
    if (mounted) {
      setState(() {
        _lock = enabled;
        _lockAvailable = available;
      });
    }
  }

  Future<void> _toggleLock(bool value) async {
    try {
      if (!await LocalAuthentication().authenticate(localizedReason: 'অ্যাপ লক বদলাতে পরিচয় নিশ্চিত করুন')) return;
    } on Exception {
      if (mounted) showMessage(context, 'পরিচয় নিশ্চিত করা যায়নি।', error: true);
      return;
    }
    await ServiceLocator.sessionStore.setBiometric(value);
    if (mounted) setState(() => _lock = value);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ServiceLocator.api.changePassword(currentPassword: _current.text, password: _next.text, passwordConfirmation: _again.text);
      _form.currentState!.reset();
      for (final field in [_current, _next, _again]) {
        field.clear();
      }
      if (mounted) showMessage(context, 'পাসওয়ার্ড বদলানো হয়েছে।');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _password(TextEditingController controller, String label, String? Function(String) check) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(controller: controller, obscureText: true, decoration: InputDecoration(labelText: label), validator: (value) => check(value ?? '')),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('পাসওয়ার্ড ও নিরাপত্তা')),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SoftCard(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('অ্যাপ লক'),
                  subtitle: Text(_lockAvailable ? 'অ্যাপ খুলতে আঙুলের ছাপ বা ফোনের লক লাগবে' : 'আগে ফোনে স্ক্রিন লক চালু করুন'),
                  value: _lock,
                  onChanged: _lockAvailable ? _toggleLock : null,
                ),
              ),
              const SizedBox(height: 22),
              Text('পাসওয়ার্ড বদল', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              _password(_current, 'বর্তমান পাসওয়ার্ড', (value) => value.isEmpty ? 'বর্তমান পাসওয়ার্ড দিন' : null),
              _password(_next, 'নতুন পাসওয়ার্ড', (value) => value.length < 4 ? 'কমপক্ষে ৪ অক্ষর দিন' : null),
              _password(_again, 'নতুন পাসওয়ার্ড আবার', (value) => value != _next.text ? 'দুটি পাসওয়ার্ড মেলেনি' : null),
              PrimaryButton(label: 'পাসওয়ার্ড বদলান', loading: _saving, onPressed: _save),
              const SizedBox(height: 22),
              OutlinedButton(onPressed: () => ServiceLocator.session.logout(everywhere: true), child: const Text('সব ফোন থেকে লগ আউট')),
            ],
          ),
        ),
      );
}
