//! Bounded history of queue progress before a stall or device removal.

use std::collections::VecDeque;
use std::fmt;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::{Mutex, OnceLock, mpsc};
use std::time::Duration;

const INTERVAL: Duration = Duration::from_millis(250);
const SHORT_INTERVAL: Duration = Duration::from_millis(12);
const SHORT_GAP: Duration = Duration::from_millis(40);
const MAX_SAMPLES: usize = 16;

#[derive(Clone, Copy)]
struct PresentGap {
    token: u64,
    end_us: u64,
    elapsed_us: u64,
    path: Option<PresentPath>,
}

impl PresentGap {
    fn samples(self, samples: &[Sample]) -> &[Sample] {
        let begin_us = self.end_us.saturating_sub(self.elapsed_us);
        let start = samples.partition_point(|sample| sample.at_us < begin_us).saturating_sub(1);
        let end = (samples.partition_point(|sample| sample.at_us <= self.end_us) + 1).min(samples.len());
        &samples[start..end]
    }

    fn report(self) {
        let history = recent();
        let samples = self.samples(&history);
        tracing::info!(
            token = self.token,
            gap_end_us = self.end_us,
            gap_us = self.elapsed_us,
            samples = samples.len(),
            "queue snapshots: counted present after a long gap"
        );
        if let Some(path) = self.path.filter(|path| path.entry.token == self.token) {
            tracing::info!(
                token = self.token,
                queue_enter_us = path.entry.entered_us,
                held_released_us = path.entry.released_us,
                dxgi_begin_us = path.dxgi_begin_us,
                dxgi_end_us = path.dxgi_end_us,
                own_submission = path.own_submission,
                graphics_fence = path.graphics_fence,
                hresult = path.hresult,
                "queue snapshots: present call in gap"
            );
            for (queue, write) in path.plane_writes.into_iter().enumerate() {
                if let Some(write) = write {
                    tracing::info!(
                        token = self.token,
                        queue = crate::queues::name(queue),
                        list_id = write.list_id,
                        submission = write.submission,
                        fence = write.fence,
                        sent_us = write.sent_us,
                        "queue snapshots: submitted write use for the first present plane"
                    );
                }
            }
        }
        for sample in samples {
            tracing::info!(token = self.token, %sample, "queue snapshots: sample near present gap");
        }
    }
}

struct GapObserver {
    sender: mpsc::SyncSender<PresentGap>,
    threshold: Duration,
}

static PRESENT_GAPS: OnceLock<GapObserver> = OnceLock::new();
static SUBMIT_LOCK_ATTEMPTS: AtomicUsize = AtomicUsize::new(0);

/// A Host::submit caller between the lock attempt and lock acquisition.
pub(crate) struct SubmitLockAttempt<'a>(&'a AtomicUsize);

impl SubmitLockAttempt<'static> {
    pub(crate) fn observe() -> Option<Self> {
        PRESENT_GAPS
            .get()
            .map(|_| Self::begin(&SUBMIT_LOCK_ATTEMPTS))
    }
}

impl<'a> SubmitLockAttempt<'a> {
    fn begin(attempts: &'a AtomicUsize) -> Self {
        attempts.fetch_add(1, Ordering::Relaxed);
        Self(attempts)
    }
}

impl Drop for SubmitLockAttempt<'_> {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::Relaxed);
    }
}

pub(crate) fn submit_lock_attempts() -> usize {
    SUBMIT_LOCK_ATTEMPTS.load(Ordering::Relaxed)
}

