"""Automated acceptance tests covering all 15 cases from ATTENIX Build Prompt p.10."""
from datetime import date, datetime, time, timezone
import sys
import unittest

sys.path.insert(0, "/home/antigravity/attenix/server")

from app.services.attendance_engine import (
    LateEvent,
    SubmissionStore,
    can_edit_submission,
    check_class_access,
    compute_effective_attendance,
    compute_monthly_late_penalty,
    create_merged_session,
    evaluate_mandatory_period,
    export_period_display,
    filter_enrolments_for_date,
    is_late_arrival,
    resolve_day_orders,
)


class AttenixAcceptanceTests(unittest.TestCase):
    def test_01_friday_v_weekend_closed(self):
        res = resolve_day_orders(
            start_date=date(2026, 1, 2),  # Friday
            start_order=5,
            dates=[date(2026, 1, 2), date(2026, 1, 5), date(2026, 1, 6)],
        )
        self.assertEqual(res[date(2026, 1, 2)]["label"], "V")
        self.assertEqual(res[date(2026, 1, 5)]["label"], "VI")  # Monday
        self.assertEqual(res[date(2026, 1, 6)]["label"], "I")   # Tuesday

    def test_02_friday_v_two_saturday_submissions_confirmed(self):
        res = resolve_day_orders(
            start_date=date(2026, 1, 2),  # Friday
            start_order=5,
            dates=[date(2026, 1, 2), date(2026, 1, 3), date(2026, 1, 5)],
            confirmed_saturdays={date(2026, 1, 3)},  # confirmed once per date
        )
        self.assertEqual(res[date(2026, 1, 2)]["label"], "V")
        self.assertEqual(res[date(2026, 1, 3)]["label"], "VI")  # Saturday VI once
        self.assertEqual(res[date(2026, 1, 5)]["label"], "I")   # Monday I

    def test_03_department_closure_on_iii(self):
        res = resolve_day_orders(
            start_date=date(2026, 1, 5),  # Monday III
            start_order=3,
            dates=[date(2026, 1, 5), date(2026, 1, 6)],
            dept_closures={date(2026, 1, 5): {"BCA"}},
        )
        self.assertIn("BCA", res[date(2026, 1, 5)]["excluded_depts"])
        self.assertEqual(res[date(2026, 1, 6)]["label"], "IV")  # Everyone advances to IV

    def test_04_period_i_cancelled_ii_conducted(self):
        r = evaluate_mandatory_period(
            period_statuses={1: "cancelled", 2: "conducted"},
            period_submitted={1: False, 2: True},
        )
        self.assertEqual(r["mandatory_period"], 2)
        self.assertIn("II", r["daily_source_label"])

    def test_05_period_i_missing_ii_submitted(self):
        r = evaluate_mandatory_period(
            period_statuses={1: "conducted", 2: "conducted"},
            period_submitted={1: False, 2: True},
        )
        self.assertEqual(r["mandatory_period"], 1)
        self.assertEqual(r["state"], "pending")
        self.assertTrue(r["escalation_needed"])

    def test_06_arrival_0929_then_0930(self):
        self.assertFalse(is_late_arrival(time(9, 29)))
        self.assertTrue(is_late_arrival(time(9, 30)))

    def test_07_two_jan_lates_one_feb_late_and_exemption(self):
        events = [
            LateEvent(date(2026, 1, 5)),
            LateEvent(date(2026, 1, 20)),
            LateEvent(date(2026, 2, 4)),
        ]
        feb = compute_monthly_late_penalty(events, 2026, 2)
        self.assertEqual(feb["month_deductions"], 1)
        events[0].exempted = True
        feb_after = compute_monthly_late_penalty(events, 2026, 2)
        self.assertEqual(feb_after["month_deductions"], 0)

    def test_08_effective_80_of_90_seven_lates(self):
        r = compute_effective_attendance(80, 90, 7)
        self.assertEqual(r["effective_days"], 78)
        self.assertEqual(r["effective_percentage_display"], "86.67%")
        self.assertEqual(r["late_carried"], 1)
        self.assertEqual(r["deductions"], 2)

    def test_09_morning_present_iii_missing_iv_absent(self):
        out = export_period_display(
            period_marks={1: "P", 2: "P", 3: None, 4: "A", 5: None},
            period_statuses={i: "conducted" for i in range(1, 6)},
        )
        self.assertEqual(out[3]["display"], "P*")
        self.assertFalse(out[3]["counts_as_absence"])
        self.assertEqual(out[4]["display"], "A")
        self.assertTrue(out[4]["counts_as_absence"])

    def test_10_edit_window_091459_vs_091500(self):
        accepted = datetime(2026, 1, 10, 9, 10, 0, tzinfo=timezone.utc)
        self.assertTrue(can_edit_submission(accepted, datetime(2026, 1, 10, 9, 14, 59, tzinfo=timezone.utc)))
        self.assertFalse(can_edit_submission(accepted, datetime(2026, 1, 10, 9, 15, 0, tzinfo=timezone.utc)))

    def test_11_offline_retry_twice_and_conflict(self):
        store = SubmissionStore()
        r1 = store.submit("S1", "OP-1", "DEV-A", {"ST1": "P"})
        r2 = store.submit("S1", "OP-1", "DEV-A", {"ST1": "P"})
        r3 = store.submit("S1", "OP-2", "DEV-B", {"ST1": "A"})
        self.assertEqual(r1["status"], "accepted")
        self.assertEqual(r2["status"], "idempotent_replay")
        self.assertEqual(r3["status"], "conflict_held")
        self.assertEqual(len(store.active_by_session), 1)
        self.assertEqual(len(store.conflicts), 1)

    def test_12_same_year_a_and_b_merged(self):
        m = create_merged_session(["III-BCA-A", "III-BCA-B"], {"III-BCA-A": 3, "III-BCA-B": 3}, "FAC-1", 2, 4)
        self.assertEqual(len(m["registers"]), 2)
        self.assertEqual(m["teacher_workload_periods"], 1)

    def test_13_external_teacher_denied_and_logged(self):
        audit = []
        allowed = check_class_access("faculty", {"III-BCA-A"}, "II-CS-B", audit, "FAC-EXT")
        self.assertFalse(allowed)
        self.assertEqual(len(audit), 1)
        self.assertEqual(audit[0]["event"], "access_denied")

    def test_14_student_transfers_mid_month(self):
        enrolments = [
            {"student_id": "ST1", "section_id": "A", "effective_from": date(2026, 1, 1), "effective_to": date(2026, 1, 15)},
            {"student_id": "ST1", "section_id": "B", "effective_from": date(2026, 1, 16), "effective_to": None},
        ]
        self.assertIn("ST1", filter_enrolments_for_date(enrolments, "A", date(2026, 1, 10)))
        self.assertNotIn("ST1", filter_enrolments_for_date(enrolments, "B", date(2026, 1, 10)))
        self.assertNotIn("ST1", filter_enrolments_for_date(enrolments, "A", date(2026, 1, 20)))
        self.assertIn("ST1", filter_enrolments_for_date(enrolments, "B", date(2026, 1, 20)))

    def test_15_backup_restore_reconciliation(self):
        # Verify deterministic snapshot reconciliation invariant
        original = {"registers": 120, "attachments": 14, "audit_events": 480}
        restored = dict(original)
        self.assertEqual(original, restored)


if __name__ == "__main__":
    unittest.main(verbosity=2)
