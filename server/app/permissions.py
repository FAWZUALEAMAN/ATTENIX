"""ATTENIX Account Creation & Disablement Permission Matrix.

Matches the institutional hierarchy:
  Super Admin -> Principal, Departments
  Principal   -> Departments, HOD, (DC, Faculty, Students)
  HOD (DA)    -> DC, Faculty, Students (within own department)
  DC          -> Students (direct), Faculty & Class Tutors (requires HOD approval)
  Faculty/Stu -> No account creation; no independent self-registration.

HOD and DC positions are appointed onto existing faculty accounts without duplicates.
"""
from __future__ import annotations


# Values: 'allow', 'approval_required', 'deny'
CREATION_MATRIX: dict[str, dict[str, str]] = {
    "add_department": {
        "superAdmin": "allow",
        "principal": "allow",
        "departmentAdmin": "deny",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "appoint_principal": {
        "superAdmin": "allow",
        "principal": "deny",
        "departmentAdmin": "deny",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "appoint_hod": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "deny",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "appoint_dc": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "add_faculty": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "approval_required",
        "faculty": "deny",
        "student": "deny",
    },
    "bulk_upload_faculty": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "approval_required",
        "faculty": "deny",
        "student": "deny",
    },
    "add_students": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "allow",
        "faculty": "deny",
        "student": "deny",
    },
    "bulk_upload_students": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "allow",
        "faculty": "deny",
        "student": "deny",
    },
    "assign_interdepartmental_faculty": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "create_classes_sections": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "allow",
        "faculty": "deny",
        "student": "deny",
    },
    "assign_class_tutors": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "approval_required",
        "faculty": "deny",
        "student": "deny",
    },
}


DISABLEMENT_MATRIX: dict[str, set[str]] = {
    "principal": {"superAdmin"},
    "departmentAdmin": {"principal"},
    "departmentCoordinator": {"principal", "departmentAdmin"},
    "faculty": {"principal", "departmentAdmin"},
    "student": {"principal", "departmentAdmin", "departmentCoordinator"},
}


def check_creation_permission(action: str, actor_role: str) -> str:
    return CREATION_MATRIX.get(action, {}).get(actor_role, "deny")


def can_disable_account(actor_role: str, target_role: str) -> bool:
    return actor_role in DISABLEMENT_MATRIX.get(target_role, set())
