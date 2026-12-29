"""Idempotent fictional seed data for ATTENIX development & initial deployment."""
from __future__ import annotations

import json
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

TAMIL_PAIRS = [
    ("Arjun Karthik", "அர்ஜுன் கார்த்திக்"),
    ("Divya Bharathi", "திவ்யா பாரதி"),
    ("Surya Prakash", "சூர்யா பிரகாஷ்"),
    ("Keerthana Devi", "கீர்த்தனா தேவி"),
    ("Vigneshwaran S", "விக்னேஸ்வரன் ச"),
    ("Nandhini R", "நந்தினி ரா"),
    ("Harish Kumar", "ஹரிஷ் குமார்"),
    ("Priyadharshini M", "பிரியதர்ஷினி மு"),
    ("Karthikeyan P", "கார்த்திகேயன் பி"),
    ("Aishwarya V", "ஐஸ்வர்யா வெ"),
    ("Dinesh Babu", "தினேஷ் பாபு"),
    ("Monisha K", "மோனிஷா க"),
    ("Sanjay Raj", "சஞ்சய் ராஜ்"),
    ("Pavithra N", "பவித்ரா ந"),
    ("Balaji G", "பாலாஜி கோ"),
    ("Revathi S", "ரேவதி சு"),
    ("Praveen Kumar", "பிரவீன் குமார்"),
    ("Swathi L", "ஸ்வாதி ல"),
    ("Gokulnath T", "கோகுல்நாத் த"),
    ("Janani M", "ஜனனி ம"),
]


