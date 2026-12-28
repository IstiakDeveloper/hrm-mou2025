import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:resource_kit/resource_kit.dart';

class PenaltyLockScreen extends StatefulWidget {
  const PenaltyLockScreen({super.key});

  @override
  State<PenaltyLockScreen> createState() => _PenaltyLockScreenState();
}

class _PenaltyLockScreenState extends State<PenaltyLockScreen> {
  final _form = GlobalKey<FormState>();
  final _sender = TextEditingController();
  final _transaction = TextEditingController();
  Record? _status;
  Object? _error;
  String _method = 'bkash';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _sender.dispose();
    _transaction.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final status = await ServiceLocator.api.penaltyStatus();
      if (!mounted) return;
      if (status['locked'] != true) return await ServiceLocator.session.refresh();
      setState(() => _status = status);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await ServiceLocator.api.submitPenalty({
        'penalty_id': readPath(_status, 'penalty.id'),
        'payment_method': _method,
        'sender_number': latinDigits(_sender.text),
        'transaction_id': _transaction.text.trim(),
      });
      await _load();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final penalty = readPath(_status, 'penalty');
    final waiting = readPath(penalty, 'status') == 'pending_verification';
    return Scaffold(
      appBar: AppBar(title: const Text('জরিমানা'), actions: [TextButton(onPressed: ServiceLocator.session.logout, child: const Text('লগ আউট'))]),
      body: _error != null
          ? AppErrorPanel(message: errorText(_error!), onRetry: _load)
          : penalty == null
              ? const SkeletonList(count: 2)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SoftCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        StatusChip(label: statusLabel(readPath(penalty, 'status')), tone: statusTone(readPath(penalty, 'status'))),
                        const SizedBox(height: 12),
                        Text(money(readPath(penalty, 'amount')), style: Theme.of(context).textTheme.displaySmall?.copyWith(color: MousumiColors.error)),
                        const Text('সময়মতো মুভমেন্ট শেষ না করা বা অনুপস্থিতির জরিমানা। পরিশোধ যাচাই হলে অ্যাপ আবার খুলবে।'),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    if (waiting) ...[
                      const NoticeBanner(message: 'আপনার পরিশোধের তথ্য জমা হয়েছে। অফিস যাচাই করছে।'),
                      PrimaryButton(label: 'আবার দেখুন', onPressed: _load),
                    ] else
                      _payment(),
                  ],
                ),
    );
  }

  Widget _payment() {
    final merchant = readPath(_status, 'merchant_hint.bkash_number');
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (merchant != null)
            SoftCard(
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('এই নম্বরে টাকা পাঠান'), Text(bn(merchant), style: Theme.of(context).textTheme.titleLarge)])),
                IconButton(
                  tooltip: 'নম্বর কপি করুন',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '$merchant'));
                    showMessage(context, 'নম্বর কপি হয়েছে');
                  },
                  icon: const Icon(Icons.copy),
                ),
              ]),
            ),
          const SizedBox(height: 16),
          SegmentedButton<String>(segments: const [ButtonSegment(value: 'bkash', label: Text('বিকাশ')), ButtonSegment(value: 'nagad', label: Text('নগদ'))], selected: {_method}, onSelectionChanged: (value) => setState(() => _method = value.first)),
          const SizedBox(height: 14),
          TextFormField(
            controller: _sender,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'যে নম্বর থেকে পাঠিয়েছেন *'),
            validator: (value) => RegExp(r'^01[3-9]\d{8}$').hasMatch(latinDigits(value ?? '')) ? null : '১১ সংখ্যার সঠিক মোবাইল নম্বর দিন',
          ),
          const SizedBox(height: 14),
          TextFormField(controller: _transaction, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'ট্রানজেকশন ID')),
          const SizedBox(height: 18),
          PrimaryButton(label: 'তথ্য জমা দিন', loading: _sending, onPressed: _submit),
        ],
      ),
    );
  }
}
