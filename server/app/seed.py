"""Clean database initializer for ATTENIX.

No sample departments, classes, students, requests, or notifications are seeded.
Keeps only the 'Super admin' bootstrap account (password read from SUPER_ADMIN_PASSWORD
env var, never hardcoded) and preserves any real accounts/records created by admins.
"""
from __future__ import annotations

import os
from werkzeug.security import generate_password_hash

from .models import (
    AttendanceRequestRecord,
    AuditEvent,
    CalendarState,
    Department,
    NotificationRecord,
    SessionRecord,
    SessionRosterLink,
    Student,
    User,
    db,
)

LEGACY_SAMPLE_IDENTIFIERS = [
    "kavitha.s@college.edu",
    "arjun.23bca014@college.edu",
    "meena.dc@college.edu",
    "senthil.hod@college.edu",
    "principal@college.edu",
    "admin@college.edu",
]

LEGACY_SAMPLE_SESSION_IDS = [
    "S-DO4-P1",
    "S-DO4-P2",
    "S-DO4-P3",
    "S-DO4-P4",
    "S-DO4-P5",
]

LEGACY_SAMPLE_REQUEST_IDS = ["REQ-101", "REQ-102", "REQ-103"]
LEGACY_SAMPLE_NOTIF_IDS = ["N1", "N2", "N3"]


def ensure_super_admin_only() -> None:
    """Remove all legacy sample accounts and ensure only real accounts + 'Super admin' exist."""
    User.query.filter(User.identifier.in_(LEGACY_SAMPLE_IDENTIFIERS)).delete(synchronize_session=False)

    existing = User.query.filter_by(identifier="super admin").first()
    env_pw = (os.getenv("SUPER_ADMIN_PASSWORD") or "").strip()

    if existing is None:
        if env_pw:
            db.session.add(
                User(
                    identifier="super admin",
                    employee_id="SA001",
                    full_name="Super admin",
                    tamil_name="சூப்பர் அட்மின்",
                    designation="Super Admin",
                    employment_status="Permanent",
                    approval_status="Approved",
                    password_hash=generate_password_hash(env_pw),
                    roles="superAdmin",
                    active_role="superAdmin",
                    department="Platform Ops",
                    is_active=True,
                    must_change_password=True,
                )
            )
    else:
        existing.full_name = "Super admin"
        existing.roles = "superAdmin"
        existing.active_role = "superAdmin"
        existing.is_active = True
        if env_pw:
            existing.password_hash = generate_password_hash(env_pw)
    db.session.commit()


def clear_legacy_sample_data() -> None:
    """Idempotently remove previously seeded fictional demo rows from Neon PostgreSQL.

    Does NOT touch any real accounts or custom records created by users.
    """
    # 1. Remove sample session roster links and sample sessions
    SessionRosterLink.query.filter(
        SessionRosterLink.session_id.in_(LEGACY_SAMPLE_SESSION_IDS)
    ).delete(synchronize_session=False)
    SessionRecord.query.filter(
        SessionRecord.id.in_(LEGACY_SAMPLE_SESSION_IDS)
    ).delete(synchronize_session=False)

    # 2. Remove sample students created by the original seed
    sample_prefixes = ("III-BCA-A-", "III-BCA-B-", "II-BCA-A-", "I-CS-A-", "II-CS-B-")
    for prefix in sample_prefixes:
        sample_ids = [s.id for s in Student.query.filter(Student.id.like(f"{prefix}%")).all()]
        if sample_ids:
            SessionRosterLink.query.filter(SessionRosterLink.student_id.in_(sample_ids)).delete(synchronize_session=False)
            Student.query.filter(Student.id.in_(sample_ids)).delete(synchronize_session=False)

    # 3. Remove sample requests, notifications, and seeded audit entries
    AttendanceRequestRecord.query.filter(
        AttendanceRequestRecord.id.in_(LEGACY_SAMPLE_REQUEST_IDS)
    ).delete(synchronize_session=False)
    NotificationRecord.query.filter(
        NotificationRecord.id.in_(LEGACY_SAMPLE_NOTIF_IDS)
    ).delete(synchronize_session=False)

    # 4. Remove untouched/sample-assigned default seeded departments
    for code, default_name in [("BCA", "Computer Applications (BCA)"), ("CS", "Computer Science (CS)")]:
        dept = Department.query.filter_by(code=code, name=default_name).first()
        hod_name = (dept.assigned_hod or "").strip().upper() if dept else ""
        if dept and not dept.department_email and (not hod_name or hod_name.startswith("SAMPLE")):
            # Keep real user-customized departments; remove only leftover seeded ones
            db.session.delete(dept)

    # 5. Remove seeded sample audit text lines
    for phrase in (
        "Database initialized with fictional demo seed",
        "Period I register opened for II BCA",
        "Calendar check: Day Order IV active",
    ):
        AuditEvent.query.filter(AuditEvent.message.like(f"%{phrase}%")).delete(synchronize_session=False)

    db.session.commit()


def seed_database() -> None:
    """Clean out sample data, keep Super admin & real user records, ensure CalendarState exists."""
    ensure_super_admin_only()
    clear_legacy_sample_data()
    if CalendarState.query.first() is None:
        db.session.add(
            CalendarState(
                college_date_label="Tue, 29 Dec 2026",
                current_day_order=1,
                working_saturday_confirmed=False,
            )
        )
        db.session.commit()
