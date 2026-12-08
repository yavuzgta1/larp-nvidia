import unittest

from audit_fg_present import audit_window, timestamp


BEGIN = "2026-12-06T10:00:01Z"
END = "2026-12-06T10:00:02Z"


def audit(token, stamp=BEGIN, requested=0, configured=0, generated=False, result=0):
    return (
        f"{stamp} INFO larp_gpu::frame: present: fg audit token={token} "
        f"requested={requested} configured={configured} generated={str(generated).lower()} hresult={result}"
    )


def counted(token, stamp=BEGIN):
    return f"{stamp} TRACE larp_gpu::frame: present: counted token={token}"


class FrameGenerationAuditTests(unittest.TestCase):
    def report(self, *lines):
        return audit_window(lines, timestamp(BEGIN), timestamp(END))

    def test_off_interval_uses_current_presents(self):
        report = self.report(
            audit(1, stamp="2026-12-06T10:00:00Z", requested=1, configured=1),
            audit(2), counted(2), audit(3), counted(3),
            audit(4, stamp=END, requested=1, configured=1), counted(4, stamp=END),
        )
        self.assertEqual(report["status"], "off")
        self.assertEqual(report["counted_title_frames"], 2)

    def test_startup_and_generator_specific_status_are_insufficient(self):
        report = self.report(
            f"{BEGIN} INFO larp_gpu::dlssfg: frame generation: off; the title's frames are presented as they are",
            f"{BEGIN} ERROR larp_gpu::dlssfg: DLSS frame generation is off for the rest of the run: no inputs; the other generator takes over where it can",
            counted(2),
        )
        self.assertEqual(report["status"], "unverified")

    def test_requested_or_configured_kept_frames_are_not_off(self):
        for settings in ({"requested": 1}, {"configured": 1}, {"requested": 1, "configured": 1}):
            with self.subTest(settings=settings):
                report = self.report(audit(2, **settings), counted(2))
                self.assertEqual(report["status"], "not_off")
                self.assertEqual(report["generated_present_successes"], 0)

    def test_generated_present_is_distinguished_from_kept_frame(self):
        report = self.report(audit(2, generated=True), audit(2), counted(2))
        self.assertEqual(report["status"], "not_off")
        self.assertEqual(report["generated_present_successes"], 1)
        self.assertEqual(report["plain_successful_title_presents"], 1)

    def test_missing_duplicate_and_non_plain_presents_are_unverified(self):
        for events in ((audit(2),), (audit(2), counted(3)), (audit(2), audit(2), counted(2)),
                       (audit(2, result=-2005270527), counted(2)), (audit(2), counted(2, stamp=END))):
            with self.subTest(events=events):
                self.assertEqual(self.report(*events)["status"], "unverified")
        self.assertEqual(self.report(audit(2), counted(2), audit(2), counted(2))["status"], "off")


if __name__ == "__main__":
    unittest.main()