def seed_database() -> None:
    """Populate initial fictional records only if tables are empty."""
    if User.query.first() is not None:
        return

    demo_pw = generate_password_hash("DemoPass@2026")
    all_roles = "faculty,departmentCoordinator,departmentAdmin,principal,student,superAdmin"

    users = [
        User(
            identifier="kavitha.s@college.edu",
            full_name="Dr. Kavitha Sundaram",
            tamil_name="முனைவர் கவிதா சுந்தரம்",
            password_hash=demo_pw,
            roles=all_roles,
            active_role="faculty",
            department="BCA",
        ),
        User(
            identifier="arjun.23bca014@college.edu",
            full_name="Arjun Karthik (23BCA014)",
            tamil_name="அர்ஜுன் கார்த்திக்",
            password_hash=demo_pw,
            roles="student",
            active_role="student",
            department="BCA",
        ),
        User(
            identifier="meena.dc@college.edu",
            full_name="Prof. Meena Ramesh",
            tamil_name="பேராசிரியர் மீனா ரமேஷ்",
            password_hash=demo_pw,
            roles="departmentCoordinator,faculty",
            active_role="departmentCoordinator",
            department="BCA",
        ),
        User(
            identifier="senthil.hod@college.edu",
            full_name="Dr. Senthil Kumar (HOD)",
            tamil_name="முனைவர் செந்தில் குமார்",
            password_hash=demo_pw,
            roles="departmentAdmin,faculty",
            active_role="departmentAdmin",
            department="BCA",
        ),
        User(
            identifier="principal@college.edu",
            full_name="Dr. Lakshmi Narayanan",
            tamil_name="முனைவர் லட்சுமி நாராயணன்",
            password_hash=demo_pw,
            roles="principal,departmentAdmin,faculty",
            active_role="principal",
            department="All Departments",
        ),
        User(
            identifier="admin@college.edu",
            full_name="System Administrator",
            tamil_name="அமைப்பு நிர்வாகி",
            password_hash=demo_pw,
            roles="superAdmin",
            active_role="superAdmin",
            department="Platform Ops",
        ),
    ]
    db.session.add_all(users)

    db.session.add_all([
        Department(
            code="BCA",
            name="Computer Applications (BCA)",
            sections_count=6,
            first_period_submitted=4,
            first_period_total=6,
            confirmed_present_pct=89,
            pending_requests=5,
        ),
        Department(
            code="CS",
            name="Computer Science (CS)",
            sections_count=6,
            first_period_submitted=6,
            first_period_total=6,
            confirmed_present_pct=92,
            pending_requests=2,
        ),
    ])

    db.session.add(
        CalendarState(
            college_date_label="Tue, 29 Dec 2026",
            current_day_order=4,
            working_saturday_confirmed=False,
        )
    )

    students_by_id: dict[str, Student] = {}

    def ensure_student(sid: str, reg_no: str, name: str, tamil_name: str, dept: str, sec: str) -> Student:
        if sid not in students_by_id:
            st = Student(id=sid, reg_no=reg_no, name=name, tamil_name=tamil_name, department=dept, section=sec)
            students_by_id[sid] = st
            db.session.add(st)
        return students_by_id[sid]

    # Build III BCA A (45) & III BCA B (40)
    merged_ids: list[str] = []
    for i in range(1, 46):
        en, ta = TAMIL_PAIRS[(i - 1) % len(TAMIL_PAIRS)]
        sid = f"III-BCA-A-{i}"
        ensure_student(sid, f"23BCA{i:03d}", en if i <= len(TAMIL_PAIRS) else f"{en} {i}", ta, "BCA", "A")
        merged_ids.append(sid)
    for i in range(1, 41):
        en, ta = TAMIL_PAIRS[(i + 5) % len(TAMIL_PAIRS)]
        sid = f"III-BCA-B-{i}"
        ensure_student(sid, f"23BCB{i:03d}", en if i <= len(TAMIL_PAIRS) else f"{en} {i}", ta, "BCA", "B")
        merged_ids.append(sid)

    ii_bca_a_ids: list[str] = []
    for i in range(1, 43):
        en, ta = TAMIL_PAIRS[(i - 1) % len(TAMIL_PAIRS)]
        sid = f"II-BCA-A-{i}"
        ensure_student(sid, f"24BCA{i:03d}", en if i <= len(TAMIL_PAIRS) else f"{en} {i}", ta, "BCA", "A")
        ii_bca_a_ids.append(sid)

    i_cs_a_ids: list[str] = []
    for i in range(1, 39):
        en, ta = TAMIL_PAIRS[(i - 1) % len(TAMIL_PAIRS)]
        sid = f"I-CS-A-{i}"
        ensure_student(sid, f"25CSA{i:03d}", en if i <= len(TAMIL_PAIRS) else f"{en} {i}", ta, "CS", "A")
        i_cs_a_ids.append(sid)

    ii_cs_b_ids: list[str] = []
    for i in range(1, 41):
        en, ta = TAMIL_PAIRS[(i - 1) % len(TAMIL_PAIRS)]
        sid = f"II-CS-B-{i}"
        ensure_student(sid, f"24CSB{i:03d}", en if i <= len(TAMIL_PAIRS) else f"{en} {i}", ta, "CS", "B")
        ii_cs_b_ids.append(sid)

    sessions_spec = [
        (
            SessionRecord(
                id="S-DO4-P1",
                period=1,
                time_range="09:00 – 09:50",
                start_time="09:00 AM",
                class_title="II BCA · A",
                subject="Data Structures",
                faculty_name="Dr. Kavitha Sundaram",
                room="Room 204",
                department="BCA",
                sections_csv="A",
                is_mandatory=True,
            ),
            ii_bca_a_ids,
        ),
        (
            SessionRecord(
                id="S-DO4-P2",
                period=2,
                time_range="09:55 – 10:45",
                start_time="09:55 AM",
                class_title="III BCA · A + B",
                subject="Machine Learning",
                faculty_name="Dr. Kavitha Sundaram",
                room="Seminar Hall",
                department="BCA",
                sections_csv="A,B",
                is_combined=True,
                topic="Decision Trees & Entropy",
            ),
            merged_ids,
        ),
        (
            SessionRecord(
                id="S-DO4-P3",
                period=3,
                time_range="11:00 – 11:50",
                start_time="11:00 AM",
                class_title="I CS · A",
                subject="Discrete Mathematics",
                faculty_name="Prof. Arunachalam V",
                room="Lab 2",
                department="CS",
                sections_csv="A",
                is_substitute=True,
            ),
            i_cs_a_ids,
        ),
        (
            SessionRecord(
                id="S-DO4-P4",
                period=4,
                time_range="12:00 – 12:50",
                start_time="12:00 PM",
                class_title="III BCA · A",
                subject="Cloud Computing Lab",
                faculty_name="Dr. Kavitha Sundaram",
                room="Cloud Lab",
                department="BCA",
                sections_csv="A",
            ),
            merged_ids[:45],
        ),
        (
            SessionRecord(
                id="S-DO4-P5",
                period=5,
                time_range="02:00 – 02:50",
                start_time="02:00 PM",
                class_title="II CS · B",
                subject="Placement & Soft Skills",
                faculty_name="Dr. Kavitha Sundaram",
                room="Auditorium",
                department="CS",
                sections_csv="B",
                activity_type="Placement",
            ),
            ii_cs_b_ids,
        ),
    ]

    for sess, st_ids in sessions_spec:
        db.session.add(sess)
        db.session.flush()
        for sid in st_ids:
            db.session.add(SessionRosterLink(session_id=sess.id, student_id=sid, mark="unmarked"))

    db.session.add_all([
        AttendanceRequestRecord(
            id="REQ-101",
            req_type="Attendance Correction",
            date_label="26 Dec 2026",
            period_label="Period III · Machine Learning",
            applicant_name="Arjun Karthik (23BCA014)",
            department="BCA",
            reason="Was marked absent during seminar roll call while presenting project demo.",
            has_attachment=True,
            status="Pending DC",
            timeline_json=json.dumps(["Submitted 26 Dec 02:14 PM · Waiting DC verification"]),
        ),
        AttendanceRequestRecord(
            id="REQ-102",
            req_type="On-Duty (OD)",
            date_label="22 Dec 2026",
            period_label="Full Day (I–V)",
            applicant_name="Divya Bharathi (23BCA008)",
            department="BCA",
            reason="Inter-collegiate Hackathon participation at Anna University.",
            has_attachment=True,
            status="Verified (Pending DA)",
            timeline_json=json.dumps([
                "Submitted 21 Dec 11:00 AM",
                "DC verified certificate 22 Dec 09:30 AM · Waiting HOD approval",
            ]),
        ),
        AttendanceRequestRecord(
            id="REQ-103",
            req_type="Late Exemption",
            date_label="19 Dec 2026",
            period_label="Morning Arrival (09:34 AM)",
            applicant_name="Surya Prakash (23BCA021)",
            department="BCA",
            reason="College bus route #4 delayed due to roadblock near Guindy.",
            has_attachment=False,
            status="Approved",
            decision_note="Transport office confirmed 15-min bus delay.",
            timeline_json=json.dumps([
                "Submitted 19 Dec 10:15 AM",
                "DC verified delay log",
                "HOD approved exemption · Late triple count recalculated",
            ]),
        ),
    ])

    db.session.add_all([
        NotificationRecord(
            id="N1",
            title="Pending Period I register",
            body="II BCA · A (Data Structures) requires mandatory daily submission.",
            time_label="09:50 AM",
            is_today=True,
            unread=True,
            tag="Mandatory",
        ),
        NotificationRecord(
            id="N2",
            title="Substitute session assigned",
            body="Period III · I CS · A Discrete Mathematics in Lab 2.",
            time_label="08:40 AM",
            is_today=True,
            unread=True,
            tag="Substitute",
        ),
        NotificationRecord(
            id="N3",
            title="Working Saturday confirmation needed",
            body="Principal confirmation advances common Day Order V → VI once.",
            time_label="Yesterday",
            is_today=False,
            unread=False,
            tag="Calendar",
        ),
    ])

    db.session.add_all([
        AuditEvent(message="09:12 AM · Calendar check: Day Order IV active (Asia/Kolkata)", actor="system"),
        AuditEvent(message="09:00 AM · Period I register opened for II BCA · A", actor="system"),
        AuditEvent(message="Yesterday · Database initialized with fictional demo seed", actor="system"),
    ])

    db.session.commit()
