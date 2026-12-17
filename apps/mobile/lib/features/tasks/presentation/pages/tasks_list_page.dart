import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart';
import 'package:saark_erp_mobile/features/my_work/data/my_work_repository.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/widgets/industrial_new_task_view.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/widgets/my_daily_work_view.dart';

enum TaskViewMode { table, list, kanban, dailyWork }

enum TaskScopeFilter { all, myTasks, assignedByMe, blocker, overdue }

enum TaskSortBy { dueDate, priority, progress, newest }

enum TaskDateFilter { all, today, next7Days, thisMonth, custom }

enum _DragDropRole { assignee, blocker }

class TasksListPage extends ConsumerStatefulWidget {
  final String? initialView;
  final String? initialDate;

  const TasksListPage({super.key, this.initialView, this.initialDate});

  @override
  ConsumerState<TasksListPage> createState() => _TasksListPageState();
}

class _TasksListPageState extends ConsumerState<TasksListPage> {
  TaskViewMode _viewMode = TaskViewMode.table;
  TaskScopeFilter _scopeFilter = TaskScopeFilter.all;
  String _selectedStatus = 'ALL';
  String _selectedPriority = 'ALL';
  String _selectedDepartment = 'ALL';
  String _selectedEmployee = 'ALL';
  String _selectedProject = 'ALL';
  String _selectedCategory = 'ALL';
  TaskDateFilter _dateFilter = TaskDateFilter.all;
  DateTimeRange? _customDateRange;
  TaskSortBy _sortBy = TaskSortBy.dueDate;
  bool _pendingOnly = false;
  bool _criticalOnly = false;
  bool _showAdvancedFilters = false;
  bool _showDragAssignRoster = false;
  _DragDropRole _dragDropRole = _DragDropRole.assignee;
  final TextEditingController _rosterSearchController = TextEditingController();
  String _rosterSearchQuery = '';
  bool _isUpdatingDrop = false;
  bool _isExportingMonthly = false;

  bool _isNewTaskOpen = false;
  TaskItem? _editingDraftTask;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Adaptive enterprise palette shared with the rest of SAARK ERP
  Color get _bgPage => AppTheme.bg(context);
  Color get _bgCard => AppTheme.surface(context);
  Color get _border => AppTheme.border(context);
  Color get _inkPrimary => AppTheme.textPrimary(context);
  Color get _inkSecondary => AppTheme.textSecondary(context);
  Color get _inkMuted => AppTheme.textMuted(context);

  @override
  void initState() {
    super.initState();
    if (widget.initialView == 'daily') {
      _viewMode = TaskViewMode.dailyWork;
    } else if (widget.initialView == 'kanban') {
      _viewMode = TaskViewMode.kanban;
    } else if (widget.initialView == 'list') {
      _viewMode = TaskViewMode.list;
    }
    _searchController.addListener(() {
      setState(
          () => _searchQuery = _searchController.text.trim().toLowerCase());
    });
    _rosterSearchController.addListener(() {
      setState(() =>
          _rosterSearchQuery = _rosterSearchController.text.trim().toLowerCase());
    });
  }

