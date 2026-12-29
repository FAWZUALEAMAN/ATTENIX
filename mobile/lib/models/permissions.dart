import '../models/attenix_models.dart';

enum CreationAccess { allow, approvalRequired, deny }

/// ATTENIX Account Creation, Role Appointment & Disablement Permission Matrix.
///
/// SA        -> Department, Principal, DA/HOD, DC, Faculty, Bulk Faculty (NOT Students)
/// Principal -> Department, DA/HOD, DC, Faculty, Bulk Faculty, Students, Bulk Students
/// DA/HOD    -> DC, Faculty, Bulk Faculty, Students, Bulk Students (own dept)
/// DC        -> Students, Bulk Students; Faculty/Bulk Faculty require HOD approval
/// HOD = Faculty + DA · DC = Faculty + DC
class AttenixPermissions {
  static const Map<String, Map<UserRole, CreationAccess>> creationMatrix = {
    'add_department': {
      UserRole.superAdmin: CreationAccess.allow,
      UserRole.principal: CreationAccess.allow,
    },
    'appoint_principal': {
      UserRole.superAdmin: CreationAccess.allow,
    },
    'appoint_hod': {
      UserRole.superAdmin: CreationAccess.allow,
      UserRole.principal: CreationAccess.allow,
    },
    'appoint_dc': {
      UserRole.superAdmin: CreationAccess.allow,
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
    },
    'add_faculty': {
      UserRole.superAdmin: CreationAccess.allow,
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.approvalRequired,
    },
    'bulk_upload_faculty': {
      UserRole.superAdmin: CreationAccess.allow,
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.approvalRequired,
    },
    'add_students': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.allow,
      UserRole.faculty: CreationAccess.allow,
    },
    'bulk_upload_students': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.allow,
      UserRole.faculty: CreationAccess.allow,
    },
  };

  static const Map<String, Set<UserRole>> disablementMatrix = {
    'principal': {UserRole.superAdmin},
    'departmentAdmin': {UserRole.superAdmin, UserRole.principal},
    'departmentCoordinator': {UserRole.superAdmin, UserRole.principal, UserRole.departmentAdmin},
    'faculty': {UserRole.superAdmin, UserRole.principal, UserRole.departmentAdmin},
    'student': {UserRole.principal, UserRole.departmentAdmin, UserRole.departmentCoordinator},
  };

  static CreationAccess creationAccess(String action, UserRole role) {
    return creationMatrix[action]?[role] ?? CreationAccess.deny;
  }

  static bool canCreate(String action, UserRole role) {
    return creationAccess(action, role) != CreationAccess.deny;
  }

  static bool canDisable(UserRole actor, String targetRoleKey) {
    return disablementMatrix[targetRoleKey]?.contains(actor) ?? false;
  }

  static const List<(String, String)> matrixLabels = [
    ('Department', 'add_department'),
    ('Principal', 'appoint_principal'),
    ('DA/HOD', 'appoint_hod'),
    ('DC', 'appoint_dc'),
    ('Faculty', 'add_faculty'),
    ('Student', 'add_students'),
    ('Bulk faculty upload', 'bulk_upload_faculty'),
    ('Bulk student upload', 'bulk_upload_students'),
  ];
}
