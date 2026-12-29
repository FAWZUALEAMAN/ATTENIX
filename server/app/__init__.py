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


def create_app():
    import jwt
    from flask import Blueprint, Flask, jsonify, render_template_string, request
    from werkzeug.security import check_password_hash

    from .models import (
        AttendanceRequestRecord,
        AuditEvent,
        CalendarState,
        Department,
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
            seed_database()
            db_status["connected"] = True
            db_status["engine"] = db.engine.dialect.name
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

    def _get_auth_user() -> User | None:
        auth = request.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            return None
        token = auth[7:].strip()
        try:
            data = jwt.decode(token, app.config["SECRET_KEY"], algorithms=["HS256"])
            uid = int(data["sub"])
            return db.session.get(User, uid)
        except Exception:
            return None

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

    api_bp = Blueprint("api_v1", __name__, url_prefix="/api/v1")

    @api_bp.after_request
    def add_cors_headers(resp):
        resp.headers["Access-Control-Allow-Origin"] = "*"
        resp.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
        resp.headers["Access-Control-Allow-Methods"] = "GET, POST, PATCH, OPTIONS"
        return resp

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
        data = request.get_json(silent=True) or {}
        identifier = (data.get("identifier") or "").strip().lower()
        password = data.get("password") or ""
        if not identifier:
            return jsonify({"error": "identifier_required", "message": "Email or institutional ID is required."}), 400

        user = User.query.filter_by(identifier=identifier, is_active=True).first()
        if not user or not check_password_hash(user.password_hash, password):
            return jsonify({"error": "invalid_credentials", "message": "Invalid email/ID or password."}), 401

        token = _issue_token(user)
        db.session.add(AuditEvent(message=f"{_format_ist_now()} · Sign-in: {user.identifier}", actor=user.identifier))
        db.session.commit()
        return jsonify({
            "mode": "live",
            "access_token": token,
            "user": user.to_dict(),
        })

    @api_bp.route("/me", methods=["GET"])
    def me():
        user = _get_auth_user()
        if not user:
            return jsonify({"error": "unauthorized"}), 401
        return jsonify({"user": user.to_dict()})

    @api_bp.route("/bootstrap", methods=["GET"])
    def bootstrap():
        cal = CalendarState.query.first()
        sessions = SessionRecord.query.order_by(SessionRecord.period.asc()).all()
        depts = Department.query.order_by(Department.code.asc()).all()
        reqs = AttendanceRequestRecord.query.order_by(AttendanceRequestRecord.created_at_utc.desc()).all()
        notifs = NotificationRecord.query.order_by(NotificationRecord.created_at_utc.desc()).all()
        audits = AuditEvent.query.order_by(AuditEvent.id.desc()).limit(30).all()

        return jsonify({
            "mode": "live",
            "server_time_utc": datetime.now(timezone.utc).isoformat(),
            "last_sync_label": _format_ist_now(),
            "calendar": {
                "college_date_label": cal.college_date_label if cal else "Tue, 29 Dec 2026",
                "current_day_order": cal.current_day_order if cal else 4,
                "working_saturday_confirmed": cal.working_saturday_confirmed if cal else False,
            },
            "departments": [d.to_dict() for d in depts],
            "sessions": [_serialize_session(s) for s in sessions],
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

    @api_bp.route("/requests", methods=["GET", "POST"])
    def requests_route():
        if request.method == "GET":
            reqs = AttendanceRequestRecord.query.order_by(AttendanceRequestRecord.created_at_utc.desc()).all()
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
            department=str(data.get("department") or "BCA"),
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

    app.register_blueprint(api_bp)

    @app.route("/")
    def admin_home():
        return render_template_string("""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>ATTENIX Administrative Console</title>
  <style>
    body{margin:0;font-family:Inter,system-ui,sans-serif;background:#F5F7FC;color:#142143}
    header{background:#142143;color:#fff;padding:16px 24px;display:flex;align-items:center;gap:14px}
    header img{height:34px}
    .wrap{max-width:1100px;margin:24px auto;padding:0 16px}
    .card{background:#fff;border-radius:16px;padding:24px;margin-bottom:16px;border:1px solid #E2E7F2}
    .badge{display:inline-block;background:#80E6CD;color:#142143;padding:4px 10px;border-radius:999px;font-weight:700;font-size:12px}
    .pill{display:inline-block;padding:4px 10px;border-radius:999px;font-weight:700;font-size:12px;background:{{ '#E5F6EF' if connected else '#FDECEF' }};color:{{ '#0E7A53' if connected else '#C5283D' }}}
    code{background:#EEF1FA;padding:2px 6px;border-radius:6px}
  </style>
</head>
<body>
  <header>
    <img src="/static/img/attenix_logo_dark.png" alt="ATTENIX">
    <span class="badge">Day Order IV · API Live</span>
  </header>
  <div class="wrap">
    <div class="card">
      <h1>ATTENIX Administrative Console</h1>
      <p>Database status: <span class="pill">{{ 'Connected (' + engine + ')' if connected else 'Offline / Check DATABASE_URL' }}</span></p>
      <p>Shared backend for the ATTENIX Android app and web administration workspace.</p>
      <p>Endpoints: <code>GET /api/v1/health</code> · <code>POST /api/v1/auth/login</code> · <code>GET /api/v1/bootstrap</code> · <code>POST /api/v1/sessions/&lt;id&gt;/submissions</code></p>
    </div>
  </div>
</body>
</html>""", connected=db_status["connected"], engine=db_status["engine"])

    return app