  @override
  void didUpdateWidget(covariant TasksListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialView == 'daily' && oldWidget.initialView != 'daily') {
      setState(() {
        _isNewTaskOpen = false;
        _viewMode = TaskViewMode.dailyWork;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _rosterSearchController.dispose();
    super.dispose();
  }

  bool _isAdminUser(AuthUser? user) {
    if (user == null) return false;
    final uname = user.username.toLowerCase();
    return user.isAdmin || uname == 'saarkadmin' || uname == 'admin';
  }

  bool _canManageTask(TaskItem task, AuthUser? user) {
    final isTaskAssigner = task.isTaskAssigner ||
        (user?.staffId != null &&
            (task.assignedByStaffId == user?.staffId ||
                task.createdByStaffId == user?.staffId ||
                task.ownerStaffId == user?.staffId));
    return _isAdminUser(user) ||
        user?.isProjectManager == true ||
        isTaskAssigner ||
        task.teamRole == 'LEADER';
  }

  Widget _buildAssigneeAccessWarning(TaskItem task, AuthUser? user) {
    final staffId = user?.staffId;
    final isSentByCurrentUser = staffId != null &&
        (task.assignedByStaffId == staffId ||
            task.createdByStaffId == staffId);
    if (_scopeFilter != TaskScopeFilter.assignedByMe ||
        !isSentByCurrentUser ||
        task.assigneeHasTaskManagerAccess != false) {
      return const SizedBox.shrink();
    }

    return const Padding(
      padding: EdgeInsets.only(top: 3),
      child: Text(
        'Assignee has no active Task Manager account; no notification was sent.',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Color(0xFFDC2626),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Future<void> _exportAdminMonthlyTasks() async {
    if (_isExportingMonthly) return;
    final now = DateTime.now();
    final monthOptions = List.generate(6, (i) {
      final dt = DateTime(now.year, now.month - i, 1);
      return (
        value: DateFormat('yyyy-MM').format(dt),
        label: DateFormat('MMMM yyyy').format(dt),
      );
    });
    String selectedMonth = monthOptions.first.value;

    final confirmedMonth = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: _bgCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: _border),
              ),
              title: Row(
                children: [
                  const Icon(LucideIcons.fileSpreadsheet,
                      size: 18, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Export Monthly Task Report',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Download formatted Excel (.xls) covering all employee tasks, assigners, blockers, and Sunday holidays for the selected month.',
                    style: TextStyle(fontSize: 12.5, color: _inkSecondary),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedMonth,
                    dropdownColor: AppTheme.card(context),
                    style: TextStyle(fontSize: 13.5, color: _inkPrimary),
                    decoration: InputDecoration(
                      labelText: 'Select Month',
                      labelStyle: TextStyle(fontSize: 12.5, color: _inkMuted),
                      filled: true,
                      fillColor: AppTheme.card(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: _border),
                      ),
                    ),
                    items: monthOptions
                        .map((m) => DropdownMenuItem(
                              value: m.value,
                              child: Text('${m.label} (${m.value})'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => selectedMonth = v);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(ctx).pop(selectedMonth),
                  icon: const Icon(LucideIcons.download, size: 15),
                  label: const Text('Export Excel (.xls)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmedMonth == null || !mounted) return;
    setState(() => _isExportingMonthly = true);
    try {
      final xlsContent =
          await ref.read(tasksRepositoryProvider).exportMonthlyTasksExcel(
                month: confirmedMonth,
                departmentName: _selectedDepartment,
                status: _selectedStatus,
                priority: _selectedPriority,
                assigneeStaffId: _selectedEmployee,
                search: _searchQuery,
              );
      if (!mounted) return;
      final filename = 'saark_monthly_task_report_$confirmedMonth.xls';
      downloadExcelFile(xlsContent, filename);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Monthly task report exported: $filename'),
          backgroundColor: AppTheme.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Monthly export failed: $e'),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingMonthly = false);
      }
    }
  }

  Future<void> _handleUserDropOnTask(
    TaskItem task,
    Map<String, dynamic> staff,
  ) async {
    if (_isUpdatingDrop) return;
    final staffId = staff['id']?.toString() ?? '';
    final staffName = (staff['fullName'] ?? 'User').toString();
    if (staffId.isEmpty) return;

    setState(() => _isUpdatingDrop = true);
    try {
      final repo = ref.read(tasksRepositoryProvider);
      final isBlockerMode = _dragDropRole == _DragDropRole.blocker;
      await repo.updateTask(
        task.id,
        isBlockerMode
            ? {'addBlockerStaffId': staffId}
            : {'assigneeStaffId': staffId},
      );
      ref.invalidate(allTasksProvider(null));
      ref.invalidate(myTasksProvider);
      ref.invalidate(taskStatsProvider);
      ref.read(notificationsProvider.notifier).fetchNotifications(silent: true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: isBlockerMode ? AppTheme.warning : AppTheme.success,
            content: Text(
              isBlockerMode
                  ? 'Marked $staffName as Blocker on ${task.taskNumber} & sent notification.'
                  : 'Assigned $staffName to ${task.taskNumber} & sent notification.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.error,
            content: Text('Failed to update ${task.taskNumber}: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingDrop = false);
    }
  }

  Widget _wrapTaskDragTarget({
    required TaskItem task,
    required bool canManage,
    required Widget child,
    EdgeInsetsGeometry margin = EdgeInsets.zero,
  }) {
    if (!canManage) return child;
    final isBlocker = _dragDropRole == _DragDropRole.blocker;
    final accent = isBlocker ? AppTheme.error : AppTheme.primary;

    return DragTarget<Map<String, dynamic>>(
      onWillAcceptWithDetails: (details) =>
          (details.data['id']?.toString().isNotEmpty ?? false),
      onAcceptWithDetails: (details) => _handleUserDropOnTask(task, details.data),
      builder: (context, candidateData, rejectedData) {
        final hovering = candidateData.isNotEmpty;
        if (!hovering) return child;
        final draggedName =
            (candidateData.first?['fullName'] ?? 'User').toString();
        return Stack(
          children: [
            DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent, width: 2),
                color: accent.withValues(alpha: 0.08),
              ),
              child: child,
            ),
            Positioned(
              right: 12,
              top: 8,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  margin: margin,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isBlocker
                        ? 'Drop Blocker: $draggedName'
                        : 'Drop to Assign: $draggedName',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBlockerBadgeRow(TaskItem task, {bool compact = false}) {
    final hasBlockers = task.blockers.isNotEmpty;
    final hasReason = task.dependenciesBlockers?.trim().isNotEmpty == true;
    if (!hasBlockers && !hasReason) return const SizedBox.shrink();

    final blockerNames = task.blockers
        .map((b) => (b['fullName'] ?? '').toString())
        .where((n) => n.isNotEmpty)
        .join(', ');

    return Padding(
      padding: EdgeInsets.only(top: compact ? 4 : 8),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 7 : 9,
          vertical: compact ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: AppTheme.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppTheme.error.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.shieldAlert,
              size: compact ? 12 : 13.5,
              color: const Color(0xFFFCA5A5),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                [
                  if (blockerNames.isNotEmpty) 'Blocker: $blockerNames',
                  if (hasReason) task.dependenciesBlockers!.trim(),
                ].join(' • '),
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  color: const Color(0xFFFCA5A5),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDragDropRosterBar() {
    final staffAsync = ref.watch(assignableStaffProvider);
    final isBlockerMode = _dragDropRole == _DragDropRole.blocker;
    final accent = isBlockerMode ? AppTheme.error : AppTheme.primary;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isBlockerMode ? LucideIcons.shieldAlert : LucideIcons.userPlus,
                    size: 16,
                    color: accent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Drag & Drop User Roster',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _inkPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: AppTheme.card(context),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildRosterModeButton(
                      label: 'Assign Task',
                      icon: LucideIcons.userCheck,
                      selected: !isBlockerMode,
                      color: AppTheme.primary,
                      onTap: () =>
                          setState(() => _dragDropRole = _DragDropRole.assignee),
                    ),
                    _buildRosterModeButton(
                      label: 'Mark as Blocker',
                      icon: LucideIcons.shieldAlert,
                      selected: isBlockerMode,
                      color: AppTheme.error,
                      onTap: () =>
                          setState(() => _dragDropRole = _DragDropRole.blocker),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 190,
                height: 32,
                child: TextField(
                  controller: _rosterSearchController,
                  style: TextStyle(fontSize: 12.5, color: _inkPrimary),
                  decoration: InputDecoration(
                    hintText: 'Filter employees...',
                    hintStyle: TextStyle(fontSize: 12, color: _inkMuted),
                    prefixIcon:
                        Icon(LucideIcons.search, size: 13, color: _inkMuted),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    filled: true,
                    fillColor: AppTheme.card(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: BorderSide(color: _border),
                    ),
                  ),
                ),
              ),
              Text(
                isBlockerMode
                    ? 'Drag a user onto any task to mark them as Blocker & notify'
                    : 'Drag a user onto any task to assign & notify',
                style: TextStyle(fontSize: 11.5, color: _inkSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          staffAsync.when(
            loading: () => const SizedBox(
              height: 40,
              child: Center(
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppTheme.primary,
                ),
              ),
            ),
            error: (err, _) => Text(
              'Unable to load verified users: $err',
              style: const TextStyle(fontSize: 12, color: AppTheme.error),
            ),
            data: (staffList) {
              final filtered = staffList.where((s) {
                if (_rosterSearchQuery.isEmpty) return true;
                final fullName = (s['fullName'] ?? '').toString().toLowerCase();
                final uname = (s['username'] ?? '').toString().toLowerCase();
                final dept = (s['department'] is Map ? s['department']['name'] : '')
                    .toString()
                    .toLowerCase();
                return fullName.contains(_rosterSearchQuery) ||
                    uname.contains(_rosterSearchQuery) ||
                    dept.contains(_rosterSearchQuery);
              }).toList();

              if (filtered.isEmpty) {
                return Text(
                  'No verified company users match your filter.',
                  style: TextStyle(fontSize: 12, color: _inkMuted),
                );
              }

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: filtered.map((staff) {
                    final fullName = (staff['fullName'] ?? 'User').toString();
                    final dept = (staff['department'] is Map
                            ? staff['department']['name']
                            : null)
                        ?.toString();
                    final uname = (staff['username'] ?? '').toString();
                    final subtitle = dept?.isNotEmpty == true
                        ? dept!
                        : (uname.isNotEmpty ? '@$uname' : 'Verified');
                    final initial =
                        fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U';

                    final chipBody = Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.cardElevated(context),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.gripVertical,
                              size: 13, color: _inkMuted),
                          const SizedBox(width: 5),
                          CircleAvatar(
                            radius: 11,
                            backgroundColor: accent.withValues(alpha: 0.2),
                            child: Text(
                              initial,
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                fullName,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _inkPrimary,
                                ),
                              ),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: _inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );

                    return Draggable<Map<String, dynamic>>(
                      data: staff,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isBlockerMode
                                    ? LucideIcons.shieldAlert
                                    : LucideIcons.userCheck,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isBlockerMode
                                    ? 'Blocker: $fullName'
                                    : 'Assign: $fullName',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      childWhenDragging: Opacity(opacity: 0.4, child: chipBody),
                      child: chipBody,
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRosterModeButton({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: selected ? Border.all(color: color.withValues(alpha: 0.5)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: selected ? color : _inkSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? color : _inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openNewTaskForm({TaskItem? draft}) {
    setState(() {
      _editingDraftTask = draft;
      _isNewTaskOpen = true;
    });
  }

  void _resetAllFilters() {
    setState(() {
      _searchController.clear();
      _scopeFilter = TaskScopeFilter.all;
      _selectedStatus = 'ALL';
      _selectedPriority = 'ALL';
      _selectedDepartment = 'ALL';
      _selectedEmployee = 'ALL';
      _selectedProject = 'ALL';
      _selectedCategory = 'ALL';
      _dateFilter = TaskDateFilter.all;
      _customDateRange = null;
      _pendingOnly = false;
      _criticalOnly = false;
    });
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _scopeFilter != TaskScopeFilter.all ||
      _selectedStatus != 'ALL' ||
      _selectedPriority != 'ALL' ||
      _selectedDepartment != 'ALL' ||
      _selectedEmployee != 'ALL' ||
      _selectedProject != 'ALL' ||
      _selectedCategory != 'ALL' ||
      _dateFilter != TaskDateFilter.all ||
      _pendingOnly ||
      _criticalOnly;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    if (_isNewTaskOpen) {
      return Scaffold(
        backgroundColor: _bgPage,
        body: SafeArea(
          child: IndustrialNewTaskView(
            initialDraft: _editingDraftTask,
            onCancel: () => setState(() {
              _isNewTaskOpen = false;
              _editingDraftTask = null;
            }),
            onSaved: (_, __) => setState(() {
              _isNewTaskOpen = false;
              _editingDraftTask = null;
            }),
          ),
        ),
      );
    }

    final allTasksAsync = ref.watch(allTasksProvider(null));
    final isDailyWork = _viewMode == TaskViewMode.dailyWork;
    final screenW = MediaQuery.of(context).size.width;
    final isCompactScreen = screenW < 840;

    final tableToggle = _buildViewToggleButton(
      icon: LucideIcons.table,
      label: 'Table',
      isSelected: _viewMode == TaskViewMode.table,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.table),
    );
    final listToggle = _buildViewToggleButton(
      icon: LucideIcons.list,
      label: 'List',
      isSelected: _viewMode == TaskViewMode.list,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.list),
    );
    final kanbanToggle = _buildViewToggleButton(
      icon: LucideIcons.columns3,
      label: 'Kanban',
      isSelected: _viewMode == TaskViewMode.kanban,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.kanban),
    );
    final dailyWorkToggle = _buildViewToggleButton(
      icon: LucideIcons.calendar,
      label: 'My Daily Work',
      isSelected: _viewMode == TaskViewMode.dailyWork,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.dailyWork),
    );

    final viewModeSwitcher = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.card(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _border,
        ),
      ),
      child: Row(
        mainAxisSize: isCompactScreen ? MainAxisSize.max : MainAxisSize.min,
        children: isCompactScreen
            ? [
                Expanded(child: tableToggle),
                Expanded(child: listToggle),
                Expanded(child: kanbanToggle),
                Expanded(flex: 2, child: dailyWorkToggle),
              ]
            : [tableToggle, listToggle, kanbanToggle, dailyWorkToggle],
      ),
    );

    return Scaffold(
      backgroundColor: _bgPage,
      appBar: AppBar(
        backgroundColor: _bgCard,
        foregroundColor: _inkPrimary,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: isCompactScreen ? 12 : 20,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(LucideIcons.clipboardCheck,
                  color: AppTheme.primary, size: 19),
            ),
            SizedBox(width: isCompactScreen ? 8 : 10),
            Flexible(
              child: Text(
                'Task Manager',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isCompactScreen ? 17 : 19,
                  fontWeight: FontWeight.w700,
                  color: _inkPrimary,
                ),
              ),
            ),
          ],
        ),
        bottom: isCompactScreen
            ? PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  decoration: BoxDecoration(
                    color: _bgCard,
                    border: Border(bottom: BorderSide(color: _border)),
                  ),
                  child: viewModeSwitcher,
                ),
              )
            : PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(
                  height: 1,
                  color: _border,
                ),
              ),
        actions: [
          if (!isCompactScreen) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: viewModeSwitcher,
            ),
            const SizedBox(width: 8),
          ],
          IconButton(
            icon: Icon(
              LucideIcons.refreshCw,
              size: 18,
              color: _inkSecondary,
            ),
            tooltip: isDailyWork ? 'Refresh daily work' : 'Refresh tasks',
            onPressed: () {
              if (isDailyWork) {
                ref.read(dailyWorkRefreshProvider.notifier).state++;
              } else {
                ref.invalidate(allTasksProvider(null));
                ref.invalidate(myTasksProvider);
                ref.invalidate(taskStatsProvider);
              }
            },
          ),
          if (!isDailyWork && !isCompactScreen && _isAdminUser(user))
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: OutlinedButton.icon(
            onPressed: _isExportingMonthly ? null : _exportAdminMonthlyTasks,
            icon: _isExportingMonthly
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.fileSpreadsheet,
                    size: 15, color: AppTheme.success),
            label: Text(
              'Monthly Excel',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _inkPrimary,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppTheme.success.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      if (user != null)
            Padding(
              padding: EdgeInsets.only(right: isCompactScreen ? 10.0 : 16.0),
              child: ElevatedButton.icon(
                icon: Icon(LucideIcons.plus, size: isCompactScreen ? 15 : 17),
                label: Text(
                  'New Task',
                  style: TextStyle(
                    fontSize: isCompactScreen ? 12.5 : 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompactScreen ? 10 : 16,
                    vertical: isCompactScreen ? 8 : 10,
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _openNewTaskForm(),
              ),
            ),
        ],
      ),
      body: isDailyWork
          ? MyDailyWorkView(initialDateMode: widget.initialDate)
          : allTasksAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary)),
              error: (e, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.triangleAlert,
                        size: 44, color: AppTheme.error),
                    const SizedBox(height: 12),
                    Text('Error loading tasks: $e',
                        style: const TextStyle(color: AppTheme.error)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(allTasksProvider(null)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (allTasks) {
                final stats = _computeTaskStats(allTasks, user?.staffId);
                final filteredTasks = _filterAndSortTasks(allTasks, user);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildKpiMetricsBar(stats),
                    _buildFilterAndSearchBar(allTasks, filteredTasks.length),
                    if (_showDragAssignRoster) _buildDragDropRosterBar(),
                    Expanded(
                      child: _viewMode == TaskViewMode.table
                          ? _buildTableView(filteredTasks, user)
                          : _viewMode == TaskViewMode.list
                              ? _buildListView(filteredTasks, user)
                              : _buildKanbanView(filteredTasks, user),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildViewToggleButton({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    final unselectedFg = _inkSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding:
            EdgeInsets.symmetric(horizontal: compact ? 6 : 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: compact ? 14 : 15,
                  color: isSelected ? Colors.white : unselectedFg),
              SizedBox(width: compact ? 4 : 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 12 : 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : unselectedFg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── 1. 6 INDUSTRIAL KPI SUMMARY METRICS ───────────────────────────────────

  Map<String, int> _computeTaskStats(List<TaskItem> tasks, String? staffId) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final total = tasks.length;
    final pending = tasks
        .where((t) => ['DRAFT', 'CREATED', 'ASSIGNED', 'ACCEPTED', 'PENDING']
            .contains(t.status))
        .length;
    final inProgress = tasks.where((t) => t.status == 'IN_PROGRESS').length;
    final completed = tasks.where((t) => t.status == 'COMPLETED').length;
    final overdue = tasks.where((t) {
      if (t.status == 'COMPLETED' ||
          t.status == 'CANCELLED' ||
          t.status == 'DRAFT' ||
          t.dueDate == null) {
        return false;
      }
      final due = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
      return due.isBefore(today);
    }).length;
    final critical = tasks
        .where((t) =>
            t.priority.toUpperCase() == 'CRITICAL' &&
            t.status != 'COMPLETED' &&
            t.status != 'CANCELLED')
        .length;

    return {
      'total': total,
      'pending': pending,
      'inProgress': inProgress,
      'completed': completed,
      'overdue': overdue,
      'critical': critical,
    };
  }

  Widget _buildKpiMetricsBar(Map<String, int> stats) {
    final overdueCount = stats['overdue'] ?? 0;
    final criticalCount = stats['critical'] ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _bgCard,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 980;
          final cards = [
            _buildMetricCard(
              title: 'Total Tasks',
              value: '${stats['total']}',
              icon: LucideIcons.layers,
              color: AppTheme.info,
              isActive: !_hasActiveFilters,
              onTap: _resetAllFilters,
            ),
            _buildMetricCard(
              title: 'Pending Tasks',
              value: '${stats['pending']}',
              icon: LucideIcons.hourglass,
              color: AppTheme.textSecondary(context),
              isActive: _pendingOnly,
              onTap: () => setState(() {
                _pendingOnly = !_pendingOnly;
                _selectedStatus = 'ALL';
                _criticalOnly = false;
                _scopeFilter = TaskScopeFilter.all;
              }),
            ),
            _buildMetricCard(
              title: 'In Progress',
              value: '${stats['inProgress']}',
              icon: LucideIcons.activity,
              color: AppTheme.primary,
              isActive: _selectedStatus == 'IN_PROGRESS',
              onTap: () => setState(() {
                _pendingOnly = false;
                _criticalOnly = false;
                _selectedStatus =
                    _selectedStatus == 'IN_PROGRESS' ? 'ALL' : 'IN_PROGRESS';
              }),
            ),
            _buildMetricCard(
              title: 'Completed Tasks',
              value: '${stats['completed']}',
              icon: LucideIcons.circleCheck,
              color: AppTheme.success,
              isActive: _selectedStatus == 'COMPLETED',
              onTap: () => setState(() {
                _pendingOnly = false;
                _criticalOnly = false;
                _selectedStatus =
                    _selectedStatus == 'COMPLETED' ? 'ALL' : 'COMPLETED';
              }),
            ),
            _buildMetricCard(
              title: 'Overdue Tasks',
              value: '$overdueCount',
              icon: LucideIcons.triangleAlert,
              color: overdueCount > 0
                  ? const Color(0xFFDC2626)
                  : AppTheme.textMuted(context),
              isAlert: overdueCount > 0,
              isActive: _scopeFilter == TaskScopeFilter.overdue,
              onTap: () => setState(() {
                _pendingOnly = false;
                _scopeFilter = _scopeFilter == TaskScopeFilter.overdue
                    ? TaskScopeFilter.all
                    : TaskScopeFilter.overdue;
              }),
            ),
            _buildMetricCard(
              title: 'Critical Tasks',
              value: '$criticalCount',
              icon: LucideIcons.shieldAlert,
              color: criticalCount > 0
                  ? const Color(0xFFDC2626)
                  : AppTheme.textMuted(context),
              isAlert: criticalCount > 0,
              isActive: _criticalOnly || _selectedPriority == 'CRITICAL',
              onTap: () => setState(() {
                _criticalOnly = !_criticalOnly;
                _selectedPriority = _criticalOnly ? 'CRITICAL' : 'ALL';
              }),
            ),
          ];

          if (isWide) {
            return Row(
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: cards[i]),
                ],
              ],
            );
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  cards[i],
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    bool isAlert = false,
    bool isActive = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        constraints: const BoxConstraints(minWidth: 148),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.06) : AppTheme.card(context),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive
                ? color
                : (isAlert ? AppTheme.error.withValues(alpha: 0.45) : _border),
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: isAlert ? const Color(0xFFDC2626) : _inkPrimary,
                    ),
                  ),
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isActive ? color : _inkMuted,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 2. ENTERPRISE FILTER & SEARCH TOOLBAR ────────────────────────────────

  Widget _buildFilterAndSearchBar(List<TaskItem> allTasks, int filteredCount) {
    final deptNames = <String>{
      ...kIndustrialDepartments,
      for (final t in allTasks)
        if (t.departmentName != null && t.departmentName!.trim().isNotEmpty)
          t.departmentName!.trim(),
    }.toList()
      ..sort();

    final employees = <String, String>{};
    for (final t in allTasks) {
      if (t.assigneeStaffId != null && t.assigneeName != null) {
        employees[t.assigneeStaffId!] = t.assigneeName!;
      }
    }

    final projects = <String, String>{};
    for (final t in allTasks) {
      if (t.projectId != null && t.projectName != null) {
        projects[t.projectId!] = t.projectName!;
      }
    }

    final searchField = SizedBox(
      height: 40,
      child: TextField(
        controller: _searchController,
        style: TextStyle(fontSize: 13.5, color: _inkPrimary),
        decoration: InputDecoration(
          hintText: 'Search Task ID, title, customer, machine/panel ref...',
          hintStyle: TextStyle(fontSize: 13, color: _inkMuted),
          prefixIcon:
              Icon(LucideIcons.search, size: 17, color: _inkMuted),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(LucideIcons.x, size: 15, color: _inkMuted),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          filled: true,
          fillColor: AppTheme.card(context),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: _border)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: _border)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppTheme.primary),
          ),
        ),
      ),
    );

    final currentUser = ref.watch(currentUserProvider);
    final isAdmin = _isAdminUser(currentUser);

    final quickFilterPills = <Widget>[
      _buildDropdownMenuPill<TaskScopeFilter>(
        tooltip: 'Task Visibility Scope',
        label: _scopeLabel(_scopeFilter, isAdmin: isAdmin),
        highlighted: _scopeFilter != TaskScopeFilter.all,
        highlightColor: AppTheme.primary,
        items: [
          PopupMenuItem(
            value: TaskScopeFilter.all,
            child: Text(isAdmin
                ? 'All Employee Tasks'
                : 'All My Tasks (Received/Sent/Blocker)'),
          ),
          const PopupMenuItem(
            value: TaskScopeFilter.myTasks,
            child: Text('Received (Assigned to Me)'),
          ),
          const PopupMenuItem(
            value: TaskScopeFilter.assignedByMe,
            child: Text('Sent by Me'),
          ),
          const PopupMenuItem(
            value: TaskScopeFilter.blocker,
            child: Text('Blocker (Locked on Me)'),
          ),
          const PopupMenuItem(
            value: TaskScopeFilter.overdue,
            child: Text('Overdue Only'),
          ),
        ],
        onSelected: (v) => setState(() => _scopeFilter = v),
      ),
      _buildDropdownMenuPill<String>(
        tooltip: 'Department',
        label:
            _selectedDepartment == 'ALL' ? 'Department' : _selectedDepartment,
        highlighted: _selectedDepartment != 'ALL',
        items: [
          const PopupMenuItem(value: 'ALL', child: Text('All Departments')),
          ...deptNames.map((d) => PopupMenuItem(value: d, child: Text(d))),
        ],
        onSelected: (v) => setState(() => _selectedDepartment = v),
      ),
      _buildDropdownMenuPill<String>(
        tooltip: 'Employee',
        label: _selectedEmployee == 'ALL'
            ? 'Employee'
            : (employees[_selectedEmployee] ?? 'Employee'),
        highlighted: _selectedEmployee != 'ALL',
        items: [
          const PopupMenuItem(value: 'ALL', child: Text('All Employees')),
          ...employees.entries
              .map((e) => PopupMenuItem(value: e.key, child: Text(e.value))),
        ],
        onSelected: (v) => setState(() => _selectedEmployee = v),
      ),
      _buildDropdownMenuPill<String>(
        tooltip: 'Priority',
        label: _selectedPriority == 'ALL'
            ? 'Priority'
            : _titleCase(_selectedPriority),
        highlighted: _selectedPriority != 'ALL',
        highlightColor: _selectedPriority == 'CRITICAL'
            ? const Color(0xFFDC2626)
            : AppTheme.primary,
        items: const [
          PopupMenuItem(value: 'ALL', child: Text('All Priorities')),
          PopupMenuItem(value: 'CRITICAL', child: Text('Critical')),
          PopupMenuItem(value: 'HIGH', child: Text('High')),
          PopupMenuItem(value: 'MEDIUM', child: Text('Medium')),
          PopupMenuItem(value: 'LOW', child: Text('Low')),
        ],
        onSelected: (v) => setState(() {
          _selectedPriority = v;
          _criticalOnly = v == 'CRITICAL';
        }),
      ),
      _buildDropdownMenuPill<String>(
        tooltip: 'Status',
        label:
            _selectedStatus == 'ALL' ? 'Status' : _statusLabel(_selectedStatus),
        highlighted: _selectedStatus != 'ALL',
        items: [
          'ALL',
          'DRAFT',
          'CREATED',
          'ASSIGNED',
          'ACCEPTED',
          'IN_PROGRESS',
          'PENDING',
          'REVIEW',
          'RETURNED',
          'COMPLETED'
        ]
            .map((s) => PopupMenuItem(value: s, child: Text(_statusLabel(s))))
            .toList(),
        onSelected: (v) => setState(() {
          _pendingOnly = false;
          _selectedStatus = v;
        }),
      ),
      InkWell(
        onTap: () =>
            setState(() => _showDragAssignRoster = !_showDragAssignRoster),
        borderRadius: BorderRadius.circular(8),
        child: _filterPillContainer(
          label: 'Drag Assign / Blocker',
          icon: LucideIcons.gripVertical,
          highlighted: _showDragAssignRoster,
        ),
      ),
      InkWell(
        onTap: () =>
            setState(() => _showAdvancedFilters = !_showAdvancedFilters),
        borderRadius: BorderRadius.circular(8),
        child: _filterPillContainer(
          label: _showAdvancedFilters ? 'Fewer Filters' : 'More Filters',
          icon: LucideIcons.chevronDown,
          highlighted: _selectedProject != 'ALL' ||
              _selectedCategory != 'ALL' ||
              _dateFilter != TaskDateFilter.all ||
              _scopeFilter != TaskScopeFilter.all,
        ),
      ),
      if (isAdmin && MediaQuery.of(context).size.width < 920)
        InkWell(
          onTap: _isExportingMonthly ? null : _exportAdminMonthlyTasks,
          borderRadius: BorderRadius.circular(8),
          child: _filterPillContainer(
            label: _isExportingMonthly ? 'Exporting...' : 'Monthly Excel',
            icon: LucideIcons.fileSpreadsheet,
            highlighted: true,
            highlightColor: AppTheme.success,
          ),
        ),
      if (_hasActiveFilters)
        TextButton.icon(
          onPressed: _resetAllFilters,
          icon: const Icon(LucideIcons.x, size: 14, color: AppTheme.primary),
          label: const Text('Clear',
              style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w600)),
        ),
    ];

    final advancedRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildDropdownMenuPill<TaskScopeFilter>(
          tooltip: 'Scope',
          label: _scopeLabel(_scopeFilter, isAdmin: isAdmin),
          highlighted: _scopeFilter != TaskScopeFilter.all,
          items: [
            PopupMenuItem(
              value: TaskScopeFilter.all,
              child: Text(isAdmin
                  ? 'All Employee Tasks'
                  : 'All My Tasks (Received/Sent/Blocker)'),
            ),
            const PopupMenuItem(
                value: TaskScopeFilter.myTasks,
                child: Text('Received (Assigned to Me)')),
            const PopupMenuItem(
                value: TaskScopeFilter.assignedByMe,
                child: Text('Sent by Me')),
            const PopupMenuItem(
                value: TaskScopeFilter.blocker,
                child: Text('Blocker (Locked on Me)')),
            const PopupMenuItem(
                value: TaskScopeFilter.overdue, child: Text('Overdue Only')),
          ],
          onSelected: (v) => setState(() => _scopeFilter = v),
        ),
        _buildDropdownMenuPill<String>(
          tooltip: 'Project',
          label: _selectedProject == 'ALL'
              ? 'Project'
              : (projects[_selectedProject] ?? 'Project'),
          highlighted: _selectedProject != 'ALL',
          items: [
            const PopupMenuItem(value: 'ALL', child: Text('All Projects')),
            ...projects.entries
                .map((e) => PopupMenuItem(value: e.key, child: Text(e.value))),
          ],
          onSelected: (v) => setState(() => _selectedProject = v),
        ),
        _buildDropdownMenuPill<String>(
          tooltip: 'Task Category',
          label:
              _selectedCategory == 'ALL' ? 'Task Category' : _selectedCategory,
          highlighted: _selectedCategory != 'ALL',
          items: [
            const PopupMenuItem(value: 'ALL', child: Text('All Categories')),
            ...kIndustrialTaskCategories
                .map((c) => PopupMenuItem(value: c, child: Text(c))),
          ],
          onSelected: (v) => setState(() => _selectedCategory = v),
        ),
        _buildDropdownMenuPill<TaskDateFilter>(
          tooltip: 'Due Date Range',
          label: _dateFilter == TaskDateFilter.all
              ? 'Date Range'
              : _dateFilter == TaskDateFilter.custom && _customDateRange != null
                  ? '${DateFormat('dd MMM').format(_customDateRange!.start)} – ${DateFormat('dd MMM').format(_customDateRange!.end)}'
                  : _dateFilterLabel(_dateFilter),
          highlighted: _dateFilter != TaskDateFilter.all,
          items: const [
            PopupMenuItem(value: TaskDateFilter.all, child: Text('All Dates')),
            PopupMenuItem(
                value: TaskDateFilter.today, child: Text('Due Today')),
            PopupMenuItem(
                value: TaskDateFilter.next7Days, child: Text('Next 7 Days')),
            PopupMenuItem(
                value: TaskDateFilter.thisMonth, child: Text('This Month')),
            PopupMenuItem(
                value: TaskDateFilter.custom,
                child: Text('Custom Date Range...')),
          ],
          onSelected: (v) async {
            if (v == TaskDateFilter.custom) {
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                initialDateRange: _customDateRange,
              );
              if (picked != null && mounted) {
                setState(() {
                  _dateFilter = TaskDateFilter.custom;
                  _customDateRange = picked;
                });
              }
            } else {
              setState(() {
                _dateFilter = v;
                _customDateRange = null;
              });
            }
          },
        ),
        _buildDropdownMenuPill<TaskSortBy>(
          tooltip: 'Sort Order',
          label: 'Sort: ${_getSortLabel(_sortBy)}',
          highlighted: false,
          items: const [
            PopupMenuItem(value: TaskSortBy.dueDate, child: Text('Due Date')),
            PopupMenuItem(value: TaskSortBy.priority, child: Text('Priority')),
            PopupMenuItem(value: TaskSortBy.progress, child: Text('Progress')),
            PopupMenuItem(value: TaskSortBy.newest, child: Text('Newest')),
          ],
          onSelected: (v) => setState(() => _sortBy = v),
        ),
        Text(
          isAdmin
              ? '$filteredCount tasks • Admin All-Employee View'
              : '$filteredCount tasks • Secured: Received, Sent & Blocker Only',
          style: TextStyle(
              fontSize: 12,
              color: isAdmin ? AppTheme.success : _inkMuted,
              fontWeight: FontWeight.w500),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: _bgCard,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (_, c) {
              if (c.maxWidth >= 980) {
                return Row(
                  children: [
                    Expanded(child: searchField),
                    for (final p in quickFilterPills) ...[
                      const SizedBox(width: 8),
                      p,
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(width: c.maxWidth, child: searchField),
                  ...quickFilterPills,
                ],
              );
            },
          ),
          if (_showAdvancedFilters) ...[
            const SizedBox(height: 10),
            advancedRow,
          ],
        ],
      ),
    );
  }

  Widget _buildDropdownMenuPill<T>({
    required String tooltip,
    required String label,
    required bool highlighted,
    Color? highlightColor,
    required List<PopupMenuEntry<T>> items,
    required ValueChanged<T> onSelected,
  }) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      color: AppTheme.card(context),
      onSelected: onSelected,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      itemBuilder: (_) => items,
      child: _filterPillContainer(
        label: label,
        highlighted: highlighted,
        highlightColor: highlightColor,
      ),
    );
  }

  Widget _filterPillContainer({
    required String label,
    IconData? icon,
    bool highlighted = false,
    Color? highlightColor,
  }) {
    final accent = highlightColor ?? AppTheme.info;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: highlighted ? accent.withValues(alpha: 0.08) : AppTheme.card(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: highlighted ? accent : _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                color: highlighted ? accent : _inkPrimary,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            icon ?? LucideIcons.chevronDown,
            size: 14,
            color: highlighted ? accent : _inkMuted,
          ),
        ],
      ),
    );
  }

