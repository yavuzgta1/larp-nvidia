//! Optional distribution of the frame meter's submission preparation time.
//! Each submission owns its clocks. Only the original preparation interval is
//! partitioned, with the same settle deductions on the send-ahead path.

use std::time::{Duration, Instant};

use crate::submitzones::{self, Place};

#[derive(Clone, Copy, Debug)]
pub(super) enum Stage {
    Begin,
    AskOnce,
    Steps,
    Preludes,
    Flush,
    Snapshots,
    PiecesSend,
    TextureSend,
    MipBudget,
    MipQueue,
    MipSetup,
    MipRecording,
    MipExecute,
    MipPublication,
    TextureQueue,
    TextureUploads,
    TextureMirrors,
    TextureRelease,
    BufferObjects,
    SmallSend,
    CardBefore,
}

pub(super) struct Preparation {
    #[cfg(feature = "diagnostics")]
    timing: Option<diagnostics::Timing>,
}

impl Preparation {
    pub(super) fn new(started: Instant) -> Self {
        #[cfg(not(feature = "diagnostics"))]
        let _ = started;
        Self {
            #[cfg(feature = "diagnostics")]
            timing: diagnostics::enabled().then(|| diagnostics::Timing::new(started)),
        }
    }

    pub(super) fn to(&mut self, stage: Stage, place: Place) {
        self.mark(stage);
        submitzones::to(place);
    }

    pub(super) fn mark(&mut self, stage: Stage) {
        #[cfg(feature = "diagnostics")]
        if let Some(timing) = &mut self.timing {
            timing.advance(stage, Instant::now());
        }
        #[cfg(not(feature = "diagnostics"))]
        let _ = stage;
    }

    pub(super) fn settled(&mut self, waited: Duration) {
        #[cfg(feature = "diagnostics")]
        if let Some(timing) = &mut self.timing {
            timing.settled(waited);
        }
        #[cfg(not(feature = "diagnostics"))]
        let _ = waited;
    }

    /// Called at the existing meter addition, under the existing submission
    /// mutex. No timing or logging extends the measured endpoint.
    pub(super) fn commit(self, prepared: Instant, late: bool, meter_us: u64) {
        #[cfg(feature = "diagnostics")]
        if let Some(timing) = self.timing {
            diagnostics::record(timing.finish(prepared, late, meter_us));
        }
        #[cfg(not(feature = "diagnostics"))]
        let _ = (prepared, late, meter_us);
    }
}

pub(super) fn report(frames: u32, meter_us: u64) {
    #[cfg(feature = "diagnostics")]
    if diagnostics::enabled() {
        diagnostics::report(frames, meter_us);
    }
    #[cfg(not(feature = "diagnostics"))]
    let _ = (frames, meter_us);
}

#[cfg(feature = "diagnostics")]
mod diagnostics {
    use super::{Duration, Instant, Stage};
    use std::sync::{Mutex, OnceLock};
    use std::sync::atomic::{AtomicU64, Ordering, fence};

    const STAGES: [Stage; Stage::CardBefore as usize + 1] = {
        use Stage::*;
        [Begin, AskOnce, Steps, Preludes, Flush, Snapshots, PiecesSend, TextureSend,
            MipBudget, MipQueue, MipSetup, MipRecording, MipExecute, MipPublication,
            TextureQueue, TextureUploads, TextureMirrors, TextureRelease, BufferObjects,
            SmallSend, CardBefore]
    };
    const N: usize = STAGES.len();

    pub(super) fn enabled() -> bool {
        static ENABLED: OnceLock<bool> = OnceLock::new();
        *ENABLED.get_or_init(|| std::env::var("LARP_SUBMIT_PREP_DISTRIBUTION").as_deref() == Ok("1"))
    }

    pub(super) struct Timing {
        last: Instant,
        stage: Stage,
        ns: [u64; N],
        settle_ns: [u64; N],
    }

    impl Timing {
        pub(super) fn new(start: Instant) -> Self {
            Self { last: start, stage: Stage::Begin, ns: [0; N], settle_ns: [0; N] }
        }

        pub(super) fn advance(&mut self, stage: Stage, at: Instant) {
            self.ns[self.stage as usize] += at.saturating_duration_since(self.last).as_nanos() as u64;
            self.last = at;
            self.stage = stage;
        }