/// Report from the observer thread. A blocked driver query cannot block a present.
pub(crate) fn start(sample: impl Fn(bool) -> Option<Sample> + Send + 'static) {
    let short_gaps = std::env::var("LARP_QUEUE_SNAPSHOTS_SHORT").as_deref() == Ok("1");
    let (interval, threshold) = if short_gaps { (SHORT_INTERVAL, SHORT_GAP) } else { (INTERVAL, INTERVAL) };
    let (sender, receiver) = mpsc::sync_channel::<PresentGap>(1);
    match std::thread::Builder::new().name("larp-queue-snapshots".into()).spawn(move || loop {
        std::thread::sleep(interval);
        if let Some(sample) = sample(!short_gaps) {
            record(sample);
        }
        if let Ok(gap) = receiver.try_recv() {
            gap.report();
        }
    }) {
        Ok(_) => {
            let _ = PRESENT_GAPS.set(GapObserver { sender, threshold });
        }
        Err(error) => tracing::warn!(%error, "queue snapshots: observer could not start"),
    }
}

/// The title's own present call, before and after releasing held queues.
#[derive(Clone, Copy)]
pub(crate) struct PresentEntry {
    token: u64,
    entered_us: u64,
    released_us: u64,
}

impl PresentEntry {
    pub(crate) fn observe() -> Option<Self> {
        PRESENT_GAPS.get().map(|_| Self {
            token: crate::frame::current(),
            entered_us: crate::host::now_us(),
            released_us: 0,
        })
    }

    pub(crate) fn held_released(&mut self) {
        self.released_us = crate::host::now_us();
    }
}

#[derive(Clone, Copy)]
pub(crate) struct PresentPath {
    pub(crate) entry: PresentEntry,
    pub(crate) dxgi_begin_us: u64,
    pub(crate) dxgi_end_us: u64,
    pub(crate) own_submission: u64,
    pub(crate) graphics_fence: u64,
    pub(crate) hresult: i32,
    pub(crate) plane_writes: [Option<PlaneWriteUse>; 2],
}