  // ─── 3. FILTERING & SORTING ───────────────────────────────────────────────

  List<TaskItem> _filterAndSortTasks(List<TaskItem> tasks, AuthUser? user) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final staffId = user?.staffId;

    var list = tasks.where((t) {
      if (_scopeFilter == TaskScopeFilter.myTasks &&
          t.assigneeStaffId != staffId) {
        return false;
      }
      if (_scopeFilter == TaskScopeFilter.assignedByMe &&
          t.assignedByStaffId != staffId &&
          t.createdByStaffId != staffId) {
        return false;
      }
      if (_scopeFilter == TaskScopeFilter.blocker &&
          (staffId == null || !t.blockerStaffIds.contains(staffId))) {
        return false;
      }
      if (_scopeFilter == TaskScopeFilter.overdue && !_isTaskOverdue(t)) {
        return false;
      }

      if (_pendingOnly &&
          !['DRAFT', 'CREATED', 'ASSIGNED', 'ACCEPTED', 'PENDING']
              .contains(t.status)) {
        return false;
      }
      if (_criticalOnly && t.priority.toUpperCase() != 'CRITICAL') {
        return false;
      }
      if (_selectedStatus != 'ALL' && t.status != _selectedStatus) {
        return false;
      }
      if (_selectedPriority != 'ALL' &&
          t.priority.toUpperCase() != _selectedPriority) {
        return false;
      }
      if (_selectedDepartment != 'ALL' &&
          (t.departmentName ?? '').toLowerCase() !=
              _selectedDepartment.toLowerCase()) {
        return false;
      }
      if (_selectedEmployee != 'ALL' &&
          t.assigneeStaffId != _selectedEmployee) {
        return false;
      }
      if (_selectedProject != 'ALL' && t.projectId != _selectedProject) {
        return false;
      }
      if (_selectedCategory != 'ALL' &&
          (t.taskCategory ?? '') != _selectedCategory) {
        return false;
      }

      if (_dateFilter != TaskDateFilter.all) {
        if (t.dueDate == null) return false;
        final due = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
        if (_dateFilter == TaskDateFilter.today && due != today) return false;
        if (_dateFilter == TaskDateFilter.next7Days &&
            (due.isBefore(today) ||
                due.isAfter(today.add(const Duration(days: 7))))) {
          return false;
        }
        if (_dateFilter == TaskDateFilter.thisMonth &&
            (due.year != today.year || due.month != today.month)) {
          return false;
        }
        if (_dateFilter == TaskDateFilter.custom && _customDateRange != null) {
          final start = DateTime(
            _customDateRange!.start.year,
            _customDateRange!.start.month,
            _customDateRange!.start.day,
          );
          final end = DateTime(
            _customDateRange!.end.year,
            _customDateRange!.end.month,
            _customDateRange!.end.day,
          );
          if (due.isBefore(start) || due.isAfter(end)) return false;
        }
      }

      if (_searchQuery.isNotEmpty) {
        final haystack = [
          t.title,
          t.taskNumber,
          t.projectName ?? '',
          t.assigneeName ?? '',
          t.departmentName ?? '',
          t.taskCategory ?? '',
          t.customerOrProjectName ?? '',
          t.machineOrPanelRef ?? '',
        ].join(' ').toLowerCase();
        if (!haystack.contains(_searchQuery)) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      switch (_sortBy) {
        case TaskSortBy.dueDate:
          if (a.dueDate == null && b.dueDate == null) return 0;
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return a.dueDate!.compareTo(b.dueDate!);
        case TaskSortBy.priority:
          return _priorityWeight(b.priority)
              .compareTo(_priorityWeight(a.priority));
        case TaskSortBy.progress:
          return b.progress.compareTo(a.progress);
        case TaskSortBy.newest:
          return b.createdAt.compareTo(a.createdAt);
      }
    });

    return list;
  }

