import 'package:flutter/material.dart';

import '../../core/date_labels.dart';
import '../../core/money.dart';
import '../../core/routes.dart';
import '../../core/shift_formatters.dart';
import '../../data/models/shift.dart';
import '../../state/settings_provider.dart';

/// One shared record presentation for Home, History and day details.
class ShiftTile extends StatelessWidget {
  const ShiftTile({
    super.key,
    required this.shift,
    required this.settings,
    this.showDate = true,
    this.onOpen,
  });

  final Shift shift;
  final SettingsProvider settings;
  final bool showDate;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final money = settings.hasRate
        ? formatMoney(
            shift.earnings(settings.hourlyRate),
            settings.currencyCode,
          )
        : 'Rate not set';
    final when = showDate
        ? '${shortDate(shift.start)} · ${clockTime(shift.start)}–${clockTime(shift.end)}'
        : '${clockTime(shift.start)}–${clockTime(shift.end)}';
    final subtitle = shift.tags.isEmpty
        ? when
        : '$when\n${shift.tags.join(' / ')}';
    final note = shift.note.isEmpty ? 'Untitled shift' : shift.note;

    void open() {
      final navigator = Navigator.of(context);
      onOpen?.call();
      navigator.pushNamed(AppRoutes.shiftDetail, arguments: shift.id);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 440 ||
            MediaQuery.textScalerOf(context).scale(14) > 16.1;
        final summary = [
          Text(
            shiftDuration(shift.duration),
            style: theme.textTheme.titleSmall,
          ),
          Text(
            money,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: compact
              ? InkWell(
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(spacing: 16, runSpacing: 6, children: summary),
                      ],
                    ),
                  ),
                )
              : ListTile(
                  title: Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: shift.tags.isNotEmpty,
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      summary[0],
                      const SizedBox(height: 4),
                      summary[1],
                    ],
                  ),
                  onTap: open,
                ),
        );
      },
    );
  }
}