pub(crate) fn plane_write_trace_enabled() -> bool {
    static ENABLED: OnceLock<bool> = OnceLock::new();
    *ENABLED.get_or_init(|| std::env::var_os("LARP_TRACE_PRESENT_PLANE_WRITES").is_some_and(|value| value == "1"))
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct PlaneWriteUse {
    pub(crate) list_id: u64,
    pub(crate) submission: u64,
    pub(crate) fence: u64,
    pub(crate) sent_us: u64,
}

/// Writable command uses of this texture after it has been presented.
/// Slot order is the host queue order. Neither slot establishes a write
/// by an untracked command or proves a dependency across queues.
#[derive(Default)]
pub(crate) struct PlaneWrites {
    watched: AtomicBool,
    uses: Mutex<[Option<PlaneWriteUse>; 2]>,
}

impl PlaneWrites {
    pub(crate) fn watch(&self) {
        self.watched.store(true, Ordering::Release);
    }

    pub(crate) fn watched(&self) -> bool {
        self.watched.load(Ordering::Acquire)
    }

    /// The submission lock orders records relative to composition.
    pub(crate) fn note(&self, queue: usize, write: PlaneWriteUse) {
        self.uses.lock().unwrap_or_else(|e| e.into_inner())[queue] = Some(write);
    }

    pub(crate) fn snapshot(&self) -> [Option<PlaneWriteUse>; 2] {
        *self.uses.lock().unwrap_or_else(|e| e.into_inner())
    }
}

pub(crate) fn note_present_gap(token: u64, gap: Duration, path: Option<PresentPath>) {
    if gap >= SHORT_GAP
        && let Some(observer) = PRESENT_GAPS.get()
        && gap >= observer.threshold
    {
        let _ = observer.sender.try_send(PresentGap {
            token,
            end_us: crate::host::now_us(),
            elapsed_us: gap.as_micros() as u64,
            path,
        });
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Fence {
    signalled: u64,
    completed: Option<u64>,
}

impl Fence {
    pub(crate) fn new(signalled: u64, completed: u64) -> Self {
        // D3D12 reports the removal sentinel in place of a fence value.
        Self {
            signalled,
            completed: (completed != u64::MAX).then_some(completed),
        }
    }

    fn wait_state(self, target: u64) -> &'static str {
        if target == 0 {
            return "none";
        }
        match self.completed {
            None => "device removed",
            Some(done) if done >= target => "reached",
            Some(_) if self.signalled >= target => "pending",
            Some(_) => "signal not observed",
        }
    }
}

impl fmt::Display for Fence {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self.completed {
            Some(done) => write!(f, "{}/{done}", self.signalled),
            None => write!(f, "{}/removed", self.signalled),
        }
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Sample {
    pub(crate) at_us: u64,
    pub(crate) frame: u64,
    pub(crate) started: u64,
    pub(crate) finished: u64,
    pub(crate) submit_phase: &'static str,
    pub(crate) submit_lock_attempts: usize,
    pub(crate) graphics: Fence,
    pub(crate) compute: Fence,
    pub(crate) copy: Fence,
    pub(crate) tiles: Fence,
    pub(crate) host_waits: Option<[u64; 2]>,
    pub(crate) copy_waits: Option<[u64; 2]>,
    pub(crate) tile_wait: u64,
    pub(crate) memory: Option<[[u64; 4]; 2]>,
}

impl fmt::Display for Sample {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "queue snapshot at {} us, frame {}, submissions started/finished {}/{}; fence signalled/completed: graphics {}, compute {}, copy {}, tiles {}",
            self.at_us,
            self.frame,
            self.started,
            self.finished,
            self.graphics,
            self.compute,
            self.copy,
            self.tiles
        )?;
        write!(
            f,
            "; submit phase {}, host submit lock attempts in progress {}",
            self.submit_phase, self.submit_lock_attempts
        )?;
        if let Some([graphics, compute]) = self.host_waits {
            write!(
                f,
                "; last host waits: graphics for compute {graphics} ({}), compute for graphics {compute} ({})",
                self.compute.wait_state(graphics),
                self.graphics.wait_state(compute)
            )?;
        } else {
            write!(f, "; last host waits unavailable")?;
        }
        if let Some([graphics, compute]) = self.copy_waits {
            write!(
                f,
                "; last copy targets: graphics {graphics} ({}), compute {compute} ({})",
                self.copy.wait_state(graphics),
                self.copy.wait_state(compute)
            )?;
        } else {
            write!(f, "; last copy targets unavailable")?;
        }
        write!(
            f,
            "; last copy tile target {} ({})",
            self.tile_wait,
            self.tiles.wait_state(self.tile_wait)
        )?;
        if let Some([[own_budget, own_used, ..], [shared_budget, shared_used, ..]]) = self.memory {
            write!(
                f,
                "; adapter memory used/budget bytes: local {own_used}/{own_budget}, nonlocal {shared_used}/{shared_budget}"
            )?;
        } else {
            write!(f, "; adapter memory unavailable")?;
        }
        Ok(())
    }
}

#[derive(Default)]
struct History {
    samples: VecDeque<Sample>,
}

impl History {
    fn record(&mut self, sample: Sample) {
        if self.samples.len() == MAX_SAMPLES {
            self.samples.pop_front();
        }
        self.samples.push_back(sample);
    }
}

static HISTORY: Mutex<History> = Mutex::new(History {
    samples: VecDeque::new(),
});

fn record(sample: Sample) {
    if let Ok(mut history) = HISTORY.try_lock() {
        history.record(sample);
    }
}

pub(crate) fn latest() -> Option<Sample> {
    HISTORY.try_lock().ok()?.samples.back().copied()
}

pub(crate) fn recent() -> Vec<Sample> {
    HISTORY.try_lock().ok().map_or_else(Vec::new, |history| {
        history.samples.iter().copied().collect()
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn watched_texture_keeps_its_latest_use_on_each_queue() {
        let main = PlaneWrites::default();
        let other = PlaneWrites::default();
        let graphics = PlaneWriteUse { list_id: 11, submission: 14, fence: 17, sent_us: 130 };
        let compute = PlaneWriteUse { list_id: 21, submission: 16, fence: 8, sent_us: 150 };
        let later = PlaneWriteUse { list_id: 31, submission: 20, fence: 18, sent_us: 160 };
        assert!(!main.watched());
        assert_eq!(main.snapshot(), [None; 2]);
        main.watch();
        assert!(main.watched());
        main.note(crate::queues::GRAPHICS, graphics);
        main.note(crate::queues::COMPUTE, compute);
        let before = main.snapshot();
        main.note(crate::queues::GRAPHICS, later);
        assert_eq!(before, [Some(graphics), Some(compute)]);
        assert_eq!(main.snapshot(), [Some(later), Some(compute)]);
        assert_eq!(other.snapshot(), [None; 2]);
    }

    fn sample(at_us: u64) -> Sample {
        Sample {
            at_us,
            frame: 2,
            started: 8,
            finished: 7,
            submit_phase: "preparing a submission",
            submit_lock_attempts: 2,
            graphics: Fence::new(8, 7),
            compute: Fence::new(12, u64::MAX),
            copy: Fence::new(6, 5),
            tiles: Fence::new(3, 3),
            host_waits: Some([12, 7]),
            copy_waits: Some([6, 5]),
            tile_wait: 3,
            memory: Some([[1024, 900, 0, 0], [2048, 300, 0, 0]]),
        }
    }

    #[test]
    fn history_keeps_only_the_newest_samples_in_order() {
        let mut history = History::default();
        for i in 0..MAX_SAMPLES + 3 {
            history.record(sample(i as u64));
        }
        let times: Vec<_> = history.samples.iter().map(|sample| sample.at_us).collect();
        assert_eq!(times, (3..(MAX_SAMPLES + 3) as u64).collect::<Vec<_>>());
    }

    #[test]
    fn gap_samples_include_nearest_boundaries() {
        let gap = PresentGap { token: 4, end_us: 105, elapsed_us: 40, path: None };
        let history: Vec<_> = (25..=150).step_by(25).map(sample).collect();
        let times: Vec<_> = gap.samples(&history).iter().map(|sample| sample.at_us).collect();
        assert_eq!(times, [50, 75, 100, 125]);
        assert!(gap.samples(&[]).is_empty());
        assert_eq!(gap.samples(&history[..1])[0].at_us, 25);
        assert_eq!(gap.samples(&history[4..])[0].at_us, 125);
    }

    #[test]
    fn lock_attempts_include_blocked_callers_until_they_acquire() {
        let attempts = AtomicUsize::new(0);
        let lock = Mutex::new(());
        let owner = lock.lock().unwrap();
        let (entered, seen) = mpsc::channel();
        std::thread::scope(|scope| {
            for _ in 0..2 {
                let entered = entered.clone();
                let (attempts, lock) = (&attempts, &lock);
                scope.spawn(move || {
                    let attempt = SubmitLockAttempt::begin(attempts);
                    entered.send(()).unwrap();
                    let _acquired = lock.lock().unwrap();
                    drop(attempt);
                });
            }
            seen.recv().unwrap();
            seen.recv().unwrap();
            assert_eq!(attempts.load(Ordering::Relaxed), 2);
            drop(owner);
        });
        assert_eq!(attempts.load(Ordering::Relaxed), 0);
    }

    #[test]
    fn driver_removal_is_never_reported_as_fence_completion() {
        assert_eq!(Fence::new(12, u64::MAX).wait_state(12), "device removed");
        assert_eq!(Fence::new(12, 11).wait_state(12), "pending");
        assert_eq!(Fence::new(12, 11).wait_state(13), "signal not observed");
        assert_eq!(Fence::new(12, 11).wait_state(11), "reached");
        assert_eq!(Fence::new(12, u64::MAX).wait_state(0), "none");
        let report = sample(41).to_string();
        assert!(report.contains("compute 12/removed"));
        assert!(report.contains(
            "submit phase preparing a submission, host submit lock attempts in progress 2"
        ));
        assert!(report.contains("graphics for compute 12 (device removed)"));
        assert!(report.contains("last copy targets: graphics 6 (pending), compute 5 (reached)"));
        assert!(report.contains("local 900/1024, nonlocal 300/2048"));
    }
}
