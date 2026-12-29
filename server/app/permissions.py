"""ATTENIX Account Creation, Role Appointment & Disablement Permission Matrix.

Updated Matrix:
  Create / Appoint      SA   Principal  DA/HOD  DC   Faculty  Student
  Department            ✅   ✅         ❌      ❌   ❌       ❌
  Principal             ✅   ❌         ❌      ❌   ❌       ❌
  DA/HOD                ✅   ✅         ❌      ❌   ❌       ❌
  DC                    ✅   ✅         ✅      ❌   ❌       ❌
  Faculty               ✅   ✅         ✅      🟡   ❌       ❌
  Student               ❌   ✅         ✅      ✅   ❌       ❌
  Bulk faculty upload   ✅   ✅         ✅      🟡   ❌       ❌
  Bulk student upload   ❌   ✅         ✅      ✅   ❌       ❌

Multiple roles:
  - HOD  = faculty + departmentAdmin (DA)
  - DC   = faculty + departmentCoordinator (DC)
Replacing an HOD removes departmentAdmin while retaining the faculty account & history.
"""
from __future__ import annotations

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
        "superAdmin": "allow",
        "principal": "allow",
        "departmentAdmin": "deny",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "appoint_dc": {
        "superAdmin": "allow",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "deny",
        "faculty": "deny",
        "student": "deny",
    },
    "add_faculty": {
        "superAdmin": "allow",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "approval_required",
        "faculty": "deny",
        "student": "deny",
    },
    "bulk_upload_faculty": {
        "superAdmin": "allow",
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
        "faculty": "allow",
        "student": "deny",
    },
    "bulk_upload_students": {
        "superAdmin": "deny",
        "principal": "allow",
        "departmentAdmin": "allow",
        "departmentCoordinator": "allow",
        "faculty": "allow",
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
    "departmentAdmin": {"superAdmin", "principal"},
    "departmentCoordinator": {"superAdmin", "principal", "departmentAdmin"},
    "faculty": {"superAdmin", "principal", "departmentAdmin"},
    "student": {"principal", "departmentAdmin", "departmentCoordinator"},
}


def check_creation_permission(action: str, actor_role: str) -> str:
    return CREATION_MATRIX.get(action, {}).get(actor_role, "deny")


def can_disable_account(actor_role: str, target_role: str) -> bool:
    return actor_role in DISABLEMENT_MATRIX.get(target_role, set())
