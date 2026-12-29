"""ATTENIX Attendance & Calendar Business Rules Engine.

Implements all core invariants from the ATTENIX Build Prompt:
- Asia/Kolkata college dates & UTC stored timestamps
- Rolling Day Order I..VI (holidays pause, dept closures exclude without pausing)
- Working Saturday provisional confirmation (Principal advances common order)
- Period I mandatory transfer (cancelled -> earliest conducted; missing never transfers)
- Late arrival threshold (30-min grace from start; 09:29 on time, 09:30 late)
- Semester-cumulative late triple penalties (monthly = triples_end - triples_before)
- Effective percentage = 100 * (credited - deductions) / resolved_eligible_days
- Subject percentage vs coverage (strictly separated, N/A for zero denominator)
- Unmarked conducted period fallback (P* reference only, NM if no Period I mark)
- 300-second server editing window (strictly < 300s)
- Offline retry idempotency & conflicting second-device review hold
- Same-year merged sections (separate registers, 1 workload period)
- Role & department access enforcement with audit record on denial
- Mid-month student transfer effective-date scoping
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta, timezone
from decimal import Decimal, ROUND_HALF_UP
from typing import Dict, List, Optional, Tuple


IST = timezone(timedelta(hours=5, minutes=30))
DAY_ORDER_ROMAN = {1: "I", 2: "II", 3: "III", 4: "IV", 5: "V", 6: "VI"}


def next_day_order(order: int) -> int:
    if order < 1 or order > 6:
        raise ValueError(f"Day order must be 1..6, got {order}")
    return (order % 6) + 1


def resolve_day_orders(
    start_date: date,
    start_order: int,
    dates: List[date],
    institution_holidays: Optional[set[date]] = None,
    confirmed_saturdays: Optional[set[date]] = None,
    dept_closures: Optional[Dict[date, set[str]]] = None,
) -> Dict[date, Dict[str, object]]:
    """Advance Day Order I..VI once per confirmed institutional working date.

    - Mon-Fri count unless in institution_holidays.
    - Saturdays count ONLY if in confirmed_saturdays (Principal confirmed).
      Unconfirmed Saturday is marked provisional and does NOT advance common order.
    - Sundays do not count.
    - Department closures exclude the affected department without pausing rotation.
    """
    holidays = institution_holidays or set()
    sat_ok = confirmed_saturdays or set()
    closures = dept_closures or {}

    result: Dict[date, Dict[str, object]] = {}
    current_order = start_order
    sorted_dates = sorted(set(dates))

    # Track whether start_date itself has been consumed
    cursor = start_date
    end_date = max(sorted_dates) if sorted_dates else start_date
    while cursor <= end_date:
        wd = cursor.weekday()  # Mon=0 .. Sun=6
        is_holiday = cursor in holidays
        is_sunday = wd == 6
        is_saturday = wd == 5

        if is_sunday:
            entry = {
                "date": cursor,
                "is_working": False,
                "status": "weekend",
                "day_order": None,
                "label": "Sunday",
                "excluded_depts": set(),
            }
        elif is_saturday:
            if cursor in sat_ok and not is_holiday:
                entry = {
                    "date": cursor,
                    "is_working": True,
                    "status": "confirmed_saturday",
                    "day_order": current_order,
                    "label": DAY_ORDER_ROMAN[current_order],
                    "excluded_depts": set(closures.get(cursor, set())),
                }
                current_order = next_day_order(current_order)
            else:
                entry = {
                    "date": cursor,
                    "is_working": False,
                    "status": "holiday" if is_holiday else "weekend_closed",
                    "day_order": None,
                    "provisional_order": current_order if not is_holiday else None,
                    "label": "Holiday" if is_holiday else "Saturday (Closed)",
                    "excluded_depts": set(),
                }
        elif is_holiday:
            entry = {
                "date": cursor,
                "is_working": False,
                "status": "holiday",
                "day_order": None,
                "label": "Holiday",
                "excluded_depts": set(),
            }
        else:
            entry = {
                "date": cursor,
                "is_working": True,
                "status": "working",
                "day_order": current_order,
                "label": DAY_ORDER_ROMAN[current_order],
                "excluded_depts": set(closures.get(cursor, set())),
            }
            current_order = next_day_order(current_order)

        if cursor in sorted_dates:
            result[cursor] = entry
        cursor += timedelta(days=1)

    return result


def evaluate_mandatory_period(
    period_statuses: Dict[int, str],
    period_submitted: Dict[int, bool],
) -> Dict[str, object]:
    """Determine mandatory daily-credit source period among periods 1..5.

    - Period I is mandatory.
    - If Period I is explicitly 'cancelled', earliest 'conducted' period becomes mandatory.
    - A missing submission NEVER triggers transfer.
    """
    p1_status = period_statuses.get(1, "conducted")
    if p1_status == "cancelled":
        conducted = [p for p in range(2, 6) if period_statuses.get(p) == "conducted"]
        if not conducted:
            return {
                "mandatory_period": None,
                "state": "non_instructional_pending_da",
                "daily_source_label": "Non-instructional day (DA confirmation)",
                "escalation_needed": False,
            }
        mandatory = conducted[0]
        submitted = bool(period_submitted.get(mandatory, False))
        return {
            "mandatory_period": mandatory,
            "state": "submitted" if submitted else "pending",
            "daily_source_label": f"Period {DAY_ORDER_ROMAN[mandatory]} (daily source)",
            "escalation_needed": not submitted,
        }

    p1_submitted = bool(period_submitted.get(1, False))
    return {
        "mandatory_period": 1,
        "state": "submitted" if p1_submitted else "pending",
        "daily_source_label": "Period I (daily source)",
        "escalation_needed": not p1_submitted,
    }


def is_late_arrival(
    arrival_time: time,
    scheduled_start: time = time(9, 0),
    grace_minutes: int = 30,
) -> bool:
    """For 9:00 AM start, 09:29 is on time, 09:30 or later is late."""
    base_dt = datetime.combine(date(2026, 1, 1), scheduled_start)
    threshold_dt = base_dt + timedelta(minutes=grace_minutes)
    arrival_dt = datetime.combine(date(2026, 1, 1), arrival_time)
    return arrival_dt >= threshold_dt


@dataclass
class LateEvent:
    event_date: date
    exempted: bool = False
    reason: str = ""


def compute_monthly_late_penalty(
    events: List[LateEvent],
    year: int,
    month: int,
) -> Dict[str, int]:
    """Each 3rd qualifying (non-exempted) late arrival in chronological semester order
    deducts 1 day on that date.

    Monthly deduction = floor(triples through month end) - floor(triples before month start).
    """
    month_start = date(year, month, 1)
    if month == 12:
        month_end = date(year + 1, 1, 1) - timedelta(days=1)
    else:
        month_end = date(year, month + 1, 1) - timedelta(days=1)

    qualifying = sorted(e.event_date for e in events if not e.exempted)
    before_count = sum(1 for d in qualifying if d < month_start)
    through_end_count = sum(1 for d in qualifying if d <= month_end)
    month_deductions = (through_end_count // 3) - (before_count // 3)
    return {
        "opening_balance": before_count % 3,
        "closing_balance": through_end_count % 3,
        "total_qualifying_before": before_count,
        "total_qualifying_through_end": through_end_count,
        "month_deductions": month_deductions,
    }


def compute_effective_attendance(
    credited_days: int,
    resolved_eligible_days: int,
    qualifying_lates: int,
) -> Dict[str, object]:
    """Effective % = 100 * (credited_days - deductions) / resolved_eligible_days."""
    deductions = qualifying_lates // 3
    late_carried = qualifying_lates % 3
    effective_days = max(0, credited_days - deductions)
    if resolved_eligible_days <= 0:
        pct_display = "N/A"
        pct_value: Optional[float] = None
    else:
        raw = (Decimal(effective_days) * Decimal(100)) / Decimal(resolved_eligible_days)
        rounded = raw.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        pct_value = float(rounded)
        pct_display = f"{rounded}%"
    return {
        "credited_days": credited_days,
        "resolved_eligible_days": resolved_eligible_days,
        "qualifying_lates": qualifying_lates,
        "deductions": deductions,
        "late_carried": late_carried,
        "effective_days": effective_days,
        "effective_percentage": pct_value,
        "effective_percentage_display": pct_display,
    }


def compute_subject_stats(
    attended: int,
    recorded: int,
    conducted: int,
) -> Dict[str, str]:
    """Subject percentage uses only actual recorded attendance.
    Coverage = recorded / conducted. N/A for zero denominators.
    """
    if recorded <= 0:
        subject_pct = "N/A"
    else:
        subject_pct = f"{(Decimal(attended) * 100 / Decimal(recorded)).quantize(Decimal('0.01'), rounding=ROUND_HALF_UP)}%"
    if conducted <= 0:
        coverage = "N/A"
    else:
        coverage = f"{(Decimal(recorded) * 100 / Decimal(conducted)).quantize(Decimal('0.01'), rounding=ROUND_HALF_UP)}%"
    return {
        "subject_percentage": subject_pct,
        "coverage_percentage": coverage,
        "coverage_summary": f"{recorded} of {conducted} recorded",
    }


def export_period_display(
    period_marks: Dict[int, Optional[str]],
    period_statuses: Dict[int, str],
) -> Dict[int, Dict[str, object]]:
    """Render export symbols for periods 1..5.

    - Marked conducted period -> actual mark ('P', 'A', 'L', 'OD').
    - Unmarked conducted period -> Period I reference with '*' (e.g. 'P*'),
      or 'NM' if Period I has no mark. Never counts as recorded absence/subject mark.
    - Cancelled period -> 'C'.
    """
    p1_mark = period_marks.get(1)
    out: Dict[int, Dict[str, object]] = {}
    for p in range(1, 6):
        status = period_statuses.get(p, "conducted")
        if status == "cancelled":
            out[p] = {"display": "C", "is_reference": False, "counts_as_absence": False}
            continue
        mark = period_marks.get(p)
        if mark is not None:
            out[p] = {
                "display": mark,
                "is_reference": False,
                "counts_as_absence": mark == "A",
            }
        elif p1_mark is not None:
            out[p] = {
                "display": f"{p1_mark}*",
                "is_reference": True,
                "counts_as_absence": False,
            }
        else:
            out[p] = {
                "display": "NM",
                "is_reference": True,
                "counts_as_absence": False,
            }
    return out


def can_edit_submission(
    first_accepted_utc: datetime,
    now_utc: datetime,
    window_seconds: int = 300,
) -> bool:
    """Strictly before first_accepted_utc + window_seconds (e.g. 09:14:59 allowed, 09:15:00 locked)."""
    elapsed = (now_utc - first_accepted_utc).total_seconds()
    return 0 <= elapsed < window_seconds


@dataclass
class SubmissionStore:
    """In-memory transactional submission store modelling offline retry idempotency & conflicts."""
    accepted_by_op_id: Dict[str, dict] = field(default_factory=dict)
    active_by_session: Dict[str, dict] = field(default_factory=dict)
    conflicts: List[dict] = field(default_factory=list)

    def submit(self, session_id: str, operation_id: str, device_id: str, marks: Dict[str, str]) -> dict:
        if operation_id in self.accepted_by_op_id:
            return {"status": "idempotent_replay", "receipt": self.accepted_by_op_id[operation_id]}
        if session_id in self.active_by_session:
            conflict = {
                "session_id": session_id,
                "existing": self.active_by_session[session_id],
                "incoming": {"operation_id": operation_id, "device_id": device_id, "marks": marks},
                "review_status": "held_for_da_review",
            }
            self.conflicts.append(conflict)
            return {"status": "conflict_held", "conflict": conflict}
        receipt = {
            "session_id": session_id,
            "operation_id": operation_id,
            "device_id": device_id,
            "marks": dict(marks),
            "revision": 1,
        }
        self.accepted_by_op_id[operation_id] = receipt
        self.active_by_session[session_id] = receipt
        return {"status": "accepted", "receipt": receipt}


def create_merged_session(
    section_ids: List[str],
    section_years: Dict[str, int],
    teacher_id: str,
    period: int,
    day_order: int,
) -> dict:
    """Same-year sections merged into 1 shared session with separate registers & 1 workload period."""
    years = {section_years[s] for s in section_ids}
    if len(years) != 1:
        raise ValueError("Cannot merge sections from different academic years.")
    return {
        "shared_session_id": f"M-{day_order}-{period}-{'-'.join(sorted(section_ids))}",
        "teacher_id": teacher_id,
        "registers": [f"REG-{s}-{day_order}-{period}" for s in section_ids],
        "teacher_workload_periods": 1,
    }


def check_class_access(
    role: str,
    assigned_section_ids: set[str],
    requested_section_id: str,
    audit_log: List[dict],
    actor_id: str,
) -> bool:
    if role == "principal":
        return True
    if requested_section_id in assigned_section_ids:
        return True
    audit_log.append({
        "event": "access_denied",
        "actor_id": actor_id,
        "role": role,
        "requested_section_id": requested_section_id,
    })
    return False


def filter_enrolments_for_date(
    enrolments: List[dict],
    section_id: str,
    target_date: date,
) -> List[str]:
    """Respect effective_from / effective_to when students transfer mid-month."""
    return [
        e["student_id"]
        for e in enrolments
        if e["section_id"] == section_id
        and e["effective_from"] <= target_date
        and (e.get("effective_to") is None or target_date <= e["effective_to"])
    ]
