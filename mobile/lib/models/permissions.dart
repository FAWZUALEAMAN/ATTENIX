import '../models/attenix_models.dart';

enum CreationAccess { allow, approvalRequired, deny }

/// ATTENIX Account Creation & Disablement Permission Matrix.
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
      UserRole.principal: CreationAccess.allow,
    },
    'appoint_dc': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
    },
    'add_faculty': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.approvalRequired,
    },
    'bulk_upload_faculty': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.approvalRequired,
    },
    'add_students': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.allow,
    },
    'bulk_upload_students': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.allow,
    },
    'assign_interdepartmental_faculty': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
    },
    'create_classes_sections': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.allow,
    },
    'assign_class_tutors': {
      UserRole.principal: CreationAccess.allow,
      UserRole.departmentAdmin: CreationAccess.allow,
      UserRole.departmentCoordinator: CreationAccess.approvalRequired,
    },
  };

  static const Map<String, Set<UserRole>> disablementMatrix = {
    'principal': {UserRole.superAdmin},
    'departmentAdmin': {UserRole.principal},
    'departmentCoordinator': {UserRole.principal, UserRole.departmentAdmin},
    'faculty': {UserRole.principal, UserRole.departmentAdmin},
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
    ('Add department', 'add_department'),
    ('Appoint Principal', 'appoint_principal'),
    ('Appoint HOD', 'appoint_hod'),
    ('Appoint DC', 'appoint_dc'),
    ('Add faculty', 'add_faculty'),
    ('Bulk upload faculty', 'bulk_upload_faculty'),
    ('Add students', 'add_students'),
    ('Bulk upload students', 'bulk_upload_students'),
    ('Assign interdepartmental faculty', 'assign_interdepartmental_faculty'),
    ('Create classes & sections', 'create_classes_sections'),
    ('Assign class tutors', 'assign_class_tutors'),
  ];
}
