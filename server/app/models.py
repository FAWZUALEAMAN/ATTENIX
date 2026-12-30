"""SQLAlchemy 2.0 relational models for ATTENIX (PostgreSQL / Neon & SQLite dev)."""
from __future__ import annotations

from datetime import datetime, timezone
from flask_sqlalchemy import SQLAlchemy

db = SQLAlchemy()


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


class User(db.Model):
    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    identifier = db.Column(db.String(160), unique=True, nullable=False, index=True)
    employee_id = db.Column(db.String(40), nullable=True, index=True)
    full_name = db.Column(db.String(160), nullable=False)
    tamil_name = db.Column(db.String(160), nullable=False, default="")
    designation = db.Column(db.String(120), nullable=False, default="Assistant Professor")
    mobile_number = db.Column(db.String(40), nullable=False, default="")
    dob = db.Column(db.String(32), nullable=False, default="")
    date_of_joining = db.Column(db.String(32), nullable=False, default="")
    employment_status = db.Column(db.String(32), nullable=False, default="Permanent")  # Permanent/Temporary/Guest
    approval_status = db.Column(db.String(40), nullable=False, default="Approved")  # Approved/Pending HOD Approval
    password_hash = db.Column(db.String(256), nullable=False)
    roles = db.Column(db.String(256), nullable=False, default="faculty")  # comma-separated
    active_role = db.Column(db.String(48), nullable=False, default="faculty")
    department = db.Column(db.String(80), nullable=False, default="")
    profile_image = db.Column(db.Text, nullable=False, default="")
    address = db.Column(db.Text, nullable=False, default="")
    bio = db.Column(db.String(280), nullable=False, default="")
    is_active = db.Column(db.Boolean, nullable=False, default=True)
    must_change_password = db.Column(db.Boolean, nullable=False, default=False)
    created_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)

    def role_list(self) -> list[str]:
        return [r.strip() for r in self.roles.split(",") if r.strip()]

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "identifier": self.identifier,
            "employee_id": self.employee_id or f"FAC{self.id:03d}",
            "full_name": self.full_name,
            "tamil_name": self.tamil_name,
            "designation": self.designation,
            "mobile_number": self.mobile_number,
            "dob": self.dob,
            "date_of_joining": self.date_of_joining,
            "employment_status": self.employment_status,
            "approval_status": self.approval_status,
            "roles": self.role_list(),
            "active_role": self.active_role,
            "department": self.department,
            "profile_image": self.profile_image or "",
            "address": self.address or "",
            "bio": self.bio or "",
            "is_active": self.is_active,
            "must_change_password": self.must_change_password,
        }


class Department(db.Model):
    __tablename__ = "departments"

    id = db.Column(db.Integer, primary_key=True)
    code = db.Column(db.String(24), unique=True, nullable=False)
    name = db.Column(db.String(160), nullable=False)
    programme_name = db.Column(db.String(160), nullable=False, default="")
    degree_type = db.Column(db.String(16), nullable=False, default="UG")  # UG / PG
    course_duration = db.Column(db.String(32), nullable=False, default="3 Years")
    num_semesters = db.Column(db.Integer, nullable=False, default=6)
    sections_count = db.Column(db.Integer, nullable=False, default=6)
    department_email = db.Column(db.String(160), nullable=False, default="")
    assigned_hod = db.Column(db.String(160), nullable=False, default="")
    first_period_submitted = db.Column(db.Integer, nullable=False, default=0)
    first_period_total = db.Column(db.Integer, nullable=False, default=6)
    confirmed_present_pct = db.Column(db.Integer, nullable=False, default=90)
    pending_requests = db.Column(db.Integer, nullable=False, default=0)
    is_closed_today = db.Column(db.Boolean, nullable=False, default=False)

    def to_dict(self) -> dict:
        return {
            "code": self.code,
            "name": self.name,
            "programme_name": self.programme_name or self.name,
            "degree_type": self.degree_type,
            "course_duration": self.course_duration,
            "num_semesters": self.num_semesters,
            "sections": self.sections_count,
            "department_email": self.department_email,
            "assigned_hod": self.assigned_hod,
            "first_period_submitted": self.first_period_submitted,
            "first_period_total": self.first_period_total,
            "confirmed_present_pct": self.confirmed_present_pct,
            "pending_requests": self.pending_requests,
            "is_closed_today": self.is_closed_today,
        }