  int _priorityWeight(String priority) {
    switch (priority.toUpperCase()) {
      case 'CRITICAL':
        return 4;
      case 'HIGH':
        return 3;
      case 'MEDIUM':
        return 2;
      case 'LOW':
        return 1;
      default:
        return 0;
    }
  }

  // ─── 4. INDUSTRIAL TASK TABLE VIEW ─────────────────────────────────────────

  Widget _buildTableView(List<TaskItem> tasks, AuthUser? user) {
    if (tasks.isEmpty) return _buildEmptyState();
    final availWidth = MediaQuery.of(context).size.width - 32;
    final double tableWidth = availWidth > 1280.0 ? availWidth : 1280.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: _bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _border),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Table Header
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.card(context),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(9)),
                    border: Border(bottom: BorderSide(color: _border)),
                  ),
                  child: const Row(
                    children: [
                      SizedBox(width: 118, child: _TableColHeader('TASK ID')),
                      SizedBox(
                          width: 260, child: _TableColHeader('TASK TITLE')),
                      SizedBox(
                          width: 170, child: _TableColHeader('ASSIGNED TO')),
                      SizedBox(
                          width: 130, child: _TableColHeader('DEPARTMENT')),
                      SizedBox(width: 112, child: _TableColHeader('PRIORITY')),
                      SizedBox(width: 110, child: _TableColHeader('DUE DATE')),
                      SizedBox(width: 118, child: _TableColHeader('PROGRESS')),
                      SizedBox(width: 110, child: _TableColHeader('STATUS')),
                      SizedBox(
                          width: 120,
                          child: _TableColHeader('ACTIONS', alignRight: true)),
                    ],
                  ),
                ),
                // Table Rows
                for (int i = 0; i < tasks.length; i++)
                  _buildTableRow(tasks[i], user, isLast: i == tasks.length - 1),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTableRow(TaskItem task, AuthUser? user, {required bool isLast}) {
    final isOverdue = _isTaskOverdue(task);
    final priorityColor = _getPriorityColor(task.priority);
    final canManage = _canManageTask(task, user);

    return _wrapTaskDragTarget(
      task: task,
      canManage: canManage,
      child: InkWell(
        onTap: () => task.status == 'DRAFT'
            ? _openNewTaskForm(draft: task)
            : context.go('/tasks/${task.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border:
                isLast ? null : Border(bottom: BorderSide(color: _border)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Task ID
              SizedBox(
                width: 118,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                          color: AppTheme.primary.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      task.taskNumber,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                  ),
                ),
              ),
              // Task Title + Category + Blockers
              SizedBox(
                width: 260,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _inkPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (task.taskCategory != null &&
                              task.taskCategory!.isNotEmpty)
                            task.taskCategory!,
                          if (task.machineOrPanelRef != null &&
                              task.machineOrPanelRef!.isNotEmpty)
                            task.machineOrPanelRef!,
                          if (task.projectName != null) task.projectName!,
                        ].take(2).join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: _inkMuted),
                      ),
                      _buildBlockerBadgeRow(task, compact: true),
                    ],
                  ),
                ),
              ),
            // Assigned To
            SizedBox(
              width: 170,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.assigneeName ?? 'Unassigned',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color:
                            task.assigneeName != null ? _inkPrimary : _inkMuted,
                      ),
                    ),
                    if (task.assigneeDesignation != null)
                      Text(
                        task.assigneeDesignation!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: _inkMuted),
                      ),
                    _buildAssigneeAccessWarning(task, user),
                  ],
                ),
              ),
            ),
            // Department
            SizedBox(
              width: 130,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  task.departmentName ?? task.assigneeDepartment ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: _inkSecondary,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ),
            // Priority
            SizedBox(
              width: 112,
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                          color: priorityColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _titleCase(task.priority),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: priorityColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Due Date
            SizedBox(
              width: 110,
              child: Text(
                task.dueDate != null ? _formatDueDate(task.dueDate!) : '—',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w500,
                  color: isOverdue ? const Color(0xFFDC2626) : _inkSecondary,
                ),
              ),
            ),
            // Progress
            SizedBox(
              width: 118,
              child: InkWell(
                onTap: () => _showQuickProgressDialog(task),
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: task.progress.clamp(0, 100) / 100.0,
                            backgroundColor: AppTheme.borderSubtle(context),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              task.progress == 100
                                  ? AppTheme.success
                                  : AppTheme.primary,
                            ),
                            minHeight: 6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${task.progress}%',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _inkPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Status
            SizedBox(
              width: 110,
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildStatusChip(task.status)),
            ),
            // Actions
            SizedBox(
              width: 120,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (task.status == 'DRAFT')
                    TextButton(
                      onPressed: () => _openNewTaskForm(draft: task),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Edit Draft',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                    )
                  else
                    IconButton(
                      icon: Icon(LucideIcons.eye,
                          size: 16, color: _inkSecondary),
                      tooltip: 'View Task Detail',
                      onPressed: () => context.go('/tasks/${task.id}'),
                    ),
                  _buildQuickActionMenu(task, user),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  // ─── 5. CARDS LIST VIEW ───────────────────────────────────────────────────

  Widget _buildListView(List<TaskItem> tasks, AuthUser? user) {
    if (tasks.isEmpty) return _buildEmptyState();
    final isCompact = MediaQuery.of(context).size.width < 480;

    return ListView.builder(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      itemCount: tasks.length,
      itemBuilder: (context, index) => _buildModernTaskCard(tasks[index], user),
    );
  }

  Widget _buildModernTaskCard(TaskItem task, AuthUser? user) {
    final priorityColor = _getPriorityColor(task.priority);
    final isOverdue = _isTaskOverdue(task);

    final isAssignee =
        user?.staffId != null && task.assigneeStaffId == user!.staffId;
    final canWorkTask = isAssignee ||
        (task.assignmentScope == 'TEAM' && task.assigneeStaffId == null) ||
        task.assignmentScope == 'DEPARTMENT';
    final canManage = _canManageTask(task, user);

    return _wrapTaskDragTarget(
      task: task,
      canManage: canManage,
      child: Card(
      color: _bgCard,
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isOverdue ? AppTheme.error.withValues(alpha: 0.45) : _border,
          width: isOverdue ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => task.status == 'DRAFT'
            ? _openNewTaskForm(draft: task)
            : context.go('/tasks/${task.id}'),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                                color:
                                    AppTheme.primary.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            task.taskNumber,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                      color: priorityColor,
                                      shape: BoxShape.circle)),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  _titleCase(task.priority),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: priorityColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (task.taskCategory != null &&
                            task.taskCategory!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.cardElevated(context),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              task.taskCategory!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: _inkSecondary,
                                  fontWeight: FontWeight.w500),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusChip(task.status),
                  const SizedBox(width: 2),
                  _buildQuickActionMenu(task, user),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                task.title,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _inkPrimary,
                    height: 1.3),
              ),
              if (task.description?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  task.description!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, color: _inkSecondary),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.user,
                          size: 14, color: AppTheme.primary),
                      const SizedBox(width: 5),
                      Text(
                        task.assigneeName ?? 'Unassigned',
                        style: TextStyle(
                            fontSize: 13,
                            color: _inkPrimary,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  if (task.departmentName != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.building2,
                            size: 14, color: _inkMuted),
                        const SizedBox(width: 4),
                        Text(task.departmentName!,
                            style: TextStyle(
                                fontSize: 12.5, color: _inkSecondary)),
                      ],
                    ),
                  if (task.projectName != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.folder,
                              size: 14, color: AppTheme.info),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              task.projectName!,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.info,
                                  fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (task.dueDate != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOverdue
                            ? AppTheme.error.withValues(alpha: 0.12)
                            : AppTheme.cardElevated(context),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOverdue
                                ? LucideIcons.triangleAlert
                                : LucideIcons.calendar,
                            size: 13,
                            color: isOverdue
                                ? const Color(0xFFDC2626)
                                : _inkSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatDueDate(task.dueDate!),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isOverdue
                                  ? const Color(0xFFDC2626)
                                  : _inkSecondary,
                              fontWeight:
                                  isOverdue ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              _buildAssigneeAccessWarning(task, user),
              _buildBlockerBadgeRow(task),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (_, cardConstraints) {
                  final progressWidget = InkWell(
                    onTap: () => _showQuickProgressDialog(task),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: task.progress.clamp(0, 100) / 100.0,
                                backgroundColor: AppTheme.borderSubtle(context),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  task.progress == 100
                                      ? AppTheme.success
                                      : AppTheme.primary,
                                ),
                                minHeight: 7,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${task.progress}%',
                            style: TextStyle(
                                fontSize: 13,
                                color: _inkPrimary,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  );

                  final hoursBtn = TextButton.icon(
                    onPressed: () => _showLogHoursDialog(task),
                    icon: Icon(LucideIcons.clock,
                        size: 15, color: _inkSecondary),
                    label: Text(
                      '${task.actualHours}/${task.estimatedHours}h',
                      style:
                          TextStyle(fontSize: 12.5, color: _inkSecondary),
                    ),
                  );

                  final actionWrap = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      if (task.status == 'DRAFT')
                        ElevatedButton(
                          onPressed: () => _openNewTaskForm(draft: task),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white),
                          child: const Text('Edit / Publish',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                      if (canWorkTask && task.status == 'ASSIGNED')
                        ElevatedButton(
                          onPressed: () => _updateStatus(task.id, 'ACCEPTED'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white),
                          child: const Text('Accept',
                              style: TextStyle(fontSize: 13)),
                        ),
                      if (canWorkTask && task.status == 'ACCEPTED')
                        ElevatedButton(
                          onPressed: () =>
                              _updateStatus(task.id, 'IN_PROGRESS'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white),
                          child: const Text('Start',
                              style: TextStyle(fontSize: 13)),
                        ),
                      if (canWorkTask &&
                          (task.status == 'IN_PROGRESS' ||
                              task.status == 'PENDING' ||
                              task.status == 'RETURNED')) ...[
                        OutlinedButton(
                          onPressed: () => _updateStatus(
                            task.id,
                            task.status == 'IN_PROGRESS'
                                ? 'PENDING'
                                : 'IN_PROGRESS',
                          ),
                          child: Text(
                              task.status == 'IN_PROGRESS' ? 'Pause' : 'Resume',
                              style: const TextStyle(fontSize: 13)),
                        ),
                        ElevatedButton(
                          onPressed: () => _updateStatus(task.id, 'REVIEW',
                              notes: 'Submitted for review'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.warning,
                              foregroundColor: Colors.white),
                          child: const Text('Submit',
                              style: TextStyle(fontSize: 13)),
                        ),
                      ],
                      if (canManage && task.status == 'REVIEW') ...[
                        OutlinedButton(
                          onPressed: () => _updateStatus(task.id, 'RETURNED',
                              notes: 'Returned for revisions'),
                          child: const Text('Return',
                              style: TextStyle(fontSize: 13)),
                        ),
                        ElevatedButton(
                          onPressed: () => _updateStatus(task.id, 'COMPLETED',
                              notes: 'Approved & completed'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.success,
                              foregroundColor: Colors.white),
                          child: const Text('Complete',
                              style: TextStyle(fontSize: 13)),
                        ),
                      ],
                    ],
                  );

                  if (cardConstraints.maxWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        progressWidget,
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [hoursBtn, actionWrap],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: progressWidget),
                      const SizedBox(width: 14),
                      hoursBtn,
                      const SizedBox(width: 6),
                      actionWrap,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  // ─── 6. KANBAN BOARD VIEW ─────────────────────────────────────────────────

  Widget _buildKanbanView(List<TaskItem> tasks, AuthUser? user) {
    final todoTasks = tasks
        .where((t) =>
            ['DRAFT', 'CREATED', 'ASSIGNED', 'ACCEPTED'].contains(t.status))
        .toList();
    final inProgressTasks = tasks
        .where((t) => ['IN_PROGRESS', 'PENDING'].contains(t.status))
        .toList();
    final reviewTasks =
        tasks.where((t) => ['REVIEW', 'RETURNED'].contains(t.status)).toList();
    final completedTasks = tasks.where((t) => t.status == 'COMPLETED').toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth > 1200)
            ? (constraints.maxWidth - 56) / 4
            : (constraints.maxWidth < 400
                ? (constraints.maxWidth - 36).clamp(260.0, 320.0)
                : 310.0);
        final listMaxHeight = (constraints.maxHeight - 84).clamp(120.0, 620.0);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildKanbanColumn(
                title: 'To Do / Draft',
                color: const Color(0xFF475569),
                icon: LucideIcons.clipboardCheck,
                tasks: todoTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
              const SizedBox(width: 12),
              _buildKanbanColumn(
                title: 'In Progress',
                color: AppTheme.primary,
                icon: LucideIcons.activity,
                tasks: inProgressTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
              const SizedBox(width: 12),
              _buildKanbanColumn(
                title: 'Under Review',
                color: AppTheme.info,
                icon: LucideIcons.eye,
                tasks: reviewTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
              const SizedBox(width: 12),
              _buildKanbanColumn(
                title: 'Completed',
                color: AppTheme.success,
                icon: LucideIcons.circleCheck,
                tasks: completedTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKanbanColumn({
    required String title,
    required Color color,
    required IconData icon,
    required List<TaskItem> tasks,
    required AuthUser? user,
    required double width,
    required double listMaxHeight,
  }) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppTheme.card(context),
              borderRadius: BorderRadius.vertical(top: Radius.circular(9)),
              border: Border(bottom: BorderSide(color: _border)),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${tasks.length}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color),
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: listMaxHeight),
            child: tasks.isEmpty
                ? Container(
                    height: listMaxHeight < 100 ? listMaxHeight : 100,
                    alignment: Alignment.center,
                    child: Text('No tasks in $title',
                        style:
                            TextStyle(color: _inkMuted, fontSize: 12.5)),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: tasks.length,
                    itemBuilder: (_, i) => _buildKanbanCard(tasks[i], user),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildKanbanCard(TaskItem task, AuthUser? user) {
    final isOverdue = _isTaskOverdue(task);
    final priorityColor = _getPriorityColor(task.priority);
    final canManage = _canManageTask(task, user);

    return _wrapTaskDragTarget(
      task: task,
      canManage: canManage,
      child: Card(
      color: AppTheme.card(context),
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
            color:
                isOverdue ? AppTheme.error.withValues(alpha: 0.45) : _border),
      ),
      child: InkWell(
        onTap: () => task.status == 'DRAFT'
            ? _openNewTaskForm(draft: task)
            : context.go('/tasks/${task.id}'),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            task.taskNumber,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                      color: priorityColor,
                                      shape: BoxShape.circle)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  _titleCase(task.priority),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: priorityColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildQuickActionMenu(task, user),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _inkPrimary,
                    height: 1.3),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: task.progress.clamp(0, 100) / 100.0,
                        backgroundColor: AppTheme.borderSubtle(context),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          task.progress == 100
                              ? AppTheme.success
                              : AppTheme.primary,
                        ),
                        minHeight: 5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${task.progress}%',
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _inkSecondary)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.assigneeName ?? 'Unassigned',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: _inkSecondary,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                  if (task.dueDate != null)
                    Text(
                      _formatDueDate(task.dueDate!),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            isOverdue ? FontWeight.w700 : FontWeight.w500,
                        color: isOverdue ? const Color(0xFFDC2626) : _inkMuted,
                      ),
                    ),
                ],
              ),
              _buildAssigneeAccessWarning(task, user),
              _buildBlockerBadgeRow(task, compact: true),
            ],
          ),
        ),
      ),
    ),
    );
  }

  // ─── 7. MENUS & DIALOGS ───────────────────────────────────────────────────

  Widget _buildQuickActionMenu(TaskItem task, AuthUser? user) {
    final isAdmin = user?.isAdmin == true;
    final isCreator = task.createdByStaffId == user?.staffId ||
        task.assignedByStaffId == user?.staffId;

    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert, size: 18, color: _inkMuted),
      tooltip: 'Task options',
      color: AppTheme.card(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onSelected: (action) {
        if (action == 'VIEW') context.go('/tasks/${task.id}');
        if (action == 'EDIT_DRAFT') _openNewTaskForm(draft: task);
        if (action == 'PROGRESS') _showQuickProgressDialog(task);
        if (action == 'LOG_HOURS') _showLogHoursDialog(task);
        if (action == 'DELETE') _confirmDeleteTask(task);
      },
      itemBuilder: (context) => [
        if (task.status == 'DRAFT')
          const PopupMenuItem(
            value: 'EDIT_DRAFT',
            child: Row(
              children: [
                Icon(LucideIcons.save, size: 15, color: AppTheme.primary),
                SizedBox(width: 8),
                Text('Edit & Publish Draft'),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'VIEW',
          child: Row(
            children: [
              Icon(LucideIcons.eye, size: 15, color: _inkSecondary),
              SizedBox(width: 8),
              Text('View Details'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'PROGRESS',
          child: Row(
            children: [
              Icon(LucideIcons.activity, size: 15, color: AppTheme.primary),
              SizedBox(width: 8),
              Text('Update Progress'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'LOG_HOURS',
          child: Row(
            children: [
              Icon(LucideIcons.clock, size: 15, color: AppTheme.info),
              SizedBox(width: 8),
              Text('Log Work Hours'),
            ],
          ),
        ),
        if (isAdmin || isCreator) ...[
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'DELETE',
            child: Row(
              children: [
                Icon(LucideIcons.trash2, size: 15, color: Color(0xFFDC2626)),
                SizedBox(width: 8),
                Text('Delete Task', style: TextStyle(color: Color(0xFFDC2626))),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _showQuickProgressDialog(TaskItem task) {
    var newProgress = task.progress.toDouble();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: _bgCard,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text('Update Progress: ${task.taskNumber}',
              style: TextStyle(
                  color: _inkPrimary, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${newProgress.round()}%',
                style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary),
              ),
              const SizedBox(height: 12),
              Slider(
                value: newProgress,
                min: 0,
                max: 100,
                divisions: 20,
                activeColor: AppTheme.primary,
                onChanged: (val) => setDialogState(() => newProgress = val),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [0, 25, 50, 75, 100].map((preset) {
                  return InkWell(
                    onTap: () =>
                        setDialogState(() => newProgress = preset.toDouble()),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: newProgress.round() == preset
                            ? AppTheme.primary
                            : AppTheme.card(context),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$preset%',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: newProgress.round() == preset
                              ? Colors.white
                              : _inkSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final rounded = newProgress.round();
                Navigator.pop(ctx);
                try {
                  await ref
                      .read(tasksRepositoryProvider)
                      .updateTaskProgress(task.id, rounded);
                  ref.invalidate(allTasksProvider(null));
                  ref.invalidate(myTasksProvider);
                  ref.invalidate(taskStatsProvider);
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(
                          content: Text('Progress set to $rounded%'),
                          backgroundColor: AppTheme.success),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    messenger.showSnackBar(SnackBar(
                        content: Text('Failed: $e'),
                        backgroundColor: AppTheme.error));
                  }
                }
              },
              child: const Text('Save Progress'),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogHoursDialog(TaskItem task) {
    final hoursController = TextEditingController(text: '1.0');
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _bgCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Log Work Hours (${task.taskNumber})',
            style: TextStyle(
                color: _inkPrimary, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current: ${task.actualHours} hrs logged (Est: ${task.estimatedHours} hrs)',
              style: TextStyle(fontSize: 13, color: _inkSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: hoursController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: _inkPrimary),
              decoration:
                  const InputDecoration(labelText: 'Hours spent (e.g. 2.5) *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 2,
              style: TextStyle(color: _inkPrimary),
              decoration: const InputDecoration(
                labelText: 'Activity notes (optional)',
                hintText: 'e.g. Completed wiring and panel load tests',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final h = double.tryParse(hoursController.text.trim());
              if (h == null || h <= 0) {
                messenger.showSnackBar(const SnackBar(
                    content: Text('Please enter valid positive hours')));
                return;
              }
              final notes = notesController.text.trim();
              Navigator.pop(ctx);
              try {
                await ref
                    .read(tasksRepositoryProvider)
                    .logWorkHours(task.id, h, notes: notes);
                ref.invalidate(allTasksProvider(null));
                ref.invalidate(myTasksProvider);
                ref.invalidate(taskStatsProvider);
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                        content: Text('Logged $h hours successfully'),
                        backgroundColor: AppTheme.success),
                  );
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(SnackBar(
                      content: Text('Failed: $e'),
                      backgroundColor: AppTheme.error));
                }
              }
            },
            child: const Text('Log Hours'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTask(TaskItem task) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _bgCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            const Icon(LucideIcons.trash2, color: Color(0xFFDC2626), size: 20),
            const SizedBox(width: 8),
            Text('Delete ${task.taskNumber}?',
                style: TextStyle(color: _inkPrimary)),
          ],
        ),
        content: Text(
          'Permanently delete task "${task.title}"? Comments and activity history will also be removed.',
          style: TextStyle(color: _inkSecondary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(ctx);
              try {
                await ref.read(tasksRepositoryProvider).deleteTask(task.id);
                ref.invalidate(allTasksProvider(null));
                ref.invalidate(myTasksProvider);
                ref.invalidate(taskStatsProvider);
                if (mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                        content: Text('Task deleted successfully'),
                        backgroundColor: AppTheme.success),
                  );
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(SnackBar(
                      content: Text('Failed: $e'),
                      backgroundColor: AppTheme.error));
                }
              }
            },
            child: const Text('Delete Task'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateStatus(String taskId, String status,
      {String? notes}) async {
    try {
      await ref
          .read(tasksRepositoryProvider)
          .updateTaskStatus(taskId, status, notes: notes);
      ref.invalidate(allTasksProvider(null));
      ref.invalidate(myTasksProvider);
      ref.invalidate(myWorkSummaryProvider);
      ref.invalidate(taskStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Task moved to ${status.replaceAll('_', ' ')}'),
              backgroundColor: AppTheme.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to update status: $e'),
              backgroundColor: AppTheme.error),
        );
      }
    }
  }

  // ─── 8. FORMATTING & BADGES ───────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: AppTheme.borderSubtle(context), shape: BoxShape.circle),
            child: Icon(LucideIcons.clipboardCheck,
                size: 42, color: _inkMuted),
          ),
          const SizedBox(height: 14),
          Text('No matching tasks found',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _inkPrimary)),
          const SizedBox(height: 6),
          Text(
              'Adjust search or filters, or create a new industrial task.',
              style: TextStyle(fontSize: 13.5, color: _inkMuted)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(LucideIcons.refreshCw, size: 15),
            label: const Text('Reset Filters'),
            onPressed: _resetAllFilters,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color = _inkSecondary;
    if (status == 'DRAFT') color = const Color(0xFF64748B);
    if (status == 'IN_PROGRESS') color = AppTheme.primary;
    if (status == 'PENDING') color = AppTheme.warning;
    if (status == 'REVIEW') color = AppTheme.info;
    if (status == 'COMPLETED') color = AppTheme.success;
    if (status == 'RETURNED') color = const Color(0xFFDC2626);
    if (status == 'ACCEPTED') color = AppTheme.info;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
            color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFFDC2626);
      case 'HIGH':
        return AppTheme.primary;
      case 'MEDIUM':
        return AppTheme.info;
      default:
        return _inkMuted;
    }
  }

  bool _isTaskOverdue(TaskItem task) {
    if (task.status == 'COMPLETED' ||
        task.status == 'CANCELLED' ||
        task.status == 'DRAFT' ||
        task.dueDate == null) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due =
        DateTime(task.dueDate!.year, task.dueDate!.month, task.dueDate!.day);
    return due.isBefore(today);
  }

  String _formatDueDate(DateTime date) {
    final now = DateTime.now();
    final dueDay = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (dueDay == today) return 'Today';
    if (dueDay == today.add(const Duration(days: 1))) return 'Tomorrow';
    if (dueDay == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('dd MMM yyyy').format(date);
  }

  String _scopeLabel(TaskScopeFilter scope, {bool isAdmin = false}) {
    switch (scope) {
      case TaskScopeFilter.all:
        return isAdmin ? 'All Employees' : 'All My Scope';
      case TaskScopeFilter.myTasks:
        return 'Received';
      case TaskScopeFilter.assignedByMe:
        return 'Sent by Me';
      case TaskScopeFilter.blocker:
        return 'Blocker (Me)';
      case TaskScopeFilter.overdue:
        return 'Overdue Only';
    }
  }

  String _dateFilterLabel(TaskDateFilter f) {
    switch (f) {
      case TaskDateFilter.all:
        return 'All Dates';
      case TaskDateFilter.today:
        return 'Due Today';
      case TaskDateFilter.next7Days:
        return 'Next 7 Days';
      case TaskDateFilter.thisMonth:
        return 'This Month';
      case TaskDateFilter.custom:
        return 'Custom Range';
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'ALL':
        return 'All Statuses';
      case 'DRAFT':
        return 'Draft';
      case 'CREATED':
        return 'Open';
      case 'ASSIGNED':
        return 'Assigned';
      case 'ACCEPTED':
        return 'Accepted';
      case 'IN_PROGRESS':
        return 'In Progress';
      case 'PENDING':
        return 'Paused';
      case 'REVIEW':
        return 'In Review';
      case 'RETURNED':
        return 'Returned';
      case 'COMPLETED':
        return 'Completed';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  String _getSortLabel(TaskSortBy sort) {
    switch (sort) {
      case TaskSortBy.dueDate:
        return 'Due Date';
      case TaskSortBy.priority:
        return 'Priority';
      case TaskSortBy.progress:
        return 'Progress';
      case TaskSortBy.newest:
        return 'Newest';
    }
  }

  String _titleCase(String value) {
    if (value.isEmpty) return value;
    final lower = value.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }
}

class _TableColHeader extends StatelessWidget {
  final String title;
  final bool alignRight;

  const _TableColHeader(this.title, {this.alignRight = false});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: Color(0xFF64748B),
      ),
    );
  }
}
