import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saark_erp_mobile/core/network/dio_client.dart';

class TaskItem {
  final String id;
  final String taskNumber;
  final String title;
  final String? description;
  final String? taskCategory;
  final String? projectId;
  final String? projectName;
  final String? projectNumber;
  final String? milestoneId;
  final String? milestoneTitle;
  final String? departmentId;
  final String? departmentName;
  final String? teamId;
  final String? teamName;
  final String? assigneeName;
  final String? assigneeEmployeeId;
  final String? assigneeDesignation;
  final String? assigneeDepartment;
  final String? assigneeStaffId;
  final bool? assigneeHasTaskManagerAccess;
  final String? assignedByStaffId;
  final String? assignerName;
  final String? assignerEmployeeId;
  final String? assignerDesignation;
  final String? createdByStaffId;
  final String? creatorName;
  final String? creatorDesignation;
  final String? ownerStaffId;
  final String? ownerName;
  final String? ownerDesignation;
  final List<String> supportingMemberIds;
  final List<Map<String, dynamic>> supportingMembers;
  final List<String> blockerStaffIds;
  final List<Map<String, dynamic>> blockers;
  final String assignmentScope;
  final String? teamRole;
  final bool isTaskAssigner;
  final String priority;
  final String status;
  final DateTime? startDate;
  final DateTime? dueDate;
  final DateTime? expectedCompletionDate;
  final double estimatedHours;
  final double actualHours;
  final int progress;
  final String? customerOrProjectName;
  final String? machineOrPanelRef;
  final String? productCategory;
  final String? equipmentType;
  final String? workLocation;
  final String? productionBatchNo;
  final bool testingRequired;
  final bool qualityInspectionRequired;
  final String? safetyInstructions;
  final String? technicalDocumentsNote;
  final List<Map<String, dynamic>> checklist;
  final String? dependenciesBlockers;
  final String? expectedDeliverables;
  final String? remarks;
  final List<Map<String, dynamic>> attachments;
  final DateTime createdAt;

  const TaskItem({
    required this.id,
    required this.taskNumber,
    required this.title,
    this.description,
    this.taskCategory,
    this.projectId,
    this.projectName,
    this.projectNumber,
    this.milestoneId,
    this.milestoneTitle,
    this.departmentId,
    this.departmentName,
    this.teamId,
    this.teamName,
    this.assigneeName,
    this.assigneeEmployeeId,
    this.assigneeDesignation,
    this.assigneeDepartment,
    this.assigneeStaffId,
    this.assigneeHasTaskManagerAccess,
    this.assignedByStaffId,
    this.assignerName,
    this.assignerEmployeeId,
    this.assignerDesignation,
    this.createdByStaffId,
    this.creatorName,
    this.creatorDesignation,
    this.ownerStaffId,
    this.ownerName,
    this.ownerDesignation,
    this.supportingMemberIds = const [],
    this.supportingMembers = const [],
    this.blockerStaffIds = const [],
    this.blockers = const [],
    this.assignmentScope = '',
    this.teamRole,
    this.isTaskAssigner = false,
    required this.priority,
    required this.status,
    this.startDate,
    this.dueDate,
    this.expectedCompletionDate,
    required this.estimatedHours,
    required this.actualHours,
    required this.progress,
    this.customerOrProjectName,
    this.machineOrPanelRef,
    this.productCategory,
    this.equipmentType,
    this.workLocation,
    this.productionBatchNo,
    this.testingRequired = false,
    this.qualityInspectionRequired = false,
    this.safetyInstructions,
    this.technicalDocumentsNote,
    this.checklist = const [],
    this.dependenciesBlockers,
    this.expectedDeliverables,
    this.remarks,
    this.attachments = const [],
    required this.createdAt,
  });

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final project = json['project'] is Map ? json['project'] as Map : const {};
    final milestone = json['milestone'] is Map ? json['milestone'] as Map : const {};
    final team = json['team'] is Map ? json['team'] as Map : const {};
    final department =
        json['department'] is Map ? json['department'] as Map : const {};
    final assignee =
        json['assignee'] is Map ? json['assignee'] as Map : const {};
    final assigner =
        json['assigner'] is Map ? json['assigner'] as Map : const {};
    final creator =
        json['creator'] is Map ? json['creator'] as Map : const {};
    final owner =
        json['owner'] is Map ? json['owner'] as Map : const {};

