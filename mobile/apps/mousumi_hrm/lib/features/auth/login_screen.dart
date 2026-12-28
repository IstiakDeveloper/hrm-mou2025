import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:auth_session/auth_session.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:resource_kit/resource_kit.dart';

import '../office_map/office_map_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _branchMode = false;
  bool _hidden = true;
  BranchOption? _branch;
  List<BranchOption>? _branches;
  String? _branchError;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    setState(() => _branchError = null);
    try {
      final branches = await ServiceLocator.api.listLoginBranches();
      if (mounted) setState(() => _branches = branches);
    } catch (error) {
      if (mounted) setState(() => _branchError = errorText(error));
    }
  }

  void _setMode(bool branch) {
    setState(() => _branchMode = branch);
    if (branch && _branches == null) _loadBranches();
  }

  Future<void> _pickBranch() async {
    final id = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => OptionSheet(title: 'Select Branch', options: [for (final branch in _branches!) Option(branch.id, branch.label)], selected: {if (_branch != null) '${_branch!.id}'}),
    );
    if (id != null) setState(() => _branch = _branches!.firstWhere((branch) => branch.id == id));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_branchMode && _branch == null) return showMessage(context, 'Select a branch', error: true);
    FocusScope.of(context).unfocus();
    final session = ServiceLocator.session;
    final ok = _branchMode ? await session.loginBranch(_branch!.id, latinDigits(_pin.text)) : await session.loginStaff(_login.text.trim(), _password.text);
    if (!ok && mounted) (_branchMode ? _pin : _password).clear();
  }

  @override
  Widget build(BuildContext context) {
    final session = ServiceLocator.session;
    final busy = session.status == SessionStatus.authenticating;
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: Image.asset('assets/branding/logo.png', width: 88, height: 88, semanticLabel: 'Mousumi')),
                    const SizedBox(height: 14),
                    Text('Mousumi HRM', textAlign: TextAlign.center, style: theme.headlineMedium?.copyWith(color: MousumiColors.brandPrimary)),
                    Text('All your office work in one place', textAlign: TextAlign.center, style: theme.bodyMedium),
                    const SizedBox(height: 26),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(minimumSize: const Size(0, 48)),
                      segments: const [
                        ButtonSegment(value: false, icon: Icon(Icons.person_outline), label: Text('Employee')),
                        ButtonSegment(value: true, icon: Icon(Icons.store_outlined), label: Text('Branch')),
                      ],
                      selected: {_branchMode},
                      onSelectionChanged: busy ? null : (value) => _setMode(value.first),
                    ),
                    const SizedBox(height: 20),
                    if (session.lastError != null) NoticeBanner(message: session.lastError!, tone: StatusTone.error),
                    if (_branchMode) ..._branchFields() else ..._staffFields(),
                    const SizedBox(height: 20),
                    PrimaryButton(label: 'Log In', loading: busy, onPressed: busy ? null : _submit),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                          title: Text(_branchMode ? 'Forgot PIN?' : 'Forgot password?'),
                          content: const Text('Contact HR or IT at the Head Office. They will reset it for you.'),
                          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('OK'))],
                        ),
                      ),
                      child: Text(_branchMode ? 'Forgot PIN?' : 'Forgot password?'),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OfficeMapScreen())),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('View Office Addresses'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _staffFields() => [
        TextFormField(
          key: const Key('login'),
          controller: _login,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(labelText: 'Username or Email', prefixIcon: Icon(Icons.person_outline)),
          validator: (value) => (value ?? '').trim().isEmpty ? 'Enter username or email' : null,
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('password'),
          controller: _password,
          obscureText: _hidden,
          autofillHints: const [AutofillHints.password],
          onFieldSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(tooltip: _hidden ? 'Show password' : 'Hide password', onPressed: () => setState(() => _hidden = !_hidden), icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined)),
          ),
          validator: (value) => (value ?? '').isEmpty ? 'Enter password' : null,
        ),
      ];

  List<Widget> _branchFields() => [
        if (_branchError != null)
          AppErrorPanel(message: _branchError!, onRetry: _loadBranches)
        else
          InkWell(
            onTap: _branches == null ? null : _pickBranch,
            child: InputDecorator(
              isEmpty: _branch == null,
              decoration: InputDecoration(labelText: _branches == null ? 'Loading branches…' : 'Select a branch', prefixIcon: const Icon(Icons.store_outlined), suffixIcon: const Icon(Icons.expand_more)),
              child: _branch == null ? null : Text(_branch!.label),
            ),
          ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('pin'),
          controller: _pin,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9০-৯]')), LengthLimitingTextInputFormatter(12)],
          onFieldSubmitted: (_) => _submit(),
          decoration: const InputDecoration(labelText: 'PIN', prefixIcon: Icon(Icons.dialpad)),
          validator: (value) => (value ?? '').length < 4 ? 'Enter a PIN of at least 4 digits' : null,
        ),
      ];
}