class CalendarState(db.Model):
    __tablename__ = "calendar_state"

    id = db.Column(db.Integer, primary_key=True)
    college_date_label = db.Column(db.String(64), nullable=False, default="Tue, 29 Dec 2026")
    current_day_order = db.Column(db.Integer, nullable=False, default=4)
    working_saturday_confirmed = db.Column(db.Boolean, nullable=False, default=False)
    updated_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)


class Student(db.Model):
    __tablename__ = "students"

    id = db.Column(db.String(40), primary_key=True)
    reg_no = db.Column(db.String(40), unique=True, nullable=False, index=True)
    roll_number = db.Column(db.String(40), nullable=False, default="")
    name = db.Column(db.String(160), nullable=False)
    tamil_name = db.Column(db.String(160), nullable=False, default="")
    department = db.Column(db.String(40), nullable=False)
    year = db.Column(db.String(16), nullable=False, default="III")
    section = db.Column(db.String(16), nullable=False)
    dob = db.Column(db.String(32), nullable=False, default="")
    email = db.Column(db.String(160), nullable=False, default="")
    mobile = db.Column(db.String(40), nullable=False, default="")
    admission_year = db.Column(db.String(16), nullable=False, default="2024")
    academic_year = db.Column(db.String(32), nullable=False, default="2026-2027")
    current_semester = db.Column(db.Integer, nullable=False, default=5)
    effective_admission_date = db.Column(db.String(32), nullable=False, default="")
    student_status = db.Column(db.String(32), nullable=False, default="Active")
    username = db.Column(db.String(120), nullable=True, index=True)
    password_hash = db.Column(db.String(256), nullable=False, default="")
    profile_image = db.Column(db.Text, nullable=False, default="")
    address = db.Column(db.Text, nullable=False, default="")
    bio = db.Column(db.String(280), nullable=False, default="")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "reg_no": self.reg_no,
            "roll_number": self.roll_number,
            "username": self.username or self.reg_no,
            "name": self.name,
            "tamil_name": self.tamil_name,
            "department": self.department,
            "year": self.year,
            "section": self.section,
            "dob": self.dob,
            "email": self.email,
            "mobile": self.mobile,
            "admission_year": self.admission_year,
            "academic_year": self.academic_year,
            "current_semester": self.current_semester,
            "effective_admission_date": self.effective_admission_date,
            "student_status": self.student_status,
            "profile_image": self.profile_image or "",
            "address": self.address or "",
            "bio": self.bio or "",
        }


class SessionRecord(db.Model):
    __tablename__ = "sessions"

    id = db.Column(db.String(48), primary_key=True)
    period = db.Column(db.Integer, nullable=False)
    time_range = db.Column(db.String(64), nullable=False)
    start_time = db.Column(db.String(32), nullable=False)
    class_title = db.Column(db.String(120), nullable=False)
    subject = db.Column(db.String(160), nullable=False)
    faculty_name = db.Column(db.String(160), nullable=False)
    room = db.Column(db.String(80), nullable=False)
    department = db.Column(db.String(40), nullable=False)
    sections_csv = db.Column(db.String(64), nullable=False, default="A")
    is_combined = db.Column(db.Boolean, nullable=False, default=False)
    is_substitute = db.Column(db.Boolean, nullable=False, default=False)
    is_mandatory = db.Column(db.Boolean, nullable=False, default=False)
    activity_type = db.Column(db.String(80), nullable=False, default="Same as scheduled")
    topic = db.Column(db.String(256), nullable=False, default="")
    remarks = db.Column(db.String(256), nullable=False, default="")
    change_reason = db.Column(db.String(256), nullable=False, default="")
    submission_state = db.Column(db.String(40), nullable=False, default="notStarted")
    first_accepted_utc = db.Column(db.DateTime(timezone=True), nullable=True)
    operation_id = db.Column(db.String(120), nullable=True, index=True)
    revision = db.Column(db.Integer, nullable=False, default=0)


class SessionRosterLink(db.Model):
    __tablename__ = "session_roster"

    id = db.Column(db.Integer, primary_key=True)
    session_id = db.Column(db.String(48), db.ForeignKey("sessions.id"), nullable=False, index=True)
    student_id = db.Column(db.String(40), db.ForeignKey("students.id"), nullable=False)
    mark = db.Column(db.String(16), nullable=False, default="unmarked")  # unmarked, present, absent, late, od
    arrival_time = db.Column(db.String(32), nullable=True)
    updated_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)


