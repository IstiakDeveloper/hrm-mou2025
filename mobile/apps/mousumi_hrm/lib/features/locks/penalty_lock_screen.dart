import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:resource_kit/resource_kit.dart';

/// Every open fine with its date, one payment for all of them, and automatic unlock once verified.
class PenaltyLockScreen extends StatefulWidget {
  const PenaltyLockScreen({super.key});

  @override
  State<PenaltyLockScreen> createState() => _PenaltyLockScreenState();
}

class _PenaltyLockScreenState extends State<PenaltyLockScreen> {
  final _form = GlobalKey<FormState>();
  final _sender = TextEditingController();
  final _transaction = TextEditingController();
  Record? _page;
  Object? _error;
  String _method = 'bkash';
  bool _sending = false;
  Timer? _poll;

  List<Record> get _penalties => [for (final row in _page?['activePenalties'] as List? ?? const []) Record.from(row as Map)];
  List<Record> get _due => _penalties.where((row) => row['status'] != 'pending_verification').toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _sender.dispose();
    _transaction.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _poll?.cancel();
    if (mounted) setState(() => _error = null);
    final gateway = ServiceLocator.api.gateway;
    try {
      // This check also completes a verification that has just finished.
      final state = await gateway.data('movement/penalty-status');
      if (readPath(state, 'active') != true) return await ServiceLocator.session.refresh();
      final page = await gateway.page('movement/penalty-payment');
      if (!mounted) return;
      setState(() => _page = page.props);
      if (_due.isEmpty) _poll = Timer(const Duration(seconds: 10), _load);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      final ids = [for (final row in _due) row['id']];
      await ServiceLocator.api.gateway.send('POST', 'movement/penalty-submit', body: {
        'penalty_id': ids.first,
        'penalty_ids': ids,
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Fine'), actions: [TextButton(onPressed: ServiceLocator.session.logout, child: const Text('Log Out'))]),
        body: _error != null
            ? AppErrorPanel(message: errorText(_error!), onRetry: _load)
            : _page == null
                ? const SkeletonList(count: 2)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _total(),
                        const SizedBox(height: 14),
                        for (final row in _penalties) Padding(padding: const EdgeInsets.only(bottom: 10), child: PenaltyCard(row)),
                        const SizedBox(height: 6),
                        if (_due.isEmpty) ...[
                          const NoticeBanner(message: 'Payment details submitted and under verification. The app will unlock automatically once verified.'),
                          PrimaryButton(label: 'Check Now', onPressed: _load),
                        ] else
                          _payment(),
                      ],
                    ),
                  ),
      );

  Widget _total() {
    final theme = Theme.of(context).textTheme;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total Penalty · ${_penalties.length} item(s)', style: theme.bodyMedium),
          Text(money(_page!['totalPayableAmount']), style: theme.displaySmall?.copyWith(color: MousumiColors.error)),
          const Text('The app will unlock once the payment is verified.'),
        ],
      ),
    );
  }

  Widget _payment() {
    final merchant = readPath(_page, 'merchantNumbers.$_method');
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'bkash', label: Text('bKash')), ButtonSegment(value: 'nagad', label: Text('Cash'))],
            selected: {_method},
            onSelectionChanged: (value) => setState(() => _method = value.first),
          ),
          const SizedBox(height: 14),
          if (merchant != null)
            SoftCard(
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Send money to this number'), Text('$merchant', style: Theme.of(context).textTheme.titleLarge)])),
                IconButton(
                  tooltip: 'Copy number',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '$merchant'));
                    showMessage(context, 'Number copied');
                  },
                  icon: const Icon(Icons.copy),
                ),
              ]),
            ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('sender'),
            controller: _sender,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Number You Sent From *'),
            validator: (value) => RegExp(r'^01[3-9]\d{8}$').hasMatch(latinDigits(value ?? '')) ? null : 'Enter a valid 11-digit mobile number',
          ),
          const SizedBox(height: 14),
          TextFormField(controller: _transaction, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Transaction ID')),
          const SizedBox(height: 18),
          PrimaryButton(key: const Key('submit-penalty'), label: 'Submit Details', loading: _sending, onPressed: _submit),
        ],
      ),
    );
  }
}

class PenaltyCard extends StatelessWidget {
  const PenaltyCard(this.row, {super.key});

  final Record row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final absent = row['penalty_type'] == 'attendance_absent' || row['absent_date'] != null;
    final started = readPath(row, 'movement.from_datetime');
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(absent ? 'Absence' : 'Movement not closed on time', style: theme.titleSmall),
              StatusChip(label: statusLabel(row['status']), tone: statusTone(row['status'])),
            ],
          ),
          const SizedBox(height: 4),
          Text('Date: ${formatValue(absent ? row['absent_date'] : started, ValueFormat.date)}', style: theme.bodyMedium),
          if (!absent && readPath(row, 'movement.purpose') != null) Text('${readPath(row, 'movement.purpose')}', style: theme.bodySmall),
          Text('${row['overdue_days'] ?? 1} day(s) × ${money(row['fine_per_day'])} = ${money(row['total_fine'])}', style: theme.titleSmall?.copyWith(color: MousumiColors.error)),
          if (row['status'] == 'rejected' && row['admin_remarks'] != null) Text('Office remarks: ${row['admin_remarks']}', style: theme.bodySmall),
        ],
      ),
    );
  }
}
