import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/projects/data/projects_repository.dart';
import 'package:saark_erp_mobile/features/admin/data/admin_repository.dart';
import 'package:saark_erp_mobile/features/my_work/data/my_work_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/widgets/my_daily_work_view.dart';

enum TaskViewMode { list, kanban, dailyWork }
enum TaskScopeFilter { all, myTasks, assignedByMe, overdue }
enum TaskSortBy { dueDate, priority, progress, newest }

class TasksListPage extends ConsumerStatefulWidget {
  final String? initialView;
  final String? initialDate;

  const TasksListPage({super.key, this.initialView, this.initialDate});

  @override
  ConsumerState<TasksListPage> createState() => _TasksListPageState();
}

class _TasksListPageState extends ConsumerState<TasksListPage> {
  TaskViewMode _viewMode = TaskViewMode.list;
  TaskScopeFilter _scopeFilter = TaskScopeFilter.all;
  String _selectedStatus = 'ALL';
  String _selectedPriority = 'ALL';
  TaskSortBy _sortBy = TaskSortBy.dueDate;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialView == 'daily') {
      _viewMode = TaskViewMode.dailyWork;
    } else if (widget.initialView == 'kanban') {
      _viewMode = TaskViewMode.kanban;
    }
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void didUpdateWidget(covariant TasksListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialView == 'daily' && oldWidget.initialView != 'daily') {
      setState(() => _viewMode = TaskViewMode.dailyWork);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final allTasksAsync = ref.watch(allTasksProvider(null));
    final isCompactScreen = MediaQuery.of(context).size.width < 780;

    final listToggle = _buildViewToggleButton(
      icon: Icons.view_agenda_outlined,
      label: 'List',
      isSelected: _viewMode == TaskViewMode.list,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.list),
    );
    final kanbanToggle = _buildViewToggleButton(
      icon: Icons.view_kanban_outlined,
      label: 'Kanban',
      isSelected: _viewMode == TaskViewMode.kanban,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.kanban),
    );
    final dailyWorkToggle = _buildViewToggleButton(
      icon: Icons.today_rounded,
      label: 'My Daily Work',
      isSelected: _viewMode == TaskViewMode.dailyWork,
      compact: isCompactScreen,
      onTap: () => setState(() => _viewMode = TaskViewMode.dailyWork),
    );

    final viewModeSwitcher = Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: isCompactScreen ? MainAxisSize.max : MainAxisSize.min,
        children: isCompactScreen
            ? [
                Expanded(child: listToggle),
                Expanded(child: kanbanToggle),
                Expanded(flex: 2, child: dailyWorkToggle),
              ]
            : [listToggle, kanbanToggle, dailyWorkToggle],
      ),
    );

    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.darkSurface,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: isCompactScreen ? 12 : 20,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.task_alt, color: AppTheme.primary, size: 20),
            ),
            SizedBox(width: isCompactScreen ? 8 : 10),
            Flexible(
              child: Text(
                'Task Manager',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isCompactScreen ? 17 : 20,
                  fontWeight: FontWeight.bold,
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
                  decoration: const BoxDecoration(
                    color: AppTheme.darkSurface,
                    border: Border(bottom: BorderSide(color: AppTheme.darkBorder)),
                  ),
                  child: viewModeSwitcher,
                ),
              )
            : null,
        actions: [
          if (!isCompactScreen) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: viewModeSwitcher,
            ),
            const SizedBox(width: 8),
          ],
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: _viewMode == TaskViewMode.dailyWork
                ? 'Refresh daily work'
                : 'Refresh tasks',
            onPressed: () {
              if (_viewMode == TaskViewMode.dailyWork) {
                ref.read(dailyWorkRefreshProvider.notifier).state++;
              } else {
                ref.invalidate(allTasksProvider(null));
                ref.invalidate(myTasksProvider);
                ref.invalidate(taskStatsProvider);
              }
            },
          ),
          if (user != null)
            Padding(
              padding: EdgeInsets.only(right: isCompactScreen ? 10.0 : 12.0),
              child: ElevatedButton.icon(
                icon: Icon(Icons.add, size: isCompactScreen ? 16 : 18),
                label: Text(
                  'New Task',
                  style: TextStyle(
                    fontSize: isCompactScreen ? 13 : 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompactScreen ? 10 : 16,
                    vertical: isCompactScreen ? 8 : 10,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _showCreateTaskDialog(context),
              ),
            ),
        ],
      ),
      body: _viewMode == TaskViewMode.dailyWork
          ? MyDailyWorkView(initialDateMode: widget.initialDate)
          : allTasksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text('Error loading tasks: $e', style: const TextStyle(color: Colors.red)),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. KPI Analytics Summary Bar
              _buildKpiMetricsBar(stats),

              // 2. Search & Filter Bar
              _buildFilterAndSearchBar(allTasks.length, filteredTasks.length),

              // 3. Main View: List or Kanban
              Expanded(
                child: _viewMode == TaskViewMode.list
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: compact ? 16 : 18, color: isSelected ? Colors.white : Colors.white70),
              SizedBox(width: compact ? 4 : 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 12.5 : 13.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── 1. KPI SUMMARY METRICS ─────────────────────────────────────────────

  Map<String, dynamic> _computeTaskStats(List<TaskItem> tasks, String? staffId) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final total = tasks.length;
    final completed = tasks.where((t) => t.status == 'COMPLETED').length;
    final inProgress = tasks
        .where((t) => ['IN_PROGRESS', 'PENDING', 'ACCEPTED'].contains(t.status))
        .length;
    final inReview = tasks.where((t) => ['REVIEW', 'RETURNED'].contains(t.status)).length;
    final overdue = tasks.where((t) {
      if (t.status == 'COMPLETED' || t.status == 'CANCELLED' || t.dueDate == null) {
        return false;
      }
      final due = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
      return due.isBefore(today);
    }).length;

    final completionRate = total > 0 ? ((completed / total) * 100).round() : 0;

    return {
      'total': total,
      'inProgress': inProgress,
      'inReview': inReview,
      'completed': completed,
      'overdue': overdue,
      'completionRate': completionRate,
    };
  }

  Widget _buildKpiMetricsBar(Map<String, dynamic> stats) {
    final overdueCount = stats['overdue'] as int? ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: AppTheme.darkSurface,
        border: Border(bottom: BorderSide(color: AppTheme.darkBorder)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final cards = [
            _buildMetricCard(
              title: 'Total',
              value: stats['total'].toString(),
              icon: Icons.all_inbox_rounded,
              color: Colors.blue,
              isActive: _scopeFilter == TaskScopeFilter.all && _selectedStatus == 'ALL',
              onTap: () => setState(() {
                _scopeFilter = TaskScopeFilter.all;
                _selectedStatus = 'ALL';
              }),
            ),
            _buildMetricCard(
              title: 'In Progress',
              value: stats['inProgress'].toString(),
              icon: Icons.trending_up_rounded,
              color: AppTheme.primary,
              isActive: _selectedStatus == 'IN_PROGRESS',
              onTap: () => setState(() => _selectedStatus = 'IN_PROGRESS'),
            ),
            _buildMetricCard(
              title: 'In Review',
              value: stats['inReview'].toString(),
              icon: Icons.assignment_late_outlined,
              color: AppTheme.warning,
              isActive: _selectedStatus == 'REVIEW',
              onTap: () => setState(() => _selectedStatus = 'REVIEW'),
            ),
            _buildMetricCard(
              title: 'Completed',
              value: stats['completed'].toString(),
              icon: Icons.task_alt,
              color: AppTheme.success,
              isActive: _selectedStatus == 'COMPLETED',
              onTap: () => setState(() => _selectedStatus = 'COMPLETED'),
            ),
            _buildMetricCard(
              title: 'Overdue',
              value: overdueCount.toString(),
              icon: Icons.warning_amber_rounded,
              color: overdueCount > 0 ? Colors.redAccent : Colors.teal,
              isAlert: overdueCount > 0,
              isActive: _scopeFilter == TaskScopeFilter.overdue,
              onTap: () => setState(() => _scopeFilter = TaskScopeFilter.overdue),
            ),
          ];

          if (isWide) {
            return Row(
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: cards[i]),
                ],
              ],
            );
          } else {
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
          }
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
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minWidth: 155),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isActive
              ? color.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? color : (isAlert ? color.withValues(alpha: 0.5) : AppTheme.darkBorder),
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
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
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: isAlert ? Colors.redAccent : Colors.white,
                    ),
                  ),
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: isActive ? color : Colors.white70,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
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

  // ─── 2. SEARCH & FILTER TOOLBAR ──────────────────────────────────────────

  String _scopeLabel(TaskScopeFilter scope) {
    switch (scope) {
      case TaskScopeFilter.all:
        return 'All Tasks';
      case TaskScopeFilter.myTasks:
        return 'My Tasks';
      case TaskScopeFilter.assignedByMe:
        return 'Assigned by Me';
      case TaskScopeFilter.overdue:
        return 'Overdue';
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'ALL':
        return 'All Statuses';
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

  String _titleCase(String value) {
    if (value.isEmpty) return value;
    final lower = value.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  Widget _buildFilterPill({
    required String label,
    IconData? icon,
    bool isHighlighted = false,
    Color? highlightColor,
  }) {
    final accent = highlightColor ?? AppTheme.primary;
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isHighlighted
            ? accent.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isHighlighted ? accent : AppTheme.darkBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: isHighlighted ? accent : Colors.white70),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? accent : Colors.white,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.arrow_drop_down, size: 18, color: isHighlighted ? accent : Colors.white70),
        ],
      ),
    );
  }

  Widget _buildFilterAndSearchBar(int totalCount, int filteredCount) {
    final searchField = SizedBox(
      height: 42,
      child: TextField(
        controller: _searchController,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search tasks...',
          hintStyle: const TextStyle(fontSize: 14, color: Colors.white54),
          prefixIcon: const Icon(Icons.search, size: 20, color: Colors.white60),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 14),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.05),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppTheme.darkBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppTheme.darkBorder),
          ),
        ),
      ),
    );

    final filterPills = <Widget>[
      PopupMenuButton<TaskScopeFilter>(
        initialValue: _scopeFilter,
        tooltip: 'Scope',
        onSelected: (val) => setState(() => _scopeFilter = val),
        color: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        itemBuilder: (context) => [
          const PopupMenuItem(value: TaskScopeFilter.all, child: Text('All Tasks', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: TaskScopeFilter.myTasks, child: Text('My Tasks', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: TaskScopeFilter.assignedByMe, child: Text('Assigned by Me', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: TaskScopeFilter.overdue, child: Text('Overdue', style: TextStyle(fontSize: 14))),
        ],
        child: _buildFilterPill(
          label: _scopeLabel(_scopeFilter),
          icon: Icons.filter_list,
          isHighlighted: _scopeFilter != TaskScopeFilter.all,
          highlightColor: _scopeFilter == TaskScopeFilter.overdue ? Colors.redAccent : AppTheme.primary,
        ),
      ),
      PopupMenuButton<String>(
        initialValue: _selectedStatus,
        tooltip: 'Status',
        onSelected: (val) => setState(() => _selectedStatus = val),
        color: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        itemBuilder: (context) => ['ALL', 'CREATED', 'ASSIGNED', 'IN_PROGRESS', 'REVIEW', 'COMPLETED']
            .map((s) => PopupMenuItem(
                  value: s,
                  child: Text(_statusLabel(s), style: const TextStyle(fontSize: 14)),
                ))
            .toList(),
        child: _buildFilterPill(
          label: _statusLabel(_selectedStatus),
          isHighlighted: _selectedStatus != 'ALL',
        ),
      ),
      PopupMenuButton<String>(
        initialValue: _selectedPriority,
        tooltip: 'Priority',
        onSelected: (val) => setState(() => _selectedPriority = val),
        color: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'ALL', child: Text('All Priorities', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: 'CRITICAL', child: Text('Critical', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: 'HIGH', child: Text('High', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: 'MEDIUM', child: Text('Medium', style: TextStyle(fontSize: 14))),
          const PopupMenuItem(value: 'LOW', child: Text('Low', style: TextStyle(fontSize: 14))),
        ],
        child: _buildFilterPill(
          label: _selectedPriority == 'ALL' ? 'Priority' : _titleCase(_selectedPriority),
          isHighlighted: _selectedPriority != 'ALL',
          highlightColor: _getPriorityColor(_selectedPriority),
        ),
      ),
      PopupMenuButton<TaskSortBy>(
        initialValue: _sortBy,
        tooltip: 'Sort',
        onSelected: (sort) => setState(() => _sortBy = sort),
        color: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        itemBuilder: (context) => const [
          PopupMenuItem(value: TaskSortBy.dueDate, child: Text('Due Date', style: TextStyle(fontSize: 14))),
          PopupMenuItem(value: TaskSortBy.priority, child: Text('Priority', style: TextStyle(fontSize: 14))),
          PopupMenuItem(value: TaskSortBy.progress, child: Text('Progress', style: TextStyle(fontSize: 14))),
          PopupMenuItem(value: TaskSortBy.newest, child: Text('Newest', style: TextStyle(fontSize: 14))),
        ],
        child: _buildFilterPill(
          label: _getSortLabel(_sortBy),
          icon: Icons.sort,
        ),
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: AppTheme.darkSurface,
        border: Border(bottom: BorderSide(color: AppTheme.darkBorder)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 820) {
            return Row(
              children: [
                Expanded(child: searchField),
                for (final pill in filterPills) ...[
                  const SizedBox(width: 8),
                  pill,
                ],
              ],
            );
          }
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(width: constraints.maxWidth, child: searchField),
              ...filterPills,
            ],
          );
        },
      ),
    );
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

  // ─── 3. FILTER & SORT LOGIC ──────────────────────────────────────────────

  List<TaskItem> _filterAndSortTasks(List<TaskItem> tasks, AuthUser? user) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final staffId = user?.staffId;

    var list = tasks.where((t) {
      // Scope Filter
      if (_scopeFilter == TaskScopeFilter.myTasks && t.assigneeStaffId != staffId) {
        return false;
      }
      if (_scopeFilter == TaskScopeFilter.assignedByMe &&
          t.assignedByStaffId != staffId &&
          t.createdByStaffId != staffId) {
        return false;
      }
      if (_scopeFilter == TaskScopeFilter.overdue) {
        if (t.status == 'COMPLETED' || t.status == 'CANCELLED' || t.dueDate == null) {
          return false;
        }
        final due = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
        if (!due.isBefore(today)) return false;
      }

      // Status Filter
      if (_selectedStatus != 'ALL' && t.status != _selectedStatus) {
        return false;
      }

      // Priority Filter
      if (_selectedPriority != 'ALL' && t.priority != _selectedPriority) {
        return false;
      }

      // Search Query
      if (_searchQuery.isNotEmpty) {
        final title = t.title.toLowerCase();
        final code = t.taskNumber.toLowerCase();
        final project = (t.projectName ?? '').toLowerCase();
        final assignee = (t.assigneeName ?? '').toLowerCase();
        if (!title.contains(_searchQuery) &&
            !code.contains(_searchQuery) &&
            !project.contains(_searchQuery) &&
            !assignee.contains(_searchQuery)) {
          return false;
        }
      }

      return true;
    }).toList();

    // Sorting
    list.sort((a, b) {
      switch (_sortBy) {
        case TaskSortBy.dueDate:
          if (a.dueDate == null && b.dueDate == null) return 0;
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return a.dueDate!.compareTo(b.dueDate!);

        case TaskSortBy.priority:
          return _priorityWeight(b.priority).compareTo(_priorityWeight(a.priority));

        case TaskSortBy.progress:
          return b.progress.compareTo(a.progress);

        case TaskSortBy.newest:
          return b.createdAt.compareTo(a.createdAt);
      }
    });

    return list;
  }

  int _priorityWeight(String p) {
    switch (p.toUpperCase()) {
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

  // ─── 4. LIST VIEW ────────────────────────────────────────────────────────

  Widget _buildListView(List<TaskItem> tasks, AuthUser? user) {
    if (tasks.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index];
        return _buildModernTaskCard(task, user);
      },
    );
  }

  // ─── 5. KANBAN BOARD VIEW ────────────────────────────────────────────────

  Widget _buildKanbanView(List<TaskItem> tasks, AuthUser? user) {
    final todoTasks = tasks
        .where((t) => ['CREATED', 'ASSIGNED', 'ACCEPTED'].contains(t.status))
        .toList();
    final inProgressTasks = tasks
        .where((t) => ['IN_PROGRESS', 'PENDING'].contains(t.status))
        .toList();
    final reviewTasks = tasks
        .where((t) => ['REVIEW', 'RETURNED'].contains(t.status))
        .toList();
    final completedTasks = tasks.where((t) => t.status == 'COMPLETED').toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth > 1200)
            ? (constraints.maxWidth - 50) / 4
            : (constraints.maxWidth < 400
                ? (constraints.maxWidth - 36).clamp(260.0, 320.0)
                : 320.0);
        final listMaxHeight = (constraints.maxHeight - 84).clamp(120.0, 600.0);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildKanbanColumn(
                title: 'To Do',
                subtitle: 'Assigned / Backlog',
                color: Colors.blueGrey,
                icon: Icons.checklist_rtl_rounded,
                tasks: todoTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
              const SizedBox(width: 12),
              _buildKanbanColumn(
                title: 'In Progress',
                subtitle: 'Active Execution',
                color: AppTheme.primary,
                icon: Icons.play_circle_fill_rounded,
                tasks: inProgressTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
              const SizedBox(width: 12),
              _buildKanbanColumn(
                title: 'Under Review',
                subtitle: 'Awaiting Sign-off',
                color: AppTheme.warning,
                icon: Icons.assignment_late_rounded,
                tasks: reviewTasks,
                user: user,
                width: columnWidth,
                listMaxHeight: listMaxHeight,
              ),
              const SizedBox(width: 12),
              _buildKanbanColumn(
                title: 'Completed',
                subtitle: 'Approved & Delivered',
                color: AppTheme.success,
                icon: Icons.task_alt_rounded,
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
    required String subtitle,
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
        color: AppTheme.darkSurface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Column Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
              border: Border(bottom: BorderSide(color: color.withValues(alpha: 0.25))),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${tasks.length}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Cards list
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: listMaxHeight),
            child: tasks.isEmpty
                ? Container(
                    height: listMaxHeight < 120 ? listMaxHeight : 120,
                    alignment: Alignment.center,
                    child: Text(
                      'No tasks in $title',
                      style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: tasks.length,
                    itemBuilder: (context, i) => _buildKanbanCard(tasks[i], user),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildKanbanCard(TaskItem task, AuthUser? user) {
    final isOverdue = _isTaskOverdue(task);
    final priorityColor = _getPriorityColor(task.priority);

    return Card(
      color: AppTheme.darkSurface,
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(
          color: isOverdue ? Colors.redAccent.withValues(alpha: 0.7) : AppTheme.darkBorder,
          width: isOverdue ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => context.go('/tasks/${task.id}'),
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header tag: Task code + Priority + Context Action Menu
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
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            task.taskNumber,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(color: priorityColor, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  _titleCase(task.priority),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: priorityColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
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

              // Title
              Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3),
              ),

              if (task.projectName != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.blue.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.folder_outlined, size: 12, color: Colors.blueAccent),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          task.projectName!,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.blueAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),

              // Progress Mini Bar
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: task.progress.clamp(0, 100) / 100.0,
                        backgroundColor: Colors.white10,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          task.progress == 100 ? AppTheme.success : AppTheme.primary,
                        ),
                        minHeight: 5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${task.progress}%',
                    style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Footer: Assignee & Due Date
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.25),
                    child: Text(
                      task.assigneeName?.isNotEmpty == true ? task.assigneeName![0] : '?',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      task.assigneeName ?? 'Unassigned',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Colors.white),
                    ),
                  ),
                  if (task.dueDate != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOverdue ? Colors.red.withValues(alpha: 0.2) : Colors.white10,
                        borderRadius: BorderRadius.circular(4),
                        border: isOverdue ? Border.all(color: Colors.redAccent, width: 0.8) : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOverdue ? Icons.warning_amber_rounded : Icons.schedule,
                            size: 13,
                            color: isOverdue ? Colors.redAccent : Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatDueDate(task.dueDate!),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isOverdue ? FontWeight.bold : FontWeight.w500,
                              color: isOverdue ? Colors.redAccent : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── 6. MODERN TASK CARD (LIST VIEW) ─────────────────────────────────────

  Widget _buildModernTaskCard(TaskItem task, AuthUser? user) {
    final priorityColor = _getPriorityColor(task.priority);
    final isOverdue = _isTaskOverdue(task);

    final isAssignee = user?.staffId != null && task.assigneeStaffId == user!.staffId;
    final canWorkTask = isAssignee ||
        (task.assignmentScope == 'TEAM' && task.assigneeStaffId == null) ||
        task.assignmentScope == 'DEPARTMENT';
    final isTaskAssigner = task.isTaskAssigner ||
        task.assignedByStaffId == user?.staffId ||
        task.createdByStaffId == user?.staffId;
    final canManage = user?.isProjectManager == true ||
        user?.isAdmin == true ||
        isTaskAssigner ||
        task.teamRole == 'LEADER' ||
        task.assignmentScope == 'DEPARTMENT';

    return Card(
      color: AppTheme.darkSurface,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isOverdue ? Colors.redAccent.withValues(alpha: 0.5) : AppTheme.darkBorder,
          width: isOverdue ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => context.go('/tasks/${task.id}'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Code, Priority, Status Pill, Menu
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
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            task.taskNumber,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(color: priorityColor, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _titleCase(task.priority),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: priorityColor,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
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

              // Title
              Text(
                task.title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.3),
              ),

              if (task.description?.isNotEmpty == true) ...[
                const SizedBox(height: 5),
                Text(
                  task.description!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
              ],

              const SizedBox(height: 10),

              // Compact Meta Row
              Wrap(
                spacing: 14,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_outline, size: 16, color: AppTheme.primary),
                      const SizedBox(width: 5),
                      Text(
                        task.assigneeName ?? 'Unassigned',
                        style: const TextStyle(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  if (task.projectName != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.folder_outlined, size: 15, color: Colors.blueAccent),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              task.projectName!,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: Colors.blueAccent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (task.dueDate != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOverdue ? Colors.red.withValues(alpha: 0.16) : Colors.white10,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOverdue ? Icons.alarm_on : Icons.calendar_today_outlined,
                            size: 14,
                            color: isOverdue ? Colors.redAccent : Colors.white70,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatDueDate(task.dueDate!),
                            style: TextStyle(
                              fontSize: 13,
                              color: isOverdue ? Colors.redAccent : Colors.white70,
                              fontWeight: isOverdue ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              // Inline Progress + Actions Row (stacks cleanly on narrow mobile viewports)
              LayoutBuilder(
                builder: (ctx, cardConstraints) {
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
                                backgroundColor: Colors.white10,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  task.progress == 100 ? AppTheme.success : AppTheme.primary,
                                ),
                                minHeight: 7,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${task.progress}%',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  final hoursBtn = TextButton.icon(
                    onPressed: () => _showLogHoursDialog(task),
                    icon: const Icon(Icons.timer_outlined, size: 16),
                    label: Text(
                      '${task.actualHours}/${task.estimatedHours}h',
                      style: const TextStyle(fontSize: 13),
                    ),
                  );

                  final actionWrap = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      if (canWorkTask && task.status == 'ASSIGNED')
                        ElevatedButton(
                          onPressed: () => _updateStatus(task.id, 'ACCEPTED'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                          child: const Text('Accept', style: TextStyle(fontSize: 13.5)),
                        ),
                      if (canWorkTask && task.status == 'ACCEPTED')
                        ElevatedButton(
                          onPressed: () => _updateStatus(task.id, 'IN_PROGRESS'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                          child: const Text('Start', style: TextStyle(fontSize: 13.5)),
                        ),
                      if (canWorkTask &&
                          (task.status == 'IN_PROGRESS' ||
                              task.status == 'PENDING' ||
                              task.status == 'RETURNED')) ...[
                        OutlinedButton(
                          onPressed: () => _updateStatus(
                            task.id,
                            task.status == 'IN_PROGRESS' ? 'PENDING' : 'IN_PROGRESS',
                          ),
                          child: Text(
                            task.status == 'IN_PROGRESS' ? 'Pause' : 'Resume',
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => _updateStatus(
                            task.id,
                            'REVIEW',
                            notes: 'Submitted for review',
                          ),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.warning),
                          child: const Text('Submit', style: TextStyle(fontSize: 13.5)),
                        ),
                      ],
                      if (canManage && task.status == 'REVIEW') ...[
                        OutlinedButton(
                          onPressed: () => _updateStatus(task.id, 'RETURNED',
                              notes: 'Returned for revisions'),
                          child: const Text('Return', style: TextStyle(fontSize: 13.5)),
                        ),
                        ElevatedButton(
                          onPressed: () =>
                              _updateStatus(task.id, 'COMPLETED', notes: 'Approved & completed'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success),
                          child: const Text('Complete', style: TextStyle(fontSize: 13.5)),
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
                          children: [
                            hoursBtn,
                            actionWrap,
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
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
    );
  }

  Widget _buildQuickActionMenu(TaskItem task, AuthUser? user) {
    final isAdmin = user?.isAdmin == true;
    final isCreator = task.createdByStaffId == user?.staffId || task.assignedByStaffId == user?.staffId;

    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, size: 18, color: Colors.grey),
      tooltip: 'Task options',
      color: AppTheme.darkSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onSelected: (action) {
        if (action == 'VIEW') context.go('/tasks/${task.id}');
        if (action == 'PROGRESS') _showQuickProgressDialog(task);
        if (action == 'LOG_HOURS') _showLogHoursDialog(task);
        if (action == 'DELETE') _confirmDeleteTask(task);
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'VIEW',
          child: Row(
            children: [
              Icon(Icons.open_in_new, size: 16, color: Colors.white70),
              SizedBox(width: 8),
              Text('View Details'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'PROGRESS',
          child: Row(
            children: [
              Icon(Icons.tune, size: 16, color: AppTheme.primary),
              SizedBox(width: 8),
              Text('Update Progress'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'LOG_HOURS',
          child: Row(
            children: [
              Icon(Icons.timer_outlined, size: 16, color: Colors.teal),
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
                Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                SizedBox(width: 8),
                Text('Delete Task', style: TextStyle(color: Colors.redAccent)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ─── 7. MODALS & INTERACTIVE OPERATIONS ──────────────────────────────────

  void _showQuickProgressDialog(TaskItem task) {
    var newProgress = task.progress.toDouble();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.darkSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text('Update Progress: ${task.taskNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${newProgress.round()}%',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 14),
              Slider(
                value: newProgress,
                min: 0,
                max: 100,
                divisions: 20,
                activeColor: AppTheme.primary,
                label: '${newProgress.round()}%',
                onChanged: (val) => setDialogState(() => newProgress = val),
              ),
              const SizedBox(height: 8),
              // Preset buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [0, 25, 50, 75, 100].map((preset) {
                  return InkWell(
                    onTap: () => setDialogState(() => newProgress = preset.toDouble()),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: newProgress.round() == preset
                            ? AppTheme.primary
                            : Colors.white10,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$preset%',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: newProgress.round() == preset ? Colors.white : Colors.white70,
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
              child: const Text('Cancel'),
            ),
            ElevatedButton(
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
                        content: Text('✅ Progress set to $rounded%'),
                        backgroundColor: AppTheme.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
                    );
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
        backgroundColor: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Log Work Hours (${task.taskNumber})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current: ${task.actualHours} hrs logged (Est: ${task.estimatedHours} hrs)',
              style: const TextStyle(fontSize: 13.5, color: Colors.white70),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: hoursController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Hours spent (e.g. 2.5) *',
                prefixIcon: Icon(Icons.timer),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Activity notes (optional)',
                hintText: 'e.g. Completed wiring and panel load tests',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final h = double.tryParse(hoursController.text.trim());
              if (h == null || h <= 0) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Please enter valid positive hours')),
                );
                return;
              }
              final notes = notesController.text.trim();
              Navigator.pop(ctx);
              try {
                await ref.read(tasksRepositoryProvider).logWorkHours(
                      task.id,
                      h,
                      notes: notes,
                    );
                ref.invalidate(allTasksProvider(null));
                ref.invalidate(myTasksProvider);
                ref.invalidate(taskStatsProvider);
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('✅ Logged $h hours successfully!'),
                      backgroundColor: AppTheme.success,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
                  );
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
        backgroundColor: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text('Delete ${task.taskNumber}?'),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete task "${task.title}"? All associated comments and activity logs will also be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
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
                      content: Text('✅ Task deleted successfully'),
                      backgroundColor: AppTheme.success,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Delete Task'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateStatus(String taskId, String status, {String? notes}) async {
    try {
      await ref.read(tasksRepositoryProvider).updateTaskStatus(taskId, status, notes: notes);
      ref.invalidate(allTasksProvider(null));
      ref.invalidate(myTasksProvider);
      ref.invalidate(myWorkSummaryProvider);
      ref.invalidate(taskStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Task moved to ${status.replaceAll('_', ' ')}'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ─── 8. CREATE TASK MODAL (PRESERVED TEAMS & DEPARTMENTS LOGIC) ──────────

  void _showCreateTaskDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const _CreateTaskModalDialog(),
    );
  }

  // ─── 9. HELPERS & FORMATTING ─────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.task_alt, size: 54, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          const Text(
            'No matching tasks found',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 6),
          const Text(
            'Try adjusting your search query, scope, or status filters.',
            style: TextStyle(fontSize: 14, color: Colors.white70),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.filter_alt_off),
            label: const Text('Reset Filters'),
            onPressed: () {
              setState(() {
                _searchController.clear();
                _scopeFilter = TaskScopeFilter.all;
                _selectedStatus = 'ALL';
                _selectedPriority = 'ALL';
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color = Colors.grey;
    if (status == 'IN_PROGRESS') color = AppTheme.primary;
    if (status == 'PENDING') color = AppTheme.warning;
    if (status == 'REVIEW') color = AppTheme.warning;
    if (status == 'COMPLETED') color = AppTheme.success;
    if (status == 'RETURNED') color = Colors.redAccent;
    if (status == 'ACCEPTED') color = Colors.teal;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toUpperCase()) {
      case 'CRITICAL':
        return Colors.redAccent;
      case 'HIGH':
        return Colors.orangeAccent;
      case 'MEDIUM':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  bool _isTaskOverdue(TaskItem task) {
    if (task.status == 'COMPLETED' || task.status == 'CANCELLED' || task.dueDate == null) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(task.dueDate!.year, task.dueDate!.month, task.dueDate!.day);
    return due.isBefore(today);
  }

  String _formatDueDate(DateTime date) {
    final now = DateTime.now();
    final dueDay = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (dueDay == today) return 'Today';
    if (dueDay == today.add(const Duration(days: 1))) return 'Tomorrow';
    if (dueDay == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }
}

// ─── 10. VALIDATED CREATE TASK MODAL (CLEAR FORM, ISSUER & WORKFORCE SCOPE) ──

class _CreateTaskModalDialog extends ConsumerStatefulWidget {
  const _CreateTaskModalDialog();

  @override
  ConsumerState<_CreateTaskModalDialog> createState() => _CreateTaskModalDialogState();
}

class _CreateTaskModalDialogState extends ConsumerState<_CreateTaskModalDialog> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _estHoursController = TextEditingController(text: '4.0');

  String _priority = 'MEDIUM';
  DateTime? _dueDate = DateTime.now().add(const Duration(days: 3));

  String? _selectedAssigneeStaffId;
  String? _selectedProjectId;
  String? _selectedMilestoneId;
  String? _selectedDepartmentId;
  String? _selectedTeamId;

  bool _isLoadingOptions = true;
  bool _isSubmitting = false;

  Map<String, dynamic>? _currentUserStaff;
  List<Map<String, dynamic>> _staffList = [];
  List<Map<String, dynamic>> _projectsList = [];
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _teams = [];

  @override
  void initState() {
    super.initState();
    _loadMetadata();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _estHoursController.dispose();
    super.dispose();
  }

  Future<void> _loadMetadata() async {
    setState(() => _isLoadingOptions = true);
    try {
      final opts = await ref.read(tasksRepositoryProvider).getFormOptions();
      if (opts.isNotEmpty) {
        _currentUserStaff = opts['currentUser'] is Map ? Map<String, dynamic>.from(opts['currentUser'] as Map) : null;
        _staffList = (opts['staffList'] as List? ?? []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        _projectsList = (opts['projects'] as List? ?? []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        _departments = (opts['departments'] as List? ?? []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        _teams = (opts['teams'] as List? ?? []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      } else {
        final user = ref.read(currentUserProvider);
        _staffList = await ref.read(tasksRepositoryProvider).getAssignableStaff();
        if (user?.canCreate('TASKS') == true) {
          final p = await ref.read(projectsRepositoryProvider).getProjects();
          _projectsList = p.map((e) => {
            'id': e.id,
            'name': e.name,
            'projectNumber': e.projectNumber,
            'milestones': [],
          }).toList();
          _departments = await ref.read(adminRepositoryProvider).getOrganizationStructure();
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingOptions = false);
  }

  void _resetForm() {
    setState(() {
      _formKey.currentState?.reset();
      _titleController.clear();
      _descController.clear();
      _estHoursController.text = '4.0';
      _priority = 'MEDIUM';
      _selectedAssigneeStaffId = null;
      _selectedProjectId = null;
      _selectedMilestoneId = null;
      _selectedDepartmentId = null;
      _selectedTeamId = null;
      _dueDate = DateTime.now().add(const Duration(days: 3));
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.refresh_rounded, color: Colors.amberAccent, size: 18),
            SizedBox(width: 8),
            Text('Form cleared — all fields reset to clean state'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  List<Map<String, dynamic>> _getAvailableMilestones() {
    if (_selectedProjectId == null) return [];
    for (final p in _projectsList) {
      if (p['id']?.toString() == _selectedProjectId) {
        final ms = p['milestones'];
        if (ms is List) {
          return ms.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        }
      }
    }
    return [];
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toUpperCase()) {
      case 'CRITICAL':
        return Colors.redAccent;
      case 'HIGH':
        return Colors.orangeAccent;
      case 'MEDIUM':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final dueDay = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (dueDay == today) return 'Today';
    if (dueDay == today.add(const Duration(days: 1))) return 'Tomorrow';
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _submitTask() async {
    if (!_formKey.currentState!.validate()) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
      return;
    }

    final title = _titleController.text.trim();
    final description = _descController.text.trim();
    final estH = double.tryParse(_estHoursController.text.trim()) ?? 4.0;

    setState(() => _isSubmitting = true);
    try {
      final payload = <String, dynamic>{
        'title': title,
        if (description.isNotEmpty) 'description': description,
        'priority': _priority,
        'estimatedHours': estH,
        if (_selectedProjectId != null) 'projectId': _selectedProjectId,
        if (_selectedMilestoneId != null) 'milestoneId': _selectedMilestoneId,
        if (_selectedDepartmentId != null) 'departmentId': _selectedDepartmentId,
        if (_selectedTeamId != null) 'teamId': _selectedTeamId,
        if (_selectedAssigneeStaffId != null) 'assigneeStaffId': _selectedAssigneeStaffId,
        if (_dueDate != null)
          'dueDate': DateTime.utc(_dueDate!.year, _dueDate!.month, _dueDate!.day).toIso8601String(),
      };

      await ref.read(tasksRepositoryProvider).createTask(payload);

      ref.invalidate(allTasksProvider(null));
      ref.invalidate(myTasksProvider);
      ref.invalidate(taskStatsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('Task created successfully!'),
              ],
            ),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create task: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrowDialog = screenWidth < 520;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isNarrowDialog ? 10 : 16,
        vertical: isNarrowDialog ? 12 : 18,
      ),
      child: Container(
        width: 900,
        constraints: BoxConstraints(
          maxWidth: 920,
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: BoxDecoration(
          color: AppTheme.darkSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.darkBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.65),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildModalHeader(),
            Expanded(
              child: _isLoadingOptions
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text('Loading verified system users...', style: TextStyle(color: Colors.white70, fontSize: 14)),
                        ],
                      ),
                    )
                  : Scrollbar(
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(20),
                        child: Form(
                          key: _formKey,
                          child: LayoutBuilder(
                            builder: (ctx, constraints) {
                              final isWide = constraints.maxWidth >= 660;
                              if (isWide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 6,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          _buildTitleField(),
                                          const SizedBox(height: 14),
                                          _buildDescriptionField(),
                                          const SizedBox(height: 14),
                                          _buildPrioritySelector(),
                                          const SizedBox(height: 14),
                                          _buildProjectMilestoneCard(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      flex: 5,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          _buildAssignedByLoggedInCard(),
                                          const SizedBox(height: 12),
                                          _buildAssignedToCard(),
                                          const SizedBox(height: 12),
                                          _buildDueDateCard(),
                                          const SizedBox(height: 12),
                                          _buildEstimatedEffortCard(),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildTitleField(),
                                  const SizedBox(height: 12),
                                  _buildDescriptionField(),
                                  const SizedBox(height: 12),
                                  _buildPrioritySelector(),
                                  const SizedBox(height: 12),
                                  _buildProjectMilestoneCard(),
                                  const SizedBox(height: 12),
                                  _buildAssignedByLoggedInCard(),
                                  const SizedBox(height: 12),
                                  _buildAssignedToCard(),
                                  const SizedBox(height: 12),
                                  _buildDueDateCard(),
                                  const SizedBox(height: 12),
                                  _buildEstimatedEffortCard(),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
            ),
            _buildModalFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildModalHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
      decoration: const BoxDecoration(
        color: Color(0xFF14171D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
        border: Border(bottom: BorderSide(color: AppTheme.darkBorder)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.add_task_rounded, color: AppTheme.primary, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'New Task',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 22, color: Colors.white70),
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Close',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          ),
        ],
      ),
    );
  }

  Widget _buildModalFooter() {
    final isNarrowFooter = MediaQuery.of(context).size.width < 520;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isNarrowFooter ? 12 : 20,
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF14171D),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
        border: Border(top: BorderSide(color: AppTheme.darkBorder)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: _resetForm,
              icon: const Icon(Icons.refresh_rounded, size: 17, color: Colors.amberAccent),
              label: const Text(
                'Clear Form',
                style: TextStyle(fontSize: 13.5, color: Colors.amberAccent, fontWeight: FontWeight.w600),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrowFooter ? 14 : 18,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Cancel', style: TextStyle(fontSize: 14)),
                ),
                ElevatedButton.icon(
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(
                    _isSubmitting ? 'Creating...' : 'Create Task',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrowFooter ? 14 : 20,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _isSubmitting ? null : _submitTask,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text('Task Title', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
            Text(' *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.redAccent)),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _titleController,
          autofocus: false,
          style: const TextStyle(fontSize: 14.5, color: Colors.white, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: 'e.g. Review weekly project status or prepare report',
            hintStyle: const TextStyle(fontSize: 13.5, color: Colors.white38),
            prefixIcon: const Icon(Icons.title_rounded, size: 20, color: AppTheme.primary),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.04),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.primary, width: 1.5)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.redAccent, width: 1)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.redAccent, width: 1.5)),
          ),
          validator: (val) {
            final text = val?.trim() ?? '';
            if (text.isEmpty) return 'Task title is required';
            if (text.length < 3) return 'Task title must be at least 3 characters';
            if (text.length > 150) return 'Task title cannot exceed 150 characters';
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDescriptionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Description / Notes', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _descController,
          maxLines: 3,
          style: const TextStyle(fontSize: 14, color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Add instructions, notes, or checklist details...',
            hintStyle: const TextStyle(fontSize: 13, color: Colors.white38),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(bottom: 32),
              child: Icon(Icons.notes_rounded, size: 20, color: Colors.white60),
            ),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.04),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.primary, width: 1.5)),
          ),
          validator: (val) {
            if (val != null && val.trim().length > 3000) {
              return 'Description cannot exceed 3000 characters';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildPrioritySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text('Priority Level', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
            Text(' *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.redAccent)),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'].map((p) {
            final isSelected = _priority == p;
            final color = _getPriorityColor(p);
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                child: InkWell(
                  onTap: () => setState(() => _priority = p),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    decoration: BoxDecoration(
                      color: isSelected ? color.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isSelected ? color : Colors.white12,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: isSelected ? color : Colors.grey, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            p,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? color : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildProjectMilestoneCard() {
    final availableMilestones = _getAvailableMilestones();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.folder_open_rounded, size: 16, color: Colors.blueAccent),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Project & Milestone (Optional)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            initialValue: _selectedProjectId,
            isExpanded: true,
            style: const TextStyle(fontSize: 13.5, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Select Project (Optional)',
              hintStyle: const TextStyle(fontSize: 13, color: Colors.white38),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('None (Stand-alone task)', style: TextStyle(fontSize: 13.5)),
              ),
              ..._projectsList.map((p) => DropdownMenuItem<String?>(
                    value: p['id']?.toString(),
                    child: Text('${p['projectNumber'] ?? ''} · ${p['name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                  )),
            ],
            onChanged: (val) {
              setState(() {
                _selectedProjectId = val;
                _selectedMilestoneId = null;
              });
            },
          ),
          if (_selectedProjectId != null && availableMilestones.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: _selectedMilestoneId,
              isExpanded: true,
              style: const TextStyle(fontSize: 13.5, color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Select Milestone (Optional)',
                hintStyle: const TextStyle(fontSize: 13, color: Colors.white38),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.04),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white12)),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('None', style: TextStyle(fontSize: 13.5)),
                ),
                ...availableMilestones.map((m) => DropdownMenuItem<String?>(
                      value: m['id']?.toString(),
                      child: Text('${m['title']} (${m['status'] ?? 'PENDING'})', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                    )),
              ],
              onChanged: (val) => setState(() => _selectedMilestoneId = val),
            ),
          ],
        ],
      ),
    );
  }

  /// Read-only identity banner confirming Assigned By defaults strictly to logged-in user.
  Widget _buildAssignedByLoggedInCard() {
    final user = ref.watch(currentUserProvider);
    final issuerName = _currentUserStaff?['fullName']?.toString() ?? user?.fullName ?? 'Logged-in User';
    final username = _currentUserStaff?['username']?.toString() ?? user?.username ?? '';
    final empCode = _currentUserStaff?['employeeId']?.toString() ?? user?.employeeId ?? '';
    final subParts = [
      if (username.isNotEmpty) '@$username',
      if (empCode.isNotEmpty) empCode,
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.darkBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.darkBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppTheme.success.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.verified_user_outlined, size: 16, color: AppTheme.success),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Assigned By (Logged-in User)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.darkTextMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  subParts.isEmpty ? issuerName : '$issuerName (${subParts.join(' • ')})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppTheme.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppTheme.success.withValues(alpha: 0.35)),
            ),
            child: const Text(
              'DEFAULT',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.success),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignedToCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.darkBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_add_alt_1_outlined, size: 16, color: AppTheme.primary),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Assign To (Verified System Users)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primary),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${_staffList.length} active',
                style: const TextStyle(fontSize: 11.5, color: AppTheme.darkTextMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            key: ValueKey('assignee-$_selectedAssigneeStaffId'),
            initialValue: _selectedAssigneeStaffId,
            isExpanded: true,
            dropdownColor: AppTheme.darkSurface,
            style: const TextStyle(fontSize: 13.5, color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Select System User',
              labelStyle: const TextStyle(fontSize: 13, color: AppTheme.darkTextSecondary),
              prefixIcon: const Icon(Icons.person_outline, size: 18),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              filled: true,
              fillColor: AppTheme.darkSurface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppTheme.darkBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppTheme.darkBorder)),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Unassigned (Open Queue)', style: TextStyle(fontSize: 13.5)),
              ),
              ..._staffList.map((s) {
                final dept = s['department'] is Map ? s['department']['name'] : null;
                final uname = (s['username'] ?? '').toString();
                final meta = [
                  if (uname.isNotEmpty) '@$uname',
                  if (dept != null && dept.toString().isNotEmpty) dept.toString(),
                ].join(' • ');
                final label = meta.isEmpty ? '${s['fullName']}' : '${s['fullName']} ($meta)';
                return DropdownMenuItem<String?>(
                  value: s['id']?.toString(),
                  child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                );
              }),
            ],
            onChanged: (val) {
              setState(() {
                _selectedAssigneeStaffId = val;
                if (val != null && _selectedDepartmentId == null) {
                  for (final s in _staffList) {
                    if (s['id']?.toString() == val && s['departmentId'] != null) {
                      final deptId = s['departmentId'].toString();
                      if (_departments.any((d) => d['id']?.toString() == deptId)) {
                        _selectedDepartmentId = deptId;
                      }
                      break;
                    }
                  }
                }
              });
            },
          ),
          if (_departments.isNotEmpty || _teams.isNotEmpty) ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (ctx, assignConstraints) {
                final deptField = _departments.isNotEmpty
                    ? DropdownButtonFormField<String?>(
                        key: ValueKey('dept-$_selectedDepartmentId'),
                        initialValue: _selectedDepartmentId,
                        isExpanded: true,
                        dropdownColor: AppTheme.darkSurface,
                        style: const TextStyle(fontSize: 13, color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Department',
                          labelStyle: const TextStyle(fontSize: 12.5, color: AppTheme.darkTextSecondary),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          filled: true,
                          fillColor: AppTheme.darkSurface,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppTheme.darkBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppTheme.darkBorder)),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('None', style: TextStyle(fontSize: 13)),
                          ),
                          ..._departments.map((d) => DropdownMenuItem<String?>(
                                value: d['id']?.toString(),
                                child: Text('${d['name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                              )),
                        ],
                        onChanged: (val) => setState(() => _selectedDepartmentId = val),
                      )
                    : null;

                final teamField = _teams.isNotEmpty
                    ? DropdownButtonFormField<String?>(
                        key: ValueKey('team-$_selectedTeamId'),
                        initialValue: _selectedTeamId,
                        isExpanded: true,
                        dropdownColor: AppTheme.darkSurface,
                        style: const TextStyle(fontSize: 13, color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Team',
                          labelStyle: const TextStyle(fontSize: 12.5, color: AppTheme.darkTextSecondary),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          filled: true,
                          fillColor: AppTheme.darkSurface,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppTheme.darkBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppTheme.darkBorder)),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('None', style: TextStyle(fontSize: 13)),
                          ),
                          ..._teams.map((t) => DropdownMenuItem<String?>(
                                value: t['id']?.toString(),
                                child: Text('${t['name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                              )),
                        ],
                        onChanged: (val) => setState(() => _selectedTeamId = val),
                      )
                    : null;

                if (assignConstraints.maxWidth < 360 || (deptField != null && teamField != null && assignConstraints.maxWidth < 380)) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (deptField != null) deptField,
                      if (deptField != null && teamField != null) const SizedBox(height: 8),
                      if (teamField != null) teamField,
                    ],
                  );
                }

                return Row(
                  children: [
                    if (deptField != null) Expanded(child: deptField),
                    if (deptField != null && teamField != null) const SizedBox(width: 8),
                    if (teamField != null) Expanded(child: teamField),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDueDateCard() {
    final now = DateTime.now();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.calendar_month_outlined, size: 16, color: AppTheme.primary),
                  SizedBox(width: 6),
                  Text('Due Date *', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
              if (_dueDate != null)
                InkWell(
                  onTap: () => setState(() => _dueDate = null),
                  child: const Text('Clear', style: TextStyle(fontSize: 12.5, color: Colors.redAccent)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final selected = await showDatePicker(
                context: context,
                initialDate: _dueDate ?? now,
                firstDate: DateTime(now.year, now.month, now.day),
                lastDate: DateTime(2100),
              );
              if (selected != null) {
                setState(() => _dueDate = selected);
              }
            },
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 17, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    _dueDate == null ? 'Select Due Date' : 'Due: ${_formatDate(_dueDate!)}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: _dueDate != null ? FontWeight.w600 : FontWeight.normal,
                      color: _dueDate != null ? Colors.white : Colors.white60,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildPresetChip('Today', DateTime(now.year, now.month, now.day)),
              _buildPresetChip('Tomorrow', DateTime(now.year, now.month, now.day).add(const Duration(days: 1))),
              _buildPresetChip('+3 Days', DateTime(now.year, now.month, now.day).add(const Duration(days: 3))),
              _buildPresetChip('+1 Wk', DateTime(now.year, now.month, now.day).add(const Duration(days: 7))),
              _buildPresetChip('End of Mo', DateTime(now.year, now.month + 1, 0)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChip(String label, DateTime targetDate) {
    final isSelected = _dueDate != null &&
        _dueDate!.year == targetDate.year &&
        _dueDate!.month == targetDate.month &&
        _dueDate!.day == targetDate.day;
    return InkWell(
      onTap: () => setState(() => _dueDate = targetDate),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: isSelected ? AppTheme.primary : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? AppTheme.primary : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _buildEstimatedEffortCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.hourglass_empty_rounded, size: 16, color: Colors.amberAccent),
              SizedBox(width: 6),
              Text('Estimated Hours *', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 96,
                child: TextFormField(
                  controller: _estHoursController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.amberAccent),
                  decoration: InputDecoration(
                    hintText: '4.0',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Colors.white12)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Colors.white12)),
                  ),
                  validator: (val) {
                    final t = val?.trim() ?? '';
                    if (t.isEmpty) return 'Required';
                    final h = double.tryParse(t);
                    if (h == null || h <= 0) return 'Invalid';
                    if (h > 1000) return '> 1000';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildHourStepChip('+1h', 1.0),
                    _buildHourStepChip('+2h', 2.0),
                    _buildHourStepChip('+4h (½d)', 4.0),
                    _buildHourStepChip('+8h (1d)', 8.0),
                    _buildHourStepChip('+40h (1w)', 40.0),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHourStepChip(String label, double addHours) {
    return InkWell(
      onTap: () {
        final current = double.tryParse(_estHoursController.text.trim()) ?? 0.0;
        final next = (current + addHours).clamp(0.5, 1000.0);
        setState(() {
          _estHoursController.text = next.toStringAsFixed(1);
        });
      },
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white12),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
      ),
    );
  }
}