class SubmissionConflict(db.Model):
    __tablename__ = "submission_conflicts"

    id = db.Column(db.Integer, primary_key=True)
    session_id = db.Column(db.String(48), nullable=False, index=True)
    operation_id = db.Column(db.String(120), nullable=False)
    device_id = db.Column(db.String(120), nullable=False, default="android")
    marks_json = db.Column(db.Text, nullable=False)
    review_status = db.Column(db.String(48), nullable=False, default="held_for_da_review")
    created_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)


class AttendanceRequestRecord(db.Model):
    __tablename__ = "attendance_requests"

    id = db.Column(db.String(40), primary_key=True)
    req_type = db.Column(db.String(80), nullable=False)
    date_label = db.Column(db.String(64), nullable=False)
    period_label = db.Column(db.String(120), nullable=False)
    applicant_name = db.Column(db.String(160), nullable=False)
    department = db.Column(db.String(40), nullable=False)
    reason = db.Column(db.Text, nullable=False)
    has_attachment = db.Column(db.Boolean, nullable=False, default=False)
    status = db.Column(db.String(64), nullable=False, default="Pending DC")
    decision_note = db.Column(db.Text, nullable=False, default="")
    timeline_json = db.Column(db.Text, nullable=False, default="[]")
    created_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)


class NotificationRecord(db.Model):
    __tablename__ = "notifications"

    id = db.Column(db.String(64), primary_key=True)
    title = db.Column(db.String(180), nullable=False)
    body = db.Column(db.Text, nullable=False)
    time_label = db.Column(db.String(48), nullable=False, default="Just now")
    is_today = db.Column(db.Boolean, nullable=False, default=True)
    unread = db.Column(db.Boolean, nullable=False, default=True)
    tag = db.Column(db.String(48), nullable=False, default="Alert")
    created_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)


class AuditEvent(db.Model):
    __tablename__ = "audit_events"

    id = db.Column(db.Integer, primary_key=True)
    message = db.Column(db.Text, nullable=False)
    actor = db.Column(db.String(120), nullable=False, default="system")
    created_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)


class DepartmentAccessGrant(db.Model):
    """Cross-department student/session visibility grant across ALL departments.

    A user from another department CANNOT view a target department's students
    unless the target department's DA/HOD approves OR the target department's
    DC enables access for specific years and classes/sections only.
    """
    __tablename__ = "department_access_grants"

    id = db.Column(db.Integer, primary_key=True)
    requester_identifier = db.Column(db.String(160), nullable=False, index=True)
    requester_name = db.Column(db.String(160), nullable=False, default="")
    requester_department = db.Column(db.String(40), nullable=False, index=True)
    target_department = db.Column(db.String(40), nullable=False, index=True)
    allowed_years = db.Column(db.String(64), nullable=False, default="")     # e.g. "I,II" (empty = all years)
    allowed_sections = db.Column(db.String(64), nullable=False, default="")  # e.g. "A,B"  (empty = all sections)
    reason = db.Column(db.Text, nullable=False, default="")
    status = db.Column(db.String(32), nullable=False, default="pending")  # pending | approved | rejected | revoked
    reviewed_by = db.Column(db.String(160), nullable=False, default="")
    created_at_utc = db.Column(db.DateTime(timezone=True), nullable=False, default=utc_now)
    reviewed_at_utc = db.Column(db.DateTime(timezone=True), nullable=True)

    def year_list(self) -> list[str]:
        return [x.strip().upper() for x in (self.allowed_years or "").split(",") if x.strip()]

    def section_list(self) -> list[str]:
        return [x.strip().upper() for x in (self.allowed_sections or "").split(",") if x.strip()]

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "requester_identifier": self.requester_identifier,
            "requester_name": self.requester_name,
            "requester_department": self.requester_department,
            "target_department": self.target_department,
            "allowed_years": self.year_list(),
            "allowed_sections": self.section_list(),
            "reason": self.reason,
            "status": self.status,
            "reviewed_by": self.reviewed_by,
            "created_at_utc": self.created_at_utc.isoformat() if self.created_at_utc else None,
            "reviewed_at_utc": self.reviewed_at_utc.isoformat() if self.reviewed_at_utc else None,
        }

