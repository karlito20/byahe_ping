import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import 'commute_history_detail_screen.dart';
import 'commute_history_providers.dart';

enum _HistoryRouteFilter { all, savedRoutes, otherRoutes }

class CommuteHistoryScreen extends ConsumerStatefulWidget {
  const CommuteHistoryScreen({required this.userId, super.key});

  final String userId;

  @override
  ConsumerState<CommuteHistoryScreen> createState() =>
      _CommuteHistoryScreenState();
}

class _CommuteHistoryScreenState extends ConsumerState<CommuteHistoryScreen> {
  final _searchController = TextEditingController();
  _HistoryRouteFilter _routeFilter = _HistoryRouteFilter.all;
  DateTimeRange? _completionRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _selectCompletionRange() async {
    final today = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: _completionRange,
      helpText: 'Filter by completion date',
    );
    if (range != null && mounted) {
      setState(() => _completionRange = range);
    }
  }

  bool _matches(QueryDocumentSnapshot<Map<String, dynamic>> entry) {
    final data = entry.data();
    final query = _searchController.text.trim().toLowerCase();
    final routeName = data['routeName'];
    if (query.isNotEmpty &&
        (routeName is! String || !routeName.toLowerCase().contains(query))) {
      return false;
    }

    final savedRouteId = data['savedRouteId'] ?? data['routeId'];
    final isSavedRoute = savedRouteId is String && savedRouteId.isNotEmpty;
    if (_routeFilter == _HistoryRouteFilter.savedRoutes && !isSavedRoute) {
      return false;
    }
    if (_routeFilter == _HistoryRouteFilter.otherRoutes && isSavedRoute) {
      return false;
    }

    final range = _completionRange;
    if (range != null) {
      final completion = data['endedAt'] is Timestamp
          ? (data['endedAt'] as Timestamp).toDate().toLocal()
          : data['startedAt'] is Timestamp
          ? (data['startedAt'] as Timestamp).toDate().toLocal()
          : null;
      if (completion == null) return false;
      final firstDay = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      final dayAfterLast = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
      ).add(const Duration(days: 1));
      if (completion.isBefore(firstDay) || !completion.isBefore(dayAfterLast)) {
        return false;
      }
    }
    return true;
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildEntryCard(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> entry,
  ) {
    final data = entry.data();
    final routeName = data['routeName'];
    final startedAt = data['startedAt'];
    final completedAt = data['endedAt'];
    final duration = data['durationSeconds'];
    final alertCount = data['alertCount'];
    final distance = data['distanceMeters'];
    if (routeName is! String ||
        startedAt is! Timestamp ||
        duration is! num ||
        alertCount is! num ||
        distance is! num) {
      return AppPanel(
        child: Row(
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: 12),
            const Expanded(child: Text('Invalid commute history entry')),
          ],
        ),
      );
    }

    final completedDate = completedAt is Timestamp
        ? completedAt.toDate()
        : startedAt.toDate();
    final elapsed = Duration(seconds: duration.round());
    final elapsedText = elapsed.inHours > 0
        ? '${elapsed.inHours} h ${elapsed.inMinutes.remainder(60)} min'
        : '${elapsed.inMinutes} min';
    final savedRouteId = data['savedRouteId'] ?? data['routeId'];
    final isSavedRoute = savedRouteId is String && savedRouteId.isNotEmpty;

    return AppPanel(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CommuteHistoryDetailScreen(
              userId: widget.userId,
              commuteId: entry.id,
              data: data,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.directions_transit,
                color: Theme.of(context).colorScheme.primary,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      routeName,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Completed: ${_formatDate(completedDate)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (isSavedRoute) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Saved route',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Distance: ${(distance.toDouble() / 1000).toStringAsFixed(1)} km\n'
                      'Duration: $elapsedText\n'
                      'Alerts: ${alertCount.round()}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(commuteHistoryProvider(widget.userId));
    return Scaffold(
      appBar: AppBar(title: const Text('Commute history')),
      body: history.when(
        data: (entries) {
          if (entries.isEmpty) {
            return const AppEmptyState(
              icon: Icons.history_rounded,
              title: 'No commute history',
              description: 'Completed commutes will be listed here.',
            );
          }
          final filteredEntries = entries.where(_matches).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              const AppSectionHeading(
                title: 'Commute history',
                description: 'Completed commute records.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Search route names',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<_HistoryRouteFilter>(
                key: ValueKey(_routeFilter),
                initialValue: _routeFilter,
                decoration: const InputDecoration(
                  labelText: 'Route filter',
                  prefixIcon: Icon(Icons.filter_list),
                ),
                items: const [
                  DropdownMenuItem(
                    value: _HistoryRouteFilter.all,
                    child: Text('All commutes'),
                  ),
                  DropdownMenuItem(
                    value: _HistoryRouteFilter.savedRoutes,
                    child: Text('Saved-route commutes'),
                  ),
                  DropdownMenuItem(
                    value: _HistoryRouteFilter.otherRoutes,
                    child: Text('Other commutes'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _routeFilter = value);
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectCompletionRange,
                      icon: const Icon(Icons.date_range),
                      label: Text(
                        _completionRange == null
                            ? 'Completion date range'
                            : '${_formatDate(_completionRange!.start)} – '
                                  '${_formatDate(_completionRange!.end)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (_completionRange != null)
                    IconButton(
                      tooltip: 'Clear date range',
                      onPressed: () => setState(() => _completionRange = null),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
              if (_routeFilter != _HistoryRouteFilter.all ||
                  _completionRange != null ||
                  _searchController.text.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _routeFilter = _HistoryRouteFilter.all;
                        _completionRange = null;
                      });
                    },
                    child: const Text('Clear filters'),
                  ),
                ),
              const SizedBox(height: 8),
              if (filteredEntries.isEmpty)
                const AppPanel(
                  child: Text(
                    'No matching commutes. Adjust the search or filters.',
                  ),
                )
              else
                for (final entry in filteredEntries) ...[
                  _buildEntryCard(context, entry),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
        error: (error, stackTrace) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load commute history',
          description: error.toString(),
          action: FilledButton.icon(
            onPressed: () =>
                ref.invalidate(commuteHistoryProvider(widget.userId)),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
        loading: () => const Center(
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      ),
    );
  }
}
