const assert = require('node:assert/strict');
const { test } = require('node:test');
const { TasksService } = require('../src/modules/tasks/tasks.service');

const senderStaffId = 'staff-sender';
const assigneeStaffId = 'staff-assignee';

function createService({ accountStatus = 'NONE' } = {}) {
  const notifications = [];
  const assigneeUser =
    accountStatus === 'ACTIVE'
      ? {
          id: 'user-assignee',
          username: 'verified.assignee',
          fullName: 'Verified Assignee',
          email: 'assignee@example.test',
          status: 'ACTIVE',
          userRoles: [{ roleId: 'role-1', role: { name: 'Employee' } }],
        }
      : accountStatus === 'NO_ROLE'
        ? {
            id: 'user-assignee',
            username: 'verified.assignee',
            fullName: 'Verified Assignee',
            email: 'assignee@example.test',
            status: 'ACTIVE',
            userRoles: [],
          }
        : null;
  const assigneeStaff = {
    id: assigneeStaffId,
    employeeId: 'EMP-TEST-1',
    fullName: 'Verified Assignee',
    email: 'assignee@example.test',
    userId: assigneeUser?.id ?? null,
    status: 'ACTIVE',
    departmentId: null,
    department: null,
    designation: null,
    user: assigneeUser,
  };
  const activeAccessUser = accountStatus === 'ACTIVE' ? assigneeUser : null;

  const prisma = {
    staff: {
      findFirst: async ({ where }) => {
        if (where.id === senderStaffId) return { id: senderStaffId };
        if (where.id === assigneeStaffId && where.status === 'ACTIVE') {
          return assigneeStaff;
        }
        if (where.OR) return null;
        return null;
      },
      findUnique: async ({ where }) =>
        where.id === assigneeStaffId
          ? {
              id: assigneeStaffId,
              userId: assigneeStaff.userId,
              email: assigneeStaff.email,
            }
          : null,
      findMany: async ({ where }) => {
        if (where.status === 'ACTIVE') return [assigneeStaff];
        if (where.id?.in?.includes(assigneeStaffId)) {
          return [
            {
              id: assigneeStaffId,
              status: 'ACTIVE',
              user: activeAccessUser
                ? {
                    status: 'ACTIVE',
                    userRoles: [{ roleId: 'role-1' }],
                  }
                : assigneeUser
                  ? { status: 'ACTIVE', userRoles: [] }
                  : null,
            },
          ];
        }
        return [];
      },
    },
    user: {
      findMany: async () => [],
      findFirst: async ({ where }) => {
        if (
          accountStatus === 'ACTIVE' &&
          where.id === 'user-assignee' &&
          where.status === 'ACTIVE'
        ) {
          return { id: 'user-assignee' };
        }
        return null;
      },
    },
    task: {
      create: async ({ data }) => ({
        id: 'task-1',
        ...data,
        createdAt: new Date(),
        assignee: assigneeStaff,
        creator: { fullName: 'Task Sender' },
        assigner: { fullName: 'Task Sender' },
        owner: null,
        team: null,
      }),
    },
    taskActivity: { create: async () => ({}) },
  };
  const service = new TasksService(
    prisma,
    { log: async () => {} },
    { notify: async (notification) => notifications.push(notification) },
    { nextTaskNumber: async () => 'TASK-TEST-1' },
  );
  return { service, notifications };
}

test('active verified HR staff without a Task Manager account remain assignable', async () => {
  const { service } = createService();
  const assignable = await service.getAssignableStaff(senderStaffId);

  assert.equal(assignable.length, 1);
  assert.equal(assignable[0].id, assigneeStaffId);
  assert.equal(assignable[0].verified, true);
  assert.equal(assignable[0].hasTaskManagerAccess, false);
});

test('assigning staff without an active role-bearing account creates a task without notifying them', async () => {
  const { service, notifications } = createService();
  const task = await service.create(
    {
      title: 'Production batch assignment',
      taskCategory: 'PRODUCTION',
      assigneeStaffId,
      startDate: new Date().toISOString(),
      dueDate: new Date(Date.now() + 86400000).toISOString(),
    },
    senderStaffId,
  );

  assert.equal(task.status, 'ASSIGNED');
  assert.equal(task.assigneeHasTaskManagerAccess, false);
  assert.equal(notifications.length, 0);
});

test('assigning staff with an active role-bearing account sends a task notification', async () => {
  const { service, notifications } = createService({ accountStatus: 'ACTIVE' });
  const task = await service.create(
    {
      title: 'Production batch assignment',
      taskCategory: 'PRODUCTION',
      assigneeStaffId,
      startDate: new Date().toISOString(),
      dueDate: new Date(Date.now() + 86400000).toISOString(),
    },
    senderStaffId,
  );

  assert.equal(task.assigneeHasTaskManagerAccess, true);
  assert.equal(notifications.length, 1);
  assert.equal(notifications[0].userId, 'user-assignee');
  assert.equal(notifications[0].module, 'TASK');
});

test('active accounts without a Task Manager role do not receive notifications', async () => {
  const { service, notifications } = createService({ accountStatus: 'NO_ROLE' });
  const task = await service.create(
    {
      title: 'Production batch assignment',
      taskCategory: 'PRODUCTION',
      assigneeStaffId,
    },
    senderStaffId,
  );

  assert.equal(task.assigneeHasTaskManagerAccess, false);
  assert.equal(notifications.length, 0);
});

test('assigning inactive staff is rejected', async () => {
  const { service } = createService();
  service.prisma.staff.findFirst = async ({ where }) =>
    where.id === senderStaffId ? { id: senderStaffId } : null;

  await assert.rejects(
    service.create(
      { title: 'Production batch assignment', assigneeStaffId },
      senderStaffId,
    ),
    /active Admin-verified system user/,
  );
});
