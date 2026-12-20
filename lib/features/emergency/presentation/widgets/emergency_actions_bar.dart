import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/models/emergency_event.dart';
import '../../../authentication/presentation/bloc/auth_bloc.dart';
import '../../domain/emergency_workflow.dart';
import '../bloc/emergency_bloc.dart';

/// Acknowledge → Mark as being handled → Resolve. Only actions valid for the
/// current status are enabled; every action is recorded with the operator
/// identity and timestamp by the backend.
class EmergencyActionsBar extends StatelessWidget {
  const EmergencyActionsBar({super.key, required this.event});

  final EmergencyEvent event;

  Future<void> _run(BuildContext context, EmergencyActionType action) async {
    String? note;
    if (action == EmergencyActionType.resolved ||
        action == EmergencyActionType.handling) {
      note = await showDialog<String>(
        context: context,
        builder: (_) => _NoteDialog(
          title: action == EmergencyActionType.resolved
              ? 'Resolve emergency'
              : 'Mark as being handled',
          label: action == EmergencyActionType.resolved
              ? 'Resolution summary (required)'
              : 'Handling note (optional)',
          required: action == EmergencyActionType.resolved,
        ),
      );
      if (note == null) return;
    }
    if (!context.mounted) return;
    context.read<EmergencyBloc>().add(EmergencyActionRequested(
          emergencyId: event.id,
          action: action,
          note: note,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final canHandle = context.select<AuthBloc, bool>(
        (b) => b.state.user?.canHandleEmergencies ?? false);
    final pending = context.select<EmergencyBloc, bool>(
        (b) => b.state.pendingActionId == event.id);
    final allowed = EmergencyWorkflow.allowedActions(event.status);

    Widget button(EmergencyActionType action, String label, IconData icon) {
      final enabled = canHandle && !pending && allowed.contains(action);
      final primary = allowed.isNotEmpty && allowed.first == action;
      final onPressed = enabled ? () => _run(context, action) : null;
      return primary
          ? FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.emergency,
              ),
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label),
            )
          : OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label),
            );
    }

    if (event.status == EmergencyStatus.resolved) {
      final r = event.lastActionOf(EmergencyActionType.resolved);
      return Text(
        r == null
            ? 'This emergency is resolved.'
            : 'Resolved by ${r.operatorName ?? 'unknown operator'}.',
        style: const TextStyle(
          color: AppColors.success,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            button(EmergencyActionType.acknowledged, 'Acknowledge alert',
                Icons.visibility_outlined),
            button(EmergencyActionType.handling, 'Mark as being handled',
                Icons.support_outlined),
            button(EmergencyActionType.resolved, 'Resolve emergency',
                Icons.check_circle_outline),
            if (pending)
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        if (!canHandle) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your role is view-only. An operator or administrator must '
            'handle this emergency.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.title,
    required this.label,
    required this.required,
  });

  final String title;
  final String label;
  final bool required;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.required && _controller.text.trim().isEmpty) {
      setState(() => _error = 'Please describe the outcome.');
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _controller,
          autofocus: true,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: _error,
            alignLabelWithHint: true,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Confirm')),
      ],
    );
  }
}
