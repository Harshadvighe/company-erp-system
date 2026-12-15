import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart';
import 'package:saark_erp_mobile/features/admin/data/admin_repository.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';

const List<String> kIndustrialTaskCategories = [
  'Electrical Panel Design',
  'Panel Manufacturing',
  'Electrical Wiring',
  'PLC / HMI Development',
  'BMS Development',
  'IoT & Automation',
  'Testing & Quality Inspection',
  'Installation & Commissioning',
  'Maintenance & Service',
  'Customer Support',
  'Sales & Marketing',
  'Documentation',
  'Other',
];

const List<String> kIndustrialDepartments = [
  'Development',
  'Production',
  'Testing & Quality',
  'Sales & Marketing',
  'Service',
  'Purchase',
  'Accounts',
  'Administration',
];

class IndustrialNewTaskView extends ConsumerStatefulWidget {
  final TaskItem? initialDraft;
  final VoidCallback onCancel;
  final void Function(TaskItem savedTask, bool wasDraft) onSaved;

  const IndustrialNewTaskView({
    super.key,
    this.initialDraft,
    required this.onCancel,
    required this.onSaved,
  });

  @override
  ConsumerState<IndustrialNewTaskView> createState() =>
      _IndustrialNewTaskViewState();
}

class _IndustrialNewTaskViewState extends ConsumerState<IndustrialNewTaskView> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();

  // Task information
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  // Priority and scheduling
  final _estHoursController = TextEditingController(text: '4.0');

  // Execution and tracking
  final _checklistInputController = TextEditingController();
  final _deliverablesController = TextEditingController();
  final _dependenciesController = TextEditingController();
  final _remarksController = TextEditingController();

  // State
  bool _isLoadingOptions = true;
  bool _isSubmitting = false;
  bool _isUploadingAttachment = false;
  bool _showDragUsersStrip = false;
  String? _validationBanner;

  String _previewTaskNumber = 'TSK-2026-NEW';
  String _taskCategory = kIndustrialTaskCategories.first;
  String _priority = 'MEDIUM';
  String? _selectedAssigneeStaffId;
  String? _selectedDepartmentKey; // Stores DB id when matched, or "name:<Dept>"
  String? _selectedDepartmentName;
  String? _selectedTeamId;

  DateTime? _startDate;
  DateTime? _dueDate;
  DateTime? _expectedCompletionDate;
  final List<Map<String, dynamic>> _checklist = [];
  final List<Map<String, dynamic>> _attachments = [];
  final List<String> _selectedBlockerStaffIds = [];

  // Metadata from backend
  List<Map<String, dynamic>> _staffList = [];
  List<Map<String, dynamic>> _dbDepartments = [];
  List<Map<String, dynamic>> _teams = [];

  // Enterprise dark palette shared by SAARK ERP modules
  static const Color _bgPage = AppTheme.darkBackground;
  static const Color _bgCard = AppTheme.darkSurface;
  static const Color _border = AppTheme.darkBorder;
  static const Color _inkPrimary = AppTheme.darkText;
  static const Color _inkSecondary = AppTheme.darkTextSecondary;
  static const Color _inkMuted = AppTheme.darkTextMuted;
  static const Color _inputFill = AppTheme.darkCard;

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    if (draft != null) {
      _previewTaskNumber = draft.taskNumber;
      _titleController.text = draft.title;
      _descController.text = draft.description ?? '';
      _taskCategory = kIndustrialTaskCategories.contains(draft.taskCategory)
          ? draft.taskCategory!
          : kIndustrialTaskCategories.first;
      _priority = draft.priority;
      _selectedAssigneeStaffId = draft.assigneeStaffId;
      _selectedDepartmentName = draft.departmentName;
      _selectedDepartmentKey = draft.departmentId ??
          (draft.departmentName != null
              ? 'name:${draft.departmentName}'
              : null);
      _selectedTeamId = draft.teamId;
      _startDate = draft.startDate;
      _dueDate = draft.dueDate;
      _expectedCompletionDate = draft.expectedCompletionDate;
      _estHoursController.text = draft.estimatedHours > 0
          ? draft.estimatedHours.toStringAsFixed(1)
          : '4.0';
      _deliverablesController.text = draft.expectedDeliverables ?? '';
      _dependenciesController.text = draft.dependenciesBlockers ?? '';
      _remarksController.text = draft.remarks ?? '';
      _checklist
          .addAll(draft.checklist.map((c) => Map<String, dynamic>.from(c)));
      _attachments
          .addAll(draft.attachments.map((a) => Map<String, dynamic>.from(a)));
      _selectedBlockerStaffIds.addAll(draft.blockerStaffIds);
    } else {
      final today = DateTime.now();
      _startDate = DateTime(today.year, today.month, today.day);
      _dueDate = DateTime(today.year, today.month, today.day)
          .add(const Duration(days: 3));
    }
    _loadMetadata();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _estHoursController.dispose();
    _checklistInputController.dispose();
    _deliverablesController.dispose();
    _dependenciesController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _loadMetadata() async {
    setState(() => _isLoadingOptions = true);
    try {
      final opts = await ref.read(tasksRepositoryProvider).getFormOptions();
      if (opts.isNotEmpty) {
        if (widget.initialDraft == null &&
            opts['previewTaskNumber'] != null &&
            opts['previewTaskNumber'].toString().isNotEmpty) {
          _previewTaskNumber = opts['previewTaskNumber'].toString();
        }
        _staffList = (opts['staffList'] as List? ?? [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _dbDepartments = (opts['departments'] as List? ?? [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _teams = (opts['teams'] as List? ?? [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      } else {
        final user = ref.read(currentUserProvider);
        _staffList =
            await ref.read(tasksRepositoryProvider).getAssignableStaff();
        if (user?.canCreate('TASKS') == true) {
          _dbDepartments = await ref
              .read(adminRepositoryProvider)
              .getOrganizationStructure();
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingOptions = false);
  }

  void _onCategoryChanged(String nextCat) {
    setState(() => _taskCategory = nextCat);
  }

  List<Map<String, dynamic>> _getDepartmentChoices() {
    final seenNames = <String>{};
    final result = <Map<String, dynamic>>[];

    for (final label in kIndustrialDepartments) {
      Map<String, dynamic>? dbMatch;
      for (final d in _dbDepartments) {
        final n = (d['name'] ?? '').toString().trim().toLowerCase();
        if (n == label.toLowerCase() ||
            (label == 'Development' &&
                (n.contains('r&d') ||
                    n.contains('engineering') ||
                    n == 'it')) ||
            (label == 'Testing & Quality' && n.contains('quality'))) {
          dbMatch = d;
          break;
        }
      }
      final key = dbMatch != null ? dbMatch['id'].toString() : 'name:$label';
      seenNames.add(label.toLowerCase());
      if (dbMatch != null) {
        seenNames.add((dbMatch['name'] ?? '').toString().trim().toLowerCase());
      }
      result.add({
        'key': key,
        'id': dbMatch?['id']?.toString(),
        'name': label,
      });
    }

    for (final d in _dbDepartments) {
      final name = (d['name'] ?? '').toString().trim();
      if (name.isEmpty || seenNames.contains(name.toLowerCase())) continue;
      seenNames.add(name.toLowerCase());
      result.add({
        'key': d['id'].toString(),
        'id': d['id'].toString(),
        'name': name,
      });
    }
    return result;
  }

  Map<String, dynamic>? _findStaffById(String? id) {
    if (id == null) return null;
    for (final s in _staffList) {
      if (s['id']?.toString() == id) return s;
    }
    return null;
  }

  String _staffDisplayName(Map<String, dynamic> s) {
    final name = (s['fullName'] ?? '').toString();
    final dept =
        s['department'] is Map ? s['department']['name']?.toString() : null;
    final desig =
        s['designation'] is Map ? s['designation']['name']?.toString() : null;
    final meta = [
      if (desig != null && desig.isNotEmpty) desig,
      if (dept != null && dept.isNotEmpty) dept,
    ].join(' • ');
    return meta.isEmpty ? name : '$name ($meta)';
  }

  String _formatDate(DateTime? d) {
    if (d == null) return 'Select date';
    return DateFormat('dd MMM yyyy').format(d);
  }

  Future<void> _pickAttachment() async {
    pickAndUploadWebFile(
      fieldType: 'TASK_DOC',
      onFilePicked: (fileName, bytes) async {
        if (!mounted) return;
        setState(() => _isUploadingAttachment = true);
        try {
          final uploaded = await ref
              .read(tasksRepositoryProvider)
              .uploadTaskAttachment(fileName, bytes);
          if (mounted) {
            setState(() {
              _attachments.add(uploaded);
            });
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Attachment upload failed: $e'),
                backgroundColor: AppTheme.error,
              ),
            );
          }
        } finally {
          if (mounted) setState(() => _isUploadingAttachment = false);
        }
      },
    );
  }

  Future<void> _showSearchableUserPicker({
    required String title,
    String? currentValue,
    required bool allowClear,
    required void Function(String? selectedId) onSelected,
  }) async {
    final searchCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = _staffList.where((s) {
            if (q.isEmpty) return true;
            final name = (s['fullName'] ?? '').toString().toLowerCase();
            final uname = (s['username'] ?? '').toString().toLowerCase();
            final dept = (s['department'] is Map ? s['department']['name'] : '')
                .toString()
                .toLowerCase();
            final desig =
                (s['designation'] is Map ? s['designation']['name'] : '')
                    .toString()
                    .toLowerCase();
            return name.contains(q) ||
                uname.contains(q) ||
                dept.contains(q) ||
                desig.contains(q);
          }).toList();

          return Dialog(
            backgroundColor: _bgCard,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Container(
              width: 520,
              constraints: const BoxConstraints(maxHeight: 560),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _inkPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.x,
                            size: 18, color: _inkMuted),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    onChanged: (_) => setModalState(() {}),
                    style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
                    decoration: InputDecoration(
                      hintText:
                          'Search by name, username, department, or designation',
                      hintStyle:
                          const TextStyle(color: _inkMuted, fontSize: 13),
                      filled: true,
                      fillColor: _inputFill,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (allowClear)
                    ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      title: const Text(
                        'Unassigned (Open Queue)',
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _inkPrimary),
                      ),
                      trailing: currentValue == null
                          ? const Icon(LucideIcons.check,
                              size: 16, color: AppTheme.primary)
                          : null,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        onSelected(null);
                      },
                    ),
                  const Divider(height: 12, color: _border),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'No verified company employees match your search.',
                              style: TextStyle(fontSize: 13, color: _inkMuted),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, color: _border),
                            itemBuilder: (_, idx) {
                              final s = filtered[idx];
                              final sid = s['id']?.toString();
                              final isSel = sid == currentValue;
                              final dept = s['department'] is Map
                                  ? s['department']['name']?.toString()
                                  : null;
                              final desig = s['designation'] is Map
                                  ? s['designation']['name']?.toString()
                                  : null;
                              final uname = (s['username'] ?? '').toString();
                              return ListTile(
                                dense: true,
                                selected: isSel,
                                selectedTileColor:
                                    AppTheme.primary.withValues(alpha: 0.14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                leading: CircleAvatar(
                                  radius: 17,
                                  backgroundColor:
                                      isSel ? AppTheme.primary : _border,
                                  child: Text(
                                    ((s['fullName'] ?? 'U')
                                                .toString()
                                                .isNotEmpty
                                            ? s['fullName'].toString()[0]
                                            : 'U')
                                        .toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isSel ? Colors.white : _inkPrimary,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  (s['fullName'] ?? '').toString(),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _inkPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    if (uname.isNotEmpty) '@$uname',
                                    if (desig != null && desig.isNotEmpty)
                                      desig,
                                    if (dept != null && dept.isNotEmpty) dept,
                                  ].join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12, color: _inkMuted),
                                ),
                                trailing: isSel
                                    ? const Icon(LucideIcons.check,
                                        size: 17, color: AppTheme.primary)
                                    : null,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  onSelected(sid);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  Future<void> _selectDate({
    required DateTime? current,
    required bool allowPast,
    required void Function(DateTime picked) onPicked,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: allowPast ? DateTime(2020) : today,
      lastDate: DateTime(2100),
    );
    if (selected != null) onPicked(selected);
  }

  void _addChecklistItem() {
    final text = _checklistInputController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _checklist.add({
        'id': 'chk_${DateTime.now().microsecondsSinceEpoch}',
        'title': text,
        'done': false,
      });
      _checklistInputController.clear();
    });
  }

  void _resetForm() {
    setState(() {
      _formKey.currentState?.reset();
      _validationBanner = null;
      _titleController.clear();
      _descController.clear();
      _estHoursController.text = '4.0';
      _checklistInputController.clear();
      _deliverablesController.clear();
      _dependenciesController.clear();
      _remarksController.clear();
      _taskCategory = kIndustrialTaskCategories.first;
      _priority = 'MEDIUM';
      _selectedAssigneeStaffId = null;
      _selectedDepartmentKey = null;
      _selectedDepartmentName = null;
      _selectedTeamId = null;
      final today = DateTime.now();
      _startDate = DateTime(today.year, today.month, today.day);
      _dueDate = DateTime(today.year, today.month, today.day)
          .add(const Duration(days: 3));
      _expectedCompletionDate = null;
      _checklist.clear();
      _attachments.clear();
      _selectedBlockerStaffIds.clear();
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  Future<void> _submit({required bool asDraft}) async {
    if (_isSubmitting) return;
    setState(() => _validationBanner = null);

    if (!_formKey.currentState!.validate()) {
      setState(() => _validationBanner =
          'Please resolve the highlighted mandatory fields before continuing.');
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
      return;
    }

    if (!asDraft && _dueDate == null) {
      setState(() => _validationBanner =
          'Due Date is required to publish an active task. Select a due date or Save as Draft.');
      return;
    }

    if (!asDraft) {
      final assignee = _findStaffById(_selectedAssigneeStaffId);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _bgCard,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: const Text('Confirm Task Creation',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _inkPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _titleController.text.trim(),
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _inkPrimary),
              ),
              const SizedBox(height: 10),
              _confirmRow('Category', _taskCategory),
              _confirmRow(
                  'Assigned To',
                  assignee != null
                      ? _staffDisplayName(assignee)
                      : 'Unassigned (Open Queue)'),
              if (_selectedDepartmentName != null)
                _confirmRow('Department', _selectedDepartmentName!),
              _confirmRow('Priority', _priority),
              _confirmRow('Due Date', _formatDate(_dueDate)),
              _confirmRow(
                  'Est. Hours', '${_estHoursController.text.trim()} hrs'),
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Review'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(widget.initialDraft != null
                  ? 'Publish Task'
                  : 'Confirm & Create'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isSubmitting = true);
    try {
      String? resolvedDeptId;
      if (_selectedDepartmentKey != null &&
          !_selectedDepartmentKey!.startsWith('name:')) {
        resolvedDeptId = _selectedDepartmentKey;
      }

      final payload = <String, dynamic>{
        'title': _titleController.text.trim(),
        if (_descController.text.trim().isNotEmpty)
          'description': _descController.text.trim(),
        'taskCategory': _taskCategory,
        'priority': _priority,
        'estimatedHours':
            double.tryParse(_estHoursController.text.trim()) ?? 4.0,
        if (resolvedDeptId != null) 'departmentId': resolvedDeptId,
        if (_selectedDepartmentName != null)
          'departmentName': _selectedDepartmentName,
        if (_selectedTeamId != null) 'teamId': _selectedTeamId,
        if (_selectedAssigneeStaffId != null)
          'assigneeStaffId': _selectedAssigneeStaffId,
        if (_selectedBlockerStaffIds.isNotEmpty)
          'blockerStaffIds': _selectedBlockerStaffIds,
        if (_startDate != null)
          'startDate':
              DateTime.utc(_startDate!.year, _startDate!.month, _startDate!.day)
                  .toIso8601String(),
        if (_dueDate != null)
          'dueDate':
              DateTime.utc(_dueDate!.year, _dueDate!.month, _dueDate!.day)
                  .toIso8601String(),
        if (_expectedCompletionDate != null)
          'expectedCompletionDate': DateTime.utc(
            _expectedCompletionDate!.year,
            _expectedCompletionDate!.month,
            _expectedCompletionDate!.day,
          ).toIso8601String(),
        'checklist': _checklist,
        if (_deliverablesController.text.trim().isNotEmpty)
          'expectedDeliverables': _deliverablesController.text.trim(),
        if (_dependenciesController.text.trim().isNotEmpty)
          'dependenciesBlockers': _dependenciesController.text.trim(),
        if (_remarksController.text.trim().isNotEmpty)
          'remarks': _remarksController.text.trim(),
        'attachments': _attachments,
        if (asDraft) 'isDraft': true,
        if (!asDraft && widget.initialDraft?.status == 'DRAFT')
          'publishDraft': true,
      };

      final repo = ref.read(tasksRepositoryProvider);
      final TaskItem saved = widget.initialDraft != null
          ? await repo.updateTask(widget.initialDraft!.id, payload)
          : await repo.createTask(payload);

      ref.invalidate(allTasksProvider(null));
      ref.invalidate(myTasksProvider);
      ref.invalidate(taskStatsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: asDraft ? AppTheme.info : AppTheme.success,
            content: Text(
              asDraft
                  ? 'Draft ${saved.taskNumber} saved.'
                  : 'Task ${saved.taskNumber} created and synchronized.',
            ),
          ),
        );
        widget.onSaved(saved, asDraft);
      }
    } catch (e) {
      String msg = 'Failed to save task';
      if (e is DioException) {
        final d = e.response?.data;
        if (d is Map && d['message'] != null) {
          msg = d['message'] is List
              ? (d['message'] as List).join(', ')
              : d['message'].toString();
        }
      }
      if (mounted) {
        setState(() => _validationBanner = msg);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _confirmRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text('$k:',
                style: const TextStyle(
                    fontSize: 12.5,
                    color: _inkMuted,
                    fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontSize: 12.5,
                    color: _inkPrimary,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bgPage,
      child: Column(
        children: [
          _buildSubHeader(),
          if (_validationBanner != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              color: AppTheme.error.withValues(alpha: 0.12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _validationBanner!,
                      style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.error,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x,
                        size: 16, color: AppTheme.error),
                    onPressed: () => setState(() => _validationBanner = null),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _isLoadingOptions
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary))
                : SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1320),
                        child: Form(
                          key: _formKey,
                          child: LayoutBuilder(
                            builder: (ctx, constraints) {
                              final isDesktop = constraints.maxWidth >= 940;
                              final leftColumn = Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildSectionATaskInfo(),
                                  const SizedBox(height: 16),
                                  _buildSectionEExecutionTracking(),
                                ],
                              );
                              final rightColumn = Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildSectionBAssignment(),
                                  const SizedBox(height: 16),
                                  _buildSectionCPriorityScheduling(),
                                ],
                              );

                              if (isDesktop) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 7, child: leftColumn),
                                    const SizedBox(width: 18),
                                    Expanded(flex: 5, child: rightColumn),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  leftColumn,
                                  const SizedBox(height: 16),
                                  rightColumn,
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          _buildActionFooter(),
        ],
      ),
    );
  }

  Widget _buildSubHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: _bgCard,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: LayoutBuilder(
        builder: (ctx, c) {
          final isNarrow = c.maxWidth < 560;
          return Row(
            children: [
              OutlinedButton(
                onPressed: widget.onCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _inkSecondary,
                  side: const BorderSide(color: _border),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(isNarrow ? 'Back' : 'Back to Tasks'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.initialDraft != null
                          ? 'Edit Task Draft • $_previewTaskNumber'
                          : 'Create Industrial Task',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _previewTaskNumber,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const Divider(height: 22, color: _border),
          child,
        ],
      ),
    );
  }

  Widget _fieldLabel(String label, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _inkPrimary),
            ),
          ),
          if (required)
            const Text(' *',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFDC2626))),
        ],
      ),
    );
  }

  InputDecoration _inputDec({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
      filled: true,
      fillColor: _inputFill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _border)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFEF4444)),
      ),
    );
  }

  Widget _buildSectionATaskInfo() {
    return _sectionCard(
      title: 'Task Information',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel('Task Title', required: true),
          TextFormField(
            controller: _titleController,
            style: const TextStyle(
                fontSize: 14, color: _inkPrimary, fontWeight: FontWeight.w500),
            decoration: _inputDec(hint: 'Enter a concise task title'),
            validator: (v) {
              final t = v?.trim() ?? '';
              if (t.isEmpty) return 'Task Title is required';
              if (t.length < 3) return 'Title must be at least 3 characters';
              if (t.length > 150) return 'Title cannot exceed 150 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),
          _fieldLabel('Task Category', required: true),
          DropdownButtonFormField<String>(
            initialValue: _taskCategory,
            isExpanded: true,
            dropdownColor: _bgCard,
            style: const TextStyle(
                fontSize: 13.5,
                color: _inkPrimary,
                fontWeight: FontWeight.w500),
            decoration: _inputDec(hint: 'Select industrial category'),
            items: kIndustrialTaskCategories
                .map((c) => DropdownMenuItem(
                    value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
                .toList(),
            onChanged: (v) {
              if (v != null) _onCategoryChanged(v);
            },
          ),
          const SizedBox(height: 14),
          _fieldLabel('Description / Work Instructions'),
          TextFormField(
            controller: _descController,
            maxLines: 4,
            style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
            decoration: _inputDec(hint: 'Enter work instructions'),
            validator: (v) => (v != null && v.trim().length > 3000)
                ? 'Maximum 3000 characters allowed'
                : null,
          ),
          const SizedBox(height: 14),
          _buildAttachmentZone(),
        ],
      ),
    );
  }

  Widget _buildAttachmentZone() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Attachments (PDF, Excel, Word, Images)'),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: _isUploadingAttachment ? null : _pickAttachment,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.info,
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  backgroundColor: const Color(0xFFEFF6FF),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  _isUploadingAttachment
                      ? 'Uploading...'
                      : 'Attach PDF / Excel / Word / Image',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (_attachments.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _attachments.asMap().entries.map((entry) {
              final idx = entry.key;
              final att = entry.value;
              final name =
                  (att['originalName'] ?? att['fileName'] ?? 'Attachment')
                      .toString();
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _inputFill,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(fontSize: 12, color: _inkPrimary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => setState(() => _attachments.removeAt(idx)),
                      child:
                          const Icon(LucideIcons.x, size: 14, color: _inkMuted),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  void _selectAssigneeStaff(String? sid) {
    setState(() {
      _selectedAssigneeStaffId = sid;
      if (sid != null && _selectedDepartmentKey == null) {
        final st = _findStaffById(sid);
        final dId = st?['departmentId']?.toString();
        final dName = st?['department'] is Map
            ? st!['department']['name']?.toString()
            : null;
        if (dId != null) {
          _selectedDepartmentKey = dId;
          _selectedDepartmentName = dName;
        }
      }
    });
  }

  void _addBlockerStaff(String? sid) {
    if (sid == null || sid.isEmpty) return;
    if (_selectedBlockerStaffIds.contains(sid)) return;
    setState(() => _selectedBlockerStaffIds.add(sid));
  }

  Widget _buildDraggableStaffStrip() {
    if (_staffList.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Drag & drop verified users to Assign To or Blockers:',
          style: TextStyle(fontSize: 11.5, color: _inkMuted),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _staffList.map((s) {
              final sid = s['id']?.toString() ?? '';
              final fullName = (s['fullName'] ?? 'User').toString();
              final chip = Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.darkCardElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.gripVertical,
                        size: 12, color: _inkMuted),
                    const SizedBox(width: 4),
                    Text(
                      fullName,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              );
              return Draggable<String>(
                data: sid,
                feedback: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      fullName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                childWhenDragging: Opacity(opacity: 0.4, child: chip),
                child: chip,
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildSectionBAssignment() {
    final assignee = _findStaffById(_selectedAssigneeStaffId);
    final deptChoices = _getDepartmentChoices();

    return _sectionCard(
      title: 'Assignment Details',
      trailing: TextButton.icon(
        onPressed: () =>
            setState(() => _showDragUsersStrip = !_showDragUsersStrip),
        icon: const Icon(LucideIcons.gripVertical, size: 13),
        label: Text(_showDragUsersStrip ? 'Hide Drag' : 'Drag Assign'),
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.primary,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          minimumSize: const Size(0, 28),
          textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showDragUsersStrip) _buildDraggableStaffStrip(),
          _fieldLabel('Assign To'),
          DragTarget<String>(
            onWillAcceptWithDetails: (details) => details.data.isNotEmpty,
            onAcceptWithDetails: (details) =>
                _selectAssigneeStaff(details.data),
            builder: (ctx, candidateData, _) {
              final hovering = candidateData.isNotEmpty;
              return DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: hovering
                      ? Border.all(color: AppTheme.primary, width: 2)
                      : null,
                ),
                child: _pickerTile(
                  text: hovering
                      ? 'Drop user here to assign task'
                      : (assignee != null
                          ? _staffDisplayName(assignee)
                          : 'Select company employee or leave unassigned'),
                  hasValue: assignee != null || hovering,
                  onTap: () => _showSearchableUserPicker(
                    title: 'Select Company Employee',
                    currentValue: _selectedAssigneeStaffId,
                    allowClear: true,
                    onSelected: _selectAssigneeStaff,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          _fieldLabel('Department'),
          DropdownButtonFormField<String?>(
            key: ValueKey('dept-$_selectedDepartmentKey'),
            initialValue:
                deptChoices.any((d) => d['key'] == _selectedDepartmentKey)
                    ? _selectedDepartmentKey
                    : null,
            isExpanded: true,
            dropdownColor: _bgCard,
            style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
            decoration: _inputDec(hint: 'Select department'),
            items: [
              const DropdownMenuItem<String?>(
                  value: null, child: Text('None / General')),
              ...deptChoices.map((d) => DropdownMenuItem<String?>(
                    value: d['key']?.toString(),
                    child: Text(d['name'].toString(),
                        overflow: TextOverflow.ellipsis),
                  )),
            ],
            onChanged: (val) {
              setState(() {
                _selectedDepartmentKey = val;
                _selectedDepartmentName = val == null
                    ? null
                    : deptChoices
                        .firstWhere((d) => d['key'] == val)['name']
                        ?.toString();
              });
            },
          ),
          if (_teams.isNotEmpty) ...[
            const SizedBox(height: 14),
            _fieldLabel('Operational Team (Optional)'),
            DropdownButtonFormField<String?>(
              key: ValueKey('team-$_selectedTeamId'),
              initialValue:
                  _teams.any((t) => t['id']?.toString() == _selectedTeamId)
                      ? _selectedTeamId
                      : null,
              isExpanded: true,
              dropdownColor: _bgCard,
              style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
              decoration: _inputDec(hint: 'Select operational team'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('No specific team')),
                ..._teams.map((t) => DropdownMenuItem<String?>(
                      value: t['id']?.toString(),
                      child: Text(t['name']?.toString() ?? '',
                          overflow: TextOverflow.ellipsis),
                    )),
              ],
              onChanged: (val) => setState(() => _selectedTeamId = val),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pickerTile({
    required String text,
    required bool hasValue,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: _inputFill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  color: hasValue ? _inkPrimary : _inkMuted,
                  fontWeight: hasValue ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
            const Icon(LucideIcons.chevronDown, size: 16, color: _inkMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCPriorityScheduling() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return _sectionCard(
      title: 'Priority & Scheduling',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel('Priority Level', required: true),
          Row(
            children: ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'].map((p) {
              final isSel = _priority == p;
              final activeColor = p == 'CRITICAL'
                  ? const Color(0xFFDC2626)
                  : p == 'HIGH'
                      ? AppTheme.primary
                      : p == 'MEDIUM'
                          ? AppTheme.info
                          : _inkSecondary;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => setState(() => _priority = p),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 9, horizontal: 4),
                      decoration: BoxDecoration(
                        color: isSel
                            ? activeColor.withValues(alpha: 0.08)
                            : _inputFill,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: isSel ? activeColor : _border,
                          width: isSel ? 1.5 : 1,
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
                              decoration: BoxDecoration(
                                  color: activeColor, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              p[0] + p.substring(1).toLowerCase(),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight:
                                    isSel ? FontWeight.w700 : FontWeight.w500,
                                color: isSel ? activeColor : _inkSecondary,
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
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (_, c) {
              final startBox = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Start Date'),
                  _dateTile(
                    value: _startDate,
                    onTap: () => _selectDate(
                      current: _startDate,
                      allowPast: true,
                      onPicked: (d) => setState(() => _startDate = d),
                    ),
                  ),
                ],
              );
              final dueBox = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Due Date', required: true),
                  _dateTile(
                    value: _dueDate,
                    onTap: () => _selectDate(
                      current: _dueDate,
                      allowPast: false,
                      onPicked: (d) => setState(() => _dueDate = d),
                    ),
                  ),
                ],
              );
              if (c.maxWidth < 360) {
                return Column(
                    children: [startBox, const SizedBox(height: 12), dueBox]);
              }
              return Row(
                children: [
                  Expanded(child: startBox),
                  const SizedBox(width: 10),
                  Expanded(child: dueBox),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _quickDateChip('Today', today),
              _quickDateChip('Tomorrow', today.add(const Duration(days: 1))),
              _quickDateChip('+3 Days', today.add(const Duration(days: 3))),
              _quickDateChip('+1 Week', today.add(const Duration(days: 7))),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (_, c) {
              final hoursBox = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Estimated Working Hours', required: true),
                  TextFormField(
                    controller: _estHoursController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _inkPrimary),
                    decoration: _inputDec(hint: 'Enter estimated hours'),
                    validator: (val) {
                      final t = val?.trim() ?? '';
                      if (t.isEmpty) return 'Hours required';
                      final h = double.tryParse(t);
                      if (h == null || h <= 0 || h > 1000) {
                        return 'Enter 0.5 – 1000 hrs';
                      }
                      return null;
                    },
                  ),
                ],
              );
              final expBox = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Expected Completion'),
                  _dateTile(
                    value: _expectedCompletionDate,
                    onTap: () => _selectDate(
                      current: _expectedCompletionDate ?? _dueDate,
                      allowPast: false,
                      onPicked: (d) =>
                          setState(() => _expectedCompletionDate = d),
                    ),
                  ),
                ],
              );
              if (c.maxWidth < 360) {
                return Column(
                    children: [hoursBox, const SizedBox(height: 12), expBox]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: hoursBox),
                  const SizedBox(width: 10),
                  Expanded(child: expBox),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _dateTile({required DateTime? value, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: _inputFill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _formatDate(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: value != null ? _inkPrimary : _inkMuted,
                  fontWeight: value != null ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickDateChip(String label, DateTime target) {
    final active = _dueDate != null &&
        _dueDate!.year == target.year &&
        _dueDate!.month == target.month &&
        _dueDate!.day == target.day;
    return InkWell(
      onTap: () => setState(() => _dueDate = target),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primary.withValues(alpha: 0.14)
              : AppTheme.darkCardElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? AppTheme.primary : _border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: active ? AppTheme.primary : _inkSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionEExecutionTracking() {
    return _sectionCard(
      title: 'Checklist & Deliverables',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel('Task Checklist'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _checklistInputController,
                  onSubmitted: (_) => _addChecklistItem(),
                  style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
                  decoration: _inputDec(hint: 'Add a checklist item'),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _addChecklistItem,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _inkPrimary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Add'),
              ),
            ],
          ),
          if (_checklist.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: _inputFill,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _checklist.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: _border),
                itemBuilder: (_, idx) {
                  final item = _checklist[idx];
                  final done = item['done'] == true;
                  return ListTile(
                    dense: true,
                    leading: Checkbox(
                      value: done,
                      activeColor: AppTheme.success,
                      onChanged: (v) =>
                          setState(() => item['done'] = v == true),
                    ),
                    title: Text(
                      (item['title'] ?? '').toString(),
                      style: TextStyle(
                        fontSize: 13,
                        color: done ? _inkMuted : _inkPrimary,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(LucideIcons.trash2,
                          size: 15, color: _inkMuted),
                      onPressed: () => setState(() => _checklist.removeAt(idx)),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 14),
          _twoCol(
            left: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('Expected Deliverables'),
                TextFormField(
                  controller: _deliverablesController,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
                  decoration: _inputDec(hint: 'List expected deliverables'),
                ),
              ],
            ),
            right: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('Dependencies / Blockers'),
                TextFormField(
                  controller: _dependenciesController,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
                  decoration: _inputDec(hint: 'List dependencies or blockers'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Blocker Users (Notify tagged user as Blocker)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _inkPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showSearchableUserPicker(
                  title: 'Mark Employee as Task Blocker',
                  currentValue: null,
                  allowClear: false,
                  onSelected: _addBlockerStaff,
                ),
                icon: const Icon(LucideIcons.shieldAlert, size: 14),
                label: const Text('Add Blocker'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFCA5A5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: const Size(0, 30),
                ),
              ),
            ],
          ),
          DragTarget<String>(
            onWillAcceptWithDetails: (details) => details.data.isNotEmpty,
            onAcceptWithDetails: (details) => _addBlockerStaff(details.data),
            builder: (ctx, candidateData, _) {
              final hovering = candidateData.isNotEmpty;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _inputFill,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: hovering ? AppTheme.error : _border,
                    width: hovering ? 1.8 : 1,
                  ),
                ),
                child: _selectedBlockerStaffIds.isEmpty
                    ? Text(
                        hovering
                            ? 'Drop employee here to mark as Blocker'
                            : 'Drag an employee here or click "Add Blocker" to notify them.',
                        style: TextStyle(
                          fontSize: 12,
                          color: hovering ? const Color(0xFFFCA5A5) : _inkMuted,
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _selectedBlockerStaffIds.map((blkId) {
                          final st = _findStaffById(blkId);
                          final name =
                              (st?['fullName'] ?? 'Employee').toString();
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppTheme.error.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: AppTheme.error.withValues(alpha: 0.45)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.shieldAlert,
                                    size: 12.5, color: Color(0xFFFCA5A5)),
                                const SizedBox(width: 5),
                                Text(
                                  '$name (Blocker)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFFCA5A5),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () => setState(() =>
                                      _selectedBlockerStaffIds.remove(blkId)),
                                  child: const Icon(LucideIcons.x,
                                      size: 13, color: Color(0xFFFCA5A5)),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              );
            },
          ),
          const SizedBox(height: 12),
          _fieldLabel('Remarks / Notes'),
          TextFormField(
            controller: _remarksController,
            maxLines: 2,
            style: const TextStyle(fontSize: 13.5, color: _inkPrimary),
            decoration: _inputDec(hint: 'Add handoff remarks'),
          ),
        ],
      ),
    );
  }

  Widget _twoCol({required Widget left, required Widget right}) {
    return LayoutBuilder(
      builder: (_, c) {
        if (c.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 12), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        );
      },
    );
  }

  Widget _buildActionFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: _bgCard,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                TextButton(
                  onPressed: _isSubmitting ? null : _resetForm,
                  child: const Text('Clear Form',
                      style: TextStyle(
                          color: _inkSecondary, fontWeight: FontWeight.w600)),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: _isSubmitting ? null : widget.onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _inkSecondary,
                        side: const BorderSide(color: _border),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Cancel',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                    ),
                    OutlinedButton(
                      onPressed:
                          _isSubmitting ? null : () => _submit(asDraft: true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _inkPrimary,
                        side: const BorderSide(color: Color(0xFF94A3B8)),
                        backgroundColor: _inputFill,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Save as Draft',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                    ),
                    ElevatedButton(
                      onPressed:
                          _isSubmitting ? null : () => _submit(asDraft: false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isSubmitting) ...[
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            _isSubmitting
                                ? 'Saving...'
                                : (widget.initialDraft?.status == 'DRAFT'
                                    ? 'Publish Task'
                                    : 'Create Task'),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