        pub(super) fn settled(&mut self, time: Duration) {
            self.settle_ns[self.stage as usize] += time.as_nanos() as u64;
        }

        pub(super) fn finish(mut self, end: Instant, late: bool, meter_us: u64) -> Totals {
            self.advance(self.stage, end);
            let mut net_ns = 0u64;
            let stage_us = std::array::from_fn(|stage| {
                let last_us = net_ns / 1000;
                let excluded = if late { self.settle_ns[stage] } else { 0 };
                net_ns += self.ns[stage].saturating_sub(excluded);
                // Carry remainders so the buckets round once, as the meter does.
                net_ns / 1000 - last_us
            });
            Totals {
                counts: [1, u64::from(late), meter_us,
                    if late { self.settle_ns.iter().sum::<u64>() / 1000 } else { 0 },
                    u64::from(net_ns / 1000 != meter_us)],
                stage_us,
            }
        }
    }

    #[derive(Clone, Copy, Default)]
    pub(super) struct Totals {
        // Completed submissions, send-ahead submissions, original meter input,
        // settle time excluded, and submissions with a nonmatching partition.
        counts: [u64; 5],
        stage_us: [u64; N],
    }

    struct Journal {
        version: AtomicU64,
        counts: [AtomicU64; 5],
        stages: [AtomicU64; N],
    }

    static TOTAL: Journal = Journal {
        version: AtomicU64::new(0),
        counts: [const { AtomicU64::new(0) }; 5],
        stages: [const { AtomicU64::new(0) }; N],
    };

    pub(super) fn record(sample: Totals) {
        // Host::submit already serializes writers on the single Host's mutex.
        // The reporter never takes that mutex or waits for a publication.
        let version = TOTAL.version.fetch_add(1, Ordering::AcqRel);
        for (sum, add) in TOTAL.counts.iter().chain(&TOTAL.stages)
            .zip(sample.counts.into_iter().chain(sample.stage_us))
        {
            if add != 0 {
                sum.store(sum.load(Ordering::Relaxed) + add, Ordering::Relaxed);
            }
        }
        TOTAL.version.store(version.wrapping_add(2), Ordering::Release);
    }

    fn snapshot() -> Option<Totals> {
        let before = TOTAL.version.load(Ordering::Acquire);
        if before % 2 != 0 {
            return None;
        }
        let counts = TOTAL.counts.each_ref().map(|value| value.load(Ordering::Relaxed));
        let stage_us = TOTAL.stages.each_ref().map(|value| value.load(Ordering::Relaxed));
        fence(Ordering::Acquire);
        (TOTAL.version.load(Ordering::Relaxed) == before).then_some(Totals { counts, stage_us })
    }

    #[derive(Default)]
    struct Cursor {
        previous: Totals,
        frames: u64,
        old_meter_us: u64,
    }

    impl Cursor {
        fn show(&mut self, frames: u32, meter_us: u64) {
            self.frames += u64::from(frames);
            self.old_meter_us += meter_us;
            let Some(now) = snapshot() else { return; };
            let [submissions, late, paired_meter_us, excluded_settle_us, mismatches] =
                std::array::from_fn(|i| now.counts[i] - self.previous.counts[i]);
            let stage_us: [u64; N] = std::array::from_fn(|i| now.stage_us[i] - self.previous.stage_us[i]);
            self.previous = now;
            let frames = std::mem::take(&mut self.frames);
            let frame_meter_us = std::mem::take(&mut self.old_meter_us);
            let stage_total_us = stage_us.iter().sum::<u64>();
            let stages: Vec<_> = STAGES.into_iter().zip(stage_us).filter(|&(_, time)| time != 0).collect();
            tracing::info!(frames, submissions, late, paired_meter_us, frame_meter_us, excluded_settle_us,
                stage_total_us, mismatches, ?stages, "host submission: preparation distribution");
        }
    }

    pub(super) fn report(frames: u32, meter_us: u64) {
        // Only the frame reporter uses this cursor. It survives swap-chain
        // recreation just like the original process-wide meter counter.
        static CURSOR: Mutex<Option<Cursor>> = Mutex::new(None);
        CURSOR.lock().unwrap_or_else(|e| e.into_inner())
            .get_or_insert_with(Cursor::default).show(frames, meter_us);
    }
}
