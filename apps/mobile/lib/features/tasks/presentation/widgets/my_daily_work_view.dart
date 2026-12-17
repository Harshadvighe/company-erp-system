import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';

enum _DateRangePreset { last7Days, today, yesterday, thisMonth, lastMonth, custom }

class MyDailyWorkView extends ConsumerStatefulWidget {
  final String? initialDateMode;
  final DateTime Function()? clock;

  const MyDailyWorkView({
    super.key,
    this.initialDateMode,
    this.clock,
  });

  @override
  ConsumerState<MyDailyWorkView> createState() => _MyDailyWorkViewState();
}

class _MyDailyWorkViewState extends ConsumerState<MyDailyWorkView> {
  static const List<String> _shiftOptions = [
    'General',
    'Day Shift',
    'Night Shift',
  ];
  static const List<String> _categoryOptions = [
    'Operations',
    'Production',
    'Engineering',
    'Quality',
    'Maintenance',
    'Project Site',
    'Administration',
  ];
  static const List<double> _hourOptions = [
    4.0,
    6.0,
    8.0,
    9.0,
    10.0,
    12.0,
  ];

  final TextEditingController _todayWorkController = TextEditingController();
  final TextEditingController _nextDayPlanController = TextEditingController();
  final TextEditingController _blockersController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  bool _reportLoading = false;
  bool _saving = false;
  bool _uploadingMedia = false;
  bool _exportingCsv = false;
  String? _error;

  String _todayDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
  String _yesterdayDate = DateFormat('yyyy-MM-dd')
      .format(DateTime.now().subtract(const Duration(days: 1)));
  String _selectedWorkDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

  String _selectedShift = 'General';
  String _selectedCategory = 'Operations';
  double _selectedHours = 8.0;

  bool _isAlarmWindow = false;
  bool _isAfterSixPm = false;
  int? _minutesUntilCutoff;
  bool _todaySubmitted = false;
  Map<String, dynamic>? _todayLog;
  Map<String, dynamic>? _yesterdayLog;

  List<Map<String, dynamic>> _attachments = [];

  String _reportScope = 'mine';
  bool _canViewAll = false;
  bool _alertOnly = false;
  String _departmentFilter = 'ALL';
  String _statusFilter = 'ALL';
  List<String> _availableDepartments = [];
  _DateRangePreset _datePreset = _DateRangePreset.last7Days;
  DateTime? _customFrom;
  DateTime? _customTo;
  Timer? _searchDebounce;

  Map<String, dynamic> _reportSummary = const {};
  List<Map<String, dynamic>> _reportRows = [];
  final Map<String, Future<Uint8List?>> _mediaBytesCache = {};

  @override
  void initState() {
    super.initState();
    _loadAll(applyInitialDateMode: true);
  }

