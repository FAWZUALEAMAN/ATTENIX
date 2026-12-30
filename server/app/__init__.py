"""ATTENIX Flask Application Factory.

Exposes versioned REST API under /api/v1 backed by Neon PostgreSQL (or local SQLite
when DATABASE_URL is unset) and a status home page at /.
"""
from __future__ import annotations

import json
import os
from datetime import datetime, timedelta, timezone


def _normalize_database_url(raw: str | None) -> str:
    if not raw or not raw.strip():
        return "sqlite:///attenix_dev.db"
    url = raw.strip()
    if url.startswith("postgres://"):
        url = "postgresql+psycopg://" + url[len("postgres://"):]
    elif url.startswith("postgresql://") and "+psycopg" not in url:
        url = "postgresql+psycopg://" + url[len("postgresql://"):]
    return url


def _format_ist_now() -> str:
    ist = datetime.now(timezone.utc) + timedelta(hours=5, minutes=30)
    return ist.strftime("%I:%M %p IST")


def _dob_to_password(raw_dob: str | None) -> str:
    """Normalize a date of birth string (e.g. '20-02-2007' or '20/02/2007') to 'DDMMYYYY'."""
    if not raw_dob:
        return ""
    return "".join(ch for ch in str(raw_dob) if ch.isdigit())