    final supIds = (json['supportingMemberIds'] is List)
        ? (json['supportingMemberIds'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    final supMembers = (json['supportingMembers'] is List)
        ? (json['supportingMembers'] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList()
        : const <Map<String, dynamic>>[];
    final blkIds = (json['blockerStaffIds'] is List)
        ? (json['blockerStaffIds'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    final blkMembers = (json['blockers'] is List)
        ? (json['blockers'] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList()
        : const <Map<String, dynamic>>[];
    final checklist = (json['checklist'] is List)
        ? (json['checklist'] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList()
        : const <Map<String, dynamic>>[];
    final attachments = (json['attachments'] is List)
        ? (json['attachments'] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList()
        : const <Map<String, dynamic>>[];

    return TaskItem(
      id: json['id'] ?? '',
      taskNumber: json['taskNumber'] ?? '',
      title: json['title'] ?? '',
      description: json['description'],
      taskCategory: json['taskCategory']?.toString(),
      projectId: json['projectId']?.toString() ?? project['id']?.toString(),
      projectName: project['name']?.toString(),
      projectNumber: project['projectNumber']?.toString(),
      milestoneId: json['milestoneId']?.toString() ?? milestone['id']?.toString(),
      milestoneTitle: milestone['title']?.toString(),
      departmentId: json['departmentId']?.toString() ?? department['id']?.toString(),
      departmentName:
          department['name']?.toString() ?? json['departmentName']?.toString(),
      teamId: json['teamId']?.toString() ?? team['id']?.toString(),
      teamName: team['name']?.toString(),
      assigneeName: assignee['fullName']?.toString(),
      assigneeEmployeeId: assignee['employeeId']?.toString(),
      assigneeDesignation: (assignee['designation'] is Map)
          ? assignee['designation']['name']?.toString()
          : null,
      assigneeDepartment: (assignee['department'] is Map)
          ? assignee['department']['name']?.toString()
          : null,
      assigneeStaffId: json['assigneeStaffId']?.toString(),
      assigneeHasTaskManagerAccess:
          json['assigneeHasTaskManagerAccess'] is bool
              ? json['assigneeHasTaskManagerAccess'] as bool
              : null,
      assignedByStaffId: json['assignedByStaffId']?.toString(),
      assignerName: assigner['fullName']?.toString(),
      assignerEmployeeId: assigner['employeeId']?.toString(),
      assignerDesignation: (assigner['designation'] is Map)
          ? assigner['designation']['name']?.toString()
          : null,
      createdByStaffId: json['createdByStaffId']?.toString(),
      creatorName: creator['fullName']?.toString(),
      creatorDesignation: (creator['designation'] is Map)
          ? creator['designation']['name']?.toString()
          : null,
      ownerStaffId: json['ownerStaffId']?.toString(),
      ownerName: owner['fullName']?.toString(),
      ownerDesignation: (owner['designation'] is Map)
          ? owner['designation']['name']?.toString()
          : null,
      supportingMemberIds: supIds,
      supportingMembers: supMembers,
      blockerStaffIds: blkIds,
      blockers: blkMembers,
      assignmentScope: json['assignmentScope']?.toString() ?? 'DIRECT',
      teamRole: json['teamRole']?.toString(),
      isTaskAssigner: json['isTaskAssigner'] == true,
      priority: json['priority'] ?? 'MEDIUM',
      status: json['status'] ?? 'CREATED',
      startDate:
          json['startDate'] != null ? DateTime.tryParse(json['startDate']) : null,
      dueDate:
          json['dueDate'] != null ? DateTime.tryParse(json['dueDate']) : null,
      expectedCompletionDate: json['expectedCompletionDate'] != null
          ? DateTime.tryParse(json['expectedCompletionDate'])
          : null,
      estimatedHours: (json['estimatedHours'] ?? 0).toDouble(),
      actualHours: (json['actualHours'] ?? 0).toDouble(),
      progress: json['progress'] ?? 0,
      customerOrProjectName: json['customerOrProjectName']?.toString(),
      machineOrPanelRef: json['machineOrPanelRef']?.toString(),
      productCategory: json['productCategory']?.toString(),
      equipmentType: json['equipmentType']?.toString(),
      workLocation: json['workLocation']?.toString(),
      productionBatchNo: json['productionBatchNo']?.toString(),
      testingRequired: json['testingRequired'] == true,
      qualityInspectionRequired: json['qualityInspectionRequired'] == true,
      safetyInstructions: json['safetyInstructions']?.toString(),
      technicalDocumentsNote: json['technicalDocumentsNote']?.toString(),
      checklist: checklist,
      dependenciesBlockers: json['dependenciesBlockers']?.toString(),
      expectedDeliverables: json['expectedDeliverables']?.toString(),
      remarks: json['remarks']?.toString(),
      attachments: attachments,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class TasksRepository {
  final Dio _dio;

  TasksRepository(this._dio);

  dynamic _payload(dynamic response) {
    var payload = response;
    for (var i = 0;
        i < 3 && payload is Map && payload.containsKey('data');
        i++) {
      payload = payload['data'];
    }
    return payload;
  }

  Future<List<TaskItem>> getTasks({
    String? status,
    String? priority,
    String? projectId,
    String? search,
  }) async {
    final queryParams = <String, dynamic>{};
    if (status != null && status != 'ALL') queryParams['status'] = status;
    if (priority != null && priority != 'ALL') {
      queryParams['priority'] = priority;
    }
    if (projectId != null) queryParams['projectId'] = projectId;
    if (search != null && search.isNotEmpty) queryParams['search'] = search;

    final response = await _dio.get('/tasks', queryParameters: queryParams);
    final data = _payload(response.data);
    if (data is! List) throw const FormatException('Unexpected tasks response');
    return data
        .whereType<Map>()
        .map((json) => TaskItem.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  Future<List<TaskItem>> getMyTasks() async {
    final response = await _dio.get('/tasks/my-tasks');
    final data = _payload(response.data);
    if (data is! List) {
      throw const FormatException('Unexpected my tasks response');
    }
    return data
        .whereType<Map>()
        .map((json) => TaskItem.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getMyLedTeams() async {
    final response = await _dio.get('/tasks/my-led-teams');
    final data = _payload(response.data);
    if (data is! List) {
      throw const FormatException('Unexpected led teams response');
    }
    return data
        .whereType<Map>()
        .map((team) => Map<String, dynamic>.from(team))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getAssignableStaff() async {
    final response = await _dio.get('/tasks/assignees');
    final data = _payload(response.data);
    if (data is! List) {
      throw const FormatException('Unexpected assignable staff response');
    }
    return data
        .whereType<Map>()
        .map((staff) => Map<String, dynamic>.from(staff))
        .toList();
  }

  Future<Map<String, dynamic>> getTaskDetail(String id) async {
    final response = await _dio.get('/tasks/$id');
    final data = _payload(response.data);
    if (data is! Map) {
      throw const FormatException('Unexpected task detail response');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<TaskItem> createTask(Map<String, dynamic> payload) async {
    final response = await _dio.post('/tasks', data: payload);
    final data = _payload(response.data);
    if (data is! Map) {
      throw const FormatException('Unexpected created task response');
    }
    return TaskItem.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> updateTaskStatus(String id, String status,
      {String? notes}) async {
    await _dio.patch('/tasks/$id/status', data: {
      'status': status,
      if (notes != null) 'notes': notes,
    });
  }

  Future<void> updateTaskProgress(String id, int progress) async {
    await _dio.patch('/tasks/$id/progress', data: {'progress': progress});
  }

  Future<TaskItem> updateTaskChecklist(
    String id,
    List<Map<String, dynamic>> checklist,
  ) async {
    final response = await _dio.patch(
      '/tasks/$id/checklist',
      data: {'checklist': checklist},
    );
    final data = _payload(response.data);
    if (data is! Map) {
      throw const FormatException('Unexpected checklist response');
    }
    return TaskItem.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Map<String, dynamic>> uploadTaskAttachment(
    String fileName,
    List<int> bytes,
  ) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final response = await _dio.post('/tasks/upload', data: formData);
    final data = _payload(response.data);
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Unexpected task upload response');
  }

  Future<Uint8List> fetchTaskAttachmentBytes(String urlOrPath) async {
    final cleaned = urlOrPath.startsWith('/api/v1/')
        ? urlOrPath.substring('/api/v1'.length)
        : urlOrPath;
    final response = await _dio.get<List<int>>(
      cleaned,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }

  Future<void> addComment(String id, String comment) async {
    await _dio.post('/tasks/$id/comments', data: {'comment': comment});
  }

  Future<TaskItem> updateTask(String id, Map<String, dynamic> payload) async {
    final response = await _dio.put('/tasks/$id', data: payload);
    final data = _payload(response.data);
    if (data is! Map) {
      throw const FormatException('Unexpected update task response');
    }
    return TaskItem.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> logWorkHours(String id, double hours, {String? notes}) async {
    await _dio.post('/tasks/$id/log-hours', data: {
      'hours': hours,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
  }

  Future<void> deleteTask(String id) async {
    await _dio.delete('/tasks/$id');
  }

  Future<Map<String, dynamic>> getTaskStats() async {
    try {
      final response = await _dio.get('/tasks/stats/summary');
      final data = _payload(response.data);
      if (data is! Map) return {};
      return Map<String, dynamic>.from(data);
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> getFormOptions() async {
    try {
      final response = await _dio.get('/tasks/form-options');
      final data = _payload(response.data);
      if (data is Map) return Map<String, dynamic>.from(data);
    } catch (_) {}
    return {};
  }

  // ─── MY DAILY WORK ──────────────────────────────────────────────────────────

  int get _tzOffsetMinutes => DateTime.now().timeZoneOffset.inMinutes;

  Future<Map<String, dynamic>> getDailyWorkStatus() async {
    final response = await _dio.get(
      '/tasks/daily-work/status',
      queryParameters: {'tzOffsetMinutes': _tzOffsetMinutes},
    );
    final data = _payload(response.data);
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }

  Future<Map<String, dynamic>> uploadDailyWorkMedia(
    String fileName,
    List<int> bytes,
  ) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final response = await _dio.post('/tasks/daily-work/upload', data: formData);
    final data = _payload(response.data);
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Unexpected upload response');
  }

  Future<Map<String, dynamic>> submitDailyWork({
    String? workDate,
    String shiftName = 'General',
    String workCategory = 'Operations',
    double hoursWorked = 8.0,
    required String todayWork,
    required String nextDayPlan,
    String? blockers,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    final trimmedBlockers = blockers?.trim();
    final response = await _dio.post(
      '/tasks/daily-work',
      data: {
        if (workDate != null && workDate.isNotEmpty) 'workDate': workDate,
        'shiftName': shiftName,
        'workCategory': workCategory,
        'hoursWorked': hoursWorked,
        'todayWork': todayWork,
        'nextDayPlan': nextDayPlan,
        if (trimmedBlockers != null && trimmedBlockers.isNotEmpty)
          'blockers': trimmedBlockers,
        'attachments': attachments,
        'tzOffsetMinutes': _tzOffsetMinutes,
      },
    );
    final data = _payload(response.data);
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Unexpected daily work response');
  }

  Future<Map<String, dynamic>> getDailyWorkReport({
    String? from,
    String? to,
    String scope = 'mine',
    bool alertOnly = false,
    String? search,
    String? department,
    String? statusFilter,
  }) async {
    final trimmedSearch = search?.trim();
    final response = await _dio.get(
      '/tasks/daily-work/report',
      queryParameters: {
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
        'scope': scope,
        if (alertOnly) 'alertOnly': 'true',
        if (trimmedSearch != null && trimmedSearch.isNotEmpty)
          'search': trimmedSearch,
        if (department != null && department.isNotEmpty && department != 'ALL')
          'department': department,
        if (statusFilter != null &&
            statusFilter.isNotEmpty &&
            statusFilter != 'ALL')
          'status': statusFilter,
        'tzOffsetMinutes': _tzOffsetMinutes,
      },
    );
    final data = _payload(response.data);
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'rows': [], 'summary': {}};
  }

  Future<String> _exportDailyWorkFile({
    String? from,
    String? to,
    String scope = 'mine',
    bool alertOnly = false,
    String? search,
    String? department,
    String? statusFilter,
    required String format,
  }) async {
    final trimmedSearch = search?.trim();
    final response = await _dio.get<String>(
      '/tasks/daily-work/export',
      queryParameters: {
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
        'scope': scope,
        if (alertOnly) 'alertOnly': 'true',
        if (trimmedSearch != null && trimmedSearch.isNotEmpty)
          'search': trimmedSearch,
        if (department != null && department.isNotEmpty && department != 'ALL')
          'department': department,
        if (statusFilter != null &&
            statusFilter.isNotEmpty &&
            statusFilter != 'ALL')
          'status': statusFilter,
        'format': format,
        'tzOffsetMinutes': _tzOffsetMinutes,
      },
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }

  Future<String> exportDailyWorkCsv({
    String? from,
    String? to,
    String scope = 'mine',
    bool alertOnly = false,
    String? search,
    String? department,
    String? statusFilter,
  }) {
    return _exportDailyWorkFile(
      from: from,
      to: to,
      scope: scope,
      alertOnly: alertOnly,
      search: search,
      department: department,
      statusFilter: statusFilter,
      format: 'csv',
    );
  }

  Future<String> exportDailyWorkExcel({
    String? from,
    String? to,
    String scope = 'mine',
    bool alertOnly = false,
    String? search,
    String? department,
    String? statusFilter,
  }) {
    return _exportDailyWorkFile(
      from: from,
      to: to,
      scope: scope,
      alertOnly: alertOnly,
      search: search,
      department: department,
      statusFilter: statusFilter,
      format: 'xls',
    );
  }

  Future<String> exportMonthlyTasksExcel({
    required String month,
    String? departmentName,
    String? status,
    String? priority,
    String? assigneeStaffId,
    String? search,
  }) async {
    final trimmedSearch = search?.trim();
    final response = await _dio.get<String>(
      '/tasks/export/monthly',
      queryParameters: {
        'month': month,
        if (departmentName != null &&
            departmentName.isNotEmpty &&
            departmentName != 'ALL')
          'departmentName': departmentName,
        if (status != null && status.isNotEmpty && status != 'ALL')
          'status': status,
        if (priority != null && priority.isNotEmpty && priority != 'ALL')
          'priority': priority,
        if (assigneeStaffId != null &&
            assigneeStaffId.isNotEmpty &&
            assigneeStaffId != 'ALL')
          'assigneeStaffId': assigneeStaffId,
        if (trimmedSearch != null && trimmedSearch.isNotEmpty)
          'search': trimmedSearch,
      },
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }

  Future<Map<String, dynamic>> reviewDailyWork({
    required String id,
    required String status,
    String? remarks,
  }) async {
    final trimmedRemarks = remarks?.trim();
    final response = await _dio.patch(
      '/tasks/daily-work/$id/review',
      data: {
        'status': status,
        if (trimmedRemarks != null && trimmedRemarks.isNotEmpty)
          'remarks': trimmedRemarks,
      },
    );
    final data = _payload(response.data);
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }

  Future<void> deleteDailyWork(String id) async {
    await _dio.delete('/tasks/daily-work/$id');
  }

  Future<Uint8List> fetchDailyWorkMediaBytes(String urlOrPath) async {
    final cleaned = urlOrPath.startsWith('/api/v1/')
        ? urlOrPath.substring('/api/v1'.length)
        : urlOrPath;
    final response = await _dio.get<List<int>>(
      cleaned,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }
}

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  return TasksRepository(ref.watch(dioProvider));
});

final allTasksProvider =
    FutureProvider.family<List<TaskItem>, String?>((ref, status) async {
  return ref.watch(tasksRepositoryProvider).getTasks(status: status);
});

final myTasksProvider = FutureProvider<List<TaskItem>>((ref) async {
  return ref.watch(tasksRepositoryProvider).getMyTasks();
});

final taskStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(tasksRepositoryProvider).getTaskStats();
});

final taskFormOptionsProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.watch(tasksRepositoryProvider).getFormOptions();
});

final assignableStaffProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(tasksRepositoryProvider).getAssignableStaff();
});

final dailyWorkRefreshProvider = StateProvider<int>((ref) => 0);