  @override
  void didUpdateWidget(covariant MyDailyWorkView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDateMode == 'yesterday' &&
        oldWidget.initialDateMode != 'yesterday' &&
        _yesterdayDate.isNotEmpty) {
      setState(() {
        _selectedWorkDate = _yesterdayDate;
        _hydrateFormForSelectedDate();
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _todayWorkController.dispose();
    _nextDayPlanController.dispose();
    _blockersController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _formatDateParam(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  String _formatShortDateLabel(String yyyyMmDd) {
    try {
      return DateFormat('dd MMM').format(DateTime.parse(yyyyMmDd));
    } catch (_) {
      return yyyyMmDd;
    }
  }

  ({String? from, String? to}) _computeFilterDates() {
    final now = (widget.clock ?? DateTime.now)();
    switch (_datePreset) {
      case _DateRangePreset.today:
        return (from: _todayDate, to: _todayDate);
      case _DateRangePreset.yesterday:
        return (from: _yesterdayDate, to: _yesterdayDate);
      case _DateRangePreset.thisMonth:
        final startOfMonth = DateTime(now.year, now.month, 1);
        return (from: _formatDateParam(startOfMonth), to: _todayDate);
      case _DateRangePreset.lastMonth:
        final startPrev = DateTime(now.year, now.month - 1, 1);
        final endPrev = DateTime(now.year, now.month, 0);
        return (
          from: _formatDateParam(startPrev),
          to: _formatDateParam(endPrev),
        );
      case _DateRangePreset.custom:
        final fromStr =
            _customFrom != null ? _formatDateParam(_customFrom!) : null;
        final toStr = _customTo != null ? _formatDateParam(_customTo!) : null;
        return (from: fromStr, to: toStr);
      case _DateRangePreset.last7Days:
        final from = now.subtract(const Duration(days: 6));
        return (from: _formatDateParam(from), to: _todayDate);
    }
  }

  Future<void> _loadAll({bool applyInitialDateMode = false}) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final repo = ref.read(tasksRepositoryProvider);
      final range = _computeFilterDates();
      final results = await Future.wait([
        repo.getDailyWorkStatus(),
        repo.getDailyWorkReport(
          from: range.from,
          to: range.to,
          scope: _reportScope,
          alertOnly: _alertOnly,
          search: _searchController.text,
          department: _departmentFilter,
          statusFilter: _statusFilter,
        ),
      ]);

      final status = results[0];
      final report = results[1];
      if (!mounted) return;

      final todayDate = (status['todayDate'] ?? _todayDate).toString();
      final yesterdayDate =
          (status['yesterdayDate'] ?? _yesterdayDate).toString();

      setState(() {
        _todayDate = todayDate;
        _yesterdayDate = yesterdayDate;
        _isAlarmWindow = status['isAlarmWindow'] == true;
        _isAfterSixPm = status['isAfterSixPm'] == true;
        _minutesUntilCutoff = status['minutesUntilCutoff'] is num
            ? (status['minutesUntilCutoff'] as num).toInt()
            : null;
        _todaySubmitted = status['todaySubmitted'] == true;
        _todayLog = status['todayLog'] is Map
            ? Map<String, dynamic>.from(status['todayLog'] as Map)
            : null;
        _yesterdayLog = status['yesterdayLog'] is Map
            ? Map<String, dynamic>.from(status['yesterdayLog'] as Map)
            : null;

        if (applyInitialDateMode && widget.initialDateMode == 'yesterday') {
          _selectedWorkDate = _yesterdayDate;
        } else if (_selectedWorkDate != _todayDate &&
            _selectedWorkDate != _yesterdayDate) {
          _selectedWorkDate = _todayDate;
        }

        _applyReportData(report);
        _hydrateFormForSelectedDate();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  bool _isCurrentUserAdmin(AuthUser? user) {
    if (user == null) return false;
    final u = user.username.toLowerCase();
    return u == 'saarkadmin' ||
        u == 'admin' ||
        user.roles.any(
          (r) =>
              ['ROLE_ADMIN', 'ADMIN', 'SUPER_ADMIN'].contains(r.toUpperCase()),
        );
  }

  void _applyReportData(Map<String, dynamic> report) {
    final currentUser = ref.read(currentUserProvider);
    _canViewAll =
        report['canViewAll'] == true && _isCurrentUserAdmin(currentUser);
    if (!_canViewAll) {
      _reportScope = 'mine';
    }
    _reportSummary = report['summary'] is Map
        ? Map<String, dynamic>.from(report['summary'] as Map)
        : const {};
    final deptsRaw = report['departments'];
    _availableDepartments = deptsRaw is List
        ? deptsRaw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : [];
    if (_departmentFilter != 'ALL' &&
        !_availableDepartments.contains(_departmentFilter)) {
      _departmentFilter = 'ALL';
    }
    final rowsRaw = report['rows'];
    _reportRows = rowsRaw is List
        ? rowsRaw
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
        : [];
  }

  Future<void> _reloadReportOnly() async {
    if (!mounted) return;
    setState(() => _reportLoading = true);
    try {
      final repo = ref.read(tasksRepositoryProvider);
      final range = _computeFilterDates();
      final report = await repo.getDailyWorkReport(
        from: range.from,
        to: range.to,
        scope: _reportScope,
        alertOnly: _alertOnly,
        search: _searchController.text,
        department: _departmentFilter,
        statusFilter: _statusFilter,
      );
      if (!mounted) return;
      setState(() {
        _applyReportData(report);
        _reportLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _reportLoading = false);
      _showSnack('Failed to load report: $e', isError: true);
    }
  }

  void _hydrateFormForSelectedDate() {
    final activeLog =
        _selectedWorkDate == _yesterdayDate ? _yesterdayLog : _todayLog;
    if (activeLog != null) {
      _todayWorkController.text = (activeLog['todayWork'] ?? '').toString();
      _nextDayPlanController.text = (activeLog['nextDayPlan'] ?? '').toString();
      _blockersController.text = (activeLog['blockers'] ?? '').toString();

      final shift = (activeLog['shiftName'] ?? 'General').toString();
      _selectedShift = _shiftOptions.contains(shift) ? shift : 'General';

      final cat = (activeLog['workCategory'] ?? 'Operations').toString();
      _selectedCategory = _categoryOptions.contains(cat) ? cat : 'Operations';

      final rawHours = activeLog['hoursWorked'];
      final hrs = rawHours is num ? rawHours.toDouble() : 8.0;
      _selectedHours = _hourOptions.contains(hrs) ? hrs : 8.0;

      final rawAttachments = activeLog['attachments'];
      _attachments = rawAttachments is List
          ? rawAttachments
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
          : [];
    } else {
      _todayWorkController.clear();
      _nextDayPlanController.clear();
      _blockersController.clear();
      _selectedShift = 'General';
      _selectedCategory = 'Operations';
      _selectedHours = 8.0;
      _attachments = [];
    }
  }

  Future<Uint8List?> _getMediaBytesFuture(String rawUrl) {
    if (rawUrl.isEmpty) return Future.value(null);
    return _mediaBytesCache.putIfAbsent(rawUrl, () async {
      try {
        return await ref
            .read(tasksRepositoryProvider)
            .fetchDailyWorkMediaBytes(rawUrl);
      } catch (_) {
        return null;
      }
    });
  }

  Future<void> _openAttachment(Map<String, dynamic> item) async {
    final rawUrl = (item['url'] ?? '').toString();
    if (rawUrl.isEmpty) return;
    final mimeType =
        (item['mimeType'] ?? 'application/octet-stream').toString();
    final name =
        (item['originalName'] ?? item['fileName'] ?? 'attachment').toString();
    try {
      final bytes = await _getMediaBytesFuture(rawUrl);
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        _showSnack('Unable to load attachment ($name).', isError: true);
        return;
      }
      openMediaBytes(bytes, mimeType, name);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to open attachment: $e', isError: true);
    }
  }

  Future<void> _pickMedia(String fieldType) async {
    if (_uploadingMedia || _saving) return;
    pickAndUploadWebFile(
      fieldType: fieldType,
      onFilePicked: (fileName, bytes) async {
        if (!mounted) return;
        setState(() => _uploadingMedia = true);
        try {
          final uploaded = await ref
              .read(tasksRepositoryProvider)
              .uploadDailyWorkMedia(fileName, bytes);
          if (!mounted) return;
          setState(() {
            _attachments = [..._attachments, uploaded];
            _uploadingMedia = false;
          });
          _showSnack(
            '${uploaded['mediaType'] == 'VIDEO' ? 'Video' : 'Photo'} attached: $fileName',
          );
        } catch (e) {
          if (!mounted) return;
          setState(() => _uploadingMedia = false);
          _showSnack('Upload failed: $e', isError: true);
        }
      },
    );
  }

  Future<void> _importFromMyTasks() async {
    try {
      final tasks = await ref.read(tasksRepositoryProvider).getMyTasks();
      if (!mounted) return;
      if (tasks.isEmpty) {
        _showSnack('No assigned tasks found to import.');
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: AppTheme.border(context)),
          ),
          title: const Row(
            children: [
              Icon(Icons.playlist_add_check_rounded,
                  color: AppTheme.primary, size: 22),
              SizedBox(width: 8),
              Text(
                'Import from Assigned Tasks',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppTypography.scaleTitleLarge,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            height: 320,
            child: ListView.separated(
              itemCount: tasks.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: AppTheme.border(context)),
              itemBuilder: (_, index) {
                final task = tasks[index];
                final line = '• ${task.taskNumber}: ${task.title}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: AppTypography.scaleBodyMedium,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              '${task.taskNumber} • ${task.status}',
                              style: TextStyle(
                                fontSize: AppTypography.scaleLabelMedium,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final existing = _todayWorkController.text.trim();
                          _todayWorkController.text =
                              existing.isEmpty ? line : '$existing\n$line';
                          Navigator.of(ctx).pop();
                          _showSnack(
                              'Added ${task.taskNumber} to Work Completed.');
                        },
                        child: const Text('Add to Work'),
                      ),
                      TextButton(
                        onPressed: () {
                          final existing = _nextDayPlanController.text.trim();
                          _nextDayPlanController.text =
                              existing.isEmpty ? line : '$existing\n$line';
                          Navigator.of(ctx).pop();
                          _showSnack(
                              'Added ${task.taskNumber} to Next Day Plan.');
                        },
                        child: const Text('To Plan'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to load assigned tasks: $e', isError: true);
    }
  }

  void _carryForwardYesterdayPlan() {
    final prevPlan = (_yesterdayLog?['nextDayPlan'] ?? '').toString().trim();
    if (prevPlan.isEmpty) return;
    final current = _todayWorkController.text.trim();
    setState(() {
      _todayWorkController.text =
          current.isEmpty ? prevPlan : '$current\n$prevPlan';
    });
    _showSnack("Carried yesterday's next-day plan into Today's Work.");
  }

  Future<void> _saveDailyWork() async {
    final todayWork = _todayWorkController.text.trim();
    final nextDayPlan = _nextDayPlanController.text.trim();
    if (todayWork.isEmpty) {
      _showSnack('Please enter work completed for $_selectedWorkDate.',
          isError: true);
      return;
    }
    if (nextDayPlan.isEmpty) {
      _showSnack('Please enter next day plan.', isError: true);
      return;
    }

    final now = (widget.clock ?? DateTime.now)();
    final isFunReelsWindow =
        now.hour == 17 && now.minute >= 55 && now.minute <= 58;
    if (isFunReelsWindow) {
      final proceed = await _showMarathiReelsDialog();
      if (proceed != true || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(tasksRepositoryProvider).submitDailyWork(
            workDate: _selectedWorkDate,
            shiftName: _selectedShift,
            workCategory: _selectedCategory,
            hoursWorked: _selectedHours,
            todayWork: todayWork,
            nextDayPlan: nextDayPlan,
            blockers: _blockersController.text,
            attachments: _attachments,
          );
      if (!mounted) return;
      setState(() => _saving = false);
      _showSnack('Daily work saved for $_selectedWorkDate.');
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSnack('Save failed: $e', isError: true);
    }
  }

  Future<bool?> _showMarathiReelsDialog() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.45)),
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.sentiment_very_satisfied_rounded,
                color: AppTheme.primary,
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'खरं सांगा, आज किती रील्स पाहिल्या? 😄',
              textAlign: TextAlign.center,
              style: GoogleFonts.notoSansDevanagari(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Submit Daily Work'),
          ),
        ],
      ),
    );
  }

  Future<void> _reviewEntry(
      Map<String, dynamic> row, String targetStatus) async {
    final id = (row['id'] ?? '').toString();
    if (id.isEmpty) return;

    String? remarks;
    if (targetStatus == 'FLAGGED') {
      final remarkCtrl = TextEditingController(
        text: (row['supervisorRemarks'] ?? '').toString(),
      );
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: AppTheme.border(context)),
          ),
          title: Text(
            'Flag Entry (${row['employeeName'] ?? ''})',
            style: const TextStyle(
              color: Colors.white,
              fontSize: AppTypography.scaleTitleLarge,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: TextField(
            controller: remarkCtrl,
            maxLines: 3,
            style: const TextStyle(
              color: Colors.white,
              fontSize: AppTypography.scaleBodyMedium,
            ),
            decoration: _inputDecoration(
              hintText:
                  'Enter supervisor inspection remark / corrective action...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppTheme.warning),
              child: const Text('Flag Log'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      remarks = remarkCtrl.text.trim();
    }

    try {
      await ref.read(tasksRepositoryProvider).reviewDailyWork(
            id: id,
            status: targetStatus,
            remarks: remarks,
          );
      if (!mounted) return;
      _showSnack(
        targetStatus == 'APPROVED'
            ? 'Daily work approved.'
            : 'Daily work flagged with remarks.',
      );
      await _reloadReportOnly();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Review action failed: $e', isError: true);
    }
  }

  void _openEntryDetailModal(Map<String, dynamic> row) {
    final attachments = row['attachments'] is List
        ? (row['attachments'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: AppTheme.border(context)),
        ),
        title: Row(
          children: [
            const Icon(Icons.assignment_outlined,
                color: AppTheme.primary, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${row['employeeName'] ?? ''} • ${row['workDate'] ?? ''}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppTypography.scaleTitleLarge,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildMetaTag('Shift: ${row['shiftName'] ?? 'General'}'),
                    _buildMetaTag(
                        'Category: ${row['workCategory'] ?? 'Operations'}'),
                    _buildMetaTag('Hours: ${row['hoursWorked'] ?? 8}h'),
                    _buildMetaTag(
                      'Review: ${row['supervisorStatus'] ?? 'PENDING_REVIEW'}',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildWorkDetailBlock(
                  label: 'Work Completed',
                  value: (row['todayWork'] ?? '-').toString(),
                ),
                const SizedBox(height: 12),
                _buildWorkDetailBlock(
                  label: 'Next Day Plan',
                  value: (row['nextDayPlan'] ?? '-').toString(),
                ),
                if ((row['blockers'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildWorkDetailBlock(
                    label: 'Blockers / Risks',
                    value: (row['blockers'] ?? '').toString(),
                  ),
                ],
                if ((row['supervisorRemarks'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildWorkDetailBlock(
                    label:
                        'Supervisor Remarks (${row['reviewedByName'] ?? 'Reviewer'})',
                    value: (row['supervisorRemarks'] ?? '').toString(),
                  ),
                ],
                if (attachments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Attachments',
                    style: TextStyle(
                      fontSize: AppTypography.scaleLabelMedium,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: attachments.map((att) {
                      final isVideo = att['mediaType'] == 'VIDEO';
                      final rawUrl = (att['url'] ?? '').toString();
                      final name =
                          (att['originalName'] ?? att['fileName'] ?? 'File')
                              .toString();
                      return InkWell(
                        onTap:
                            rawUrl.isEmpty ? null : () => _openAttachment(att),
                        child: Container(
                          width: 140,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppTheme.bg(context),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.border(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 84,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: isVideo
                                    ? const Center(
                                        child: Icon(
                                            Icons.play_circle_outline_rounded,
                                            color: AppTheme.info,
                                            size: 32),
                                      )
                                    : FutureBuilder<Uint8List?>(
                                        future: _getMediaBytesFuture(rawUrl),
                                        builder: (context, snapshot) {
                                          final bytes = snapshot.data;
                                          if (bytes != null &&
                                              bytes.isNotEmpty) {
                                            return ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              child: Image.memory(bytes,
                                                  fit: BoxFit.cover),
                                            );
                                          }
                                          return const Center(
                                            child: Icon(Icons.photo_outlined,
                                                color: AppTheme.primary,
                                                size: 26),
                                          );
                                        },
                                      ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.scaleLabelSmall,
                                  color: AppTheme.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (_canViewAll && (row['id'] ?? '').toString().isNotEmpty) ...[
            TextButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                _reviewEntry(row, 'APPROVED');
              },
              icon: const Icon(Icons.verified_outlined,
                  size: 16, color: AppTheme.success),
              label: const Text('Approve',
                  style: TextStyle(color: AppTheme.success)),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                _reviewEntry(row, 'FLAGGED');
              },
              icon: const Icon(Icons.flag_outlined,
                  size: 16, color: AppTheme.warning),
              label:
                  const Text('Flag', style: TextStyle(color: AppTheme.warning)),
            ),
          ],
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteLog(Map<String, dynamic> row) async {
    final id = (row['id'] ?? '').toString();
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: AppTheme.border(context)),
        ),
        title: const Text(
          'Delete Daily Work Log?',
          style: TextStyle(
            color: Colors.white,
            fontSize: AppTypography.scaleTitleLarge,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Remove daily work entry for ${row['workDate'] ?? ''}?',
          style: TextStyle(
            color: AppTheme.textSecondary(context),
            fontSize: AppTypography.scaleBodyMedium,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await ref.read(tasksRepositoryProvider).deleteDailyWork(id);
      if (!mounted) return;
      _showSnack('Entry deleted.');
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Delete failed: $e', isError: true);
    }
  }

  Future<void> _exportCsv() async {
    if (_exportingCsv) return;
    setState(() => _exportingCsv = true);
    try {
      final range = _computeFilterDates();
      final xlsContent =
          await ref.read(tasksRepositoryProvider).exportDailyWorkExcel(
                from: range.from,
                to: range.to,
                scope: _reportScope,
                alertOnly: _alertOnly,
                search: _searchController.text,
                department: _departmentFilter,
                statusFilter: _statusFilter,
              );
      if (!mounted) return;
      setState(() => _exportingCsv = false);
      if (xlsContent.trim().isEmpty) {
        _showSnack('No daily work data to export.', isError: true);
        return;
      }
      final fromLabel = range.from ?? _todayDate;
      final toLabel = range.to ?? _todayDate;
      final filename = 'saark_daily_work_report_${fromLabel}_to_$toLabel.xls';
      downloadExcelFile(xlsContent, filename);
      _showSnack('Excel report exported: $filename');
    } catch (e) {
      if (!mounted) return;
      setState(() => _exportingCsv = false);
      _showSnack('Excel export failed: $e', isError: true);
    }
  }

  void _printReport() {
    if (_reportRows.isEmpty) {
      _showSnack('No daily work rows to print.', isError: true);
      return;
    }

    const esc = HtmlEscape();
    final rowsHtml = _reportRows.map((r) {
      final rawStatus = (r['status'] ?? '').toString();
      final isHoliday = rawStatus == 'HOLIDAY';
      final isAlert = r['hasAlert'] == true;
      final status = isHoliday
          ? 'Official Holiday (Sunday)'
          : esc.convert(rawStatus);
      final dayName = esc.convert(
        (r['dayName'] ?? '').toString().isNotEmpty
            ? r['dayName'].toString()
            : (isHoliday ? 'Sunday' : ''),
      );
      final badgeColor = isHoliday
          ? '#92400e'
          : isAlert
              ? '#b91c1c'
              : '#047857';
      final rowBg = isHoliday ? 'background:#fef3c7;' : '';
      final workCompleted = isHoliday
          ? 'Official Holiday (Sunday)'
          : esc.convert((r['todayWork'] ?? '-').toString());
      final nextPlan = isHoliday
          ? 'Official Holiday'
          : esc.convert((r['nextDayPlan'] ?? '-').toString());
      return '''
        <tr style="$rowBg">
          <td>${esc.convert((r['workDate'] ?? '').toString())}</td>
          <td>$dayName</td>
          <td>${esc.convert((r['employeeName'] ?? '').toString())}</td>
          <td>${esc.convert((r['shiftName'] ?? '-').toString())} / ${esc.convert((r['workCategory'] ?? '-').toString())} (${r['hoursWorked'] ?? 0}h)</td>
          <td>$workCompleted</td>
          <td>$nextPlan</td>
          <td>${esc.convert((r['blockers'] ?? '-').toString())}</td>
          <td style="color:$badgeColor;font-weight:600;">$status</td>
          <td>${esc.convert((r['supervisorStatus'] ?? '-').toString())}</td>
        </tr>
      ''';
    }).join('');

    final totalSubmitted = _reportSummary['totalSubmitted'] ?? 0;
    final onTimeCount = _reportSummary['onTimeCount'] ?? 0;
    final totalHours = _reportSummary['totalHours'] ?? 0;
    final complianceRate = _reportSummary['complianceRate'] ?? 100;
    final holidayCount = _reportSummary['holidayCount'] ?? 0;
    final alertCount = _reportSummary['alertCount'] ?? 0;

    final html = '''
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8" />
        <style>
          body { font-family: Inter, Arial, sans-serif; color: #111827; padding: 24px; }
          h1 { margin: 0 0 6px; font-size: 20px; }
          .meta { color: #6b7280; font-size: 12px; margin-bottom: 16px; }
          .kpis { display: flex; gap: 14px; margin-bottom: 18px; }
          .kpi { border: 1px solid #e5e7eb; border-radius: 6px; padding: 10px 14px; min-width: 110px; }
          .kpi-label { font-size: 11px; color: #6b7280; text-transform: uppercase; }
          .kpi-val { font-size: 18px; font-weight: 700; margin-top: 2px; }
          table { width: 100%; border-collapse: collapse; font-size: 12px; }
          th, td { border: 1px solid #d1d5db; padding: 8px 10px; text-align: left; vertical-align: top; }
          th { background: #f3f4f6; font-weight: 600; }
        </style>
      </head>
      <body>
        <h1>SAARK ERP INDUSTRIAL - Shift & Daily Work Register</h1>
        <div class="meta">Date: $_todayDate | Scope: ${_reportScope == 'all' ? 'All Employees' : 'My Logs'}</div>
        <div class="kpis">
          <div class="kpi"><div class="kpi-label">Submitted</div><div class="kpi-val">$totalSubmitted</div></div>
          <div class="kpi"><div class="kpi-label">On Time</div><div class="kpi-val">$onTimeCount</div></div>
          <div class="kpi"><div class="kpi-label">Hours</div><div class="kpi-val">${totalHours}h</div></div>
          <div class="kpi"><div class="kpi-label">Compliance</div><div class="kpi-val">$complianceRate%</div></div>
          <div class="kpi"><div class="kpi-label">Holidays (Sun)</div><div class="kpi-val">$holidayCount</div></div>
          <div class="kpi"><div class="kpi-label">Alerts</div><div class="kpi-val">$alertCount</div></div>
        </div>
        <table>
          <thead>
            <tr>
              <th>Date</th>
              <th>Day</th>
              <th>Employee</th>
              <th>Shift / Category</th>
              <th>Work Completed</th>
              <th>Next Day Plan</th>
              <th>Blockers</th>
              <th>Status</th>
              <th>Sign-Off</th>
            </tr>
          </thead>
          <tbody>$rowsHtml</tbody>
        </table>
      </body>
      </html>
    ''';

    openPrintableDocument(html, 'SAARK ERP Industrial Daily Work Register');
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontSize: AppTypography.scaleBodySmall),
        ),
        backgroundColor: isError ? AppTheme.error : AppTheme.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickCustomDateRange() async {
    final now = (widget.clock ?? DateTime.now)();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 7)),
      initialDateRange: _customFrom != null && _customTo != null
          ? DateTimeRange(start: _customFrom!, end: _customTo!)
          : DateTimeRange(
              start: now.subtract(const Duration(days: 6)),
              end: now,
            ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    setState(() {
      _datePreset = _DateRangePreset.custom;
      _customFrom = picked.start;
      _customTo = picked.end;
    });
    await _reloadReportOnly();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    if (currentUser == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border(context)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded,
                    color: AppTheme.primary, size: 32),
                SizedBox(height: 12),
                Text(
                  'Sign in required',
                  style: TextStyle(
                    color: AppTheme.textPrimary(context),
                    fontSize: AppTypography.scaleTitleLarge,
                    fontWeight: AppTypography.semiBold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Sign in to your SAARK ERP account to access Daily Work updates and reports.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary(context),
                    fontSize: AppTypography.scaleBodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    ref.listen<int>(dailyWorkRefreshProvider, (previous, next) {
      if (previous != next) {
        _loadAll();
      }
    });

    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppTheme.error, size: 40),
              const SizedBox(height: 12),
              Text(
                'Error loading Daily Work: $_error',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.error,
                  fontSize: AppTypography.scaleBodyMedium,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadAll,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final noticeBar = _buildIndustrialStatusBar();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKpiMetricsBar(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 1060;
              final hPad = constraints.maxWidth >= 700 ? 16.0 : 12.0;

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (noticeBar != null) ...[
                          noticeBar,
                          const SizedBox(height: 12),
                        ],
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 5, child: _buildFormPanel()),
                              const SizedBox(width: 16),
                              Expanded(flex: 7, child: _buildReportPanel()),
                            ],
                          )
                        else ...[
                          _buildFormPanel(),
                          const SizedBox(height: 16),
                          _buildReportPanel(),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildKpiMetricsBar() {
    final submitted = _reportSummary['totalSubmitted'] ?? 0;
    final onTime = _reportSummary['onTimeCount'] ?? 0;
    final totalHours = _reportSummary['totalHours'] ?? 0;
    final complianceRate = _reportSummary['complianceRate'] ?? 100;
    final alerts = _reportSummary['alertCount'] ?? 0;
    final alertNum = alerts is num ? alerts.toInt() : 0;

    final String statusTitle;
    final Color statusColor;
    final IconData statusIcon;

    if (_todaySubmitted) {
      statusTitle = 'Submitted';
      statusColor = AppTheme.success;
      statusIcon = Icons.task_alt;
    } else if (_isAlarmWindow) {
      statusTitle = '${_minutesUntilCutoff ?? 15}m Left';
      statusColor = AppTheme.warning;
      statusIcon = Icons.notifications_active_outlined;
    } else if (_isAfterSixPm) {
      statusTitle = 'Cutoff Passed';
      statusColor = AppTheme.error;
      statusIcon = Icons.schedule_rounded;
    } else {
      statusTitle = 'Pending';
      statusColor = AppTheme.info;
      statusIcon = Icons.pending_actions_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        border: Border(bottom: BorderSide(color: AppTheme.border(context))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;
          final cards = [
            _buildMetricCard(
              title: 'Today Status',
              value: statusTitle,
              icon: statusIcon,
              color: statusColor,
              isActive: _selectedWorkDate == _todayDate,
              onTap: () {
                setState(() {
                  _selectedWorkDate = _todayDate;
                  _hydrateFormForSelectedDate();
                });
              },
            ),
            _buildMetricCard(
              title: 'Submitted',
              value: '$submitted',
              icon: Icons.assignment_turned_in_outlined,
              color: Colors.blue,
              isActive: !_alertOnly && _statusFilter == 'ALL',
              onTap: () {
                setState(() {
                  _alertOnly = false;
                  _statusFilter = 'ALL';
                  _departmentFilter = 'ALL';
                });
                _reloadReportOnly();
              },
            ),
            _buildMetricCard(
              title: 'On Time ($complianceRate%)',
              value: '$onTime',
              icon: Icons.verified_outlined,
              color: AppTheme.success,
              isActive: _statusFilter == 'ON_TIME',
              onTap: () {
                setState(() {
                  _alertOnly = false;
                  _statusFilter =
                      _statusFilter == 'ON_TIME' ? 'ALL' : 'ON_TIME';
                });
                _reloadReportOnly();
              },
            ),
            _buildMetricCard(
              title: 'Hours Logged',
              value: '${totalHours}h',
              icon: Icons.schedule_rounded,
              color: AppTheme.primary,
              isActive: _statusFilter == 'APPROVED',
              onTap: () {
                setState(() {
                  _statusFilter =
                      _statusFilter == 'APPROVED' ? 'ALL' : 'APPROVED';
                });
                _reloadReportOnly();
              },
            ),
            _buildMetricCard(
              title: 'Alerts',
              value: '$alertNum',
              icon: Icons.warning_amber_rounded,
              color: alertNum > 0 ? Colors.redAccent : Colors.teal,
              isAlert: alertNum > 0,
              isActive: _alertOnly,
              onTap: () {
                setState(() => _alertOnly = !_alertOnly);
                _reloadReportOnly();
              },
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
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(minWidth: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: isActive
              ? color.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive
                ? color
                : (isAlert
                    ? color.withValues(alpha: 0.45)
                    : AppTheme.border(context)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 19),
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
                      fontSize: AppTypography.scaleHeadlineMedium,
                      fontWeight: AppTypography.bold,
                      color: isAlert ? Colors.redAccent : Colors.white,
                    ),
                  ),
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.scaleBodySmall,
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

  Widget? _buildIndustrialStatusBar() {
    if (_isAlarmWindow && !_todaySubmitted) {
      return _buildNoticeStrip(
        icon: Icons.alarm_on_rounded,
        color: AppTheme.warning,
        text:
            '5:45–6:00 PM Window Active • ${_minutesUntilCutoff ?? 15} min left',
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: () {
                playAlarmChime();
                _showSnack('Reminder chime played.');
              },
              icon: const Icon(Icons.volume_up_rounded, size: 16),
              label: const Text('Test Alarm'),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.warning,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
            if (_selectedWorkDate != _todayDate)
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedWorkDate = _todayDate;
                    _hydrateFormForSelectedDate();
                  });
                },
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Today'),
              ),
          ],
        ),
      );
    }

    return null;
  }

  Widget _buildNoticeStrip({
    required IconData icon,
    required Color color,
    required String text,
    Widget? action,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: AppTypography.scaleBodySmall,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (action != null) action,
        ],
      ),
    );
  }

  Widget _buildFormPanel() {
    final isYesterday = _selectedWorkDate == _yesterdayDate;
    final activeLog = isYesterday ? _yesterdayLog : _todayLog;
    final activeStatus = activeLog?['status']?.toString();
    final hasPrevPlan = !isYesterday &&
        (_yesterdayLog?['nextDayPlan'] ?? '').toString().trim().isNotEmpty;

    final String statusLabel;
    final Color statusColor;
    if (activeLog != null) {
      if (activeStatus == 'ON_TIME') {
        statusLabel = 'Saved • On Time';
        statusColor = AppTheme.success;
      } else {
        statusLabel = activeStatus == 'PREVIOUS_DAY_BACKFILL'
            ? 'Saved • Backfill'
            : 'Saved • Late';
        statusColor = AppTheme.warning;
      }
    } else if (isYesterday) {
      statusLabel = 'Backfill Alert';
      statusColor = AppTheme.warning;
    } else if (_isAfterSixPm) {
      statusLabel = 'Late (>6 PM)';
      statusColor = AppTheme.error;
    } else {
      statusLabel = 'Cutoff 6:00 PM';
      statusColor = AppTheme.textSecondary(context);
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.card(context),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(bottom: BorderSide(color: AppTheme.border(context))),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(Icons.edit_note_rounded,
                        color: AppTheme.primary, size: 20),
                    const Text(
                      'Daily Work Update',
                      style: TextStyle(
                        fontSize: AppTypography.scaleTitleLarge,
                        fontWeight: AppTypography.semiBold,
                        color: Colors.white,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: AppTypography.scaleLabelSmall,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                _buildSegmentedSwitcher(
                  options: [
                    _SegmentOption(
                      label: 'Today',
                      selected: !isYesterday,
                      onTap: () {
                        if (!isYesterday) return;
                        setState(() {
                          _selectedWorkDate = _todayDate;
                          _hydrateFormForSelectedDate();
                        });
                      },
                    ),
                    _SegmentOption(
                      label: 'Previous Day',
                      selected: isYesterday,
                      onTap: () {
                        if (isYesterday) return;
                        setState(() {
                          _selectedWorkDate = _yesterdayDate;
                          _hydrateFormForSelectedDate();
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Industrial Shift / Category / Hours Strip
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compactFields = constraints.maxWidth < 400;
                    final shiftField = _buildCompactDropdown<String>(
                      label: 'Shift',
                      value: _selectedShift,
                      items: _shiftOptions
                          .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedShift = v);
                      },
                    );
                    final categoryField = _buildCompactDropdown<String>(
                      label: 'Category',
                      value: _selectedCategory,
                      items: _categoryOptions
                          .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedCategory = v);
                      },
                    );
                    final hoursField = _buildCompactDropdown<double>(
                      label: 'Hours',
                      value: _selectedHours,
                      items: _hourOptions
                          .map((h) => DropdownMenuItem(
                                value: h,
                                child: Text('${h.toStringAsFixed(1)}h'),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedHours = v);
                      },
                    );

                    if (compactFields) {
                      final halfW = (constraints.maxWidth - 8) / 2;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          SizedBox(width: halfW, child: shiftField),
                          SizedBox(width: halfW, child: hoursField),
                          SizedBox(
                              width: constraints.maxWidth,
                              child: categoryField),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(flex: 3, child: shiftField),
                        const SizedBox(width: 8),
                        Expanded(flex: 4, child: categoryField),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: hoursField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Quick-Fill Helpers
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildQuickHelperChip(
                      icon: Icons.playlist_add_check_rounded,
                      label: 'Import My Tasks',
                      onTap: _importFromMyTasks,
                    ),
                    if (hasPrevPlan)
                      _buildQuickHelperChip(
                        icon: Icons.content_copy_rounded,
                        label: 'Use Yesterday Plan',
                        onTap: _carryForwardYesterdayPlan,
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                _buildFieldLabel(
                  isYesterday
                      ? 'Work Completed (${_formatShortDateLabel(_yesterdayDate)}) *'
                      : "Today's Work (${_formatShortDateLabel(_todayDate)}) *",
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _todayWorkController,
                  maxLines: 4,
                  minLines: 3,
                  style: const TextStyle(
                    fontSize: AppTypography.scaleBodyMedium,
                    height: AppTypography.leadingBody,
                    color: Colors.white,
                  ),
                  decoration:
                      _inputDecoration(hintText: 'What did you complete?'),
                ),
                const SizedBox(height: 12),

                _buildFieldLabel('Next Day Plan *'),
                const SizedBox(height: 6),
                TextField(
                  controller: _nextDayPlanController,
                  maxLines: 3,
                  minLines: 2,
                  style: const TextStyle(
                    fontSize: AppTypography.scaleBodyMedium,
                    height: AppTypography.leadingBody,
                    color: Colors.white,
                  ),
                  decoration:
                      _inputDecoration(hintText: 'What will you do next day?'),
                ),
                const SizedBox(height: 12),

                _buildFieldLabel(
                    'Blockers / Safety / Material Note (Optional)'),
                const SizedBox(height: 6),
                TextField(
                  controller: _blockersController,
                  maxLines: 2,
                  minLines: 1,
                  style: const TextStyle(
                    fontSize: AppTypography.scaleBodyMedium,
                    color: Colors.white,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Any machine hold, shortage, or approval needed?',
                  ),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Text(
                      'Attachments',
                      style: TextStyle(
                        fontSize: AppTypography.scaleBodySmall,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary(context),
                      ),
                    ),
                    const Spacer(),
                    if (_uploadingMedia)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Uploading...',
                            style: TextStyle(
                              fontSize: AppTypography.scaleLabelMedium,
                              color: AppTheme.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _buildSubtleActionButton(
                        icon: Icons.add_a_photo_outlined,
                        label: 'Photo',
                        onPressed:
                            _uploadingMedia ? null : () => _pickMedia('PHOTO'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildSubtleActionButton(
                        icon: Icons.videocam_outlined,
                        label: 'Video',
                        onPressed:
                            _uploadingMedia ? null : () => _pickMedia('VIDEO'),
                      ),
                    ),
                  ],
                ),

                if (_attachments.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List.generate(_attachments.length, (index) {
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: index == _attachments.length - 1 ? 0 : 8,
                        ),
                        child: _buildAttachmentRow(_attachments[index], index),
                      );
                    }),
                  ),
                ],

                const SizedBox(height: 16),
                SizedBox(
                  height: 42,
                  child: ElevatedButton.icon(
                    onPressed:
                        _saving || _uploadingMedia ? null : _saveDailyWork,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            activeLog != null
                                ? Icons.save_as_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                    label: Text(
                      _saving
                          ? 'Saving...'
                          : activeLog != null
                              ? 'Update Daily Work'
                              : 'Submit Daily Work',
                      style: const TextStyle(
                        fontSize: AppTypography.scaleBodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppTypography.scaleLabelSmall,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted(context),
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<T>(
          key: ValueKey('$label-$value'),
          initialValue: value,
          isExpanded: true,
          items: items,
          onChanged: onChanged,
          isDense: true,
          dropdownColor: AppTheme.surface(context),
          style: const TextStyle(
            fontSize: AppTypography.scaleBodySmall,
            color: Colors.white,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppTheme.bg(context),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: AppTheme.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: AppTheme.border(context)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickHelperChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppTheme.primary),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: AppTypography.scaleLabelMedium,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: AppTypography.scaleBodySmall,
        fontWeight: FontWeight.w600,
        color: AppTheme.textSecondary(context),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        color: AppTheme.textMuted(context),
        fontSize: AppTypography.scaleBodySmall,
      ),
      filled: true,
      fillColor: AppTheme.bg(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: AppTheme.border(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: AppTheme.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: AppTheme.primary, width: 1.3),
      ),
    );
  }

  Widget _buildAttachmentRow(Map<String, dynamic> item, int index) {
    final isVideo = item['mediaType'] == 'VIDEO';
    final rawUrl = (item['url'] ?? '').toString();
    final name =
        (item['originalName'] ?? item['fileName'] ?? 'Attachment').toString();
    final sizeBytes =
        item['sizeBytes'] is num ? (item['sizeBytes'] as num).toInt() : 0;
    final sizeLabel = sizeBytes >= 1024 * 1024
        ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(sizeBytes / 1024).clamp(1, 999999).round()} KB';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.bg(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              width: 34,
              height: 34,
              color: (isVideo ? AppTheme.info : AppTheme.primary)
                  .withValues(alpha: 0.14),
              child: isVideo
                  ? const Icon(Icons.play_circle_outline_rounded,
                      color: AppTheme.info, size: 20)
                  : FutureBuilder<Uint8List?>(
                      future: _getMediaBytesFuture(rawUrl),
                      builder: (context, snapshot) {
                        final bytes = snapshot.data;
                        if (bytes != null && bytes.isNotEmpty) {
                          return Image.memory(bytes, fit: BoxFit.cover);
                        }
                        return const Icon(
                          Icons.photo_outlined,
                          color: AppTheme.primary,
                          size: 18,
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppTypography.scaleBodySmall,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '${isVideo ? 'VIDEO' : 'PHOTO'} • $sizeLabel',
                  style: TextStyle(
                    fontSize: AppTypography.scaleLabelSmall,
                    color: AppTheme.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Open media',
            icon: Icon(Icons.open_in_new_rounded,
                size: 16, color: AppTheme.textSecondary(context)),
            onPressed: rawUrl.isEmpty ? null : () => _openAttachment(item),
          ),
          IconButton(
            tooltip: 'Remove attachment',
            icon: Icon(Icons.close_rounded,
                size: 16, color: AppTheme.textSecondary(context)),
            onPressed: () {
              setState(() {
                final copy = [..._attachments];
                copy.removeAt(index);
                _attachments = copy;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildReportPanel() {
    final alertCount = _reportSummary['alertCount'] is num
        ? (_reportSummary['alertCount'] as num).toInt()
        : 0;
    final currentUser = ref.watch(currentUserProvider);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.card(context),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(bottom: BorderSide(color: AppTheme.border(context))),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(Icons.assessment_outlined,
                        color: AppTheme.info, size: 20),
                    const Text(
                      'Daily Work Report',
                      style: TextStyle(
                        fontSize: AppTypography.scaleTitleLarge,
                        fontWeight: AppTypography.semiBold,
                        color: Colors.white,
                      ),
                    ),
                    _buildStatusBadge(
                      label: alertCount > 0
                          ? '$alertCount Alert${alertCount == 1 ? '' : 's'}'
                          : 'All Clear',
                      color: alertCount > 0 ? AppTheme.error : AppTheme.success,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (_canViewAll)
                      _buildSegmentedSwitcher(
                        options: [
                          _SegmentOption(
                            label: 'My Logs',
                            selected: _reportScope == 'mine',
                            onTap: () {
                              if (_reportScope == 'mine') return;
                              setState(() => _reportScope = 'mine');
                              _reloadReportOnly();
                            },
                          ),
                          _SegmentOption(
                            label: 'All Employees',
                            selected: _reportScope == 'all',
                            onTap: () {
                              if (_reportScope == 'all') return;
                              setState(() => _reportScope = 'all');
                              _reloadReportOnly();
                            },
                          ),
                        ],
                      ),
                    _buildSubtleActionButton(
                      icon: Icons.table_view_rounded,
                      label: _exportingCsv ? '...' : 'Export Excel',
                      onPressed: _exportingCsv ? null : _exportCsv,
                      compact: true,
                    ),
                    _buildSubtleActionButton(
                      icon: Icons.print_outlined,
                      label: 'Print',
                      onPressed: _printReport,
                      compact: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: AppTheme.border(context))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildFilterChipPill(
                      label: 'Last 7 Days',
                      selected: _datePreset == _DateRangePreset.last7Days,
                      onTap: () {
                        setState(
                            () => _datePreset = _DateRangePreset.last7Days);
                        _reloadReportOnly();
                      },
                    ),
                    _buildFilterChipPill(
                      label: 'Today',
                      selected: _datePreset == _DateRangePreset.today,
                      onTap: () {
                        setState(() => _datePreset = _DateRangePreset.today);
                        _reloadReportOnly();
                      },
                    ),
                    _buildFilterChipPill(
                      label: 'Yesterday',
                      selected: _datePreset == _DateRangePreset.yesterday,
                      onTap: () {
                        setState(
                            () => _datePreset = _DateRangePreset.yesterday);
                        _reloadReportOnly();
                      },
                    ),
                    _buildFilterChipPill(
                      label: 'This Month',
                      selected: _datePreset == _DateRangePreset.thisMonth,
                      onTap: () {
                        setState(
                            () => _datePreset = _DateRangePreset.thisMonth);
                        _reloadReportOnly();
                      },
                    ),
                    _buildFilterChipPill(
                      label: 'Last Month',
                      selected: _datePreset == _DateRangePreset.lastMonth,
                      onTap: () {
                        setState(
                            () => _datePreset = _DateRangePreset.lastMonth);
                        _reloadReportOnly();
                      },
                    ),
                    _buildFilterChipPill(
                      label: _datePreset == _DateRangePreset.custom &&
                              _customFrom != null &&
                              _customTo != null
                          ? '${_formatDateParam(_customFrom!)}..${_formatDateParam(_customTo!)}'
                          : 'Custom Range',
                      icon: Icons.date_range_rounded,
                      selected: _datePreset == _DateRangePreset.custom,
                      onTap: _pickCustomDateRange,
                    ),
                    _buildFilterChipPill(
                      label: 'Alerts Only',
                      icon: Icons.warning_amber_rounded,
                      selected: _alertOnly,
                      accentColor: AppTheme.error,
                      onTap: () {
                        setState(() => _alertOnly = !_alertOnly);
                        _reloadReportOnly();
                      },
                    ),
                    if (_reportScope == 'all' &&
                        _availableDepartments.isNotEmpty)
                      _buildToolbarFilterDropdown(
                        label: _departmentFilter == 'ALL'
                            ? 'All Depts'
                            : _departmentFilter,
                        value: _departmentFilter,
                        items: [
                          const DropdownMenuItem(
                              value: 'ALL', child: Text('All Depts')),
                          ..._availableDepartments.map((d) =>
                              DropdownMenuItem(value: d, child: Text(d))),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _departmentFilter = v);
                          _reloadReportOnly();
                        },
                      ),
                    _buildToolbarFilterDropdown(
                      label:
                          _statusFilter == 'ALL' ? 'All Status' : _statusFilter,
                      value: _statusFilter,
                      items: const [
                        DropdownMenuItem(
                            value: 'ALL', child: Text('All Status')),
                        DropdownMenuItem(
                            value: 'ON_TIME', child: Text('On Time')),
                        DropdownMenuItem(
                            value: 'HOLIDAY', child: Text('Sunday Holiday')),
                        DropdownMenuItem(
                            value: 'LATE', child: Text('Late / Backfill')),
                        DropdownMenuItem(
                            value: 'MISSED', child: Text('Missed')),
                        DropdownMenuItem(
                            value: 'APPROVED', child: Text('Approved')),
                        DropdownMenuItem(
                            value: 'FLAGGED', child: Text('Flagged')),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _statusFilter = v);
                        _reloadReportOnly();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  onChanged: (_) {
                    _searchDebounce?.cancel();
                    _searchDebounce = Timer(
                      const Duration(milliseconds: 350),
                      _reloadReportOnly,
                    );
                  },
                  style: const TextStyle(
                    fontSize: AppTypography.scaleBodyMedium,
                    color: Colors.white,
                  ),
                  decoration: InputDecoration(
                    hintText: _reportScope == 'all'
                        ? 'Search employee, shift, category, blocker, or date...'
                        : 'Search work, shift, category, blocker, or date...',
                    hintStyle: TextStyle(
                      color: AppTheme.textMuted(context),
                      fontSize: AppTypography.scaleBodySmall,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: Colors.white54,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded,
                                size: 17, color: Colors.white54),
                            onPressed: () {
                              _searchController.clear();
                              _reloadReportOnly();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppTheme.bg(context),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: AppTheme.border(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: AppTheme.border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(color: AppTheme.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_reportLoading && _reportRows.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.card(context),
                border: Border(bottom: BorderSide(color: AppTheme.border(context))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'DATE, SHIFT & WORK LOG',
                      style: TextStyle(
                        fontSize: AppTypography.scaleLabelSmall,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: AppTheme.textMuted(context),
                      ),
                    ),
                  ),
                  Text(
                    'STATUS & SIGN-OFF',
                    style: TextStyle(
                      fontSize: AppTypography.scaleLabelSmall,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                ],
              ),
            ),
          if (_reportLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_reportRows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.fact_check_outlined,
                    size: 34,
                    color: AppTheme.textMuted(context),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _alertOnly
                        ? 'No alerts in selected range'
                        : 'No daily work updates found',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary(context),
                      fontSize: AppTypography.scaleBodyMedium,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(_reportRows.length, (index) {
                return _buildIndustrialLedgerRow(
                  _reportRows[index],
                  currentUser: currentUser,
                  isLast: index == _reportRows.length - 1,
                );
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbarFilterDropdown({
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.bg(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: value == 'ALL' ? AppTheme.border(context) : AppTheme.primary,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          items: items,
          onChanged: onChanged,
          dropdownColor: AppTheme.surface(context),
          isDense: true,
          style: TextStyle(
            fontSize: AppTypography.scaleLabelMedium,
            fontWeight: value == 'ALL' ? FontWeight.w500 : FontWeight.w600,
            color: value == 'ALL' ? Colors.white70 : AppTheme.primary,
          ),
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              size: 16, color: Colors.white54),
        ),
      ),
    );
  }

  Widget _buildIndustrialLedgerRow(
    Map<String, dynamic> row, {
    required AuthUser? currentUser,
    required bool isLast,
  }) {
    final status = (row['status'] ?? 'ON_TIME').toString();
    final supervisorStatus = (row['supervisorStatus'] ?? 'NONE').toString();
    final hasSubmittedRecord =
        row['id'] != null && row['id'].toString().isNotEmpty;
    final workDate = (row['workDate'] ?? '').toString();
    final employeeName = (row['employeeName'] ?? '').toString();
    final employeeId = (row['employeeCode'] ?? '').toString();
    final department = (row['departmentName'] ?? '').toString();
    final shiftName = (row['shiftName'] ?? '').toString();
    final workCategory = (row['workCategory'] ?? '').toString();
    final hoursWorked = row['hoursWorked'] is num
        ? (row['hoursWorked'] as num).toDouble()
        : 0.0;
    final todayWork = (row['todayWork'] ?? '').toString();
    final nextDayPlan = (row['nextDayPlan'] ?? '').toString();
    final blockers = (row['blockers'] ?? '').toString();
    final supervisorRemarks = (row['supervisorRemarks'] ?? '').toString();
    final reviewedByName = (row['reviewedByName'] ?? '').toString();
    final alertReason = (row['alertMessage'] ?? '').toString();
    final attachments = row['attachments'] is List
        ? (row['attachments'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final Color badgeColor;
    final String badgeLabel;
    switch (status) {
      case 'ON_TIME':
        badgeColor = AppTheme.success;
        badgeLabel = 'ON TIME';
        break;
      case 'PREVIOUS_DAY_BACKFILL':
        badgeColor = AppTheme.warning;
        badgeLabel = 'BACKFILL ALERT';
        break;
      case 'LATE_AFTER_6PM':
        badgeColor = AppTheme.primary;
        badgeLabel = 'LATE ALERT';
        break;
      case 'DUE_SOON':
        badgeColor = AppTheme.warning;
        badgeLabel = 'DUE 6:00 PM';
        break;
      case 'PENDING':
        badgeColor = AppTheme.info;
        badgeLabel = 'PENDING';
        break;
      case 'HOLIDAY':
        badgeColor = Colors.teal;
        badgeLabel = 'SUNDAY HOLIDAY';
        break;
      case 'MISSED':
      default:
        badgeColor = AppTheme.error;
        badgeLabel = 'MISSED';
        break;
    }

    String formattedDate = workDate;
    try {
      formattedDate =
          DateFormat('EEE, dd MMM yyyy').format(DateTime.parse(workDate));
    } catch (_) {}

    final canDelete =
        hasSubmittedRecord && (row['userId'] == currentUser?.id || _canViewAll);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: badgeColor, width: 3),
          bottom: isLast
              ? BorderSide.none
              : BorderSide(color: AppTheme.border(context)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    formattedDate,
                    style: const TextStyle(
                      fontSize: AppTypography.scaleBodyMedium,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  if (_reportScope == 'all' || employeeName.isNotEmpty)
                    Text(
                      [
                        if (employeeName.isNotEmpty) employeeName,
                        if (employeeId.isNotEmpty) employeeId,
                        if (department.isNotEmpty) department,
                      ].join(' • '),
                      style: TextStyle(
                        fontSize: AppTypography.scaleLabelMedium,
                        color: AppTheme.textSecondary(context),
                      ),
                    ),
                  if (hasSubmittedRecord) ...[
                    if (shiftName.isNotEmpty && shiftName != '-')
                      _buildMetaTag(shiftName),
                    if (workCategory.isNotEmpty && workCategory != '-')
                      _buildMetaTag(workCategory),
                    if (hoursWorked > 0)
                      _buildMetaTag('${hoursWorked.toStringAsFixed(1)}h'),
                  ],
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildStatusBadge(label: badgeLabel, color: badgeColor),
                  if (hasSubmittedRecord && supervisorStatus != 'NONE')
                    _buildSupervisorBadge(supervisorStatus),
                  if (hasSubmittedRecord)
                    IconButton(
                      tooltip: 'View full shift log',
                      padding: const EdgeInsets.only(left: 2),
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        Icons.visibility_outlined,
                        size: 17,
                        color: AppTheme.textSecondary(context),
                      ),
                      onPressed: () => _openEntryDetailModal(row),
                    ),
                  if (_canViewAll && hasSubmittedRecord) ...[
                    if (supervisorStatus != 'APPROVED')
                      IconButton(
                        tooltip: 'Approve entry',
                        padding: const EdgeInsets.only(left: 2),
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          Icons.verified_outlined,
                          size: 17,
                          color: AppTheme.success,
                        ),
                        onPressed: () => _reviewEntry(row, 'APPROVED'),
                      ),
                    IconButton(
                      tooltip: 'Flag entry with remarks',
                      padding: const EdgeInsets.only(left: 2),
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.flag_outlined,
                        size: 17,
                        color: AppTheme.warning,
                      ),
                      onPressed: () => _reviewEntry(row, 'FLAGGED'),
                    ),
                  ],
                  if (canDelete)
                    IconButton(
                      tooltip: 'Delete entry',
                      padding: const EdgeInsets.only(left: 2),
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 17,
                        color: AppTheme.textSecondary(context),
                      ),
                      onPressed: () => _confirmDeleteLog(row),
                    ),
                ],
              ),
            ],
          ),
          if (alertReason.isNotEmpty || status == 'HOLIDAY') ...[
            const SizedBox(height: 5),
            Text(
              alertReason.isNotEmpty
                  ? alertReason
                  : 'Official Holiday (Sunday)',
              style: TextStyle(
                fontSize: AppTypography.scaleLabelMedium,
                color: badgeColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (hasSubmittedRecord) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildWorkDetailBlock(
                    label: 'Work Completed',
                    value: todayWork.isEmpty ? '-' : todayWork,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildWorkDetailBlock(
                    label: 'Next Day Plan',
                    value: nextDayPlan.isEmpty ? '-' : nextDayPlan,
                  ),
                ),
              ],
            ),
          ],
          if (blockers.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Blocker / Risk: $blockers',
              style: const TextStyle(
                fontSize: AppTypography.scaleLabelMedium,
                color: AppTheme.warning,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (supervisorRemarks.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Supervisor Note (${reviewedByName.isEmpty ? 'Reviewer' : reviewedByName}): $supervisorRemarks',
              style: const TextStyle(
                fontSize: AppTypography.scaleLabelMedium,
                color: AppTheme.info,
              ),
            ),
          ],
          if (attachments.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: attachments.map((att) {
                final isVideo = att['mediaType'] == 'VIDEO';
                final name = (att['originalName'] ?? att['fileName'] ?? 'File')
                    .toString();
                final rawUrl = (att['url'] ?? '').toString();
                return InkWell(
                  onTap: rawUrl.isEmpty ? null : () => _openAttachment(att),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.bg(context),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppTheme.border(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isVideo
                              ? Icons.videocam_outlined
                              : Icons.photo_outlined,
                          size: 14,
                          color: isVideo ? AppTheme.info : AppTheme.primary,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.scaleLabelMedium,
                              color: AppTheme.textSecondary(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTypography.scaleLabelSmall,
          color: AppTheme.textSecondary(context),
        ),
      ),
    );
  }

  Widget _buildSupervisorBadge(String supervisorStatus) {
    switch (supervisorStatus) {
      case 'APPROVED':
        return _buildStatusBadge(label: 'APPROVED', color: AppTheme.success);
      case 'FLAGGED':
        return _buildStatusBadge(label: 'FLAGGED', color: AppTheme.warning);
      case 'PENDING_REVIEW':
      default:
        return _buildStatusBadge(
          label: 'REVIEW PENDING',
          color: AppTheme.textSecondary(context),
        );
    }
  }

  Widget _buildWorkDetailBlock({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppTypography.scaleLabelMedium,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: AppTypography.scaleBodyMedium,
            height: 1.45,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTypography.scaleLabelSmall,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSegmentedSwitcher({required List<_SegmentOption> options}) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: options.map((opt) {
            return InkWell(
              onTap: opt.onTap,
              borderRadius: BorderRadius.circular(5),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: opt.selected ? AppTheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  opt.label,
                  style: TextStyle(
                    fontSize: AppTypography.scaleLabelLarge,
                    fontWeight:
                        opt.selected ? FontWeight.w600 : FontWeight.w500,
                    color: opt.selected ? Colors.white : Colors.white70,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSubtleActionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    bool compact = false,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: AppTypography.scaleLabelLarge,
          fontWeight: FontWeight.w500,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white70,
        backgroundColor: AppTheme.bg(context),
        side: BorderSide(color: AppTheme.border(context)),
        minimumSize: Size(0, compact ? 34 : 38),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 5 : 7,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }

  Widget _buildFilterChipPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
    Color? accentColor,
  }) {
    final accent = accentColor ?? AppTheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.15)
              : AppTheme.bg(context),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? accent : AppTheme.border(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? accent : Colors.white70,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: AppTypography.scaleLabelMedium,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? accent : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentOption {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });
}