def create_app():
    import jwt
    from flask import Blueprint, Flask, jsonify, render_template, request
    from werkzeug.security import check_password_hash

    from .models import (
        AttendanceRequestRecord,
        AuditEvent,
        CalendarState,
        Department,
        DepartmentAccessGrant,
        NotificationRecord,
        SessionRecord,
        SessionRosterLink,
        Student,
        SubmissionConflict,
        User,
        db,
    )
    from .seed import seed_database

    app = Flask(__name__)
    secret_key = os.getenv("SECRET_KEY") or "dev-only-change-me"
    app.config["SECRET_KEY"] = secret_key
    app.config["SQLALCHEMY_DATABASE_URI"] = _normalize_database_url(os.getenv("DATABASE_URL"))
    app.config["SQLALCHEMY_TRACK_MODIFICATIONS"] = False
    app.config["SQLALCHEMY_ENGINE_OPTIONS"] = {"pool_pre_ping": True}

    db.init_app(app)

    db_status = {"connected": False, "error": None, "engine": "unknown"}
    with app.app_context():
        try:
            db.create_all()
            dialect = db.engine.dialect.name
            if dialect == "postgresql":
                from sqlalchemy import text
                alter_stmts = [
                    # users
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS employee_id VARCHAR(40)",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS designation VARCHAR(120) NOT NULL DEFAULT 'Assistant Professor'",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS mobile_number VARCHAR(40) NOT NULL DEFAULT ''",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS dob VARCHAR(32) NOT NULL DEFAULT ''",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS date_of_joining VARCHAR(32) NOT NULL DEFAULT ''",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS employment_status VARCHAR(32) NOT NULL DEFAULT 'Permanent'",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS approval_status VARCHAR(40) NOT NULL DEFAULT 'Approved'",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS must_change_password BOOLEAN NOT NULL DEFAULT FALSE",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS profile_image TEXT NOT NULL DEFAULT ''",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS address TEXT NOT NULL DEFAULT ''",
                    "ALTER TABLE users ADD COLUMN IF NOT EXISTS bio VARCHAR(280) NOT NULL DEFAULT ''",
                    # departments
                    "ALTER TABLE departments ADD COLUMN IF NOT EXISTS programme_name VARCHAR(160) NOT NULL DEFAULT ''",
                    "ALTER TABLE departments ADD COLUMN IF NOT EXISTS degree_type VARCHAR(16) NOT NULL DEFAULT 'UG'",
                    "ALTER TABLE departments ADD COLUMN IF NOT EXISTS course_duration VARCHAR(32) NOT NULL DEFAULT '3 Years'",
                    "ALTER TABLE departments ADD COLUMN IF NOT EXISTS num_semesters INTEGER NOT NULL DEFAULT 6",
                    "ALTER TABLE departments ADD COLUMN IF NOT EXISTS department_email VARCHAR(160) NOT NULL DEFAULT ''",
                    "ALTER TABLE departments ADD COLUMN IF NOT EXISTS assigned_hod VARCHAR(160) NOT NULL DEFAULT ''",
                    # students
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS roll_number VARCHAR(40) NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS year VARCHAR(16) NOT NULL DEFAULT 'III'",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS dob VARCHAR(32) NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS email VARCHAR(160) NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS mobile VARCHAR(40) NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS admission_year VARCHAR(16) NOT NULL DEFAULT '2024'",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS academic_year VARCHAR(32) NOT NULL DEFAULT '2026-2027'",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS current_semester INTEGER NOT NULL DEFAULT 5",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS effective_admission_date VARCHAR(32) NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS student_status VARCHAR(32) NOT NULL DEFAULT 'Active'",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS username VARCHAR(120)",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS password_hash VARCHAR(256) NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS profile_image TEXT NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS address TEXT NOT NULL DEFAULT ''",
                    "ALTER TABLE students ADD COLUMN IF NOT EXISTS bio VARCHAR(280) NOT NULL DEFAULT ''",
                    # department_access_grants
                    "ALTER TABLE department_access_grants ADD COLUMN IF NOT EXISTS allowed_years VARCHAR(64) NOT NULL DEFAULT ''",
                    "ALTER TABLE department_access_grants ADD COLUMN IF NOT EXISTS allowed_sections VARCHAR(64) NOT NULL DEFAULT ''",
                ]
                with db.engine.begin() as conn:
                    for stmt in alter_stmts:
                        conn.execute(text(stmt))
            seed_database()
            db_status["connected"] = True
            db_status["engine"] = dialect
        except Exception as exc:  # pragma: no cover - surfaced via /api/v1/health
            db_status["connected"] = False
            db_status["error"] = str(exc)

    def _issue_token(user: User) -> str:
        now = datetime.now(timezone.utc)
        payload = {
            "sub": str(user.id),
            "identifier": user.identifier,
            "roles": user.role_list(),
            "iat": int(now.timestamp()),
            "exp": int((now + timedelta(hours=12)).timestamp()),
        }
        return jwt.encode(payload, app.config["SECRET_KEY"], algorithm="HS256")

    def _get_auth_claims() -> dict | None:
        auth = request.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            return None
        token = auth[7:].strip()
        try:
            return jwt.decode(token, app.config["SECRET_KEY"], algorithms=["HS256"])
        except Exception:
            return None

    def _get_auth_user() -> User | None:
        data = _get_auth_claims()
        if not data:
            return None
        try:
            uid = int(data["sub"])
            return db.session.get(User, uid)
        except Exception:
            return None

    def _allowed_departments(auth_user: User | None, claims: dict | None) -> set[str] | None:
        """Return None for unrestricted college-wide access (SA/Principal),
        a set of uppercase department codes for department-scoped users
        (own dept + DA-approved DepartmentAccessGrant targets),
        or an empty set for unauthenticated callers / students."""
        if not auth_user:
            return set()
        roles = set(auth_user.role_list())
        if "superAdmin" in roles or "principal" in roles:
            return None
        allowed = set()
        if auth_user.department and auth_user.department.strip():
            allowed.add(auth_user.department.strip().upper())
        grants = DepartmentAccessGrant.query.filter_by(
            requester_identifier=auth_user.identifier.lower(),
            status="approved",
        ).all()
        for g in grants:
            if g.target_department:
                allowed.add(g.target_department.strip().upper())
        return allowed

    def _normalize_csv_list(val) -> str:
        if isinstance(val, list):
            items = [str(x).strip().upper() for x in val if str(x).strip()]
        else:
            items = [x.strip().upper() for x in str(val or "").split(",") if x.strip()]
        return ",".join(dict.fromkeys(items))

    def _student_access_rules(auth_user: User | None) -> dict[str, dict[str, set[str] | None]] | None:
        """Return None for unrestricted (SA/Principal), or mapping:
        DEPT_CODE -> {"years": set[str]|None, "sections": set[str]|None}
        where None means ALL years / ALL sections in that department.
        Applies uniformly to ALL departments (11+)."""
        if not auth_user:
            return {}
        roles = set(auth_user.role_list())
        if "superAdmin" in roles or "principal" in roles:
            return None
        rules: dict[str, dict[str, set[str] | None]] = {}
        own_dept = (auth_user.department or "").strip().upper()
        if own_dept:
            rules[own_dept] = {"years": None, "sections": None}
        grants = DepartmentAccessGrant.query.filter_by(
            requester_identifier=auth_user.identifier.lower(),
            status="approved",
        ).all()
        for g in grants:
            td = (g.target_department or "").strip().upper()
            if not td:
                continue
            gy = set(g.year_list()) if g.year_list() else None
            gs = set(g.section_list()) if g.section_list() else None
            if td not in rules:
                rules[td] = {"years": gy, "sections": gs}
            else:
                cur = rules[td]
                cur["years"] = None if (cur["years"] is None or gy is None) else (cur["years"] | gy)
                cur["sections"] = None if (cur["sections"] is None or gs is None) else (cur["sections"] | gs)
        return rules

    def _student_matches_rules(st: Student, rules: dict[str, dict[str, set[str] | None]] | None) -> bool:
        if rules is None:
            return True
        dept = (st.department or "").strip().upper()
        rule = rules.get(dept)
        if not rule:
            return False
        if rule["years"] is not None and (st.year or "").strip().upper() not in rule["years"]:
            return False
        if rule["sections"] is not None and (st.section or "").strip().upper() not in rule["sections"]:
            return False
        return True

    def _is_student_token(claims: dict | None) -> bool:
        return bool(claims and "student" in (claims.get("roles") or []) and len(claims.get("roles") or []) == 1)

    def _serialize_session(sess: SessionRecord) -> dict:
        links = (
            db.session.query(SessionRosterLink, Student)
            .join(Student, SessionRosterLink.student_id == Student.id)
            .filter(SessionRosterLink.session_id == sess.id)
            .order_by(Student.reg_no.asc())
            .all()
        )
        roster = [
            {
                "id": st.id,
                "reg_no": st.reg_no,
                "name": st.name,
                "tamil_name": st.tamil_name,
                "section": st.section,
                "mark": link.mark,
                "arrival_time": link.arrival_time,
            }
            for link, st in links
        ]
        return {
            "id": sess.id,
            "period": sess.period,
            "time_range": sess.time_range,
            "start_time": sess.start_time,
            "class_title": sess.class_title,
            "subject": sess.subject,
            "faculty_name": sess.faculty_name,
            "room": sess.room,
            "department": sess.department,
            "sections": [x.strip() for x in sess.sections_csv.split(",") if x.strip()],
            "is_combined": sess.is_combined,
            "is_substitute": sess.is_substitute,
            "is_mandatory": sess.is_mandatory,
            "activity_type": sess.activity_type,
            "topic": sess.topic,
            "remarks": sess.remarks,
            "change_reason": sess.change_reason,
            "submission_state": sess.submission_state,
            "first_accepted_utc": sess.first_accepted_utc.isoformat() if sess.first_accepted_utc else None,
            "operation_id": sess.operation_id,
            "revision": sess.revision,
            "roster": roster,
        }

    def _serialize_all_sessions(sessions: list[SessionRecord]) -> list[dict]:
        """Batch-load all roster links & students in 1 query (eliminates N+1 lag on Neon)."""
        if not sessions:
            return []
        session_ids = [s.id for s in sessions]
        links = (
            db.session.query(SessionRosterLink, Student)
            .join(Student, SessionRosterLink.student_id == Student.id)
            .filter(SessionRosterLink.session_id.in_(session_ids))
            .order_by(Student.reg_no.asc())
            .all()
        )
        by_session: dict[str, list[dict]] = {sid: [] for sid in session_ids}
        for link, st in links:
            by_session.setdefault(link.session_id, []).append({
                "id": st.id,
                "reg_no": st.reg_no,
                "name": st.name,
                "tamil_name": st.tamil_name,
                "section": st.section,
                "mark": link.mark,
                "arrival_time": link.arrival_time,
            })
        return [
            {
                "id": sess.id,
                "period": sess.period,
                "time_range": sess.time_range,
                "start_time": sess.start_time,
                "class_title": sess.class_title,
                "subject": sess.subject,
                "faculty_name": sess.faculty_name,
                "room": sess.room,
                "department": sess.department,
                "sections": [x.strip() for x in sess.sections_csv.split(",") if x.strip()],
                "is_combined": sess.is_combined,
                "is_substitute": sess.is_substitute,
                "is_mandatory": sess.is_mandatory,
                "activity_type": sess.activity_type,
                "topic": sess.topic,
                "remarks": sess.remarks,
                "change_reason": sess.change_reason,
                "submission_state": sess.submission_state,
                "first_accepted_utc": sess.first_accepted_utc.isoformat() if sess.first_accepted_utc else None,
                "operation_id": sess.operation_id,
                "revision": sess.revision,
                "roster": by_session.get(sess.id, []),
            }
            for sess in sessions
        ]

    api_bp = Blueprint("api_v1", __name__, url_prefix="/api/v1")

    @api_bp.before_request
    def handle_preflight():
        if request.method == "OPTIONS":
            resp = app.make_default_options_response()
            resp.headers["Access-Control-Allow-Origin"] = "*"
            resp.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
            resp.headers["Access-Control-Allow-Methods"] = "GET, POST, PATCH, DELETE, OPTIONS"
            return resp

    @api_bp.after_request
    def add_cors_headers(resp):
        resp.headers["Access-Control-Allow-Origin"] = "*"
        resp.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
        resp.headers["Access-Control-Allow-Methods"] = "GET, POST, PATCH, DELETE, OPTIONS"
        return resp

    def _safe_int(val, default: int) -> int:
        try:
            if val is None or str(val).strip() == "":
                return default
            return int(val)
        except Exception:
            return default

    def _verify_hash(stored_hash: str | None, candidate: str) -> bool:
        if not stored_hash:
            return False
        try:
            return check_password_hash(stored_hash, candidate)
        except Exception:
            return False

    @api_bp.errorhandler(Exception)
    def handle_api_error(exc):
        import traceback
        from werkzeug.exceptions import HTTPException
        if isinstance(exc, HTTPException):
            return jsonify({"error": exc.name.lower().replace(" ", "_"), "message": exc.description}), exc.code
        db.session.rollback()
        traceback.print_exc()
        return jsonify({
            "error": "internal_server_error",
            "message": f"Server error ({type(exc).__name__}). Please try again.",
            "detail": str(exc)[:240],
        }), 500

    @api_bp.route("/health", methods=["GET"])
    def health():
        counts = {}
        connected = db_status["connected"]
        err = db_status["error"]
        try:
            counts = {
                "users": User.query.count(),
                "sessions": SessionRecord.query.count(),
                "students": Student.query.count(),
                "requests": AttendanceRequestRecord.query.count(),
            }
            connected = True
            err = None
        except Exception as exc:
            connected = False
            err = str(exc)

        return jsonify({
            "status": "ok" if connected else "degraded",
            "service": "ATTENIX API",
            "version": "1.1.0",
            "db_connected": connected,
            "db_engine": db_status["engine"],
            "db_error": err,
            "counts": counts,
            "server_time_utc": datetime.now(timezone.utc).isoformat(),
            "college_timezone": os.getenv("COLLEGE_TIMEZONE", "Asia/Kolkata"),
            "edit_window_seconds": int(os.getenv("EDIT_WINDOW_SECONDS", "300")),
        })

    @api_bp.route("/auth/login", methods=["POST"])
    def login():
        from sqlalchemy import func
        data = request.get_json(silent=True) or {}
        identifier = (data.get("identifier") or "").strip()
        ident_lower = identifier.lower()
        password = (data.get("password") or "").strip()
        if not identifier:
            return jsonify({"error": "identifier_required", "message": "Student ID, Faculty ID, or username is required."}), 400

        # 1. Try User table by identifier (email / 'super admin') OR employee_id (faculty ID)
        user = User.query.filter(
            User.is_active.is_(True),
            db.or_(
                func.lower(User.identifier) == ident_lower,
                func.lower(func.coalesce(User.employee_id, "")) == ident_lower,
            ),
        ).first()

        if user:
            pw_ok = _verify_hash(user.password_hash, password)
            if not pw_ok and user.active_role != "superAdmin" and user.dob:
                # Also accept DOB normalized as DDMMYYYY
                if _dob_to_password(password) == _dob_to_password(user.dob) and len(_dob_to_password(password)) == 8:
                    pw_ok = True
            if not pw_ok:
                return jsonify({"error": "invalid_credentials", "message": "Invalid ID or password (use DOB as DDMMYYYY)."}), 401
            token = _issue_token(user)
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Sign-in: {user.identifier}", actor=user.identifier))
            db.session.commit()
            return jsonify({
                "mode": "live",
                "access_token": token,
                "must_change_password": user.must_change_password,
                "user": user.to_dict(),
            })

        # 2. Try Student table by Registration No., Roll No., Username, or Email with custom password or DOB (DDMMYYYY)
        student = Student.query.filter(
            db.or_(
                func.lower(Student.reg_no) == ident_lower,
                func.lower(func.coalesce(Student.roll_number, "")) == ident_lower,
                func.lower(func.coalesce(Student.username, "")) == ident_lower,
                func.lower(func.coalesce(Student.email, "")) == ident_lower,
            )
        ).first()

        if student:
            pw_ok = False
            if student.password_hash:
                pw_ok = _verify_hash(student.password_hash, password)
            if not pw_ok:
                expected_dob_pw = _dob_to_password(student.dob)
                provided_pw = _dob_to_password(password)
                pw_ok = bool(expected_dob_pw and len(expected_dob_pw) == 8 and provided_pw == expected_dob_pw)
            if not pw_ok:
                return jsonify({"error": "invalid_credentials", "message": "Invalid Student ID/username or password (default: DOB as DDMMYYYY)."}), 401
            now = datetime.now(timezone.utc)
            token = jwt.encode(
                {
                    "sub": student.id,
                    "identifier": student.reg_no,
                    "roles": ["student"],
                    "iat": int(now.timestamp()),
                    "exp": int((now + timedelta(hours=12)).timestamp()),
                },
                app.config["SECRET_KEY"],
                algorithm="HS256",
            )
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Student sign-in: {student.reg_no}", actor=student.reg_no))
            db.session.commit()
            return jsonify({
                "mode": "live",
                "access_token": token,
                "must_change_password": False,
                "user": {
                    "id": student.id,
                    "identifier": student.username or student.reg_no,
                    "username": student.username or student.reg_no,
                    "reg_no": student.reg_no,
                    "full_name": student.name,
                    "tamil_name": student.tamil_name,
                    "email": student.email,
                    "mobile_number": student.mobile,
                    "dob": student.dob,
                    "profile_image": student.profile_image or "",
                    "address": student.address or "",
                    "bio": student.bio or "",
                    "roles": ["student"],
                    "active_role": "student",
                    "department": student.department,
                    "is_active": True,
                },
            })

        return jsonify({"error": "invalid_credentials", "message": "Account not found. Check Student ID / Faculty ID and DOB (DDMMYYYY)."}), 401

    @api_bp.route("/auth/change-password", methods=["POST"])
    def change_password():
        from werkzeug.security import generate_password_hash
        user = _get_auth_user()
        data = request.get_json(silent=True) or {}
        if not user:
            ident = str(data.get("identifier") or "").strip().lower()
            curr_pw = str(data.get("current_password") or "")
            if ident and curr_pw:
                cand = User.query.filter_by(identifier=ident, is_active=True).first()
                if cand and _verify_hash(cand.password_hash, curr_pw):
                    user = cand
        if not user:
            return jsonify({"error": "unauthorized", "message": "Valid session token or current password required."}), 401
        new_pw = str(data.get("new_password") or "")
        if len(new_pw) < 8:
            return jsonify({"error": "weak_password", "message": "New password must be at least 8 characters."}), 400
        user.password_hash = generate_password_hash(new_pw)
        user.must_change_password = False
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Password changed: {user.identifier}", actor=user.identifier))
        db.session.commit()
        return jsonify({"status": "ok", "must_change_password": False, "user": user.to_dict()})

    @api_bp.route("/me", methods=["GET", "PATCH"])
    def me():
        from sqlalchemy import func
        from werkzeug.security import generate_password_hash
        claims = _get_auth_claims()
        if not claims:
            return jsonify({"error": "unauthorized", "message": "Sign in required."}), 401

        is_student = _is_student_token(claims)
        user = None if is_student else _get_auth_user()
        student = db.session.get(Student, str(claims.get("sub") or "")) if is_student else None
        if not user and not student:
            return jsonify({"error": "unauthorized", "message": "Account not found."}), 401

        def _student_profile_dict(st: Student) -> dict:
            return {
                "id": st.id,
                "identifier": st.username or st.reg_no,
                "username": st.username or st.reg_no,
                "reg_no": st.reg_no,
                "full_name": st.name,
                "tamil_name": st.tamil_name,
                "email": st.email,
                "mobile_number": st.mobile,
                "dob": st.dob,
                "profile_image": st.profile_image or "",
                "address": st.address or "",
                "bio": st.bio or "",
                "roles": ["student"],
                "active_role": "student",
                "department": st.department,
                "is_active": True,
            }

        if request.method == "GET":
            return jsonify({"user": _student_profile_dict(student) if is_student else user.to_dict()})

        # PATCH
        if user and "superAdmin" in user.role_list():
            return jsonify({"error": "super_admin_profile_locked", "message": "Self-profile editing is disabled for Super Admin."}), 403

        data = request.get_json(silent=True) or {}

        # Profile image size guard (~600 KB)
        if "profile_image" in data:
            img = str(data.get("profile_image") or "").strip()
            if len(img) > 650_000:
                return jsonify({"error": "image_too_large", "message": "Profile image is too large (max ~450 KB)."}), 400
            if img and not (img.startswith("data:image/") or img.startswith("https://") or img.startswith("http://")):
                return jsonify({"error": "invalid_image", "message": "Profile image must be an uploaded image or http(s) URL."}), 400

        new_pw = str(data.get("new_password") or "").strip()
        curr_pw = str(data.get("current_password") or "").strip()
        if new_pw:
            if len(new_pw) < 6:
                return jsonify({"error": "weak_password", "message": "New password must be at least 6 characters."}), 400
            if is_student:
                pw_ok = bool(student.password_hash and _verify_hash(student.password_hash, curr_pw))
                if not pw_ok:
                    dob_pw = _dob_to_password(student.dob)
                    pw_ok = bool(dob_pw and len(dob_pw) == 8 and _dob_to_password(curr_pw) == dob_pw)
                if not pw_ok:
                    return jsonify({"error": "invalid_current_password", "message": "Current password (or DOB DDMMYYYY) is incorrect."}), 400
                student.password_hash = generate_password_hash(new_pw)
            else:
                pw_ok = _verify_hash(user.password_hash, curr_pw)
                if not pw_ok and user.dob:
                    dob_pw = _dob_to_password(user.dob)
                    pw_ok = bool(dob_pw and len(dob_pw) == 8 and _dob_to_password(curr_pw) == dob_pw)
                if not pw_ok:
                    return jsonify({"error": "invalid_current_password", "message": "Current password (or DOB DDMMYYYY) is incorrect."}), 400
                user.password_hash = generate_password_hash(new_pw)
                user.must_change_password = False

        if is_student:
            if "username" in data or "identifier" in data:
                new_un = str(data.get("username") if "username" in data else data.get("identifier") or "").strip().lower()
                if new_un and new_un != (student.username or "").lower():
                    if new_un == "super admin":
                        return jsonify({"error": "reserved_username", "message": "That username is reserved."}), 400
                    clash_u = User.query.filter(func.lower(User.identifier) == new_un).first()
                    clash_s = Student.query.filter(func.lower(func.coalesce(Student.username, "")) == new_un, Student.id != student.id).first()
                    if clash_u or clash_s:
                        return jsonify({"error": "username_taken", "message": "That username is already in use."}), 409
                    student.username = new_un
            if "full_name" in data and str(data["full_name"]).strip():
                student.name = str(data["full_name"]).strip()
            if "tamil_name" in data:
                student.tamil_name = str(data["tamil_name"]).strip()
            if "mobile_number" in data or "mobile" in data:
                student.mobile = str(data.get("mobile_number") if "mobile_number" in data else data.get("mobile") or "").strip()
            if "email" in data:
                student.email = str(data["email"]).strip()
            if "address" in data:
                student.address = str(data["address"]).strip()
            if "bio" in data:
                student.bio = str(data["bio"]).strip()[:280]
            if "profile_image" in data:
                student.profile_image = str(data["profile_image"]).strip()
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Student profile updated: {student.reg_no}", actor=student.reg_no))
            db.session.commit()
            return jsonify({"status": "ok", "user": _student_profile_dict(student)})

        # Non-Super-Admin User (Principal / DA / DC / Faculty)
        new_token = None
        if "username" in data or "identifier" in data:
            new_un = str(data.get("username") if "username" in data else data.get("identifier") or "").strip().lower()
            if new_un and new_un != user.identifier.lower():
                if new_un == "super admin":
                    return jsonify({"error": "reserved_username", "message": "That username is reserved."}), 400
                clash_u = User.query.filter(func.lower(User.identifier) == new_un, User.id != user.id).first()
                clash_s = Student.query.filter(func.lower(func.coalesce(Student.username, "")) == new_un).first()
                if clash_u or clash_s:
                    return jsonify({"error": "username_taken", "message": "That username is already in use."}), 409
                user.identifier = new_un
                new_token = _issue_token(user)
        if "full_name" in data and str(data["full_name"]).strip():
            user.full_name = str(data["full_name"]).strip()
        if "tamil_name" in data:
            user.tamil_name = str(data["tamil_name"]).strip()
        if "mobile_number" in data or "mobile" in data:
            user.mobile_number = str(data.get("mobile_number") if "mobile_number" in data else data.get("mobile") or "").strip()
        if "address" in data:
            user.address = str(data["address"]).strip()
        if "bio" in data:
            user.bio = str(data["bio"]).strip()[:280]
        if "profile_image" in data:
            user.profile_image = str(data["profile_image"]).strip()
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Profile updated: {user.identifier}", actor=user.identifier))
        db.session.commit()
        resp = {"status": "ok", "user": user.to_dict()}
        if new_token:
            resp["access_token"] = new_token
        return jsonify(resp)

    @api_bp.route("/bootstrap", methods=["GET"])
    def bootstrap():
        from sqlalchemy import func
        claims = _get_auth_claims()
        auth_user = _get_auth_user()
        allowed_depts = _allowed_departments(auth_user, claims)
        is_student = _is_student_token(claims)

        cal = CalendarState.query.first()
        depts = Department.query.order_by(Department.code.asc()).all()
        notifs = NotificationRecord.query.order_by(NotificationRecord.created_at_utc.desc()).all()
        audits = AuditEvent.query.order_by(AuditEvent.id.desc()).limit(30).all() if auth_user else []

        if allowed_depts is None:
            # College-wide authority: Super Admin & Principal
            sessions = SessionRecord.query.order_by(SessionRecord.period.asc()).all()
            reqs = AttendanceRequestRecord.query.order_by(AttendanceRequestRecord.created_at_utc.desc()).all()
            users = User.query.order_by(User.id.asc()).all()
            students = Student.query.order_by(Student.reg_no.asc()).all()
            grants = DepartmentAccessGrant.query.order_by(DepartmentAccessGrant.created_at_utc.desc()).all()
        elif is_student and claims:
            # Students ONLY see their own record — never other students
            reg_no = str(claims.get("identifier") or "").strip().lower()
            students = Student.query.filter(func.lower(Student.reg_no) == reg_no).all()
            own_dept = students[0].department.upper() if students else ""
            sessions = SessionRecord.query.filter(func.upper(SessionRecord.department) == own_dept).order_by(SessionRecord.period.asc()).all() if own_dept else []
            reqs = AttendanceRequestRecord.query.filter(func.upper(AttendanceRequestRecord.department) == own_dept).order_by(AttendanceRequestRecord.created_at_utc.desc()).all() if own_dept else []
            users = []
            grants = []
        elif allowed_depts:
            # Department-scoped (HOD/DA, DC, Faculty): own dept + approved cross-dept grants (year & section scoped!)
            access_rules = _student_access_rules(auth_user)
            sessions = SessionRecord.query.filter(func.upper(SessionRecord.department).in_(allowed_depts)).order_by(SessionRecord.period.asc()).all()
            reqs = AttendanceRequestRecord.query.filter(func.upper(AttendanceRequestRecord.department).in_(allowed_depts)).order_by(AttendanceRequestRecord.created_at_utc.desc()).all()
            users = User.query.filter(func.upper(User.department).in_(allowed_depts)).order_by(User.id.asc()).all()
            cand_students = Student.query.filter(func.upper(Student.department).in_(allowed_depts)).order_by(Student.reg_no.asc()).all()
            students = [st for st in cand_students if _student_matches_rules(st, access_rules)]
            user_dept = (auth_user.department or "").strip().upper()
            user_roles = set(auth_user.role_list())
            if ("departmentAdmin" in user_roles or "departmentCoordinator" in user_roles) and user_dept:
                grants = DepartmentAccessGrant.query.filter(
                    db.or_(
                        func.upper(DepartmentAccessGrant.target_department) == user_dept,
                        func.lower(DepartmentAccessGrant.requester_identifier) == auth_user.identifier.lower(),
                    )
                ).order_by(DepartmentAccessGrant.created_at_utc.desc()).all()
            else:
                grants = DepartmentAccessGrant.query.filter(
                    func.lower(DepartmentAccessGrant.requester_identifier) == auth_user.identifier.lower()
                ).order_by(DepartmentAccessGrant.created_at_utc.desc()).all()
        else:
            # Unauthenticated: NEVER expose student, session, user, or request records
            sessions = []
            reqs = []
            users = []
            students = []
            grants = []

        return jsonify({
            "mode": "live",
            "server_time_utc": datetime.now(timezone.utc).isoformat(),
            "last_sync_label": _format_ist_now(),
            "allowed_departments": sorted(allowed_depts) if allowed_depts is not None else "all",
            "calendar": {
                "college_date_label": cal.college_date_label if cal else "Tue, 29 Dec 2026",
                "current_day_order": cal.current_day_order if cal else 4,
                "working_saturday_confirmed": cal.working_saturday_confirmed if cal else False,
            },
            "departments": [d.to_dict() for d in depts],
            "sessions": _serialize_all_sessions(sessions),
            "users": [u.to_dict() for u in users],
            "students": [st.to_dict() for st in students],
            "access_grants": [g.to_dict() for g in grants],
            "requests": [
                {
                    "id": r.id,
                    "type": r.req_type,
                    "date": r.date_label,
                    "period_label": r.period_label,
                    "applicant_name": r.applicant_name,
                    "department": r.department,
                    "reason": r.reason,
                    "has_attachment": r.has_attachment,
                    "status": r.status,
                    "decision_note": r.decision_note,
                    "timeline": json.loads(r.timeline_json or "[]"),
                }
                for r in reqs
            ],
            "notifications": [
                {
                    "id": n.id,
                    "title": n.title,
                    "body": n.body,
                    "time_label": n.time_label,
                    "is_today": n.is_today,
                    "unread": n.unread,
                    "tag": n.tag,
                }
                for n in notifs
            ],
            "audit_events": [a.message for a in audits],
        })

    @api_bp.route("/sessions/<session_id>/submissions", methods=["POST"])
    def submit_register(session_id: str):
        data = request.get_json(silent=True) or {}
        op_id = (data.get("operation_id") or "").strip()
        device_id = (data.get("device_id") or "android").strip()
        marks_map = data.get("marks") or {}  # { student_id: {"mark": "present", "arrival_time": ...} }
        details_only = bool(data.get("details_only", False))

        if not op_id:
            return jsonify({"error": "operation_id_required"}), 400

        sess = db.session.get(SessionRecord, session_id)
        if not sess:
            return jsonify({"error": "session_not_found"}), 404

        now = datetime.now(timezone.utc)
        edit_window = int(os.getenv("EDIT_WINDOW_SECONDS", "300"))

        # Idempotent retry for identical operation_id
        if sess.operation_id == op_id and sess.first_accepted_utc is not None:
            return jsonify({
                "status": "idempotent_replay",
                "submission_id": f"SUB-{op_id}",
                "session_id": session_id,
                "revision": sess.revision,
                "first_accepted_utc": sess.first_accepted_utc.isoformat(),
                "edit_window_seconds": edit_window,
            }), 200

        # If already accepted previously, enforce 300s edit window strictly
        if sess.first_accepted_utc is not None:
            accepted_at = sess.first_accepted_utc
            if accepted_at.tzinfo is None:
                accepted_at = accepted_at.replace(tzinfo=timezone.utc)
            elapsed = (now - accepted_at).total_seconds()
            if elapsed >= edit_window:
                # Hold incoming conflicting/late edit for DA review without overwriting
                conflict = SubmissionConflict(
                    session_id=session_id,
                    operation_id=op_id,
                    device_id=device_id,
                    marks_json=json.dumps(marks_map),
                )
                db.session.add(conflict)
                db.session.add(AuditEvent(
                    message=f"{_format_ist_now()} · Edit blocked/held for DA review on {sess.class_title} (op {op_id})",
                    actor=device_id,
                ))
                db.session.commit()
                return jsonify({
                    "error": "edit_window_expired",
                    "message": "300-second edit window has expired. Proposed changes held for correction review.",
                    "conflict_id": conflict.id,
                }), 409

        # Apply marks atomically
        if not details_only and isinstance(marks_map, dict):
            links = SessionRosterLink.query.filter_by(session_id=session_id).all()
            for link in links:
                if link.student_id in marks_map:
                    entry = marks_map[link.student_id]
                    if isinstance(entry, dict):
                        link.mark = str(entry.get("mark", link.mark))
                        link.arrival_time = entry.get("arrival_time")
                    else:
                        link.mark = str(entry)
                    link.updated_at_utc = now

        if "topic" in data:
            sess.topic = str(data.get("topic") or "")
        if "activity_type" in data:
            sess.activity_type = str(data.get("activity_type") or "Same as scheduled")
        if "change_reason" in data:
            sess.change_reason = str(data.get("change_reason") or "")

        if sess.first_accepted_utc is None:
            sess.first_accepted_utc = now
            sess.operation_id = op_id
        sess.revision += 1
        sess.submission_state = "submitted"

        # Update department P1 counter if Period 1
        if sess.is_mandatory:
            dept = Department.query.filter_by(code=sess.department).first()
            if dept and dept.first_period_submitted < dept.first_period_total:
                dept.first_period_submitted = min(dept.first_period_total, dept.first_period_submitted + 1)

        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Submitted P{sess.period} {sess.class_title} (rev {sess.revision}, op {op_id})",
            actor=device_id,
        ))
        db.session.commit()

        return jsonify({
            "status": "accepted",
            "submission_id": f"SUB-{sess.operation_id}",
            "session_id": session_id,
            "revision": sess.revision,
            "first_accepted_utc": sess.first_accepted_utc.isoformat(),
            "authoritative_time_utc": now.isoformat(),
            "edit_window_seconds": edit_window,
        }), 201

    @api_bp.route("/calendar/confirm-saturday", methods=["POST"])
    def confirm_saturday():
        cal = CalendarState.query.first()
        if not cal:
            cal = CalendarState()
            db.session.add(cal)
        cal.working_saturday_confirmed = True
        cal.updated_at_utc = datetime.now(timezone.utc)
        db.session.add(NotificationRecord(
            id=f"N-SAT-{int(datetime.now(timezone.utc).timestamp())}",
            title="Working Saturday confirmed",
            body="Common calendar updated: Saturday Day Order VI, next Monday Day Order I.",
            time_label="Just now",
            is_today=True,
            unread=True,
            tag="Calendar",
        ))
        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Principal confirmed working Saturday (V → VI once; Monday → I)",
            actor="principal",
        ))
        db.session.commit()
        return jsonify({"working_saturday_confirmed": True})

    @api_bp.route("/calendar/day-order", methods=["POST"])
    def update_day_order():
        cal = CalendarState.query.first()
        if not cal:
            cal = CalendarState()
            db.session.add(cal)
        data = request.get_json(silent=True) or {}
        if "current_day_order" in data:
            order = int(data["current_day_order"])
            if 1 <= order <= 6:
                cal.current_day_order = order
        if "college_date_label" in data and str(data["college_date_label"]).strip():
            cal.college_date_label = str(data["college_date_label"]).strip()
        if "working_saturday_confirmed" in data:
            cal.working_saturday_confirmed = bool(data["working_saturday_confirmed"])
        cal.updated_at_utc = datetime.now(timezone.utc)
        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Calendar updated: {cal.college_date_label} · Day Order {cal.current_day_order}",
            actor=str(data.get("actor_role") or "principal"),
        ))
        db.session.commit()
        return jsonify({
            "college_date_label": cal.college_date_label,
            "current_day_order": cal.current_day_order,
            "working_saturday_confirmed": cal.working_saturday_confirmed,
        })

    @api_bp.route("/requests", methods=["GET", "POST"])
    def requests_route():
        if request.method == "GET":
            from sqlalchemy import func
            claims = _get_auth_claims()
            auth_user = _get_auth_user()
            allowed_depts = _allowed_departments(auth_user, claims)
            if allowed_depts is None:
                reqs = AttendanceRequestRecord.query.order_by(AttendanceRequestRecord.created_at_utc.desc()).all()
            elif allowed_depts:
                reqs = AttendanceRequestRecord.query.filter(func.upper(AttendanceRequestRecord.department).in_(allowed_depts)).order_by(AttendanceRequestRecord.created_at_utc.desc()).all()
            else:
                reqs = []
            return jsonify({
                "requests": [
                    {
                        "id": r.id,
                        "type": r.req_type,
                        "date": r.date_label,
                        "period_label": r.period_label,
                        "applicant_name": r.applicant_name,
                        "department": r.department,
                        "reason": r.reason,
                        "has_attachment": r.has_attachment,
                        "status": r.status,
                        "decision_note": r.decision_note,
                        "timeline": json.loads(r.timeline_json or "[]"),
                    }
                    for r in reqs
                ]
            })

        data = request.get_json(silent=True) or {}
        req_id = f"REQ-{AttendanceRequestRecord.query.count() + 101}"
        date_label = str(data.get("date") or "Tue, 29 Dec 2026")
        req_type = str(data.get("type") or "Attendance Correction")
        rec = AttendanceRequestRecord(
            id=req_id,
            req_type=req_type,
            date_label=date_label,
            period_label=str(data.get("period_label") or "Period I"),
            applicant_name=str(data.get("applicant_name") or "Student"),
            department=str(data.get("department") or ""),
            reason=str(data.get("reason") or "Submitted via ATTENIX app"),
            has_attachment=bool(data.get("has_attachment", False)),
            status="Pending DC",
            timeline_json=json.dumps([f"Submitted on {date_label} · Waiting DC verification"]),
        )
        db.session.add(rec)
        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Request {req_id} ({req_type}) submitted by {rec.applicant_name}",
            actor=rec.applicant_name,
        ))
        db.session.commit()
        return jsonify({"id": rec.id, "status": rec.status}), 201

    @api_bp.route("/requests/<req_id>/decision", methods=["POST"])
    def request_decision(req_id: str):
        rec = db.session.get(AttendanceRequestRecord, req_id)
        if not rec:
            return jsonify({"error": "request_not_found"}), 404
        data = request.get_json(silent=True) or {}
        next_status = str(data.get("status") or "Verified (Pending DA)")
        note = str(data.get("note") or "")
        actor = str(data.get("actor") or "ADMIN")
        rec.status = next_status
        rec.decision_note = note
        tl = json.loads(rec.timeline_json or "[]")
        tl.append(f"{next_status} by {actor}: {note}".strip())
        rec.timeline_json = json.dumps(tl)
        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Request {req_id} → {next_status} by {actor}",
            actor=actor,
        ))
        db.session.commit()
        return jsonify({"id": rec.id, "status": rec.status})

    @api_bp.route("/requests/<req_id>/withdraw", methods=["POST"])
    def request_withdraw(req_id: str):
        rec = db.session.get(AttendanceRequestRecord, req_id)
        if not rec:
            return jsonify({"error": "request_not_found"}), 404
        rec.status = "Withdrawn"
        tl = json.loads(rec.timeline_json or "[]")
        tl.append("Withdrawn by requester")
        rec.timeline_json = json.dumps(tl)
        db.session.commit()
        return jsonify({"id": rec.id, "status": rec.status})

    @api_bp.route("/notifications/<notif_id>/read", methods=["POST"])
    def mark_notif_read(notif_id: str):
        n = db.session.get(NotificationRecord, notif_id)
        if not n:
            return jsonify({"error": "notification_not_found"}), 404
        n.unread = False
        db.session.commit()
        return jsonify({"id": n.id, "unread": False})

    # ── Request Edit / Delete (while pending or withdrawn) ──
    @api_bp.route("/requests/<req_id>", methods=["PATCH", "DELETE"])
    def request_item(req_id: str):
        rec = db.session.get(AttendanceRequestRecord, req_id)
        if not rec:
            return jsonify({"error": "request_not_found"}), 404
        if rec.status in ("Approved", "Rejected"):
            return jsonify({"error": "immutable_after_decision", "message": "Decided requests cannot be modified or deleted."}), 409
        if request.method == "DELETE":
            db.session.delete(rec)
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Deleted request {req_id}", actor="user"))
            db.session.commit()
            return jsonify({"deleted": req_id})
        data = request.get_json(silent=True) or {}
        if "type" in data:
            rec.req_type = str(data["type"])
        if "date" in data:
            rec.date_label = str(data["date"])
        if "period_label" in data:
            rec.period_label = str(data["period_label"])
        if "reason" in data:
            rec.reason = str(data["reason"])
        tl = json.loads(rec.timeline_json or "[]")
        tl.append(f"Edited on {_format_ist_now()}")
        rec.timeline_json = json.dumps(tl)
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Edited request {req_id}", actor="user"))
        db.session.commit()
        return jsonify({"id": rec.id, "status": rec.status})

    # ── Departments CRUD (Super Admin & Principal only) ──
    @api_bp.route("/departments", methods=["GET", "POST"])
    def departments_route():
        from .permissions import check_creation_permission
        if request.method == "GET":
            return jsonify({"departments": [d.to_dict() for d in Department.query.order_by(Department.code.asc()).all()]})
        data = request.get_json(silent=True) or {}
        actor_role = str(data.get("actor_role") or "principal")
        if check_creation_permission("add_department", actor_role) != "allow":
            return jsonify({"error": "permission_denied", "message": "Only Super Admin and Principal can add departments."}), 403
        code = str(data.get("code") or "").strip().upper()
        name = str(data.get("name") or "").strip()
        if not code or not name:
            return jsonify({"error": "code_and_name_required"}), 400
        if Department.query.filter_by(code=code).first():
            return jsonify({"error": "department_exists"}), 409
        dept = Department(
            code=code,
            name=name,
            programme_name=str(data.get("programme_name") or name).strip(),
            degree_type=str(data.get("degree_type") or "UG").strip().upper(),
            course_duration=str(data.get("course_duration") or "3 Years").strip(),
            num_semesters=_safe_int(data.get("num_semesters"), 6),
            sections_count=_safe_int(data.get("sections"), 4),
            department_email=str(data.get("department_email") or "").strip(),
            assigned_hod=str(data.get("assigned_hod") or "").strip(),
            first_period_submitted=_safe_int(data.get("first_period_submitted"), 0),
            first_period_total=_safe_int(data.get("first_period_total"), _safe_int(data.get("sections"), 4)),
            confirmed_present_pct=_safe_int(data.get("confirmed_present_pct"), 0),
            pending_requests=_safe_int(data.get("pending_requests"), 0),
            is_closed_today=bool(data.get("is_closed_today", False)),
        )
        db.session.add(dept)
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Created department {code} ({name}, {dept.degree_type})", actor=actor_role))
        db.session.commit()
        return jsonify(dept.to_dict()), 201

    @api_bp.route("/departments/<code>", methods=["PATCH", "DELETE"])
    def department_item(code: str):
        dept = Department.query.filter_by(code=code.upper()).first()
        if not dept:
            return jsonify({"error": "department_not_found"}), 404
        if request.method == "DELETE":
            db.session.delete(dept)
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Deleted department {code.upper()}", actor="admin"))
            db.session.commit()
            return jsonify({"deleted": code.upper()})
        data = request.get_json(silent=True) or {}
        for field in ("name", "programme_name", "degree_type", "course_duration", "department_email", "assigned_hod"):
            if field in data:
                setattr(dept, field, str(data[field]).strip())
        if "num_semesters" in data:
            dept.num_semesters = _safe_int(data["num_semesters"], dept.num_semesters)
        if "sections" in data:
            dept.sections_count = _safe_int(data["sections"], dept.sections_count)
        if "first_period_total" in data:
            dept.first_period_total = _safe_int(data["first_period_total"], dept.first_period_total)
        if "is_closed_today" in data:
            dept.is_closed_today = bool(data["is_closed_today"])
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Updated department {dept.code}", actor="admin"))
        db.session.commit()
        return jsonify(dept.to_dict())

    # ── Students / Roster CRUD & Bulk Upload ──
    @api_bp.route("/students", methods=["GET", "POST"])
    def students_route():
        from sqlalchemy import func
        from .permissions import check_creation_permission
        claims = _get_auth_claims()
        auth_user = _get_auth_user()
        allowed_depts = _allowed_departments(auth_user, claims)
        if request.method == "GET":
            if allowed_depts is None:
                q = Student.query.order_by(Student.reg_no.asc()).all()
            elif _is_student_token(claims) and claims:
                reg = str(claims.get("identifier") or "").strip().lower()
                q = Student.query.filter(func.lower(Student.reg_no) == reg).all()
            elif allowed_depts:
                access_rules = _student_access_rules(auth_user)
                cand = Student.query.filter(func.upper(Student.department).in_(allowed_depts)).order_by(Student.reg_no.asc()).all()
                q = [st for st in cand if _student_matches_rules(st, access_rules)]
            else:
                return jsonify({"error": "unauthorized", "message": "Sign in to view student records."}), 401
            return jsonify({"students": [st.to_dict() for st in q]})
        data = request.get_json(silent=True) or {}
        actor_roles = auth_user.role_list() if auth_user else [str(data.get("actor_role") or "departmentCoordinator")]
        if not any(check_creation_permission("add_students", r) == "allow" for r in actor_roles):
            return jsonify({"error": "permission_denied", "message": "Only Principal, DA/HOD, DC, or Faculty can add students."}), 403
        actor_role = auth_user.active_role if auth_user else actor_roles[0]
        reg_no = str(data.get("reg_no") or "").strip().upper()
        name = str(data.get("name") or "").strip()
        dept = str(data.get("department") or (auth_user.department if auth_user else "")).strip().upper()
        if auth_user and allowed_depts is not None and dept not in allowed_depts:
            return jsonify({"error": "cross_department_denied", "message": f"You can only add students to your own department ({auth_user.department}) unless approved by {dept} DA."}), 403
        sec = str(data.get("section") or "A").strip().upper()
        if not reg_no or not name:
            return jsonify({"error": "reg_no_and_name_required", "message": "Registration No. and Name are required."}), 400
        if Student.query.filter_by(reg_no=reg_no).first():
            return jsonify({"error": "reg_no_exists", "message": f"Student with Registration No. {reg_no} already exists."}), 409
        sid = str(data.get("id") or f"{dept}-{sec}-{reg_no}")
        try:
            sem_val = int(data.get("current_semester") or 5)
        except Exception:
            sem_val = 5
        st = Student(
            id=sid,
            reg_no=reg_no,
            roll_number=str(data.get("roll_number") or "").strip(),
            name=name,
            tamil_name=str(data.get("tamil_name") or name).strip(),
            department=dept,
            year=str(data.get("year") or "III").strip().upper(),
            section=sec,
            dob=str(data.get("dob") or "").strip(),
            email=str(data.get("email") or "").strip(),
            mobile=str(data.get("mobile") or "").strip(),
            admission_year=str(data.get("admission_year") or "2024").strip(),
            academic_year=str(data.get("academic_year") or "2026-2027").strip(),
            current_semester=sem_val,
            effective_admission_date=str(data.get("effective_admission_date") or "").strip(),
            student_status=str(data.get("student_status") or "Active").strip(),
        )
        db.session.add(st)
        session_id = data.get("session_id")
        if session_id and db.session.get(SessionRecord, session_id):
            db.session.add(SessionRosterLink(session_id=session_id, student_id=sid, mark="unmarked"))
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Enrolled student {reg_no} ({name}) in {dept}-{st.year}-{sec}", actor=actor_role))
        db.session.commit()
        return jsonify(st.to_dict()), 201

    @api_bp.route("/students/bulk", methods=["POST"])
    def students_bulk():
        """Bulk import matching: S.No | Registration No. | Name | Department | Year | Section | DOB | Email | Mobile"""
        from .permissions import check_creation_permission
        claims = _get_auth_claims()
        auth_user = _get_auth_user()
        allowed_depts = _allowed_departments(auth_user, claims)
        data = request.get_json(silent=True) or {}
        actor_roles = auth_user.role_list() if auth_user else [str(data.get("actor_role") or "departmentCoordinator")]
        if not any(check_creation_permission("bulk_upload_students", r) == "allow" for r in actor_roles):
            return jsonify({"error": "permission_denied", "message": "Only Principal, DA/HOD, DC, or Faculty can bulk upload students."}), 403
        actor_role = auth_user.active_role if auth_user else actor_roles[0]
        default_dept = (auth_user.department if auth_user and auth_user.department else "").strip().upper()
        rows = data.get("rows") or []
        if not rows:
            return jsonify({"error": "no_rows", "message": "No valid student rows provided."}), 400
        errors: list[dict] = []
        seen_regs: set[str] = set()
        valid_students: list[Student] = []

        for idx, row in enumerate(rows, start=1):
            reg_no = str(row.get("reg_no") or "").strip().upper()
            name = str(row.get("name") or "").strip()
            # Skip CSV header row if pasted
            if reg_no in ("REGISTRATION NO.", "REG NO", "REG_NO", "REG NO."):
                continue
            dept = str(row.get("department") or default_dept).strip().upper()
            year = str(row.get("year") or "III").strip().upper()
            sec = str(row.get("section") or "A").strip().upper()
            if not reg_no or not name:
                errors.append({"row": idx, "error": "Missing Registration No. or Name"})
                continue
            if auth_user and allowed_depts is not None and dept not in allowed_depts:
                errors.append({"row": idx, "reg_no": reg_no, "error": f"Cannot add {dept} student (your scope: {', '.join(sorted(allowed_depts))})"})
                continue
            if reg_no in seen_regs or Student.query.filter_by(reg_no=reg_no).first():
                errors.append({"row": idx, "reg_no": reg_no, "error": "Duplicate Registration No."})
                continue
            seen_regs.add(reg_no)
            try:
                sem_val = int(row.get("current_semester") or 5)
            except Exception:
                sem_val = 5
            valid_students.append(Student(
                id=f"{dept}-{sec}-{reg_no}",
                reg_no=reg_no,
                name=name,
                tamil_name=str(row.get("tamil_name") or name).strip(),
                department=dept,
                year=year,
                section=sec,
                dob=str(row.get("dob") or "").strip(),
                email=str(row.get("email") or "").strip(),
                mobile=str(row.get("mobile") or "").strip(),
                admission_year=str(row.get("admission_year") or "2024").strip(),
                academic_year=str(row.get("academic_year") or "2026-2027").strip(),
                current_semester=sem_val,
                effective_admission_date=str(row.get("effective_admission_date") or "").strip(),
                student_status="Active",
            ))

        if errors:
            first_err = errors[0].get("error", "Validation failed")
            return jsonify({"error": "validation_failed", "message": f"Row {errors[0].get('row')}: {first_err}", "errors": errors, "imported": 0}), 400

        if not valid_students:
            return jsonify({"error": "no_valid_rows", "message": "No student rows found after skipping header."}), 400

        db.session.add_all(valid_students)
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Bulk enrolled {len(valid_students)} students", actor=actor_role))
        db.session.commit()
        return jsonify({"imported": len(valid_students), "students": [s.to_dict() for s in valid_students]}), 201

    @api_bp.route("/students/<student_id>", methods=["PATCH", "DELETE"])
    def student_item(student_id: str):
        from .permissions import can_disable_account
        auth_user = _get_auth_user()
        claims = _get_auth_claims()
        allowed_depts = _allowed_departments(auth_user, claims)
        st = db.session.get(Student, student_id)
        if not st:
            return jsonify({"error": "student_not_found"}), 404
        if auth_user and allowed_depts is not None and (st.department or "").strip().upper() not in allowed_depts:
            return jsonify({"error": "cross_department_denied", "message": f"Access to {st.department} student records requires {st.department} DA approval."}), 403
        if request.method == "DELETE":
            actor_role = auth_user.active_role if auth_user else (request.args.get("actor_role") or "departmentAdmin")
            if not can_disable_account(actor_role, "student"):
                return jsonify({"error": "permission_denied", "message": "Only Principal, HOD, or authorised DC can remove students."}), 403
            SessionRosterLink.query.filter_by(student_id=student_id).delete()
            db.session.delete(st)
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Removed student {st.reg_no}", actor=actor_role))
            db.session.commit()
            return jsonify({"deleted": student_id})
        data = request.get_json(silent=True) or {}
        for field in ("reg_no", "roll_number", "name", "tamil_name", "department", "year", "section", "dob", "email", "mobile", "admission_year", "academic_year", "effective_admission_date", "student_status"):
            if field in data:
                setattr(st, field, str(data[field]).strip())
        if "current_semester" in data:
            st.current_semester = int(data["current_semester"])
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Updated student {st.reg_no}", actor="admin"))
        db.session.commit()
        return jsonify(st.to_dict())

    # ── Sessions / Classes CRUD ──
    @api_bp.route("/sessions", methods=["GET", "POST"])
    def sessions_route():
        from sqlalchemy import func
        from .permissions import check_creation_permission
        if request.method == "GET":
            claims = _get_auth_claims()
            auth_user = _get_auth_user()
            allowed_depts = _allowed_departments(auth_user, claims)
            if allowed_depts is None:
                rows = SessionRecord.query.order_by(SessionRecord.period.asc()).all()
            elif allowed_depts:
                rows = SessionRecord.query.filter(func.upper(SessionRecord.department).in_(allowed_depts)).order_by(SessionRecord.period.asc()).all()
            else:
                rows = []
            return jsonify({"sessions": _serialize_all_sessions(rows)})
        data = request.get_json(silent=True) or {}
        actor_role = str(data.get("actor_role") or "departmentAdmin")
        if check_creation_permission("create_classes_sections", actor_role) != "allow":
            return jsonify({"error": "permission_denied", "message": "Only Principal, HOD, or DC can create classes/sections."}), 403
        period = int(data.get("period", 1))
        class_title = str(data.get("class_title") or "").strip()
        subject = str(data.get("subject") or "").strip()
        if not class_title or not subject:
            return jsonify({"error": "class_title_and_subject_required"}), 400
        sid = str(data.get("id") or f"S-CUSTOM-{int(datetime.now(timezone.utc).timestamp())}")
        sess = SessionRecord(
            id=sid,
            period=period,
            time_range=str(data.get("time_range") or "03:00 – 03:50"),
            start_time=str(data.get("start_time") or "03:00 PM"),
            class_title=class_title,
            subject=subject,
            faculty_name=str(data.get("faculty_name") or "Assigned Faculty"),
            room=str(data.get("room") or "Room 101"),
            department=str(data.get("department") or ""),
            sections_csv=",".join(data.get("sections", ["A"])) if isinstance(data.get("sections"), list) else str(data.get("sections_csv") or "A"),
            is_combined=bool(data.get("is_combined", False)),
            is_substitute=bool(data.get("is_substitute", False)),
            is_mandatory=bool(data.get("is_mandatory", False)),
            activity_type=str(data.get("activity_type") or "Same as scheduled"),
            topic=str(data.get("topic") or ""),
        )
        db.session.add(sess)
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Created session P{period} {class_title} ({subject})", actor=actor_role))
        db.session.commit()
        return jsonify(_serialize_session(sess)), 201

    @api_bp.route("/sessions/<session_id>", methods=["PATCH", "DELETE"])
    def session_item(session_id: str):
        sess = db.session.get(SessionRecord, session_id)
        if not sess:
            return jsonify({"error": "session_not_found"}), 404
        if request.method == "DELETE":
            if sess.submission_state in ("submitted", "locked"):
                return jsonify({"error": "cannot_delete_submitted_register", "message": "Submitted or locked registers cannot be deleted."}), 409
            SessionRosterLink.query.filter_by(session_id=session_id).delete()
            db.session.delete(sess)
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Deleted session {sess.class_title} ({sess.subject})", actor="admin"))
            db.session.commit()
            return jsonify({"deleted": session_id})
        data = request.get_json(silent=True) or {}
        for field in ("class_title", "subject", "faculty_name", "room", "time_range", "start_time", "department", "topic", "remarks", "activity_type", "change_reason"):
            if field in data:
                setattr(sess, field, str(data[field]))
        if "period" in data:
            sess.period = int(data["period"])
        if "is_substitute" in data:
            sess.is_substitute = bool(data["is_substitute"])
        if "is_combined" in data:
            sess.is_combined = bool(data["is_combined"])
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Updated session {sess.id} ({sess.class_title})", actor="admin"))
        db.session.commit()
        return jsonify(_serialize_session(sess))

    # ── Users / Faculty Accounts CRUD & Role Appointment ──
    @api_bp.route("/users", methods=["GET", "POST"])
    def users_route():
        from sqlalchemy import func
        from werkzeug.security import generate_password_hash
        from .permissions import check_creation_permission
        if request.method == "GET":
            claims = _get_auth_claims()
            auth_user = _get_auth_user()
            allowed_depts = _allowed_departments(auth_user, claims)
            if allowed_depts is None:
                rows = User.query.order_by(User.id.asc()).all()
            elif allowed_depts:
                rows = User.query.filter(func.upper(User.department).in_(allowed_depts)).order_by(User.id.asc()).all()
            else:
                rows = []
            return jsonify({"users": [u.to_dict() for u in rows]})
        data = request.get_json(silent=True) or {}
        actor_role = str(data.get("actor_role") or "principal")
        target_role = str(data.get("active_role") or "faculty")
        action = "appoint_principal" if target_role == "principal" else "add_faculty"
        perm = check_creation_permission(action, actor_role)
        if actor_role == "superAdmin" and target_role == "principal":
            pass
        elif perm == "deny":
            return jsonify({"error": "permission_denied", "message": f"{actor_role} cannot create {target_role} accounts."}), 403
        approval_status = "Pending HOD Approval" if perm == "approval_required" else "Approved"

        identifier = str(data.get("identifier") or "").strip().lower()
        full_name = str(data.get("full_name") or "").strip()
        if not identifier or not full_name:
            return jsonify({"error": "identifier_and_name_required"}), 400
        if User.query.filter_by(identifier=identifier).first():
            return jsonify({"error": "user_exists", "message": "Account already exists. Appoint HOD/DC onto the existing faculty account instead."}), 409

        dob_raw = str(data.get("dob") or "").strip()
        dob_pw = _dob_to_password(dob_raw)
        if target_role != "superAdmin":
            if len(dob_pw) != 8:
                return jsonify({"error": "dob_required", "message": "Date of birth (DD-MM-YYYY or DDMMYYYY) is required to generate the password."}), 400
            pw_hash = generate_password_hash(dob_pw)
        else:
            pw_hash = generate_password_hash(str(data.get("password") or dob_pw or "TempPass@2026"))

        u = User(
            identifier=identifier,
            employee_id=str(data.get("employee_id") or "").strip() or None,
            full_name=full_name,
            tamil_name=str(data.get("tamil_name") or "").strip(),
            designation=str(data.get("designation") or "Assistant Professor").strip(),
            mobile_number=str(data.get("mobile_number") or "").strip(),
            dob=dob_raw,
            date_of_joining=str(data.get("date_of_joining") or "").strip(),
            employment_status=str(data.get("employment_status") or "Permanent").strip(),
            approval_status=approval_status,
            password_hash=pw_hash,
            roles=target_role,
            active_role=target_role,
            department=str(data.get("department") or ""),
            is_active=approval_status == "Approved",
        )
        db.session.add(u)
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Created account {u.employee_id or identifier} ({target_role}, {approval_status})", actor=actor_role))
        db.session.commit()
        return jsonify(u.to_dict()), 201

    @api_bp.route("/users/appoint", methods=["POST"])
    def appoint_role():
        """Appoint Principal (SA), HOD (Principal), or DC (Principal/HOD) onto an existing faculty account."""
        from .permissions import check_creation_permission
        data = request.get_json(silent=True) or {}
        actor_role = str(data.get("actor_role") or "principal")
        target_role = str(data.get("target_role") or "departmentCoordinator")
        user_id = data.get("user_id")
        action_map = {"principal": "appoint_principal", "departmentAdmin": "appoint_hod", "departmentCoordinator": "appoint_dc"}
        action = action_map.get(target_role)
        if not action or check_creation_permission(action, actor_role) != "allow":
            return jsonify({"error": "permission_denied", "message": f"{actor_role} is not authorised to appoint {target_role}."}), 403
        u = db.session.get(User, int(user_id)) if user_id is not None else None
        if not u:
            return jsonify({"error": "user_not_found"}), 404
        roles = set(u.role_list())
        # DA/HOD and DC are additional roles assigned onto a faculty account
        if target_role in ("departmentAdmin", "departmentCoordinator"):
            roles.add("faculty")
        roles.add(target_role)
        u.roles = ",".join(sorted(roles))
        u.active_role = target_role
        u.is_active = True
        u.approval_status = "Approved"
        if target_role == "departmentAdmin":
            dept = Department.query.filter_by(code=u.department).first()
            if dept:
                dept.assigned_hod = u.full_name
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Appointed {u.full_name} as {target_role} (roles: {u.roles})", actor=actor_role))
        db.session.commit()
        return jsonify(u.to_dict())

    @api_bp.route("/users/<int:user_id>/revoke-role", methods=["POST"])
    def revoke_role(user_id: int):
        """Remove DA/HOD or DC privilege while retaining the faculty account and teaching history."""
        from .permissions import can_disable_account
        data = request.get_json(silent=True) or {}
        actor_role = str(data.get("actor_role") or "principal")
        role_to_remove = str(data.get("role") or "departmentAdmin")
        if role_to_remove not in ("departmentAdmin", "departmentCoordinator"):
            return jsonify({"error": "invalid_role", "message": "Only DA/HOD or DC privileges can be revoked via this route."}), 400
        if not can_disable_account(actor_role, role_to_remove):
            return jsonify({"error": "permission_denied", "message": f"{actor_role} cannot revoke {role_to_remove}."}), 403
        u = db.session.get(User, user_id)
        if not u:
            return jsonify({"error": "user_not_found"}), 404
        roles = set(u.role_list())
        roles.discard(role_to_remove)
        roles.add("faculty")
        u.roles = ",".join(sorted(roles))
        u.active_role = "faculty"
        u.is_active = True
        if role_to_remove == "departmentAdmin":
            dept = Department.query.filter_by(code=u.department).first()
            if dept and dept.assigned_hod == u.full_name:
                dept.assigned_hod = ""
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Removed {role_to_remove} from {u.full_name}; retained faculty account", actor=actor_role))
        db.session.commit()
        return jsonify(u.to_dict())

    @api_bp.route("/users/<int:user_id>", methods=["PATCH", "DELETE"])
    def user_item(user_id: int):
        from .permissions import can_disable_account
        auth_user = _get_auth_user()
        u = db.session.get(User, user_id)
        if not u:
            return jsonify({"error": "user_not_found"}), 404
        if request.method == "DELETE":
            actor_role = auth_user.active_role if auth_user else (request.args.get("actor_role") or "superAdmin")
            hard = str(request.args.get("hard") or "").lower() in ("1", "true", "yes")
            if hard:
                if "superAdmin" not in (auth_user.role_list() if auth_user else [actor_role]):
                    return jsonify({"error": "permission_denied", "message": "Only Super Admin can permanently delete accounts."}), 403
                if "superAdmin" in u.role_list():
                    return jsonify({"error": "cannot_delete_super_admin", "message": "Super Admin account cannot be deleted."}), 400
                ident = u.identifier
                db.session.delete(u)
                db.session.add(AuditEvent(message=f"{_format_ist_now()} · Deleted account {ident}", actor=actor_role))
                db.session.commit()
                return jsonify({"deleted": user_id, "identifier": ident})
            if not can_disable_account(actor_role, u.active_role):
                return jsonify({"error": "permission_denied", "message": f"{actor_role} cannot disable {u.active_role} accounts."}), 403
            u.is_active = False
            db.session.add(AuditEvent(message=f"{_format_ist_now()} · Disabled account {u.identifier} ({u.active_role})", actor=actor_role))
            db.session.commit()
            return jsonify({"deactivated": user_id, "is_active": False})
        data = request.get_json(silent=True) or {}
        if "identifier" in data:
            new_ident = str(data["identifier"]).strip().lower()
            if new_ident and new_ident != u.identifier:
                if User.query.filter_by(identifier=new_ident).first():
                    return jsonify({"error": "identifier_exists", "message": "Another account already uses that email/login ID."}), 409
                u.identifier = new_ident
        for field in ("full_name", "tamil_name", "employee_id", "designation", "mobile_number", "dob", "date_of_joining", "employment_status", "approval_status", "department"):
            if field in data:
                setattr(u, field, str(data[field]).strip())
        if "dob" in data and u.active_role != "superAdmin":
            from werkzeug.security import generate_password_hash
            dob_pw = _dob_to_password(u.dob)
            if len(dob_pw) == 8:
                u.password_hash = generate_password_hash(dob_pw)
        if "active_role" in data and str(data["active_role"]).strip():
            u.active_role = str(data["active_role"]).strip()
            if u.active_role not in u.role_list():
                u.roles = f"{u.roles},{u.active_role}".strip(",")
        if "is_active" in data:
            u.is_active = bool(data["is_active"])
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Updated account {u.identifier}", actor=(auth_user.identifier if auth_user else "admin")))
        db.session.commit()
        return jsonify(u.to_dict())

    # ── Cross-Department Data Access Grants (ALL departments; DA full or DC year/class scoped) ──
    @api_bp.route("/access-grants", methods=["GET", "POST"])
    def access_grants_route():
        from sqlalchemy import func
        auth_user = _get_auth_user()
        if not auth_user:
            return jsonify({"error": "unauthorized", "message": "Sign in required."}), 401
        roles = set(auth_user.role_list())
        user_dept = (auth_user.department or "").strip().upper()
        if request.method == "GET":
            if "superAdmin" in roles or "principal" in roles:
                rows = DepartmentAccessGrant.query.order_by(DepartmentAccessGrant.created_at_utc.desc()).all()
            elif ("departmentAdmin" in roles or "departmentCoordinator" in roles) and user_dept:
                rows = DepartmentAccessGrant.query.filter(
                    db.or_(
                        func.upper(DepartmentAccessGrant.target_department) == user_dept,
                        func.lower(DepartmentAccessGrant.requester_identifier) == auth_user.identifier.lower(),
                    )
                ).order_by(DepartmentAccessGrant.created_at_utc.desc()).all()
            else:
                rows = DepartmentAccessGrant.query.filter(
                    func.lower(DepartmentAccessGrant.requester_identifier) == auth_user.identifier.lower()
                ).order_by(DepartmentAccessGrant.created_at_utc.desc()).all()
            return jsonify({"access_grants": [g.to_dict() for g in rows]})

        data = request.get_json(silent=True) or {}
        target_dept = str(data.get("target_department") or "").strip().upper()
        reason = str(data.get("reason") or "").strip()
        req_years = _normalize_csv_list(data.get("allowed_years"))
        req_sections = _normalize_csv_list(data.get("allowed_sections"))
        if not target_dept:
            return jsonify({"error": "target_department_required"}), 400
        if target_dept == user_dept:
            return jsonify({"error": "same_department", "message": "You already have access to your own department."}), 400
        if not Department.query.filter(func.upper(Department.code) == target_dept).first():
            return jsonify({"error": "department_not_found", "message": f"Department {target_dept} does not exist."}), 404

        existing = DepartmentAccessGrant.query.filter(
            func.lower(DepartmentAccessGrant.requester_identifier) == auth_user.identifier.lower(),
            func.upper(DepartmentAccessGrant.target_department) == target_dept,
            DepartmentAccessGrant.status.in_(["pending", "approved"]),
        ).first()
        if existing:
            return jsonify(existing.to_dict()), 200

        grant = DepartmentAccessGrant(
            requester_identifier=auth_user.identifier.lower(),
            requester_name=auth_user.full_name,
            requester_department=user_dept or "UNKNOWN",
            target_department=target_dept,
            allowed_years=req_years,
            allowed_sections=req_sections,
            reason=reason or "Cross-department academic requirement",
            status="pending",
        )
        db.session.add(grant)
        scope_label = f" [Years: {req_years or 'ALL'}, Classes: {req_sections or 'ALL'}]"
        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Cross-dept access requested: {auth_user.full_name} ({user_dept}) → {target_dept}{scope_label} (pending DA/DC approval)",
            actor=auth_user.identifier,
        ))
        db.session.commit()
        return jsonify(grant.to_dict()), 201

    @api_bp.route("/access-grants/<int:grant_id>/decision", methods=["POST"])
    def access_grant_decision(grant_id: int):
        auth_user = _get_auth_user()
        if not auth_user:
            return jsonify({"error": "unauthorized", "message": "Sign in required."}), 401
        grant = db.session.get(DepartmentAccessGrant, grant_id)
        if not grant:
            return jsonify({"error": "grant_not_found"}), 404

        roles = set(auth_user.role_list())
        user_dept = (auth_user.department or "").strip().upper()
        target_dept = (grant.target_department or "").strip().upper()
        is_target_da = ("departmentAdmin" in roles) and (user_dept == target_dept)
        is_target_dc = ("departmentCoordinator" in roles) and (user_dept == target_dept)
        is_principal = "principal" in roles
        if not (is_target_da or is_target_dc or is_principal):
            return jsonify({
                "error": "permission_denied",
                "message": f"Only the DA/HOD or DC of {target_dept} (or Principal) can manage access to {target_dept} data.",
            }), 403

        data = request.get_json(silent=True) or {}
        decision = str(data.get("status") or "").strip().lower()
        if decision not in ("approved", "rejected", "revoked"):
            return jsonify({"error": "invalid_status", "message": "Status must be approved, rejected, or revoked."}), 400

        if "allowed_years" in data:
            grant.allowed_years = _normalize_csv_list(data.get("allowed_years"))
        if "allowed_sections" in data:
            grant.allowed_sections = _normalize_csv_list(data.get("allowed_sections"))

        # DCs can ONLY enable specific years and/or classes/sections (not unrestricted full department)
        if decision == "approved" and is_target_dc and not (is_target_da or is_principal):
            if not grant.allowed_years and not grant.allowed_sections:
                return jsonify({
                    "error": "scope_required_for_dc",
                    "message": f"As DC of {target_dept}, select at least one specific year or class/section to enable.",
                }), 400

        grant.status = decision
        grant.reviewed_by = auth_user.full_name or auth_user.identifier
        grant.reviewed_at_utc = datetime.now(timezone.utc)
        scope_label = f" [Years: {grant.allowed_years or 'ALL'}, Classes: {grant.allowed_sections or 'ALL'}]"
        db.session.add(AuditEvent(
            message=f"{_format_ist_now()} · Cross-dept access {decision}: {grant.requester_name} ({grant.requester_department}) → {target_dept}{scope_label} by {grant.reviewed_by}",
            actor=auth_user.identifier,
        ))
        db.session.commit()
        return jsonify(grant.to_dict())

    app.register_blueprint(api_bp)

    @app.route("/")
    def admin_home():
        counts = {"users": 0, "departments": 0, "sessions": 0, "students": 0}
        connected = db_status["connected"]
        engine = db_status["engine"]
        try:
            counts = {
                "users": User.query.count(),
                "departments": Department.query.count(),
                "sessions": SessionRecord.query.count(),
                "students": Student.query.count(),
            }
            connected = True
        except Exception:
            connected = False
        return render_template("console.html", connected=connected, engine=engine, counts=counts)

    @app.route("/public-policy")
    @app.route("/privacy")
    @app.route("/privacy-policy")
    def public_policy():
        return render_template("public_policy.html")

    return app
