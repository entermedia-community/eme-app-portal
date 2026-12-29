import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Tone of a serverstatus id.
StatusTone serverStatusTone(String id) => switch (id) {
  'paying' => StatusTone.positive,
  'requested' || 'created' => StatusTone.info,
  'expired' => StatusTone.warning,
  'deleted' => StatusTone.danger,
  _ => StatusTone.neutral,
};

/// Tone of a client's clientstatus value.
StatusTone clientStatusTone(String status) => switch (status) {
  'Active' => StatusTone.positive,
  'No activity' => StatusTone.warning,
  _ => StatusTone.neutral,
};

/// Small colored pill with a status.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.tone});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = StatusColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: colors.background(tone),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: colors.text(tone),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
