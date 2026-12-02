//! Host-memory admission for speculative texture work and reusable upload storage.
use std::sync::OnceLock;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use windows_sys::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};

const MIB: u64 = 1 << 20;
const GIB: u64 = 1 << 30;
static PRESSURED: AtomicBool = AtomicBool::new(false);
static HEADROOM: AtomicU64 = AtomicU64::new(u64::MAX);

fn memory_status() -> Option<MEMORYSTATUSEX> {
    // SAFETY: the API initializes the fields of a correctly sized structure.
    let mut status: MEMORYSTATUSEX = unsafe { std::mem::zeroed() };
    status.dwLength = std::mem::size_of::<MEMORYSTATUSEX>() as u32;
    (unsafe { GlobalMemoryStatusEx(&mut status) } != 0).then_some(status)
}

// The texture sweep may run for seconds inside a single submitted frame.
static NEXT_COMMIT_SAMPLE: AtomicU64 = AtomicU64::new(0);
static AVAILABLE_COMMIT: AtomicU64 = AtomicU64::new(u64::MAX);
static RETRY_UPLOAD_AT: AtomicU64 = AtomicU64::new(0);

pub(crate) fn allocation_error(error: &windows::core::Error) {
    if error.code() == windows::Win32::Foundation::E_OUTOFMEMORY {
        count(SAID_FAILED);
        RETRY_UPLOAD_AT.fetch_max(crate::host::coarse_ms().saturating_add(500), Ordering::Relaxed);
    }
}

thread_local! {
    static STAGING_DEFERRED: std::cell::Cell<bool> = const { std::cell::Cell::new(false) };
}

pub(crate) fn note_staging_deferred() {
    STAGING_DEFERRED.set(true);
}

pub(crate) fn take_staging_deferred() -> bool {
    STAGING_DEFERRED.replace(false)
}

pub(crate) fn upload_refused() -> bool {
    crate::host::coarse_ms() < RETRY_UPLOAD_AT.load(Ordering::Relaxed)
}

fn sample_commit(now: u64) -> u64 {
    let next = NEXT_COMMIT_SAMPLE.load(Ordering::Relaxed);
    if now >= next
        && NEXT_COMMIT_SAMPLE
            .compare_exchange(next, now.saturating_add(32), Ordering::Relaxed, Ordering::Relaxed)
            .is_ok()
        && let Some(status) = memory_status()
    {
        AVAILABLE_COMMIT.store(status.ullAvailPageFile, Ordering::Relaxed);
    }
    AVAILABLE_COMMIT.load(Ordering::Relaxed)
}

fn has_upload_reserve(commit: u64, bake: bool) -> bool {
    // Keep a protective floor against Rust/game OOM aborts without starving
    // bindless world textures or one-shot ped decoration bakes when steady-state
    // commit headroom sits in the 1-4 GiB range on 32 GiB hosts.
    commit >= if bake { 256 * MIB } else { 512 * MIB }
}

fn has_growth_reserve(commit: u64, bake: bool) -> bool {
    // Growing a fresh 64 MiB upload block for speculative bindless prefetch
    // requires more headroom than reusing slices already committed inside the
    // staging pool.
    commit >= if bake { 256 * MIB } else { 1024 * MIB }
}

/// Leave commit for game allocations and submissions already in flight while
/// still letting bindless textures and one-shot material bakes upload.
pub(crate) fn admit_texture_pass(bake: bool) -> bool {
    let now = crate::host::coarse_ms();
    count(SAID_PASSES);
    if now < RETRY_UPLOAD_AT.load(Ordering::Relaxed) {
        count(SAID_PASSES_REFUSED_FAILURE);
        return false;
    }
    let admitted = has_upload_reserve(sample_commit(now), bake);
    if !admitted {
        count(SAID_PASSES_REFUSED_RESERVE);
    }
    admitted
}

/// What this module said since the start, for the memory lines ([`line`]):
/// looks once a second ([`refresh`]), those under pressure, those of them
/// with commit above where pressure by commit begins (4 GiB: the pressure was
/// physical memory's), those with commit under [`critical_commit`]'s 1.5 GiB;
/// texture passes asked for and refused for a failed allocation and for the
/// reserve ([`admit_texture_pass`]); new staging buffers asked for and
/// refused likewise ([`allow_staging_growth`]); allocations that failed for
/// want of memory; questions whether commit is critical and how often it was.
static SAID: [AtomicU64; 13] = [const { AtomicU64::new(0) }; 13];
const SAID_LOOKS: usize = 0;
const SAID_PRESSURED: usize = 1;
const SAID_PRESSURED_PHYSICAL: usize = 2;
const SAID_LOOKS_CRITICAL: usize = 3;
const SAID_PASSES: usize = 4;
const SAID_PASSES_REFUSED_FAILURE: usize = 5;
const SAID_PASSES_REFUSED_RESERVE: usize = 6;
const SAID_GROWTH: usize = 7;
const SAID_GROWTH_REFUSED_FAILURE: usize = 8;
const SAID_GROWTH_REFUSED_RESERVE: usize = 9;
const SAID_FAILED: usize = 10;
const SAID_CRITICAL_ASKED: usize = 11;
const SAID_CRITICAL: usize = 12;
/// The least physical memory free and the least commit left that [`refresh`]
/// has seen.
static LEAST: [AtomicU64; 2] = [const { AtomicU64::new(u64::MAX) }; 2];

fn count(what: usize) {
    SAID[what].fetch_add(1, Ordering::Relaxed);
}

/// The memory lines' line of what this module said since the start
/// ([`SAID`]).
#[cfg(feature = "diagnostics")]
pub(crate) fn line() {
    let n: Vec<u64> = SAID.iter().map(|c| c.load(Ordering::Relaxed)).collect();
    let least = |i: usize| match LEAST[i].load(Ordering::Relaxed) {
        u64::MAX => 0,
        bytes => bytes >> 20,
    };
    tracing::info!(
        "memory, the PC's (residency), since the start: {} looks a second apart, {} under pressure ({} of them with more than 4 GiB left to commit: \
         by physical memory alone), {} with less than 1.5 GiB left to commit; the least seen: {} MB of physical memory free, {} MB left to commit; \
         texture passes asked for {}, refused {} after a failed allocation and {} for the reserve; new staging buffers ahead asked for {}, refused {} \
         and {}; allocations failed for want of memory {}; commit critical in {} of {} questions; now {} (LEONIDA_COMMIT_FLOOR: {})",
        n[SAID_LOOKS],
        n[SAID_PRESSURED],
        n[SAID_PRESSURED_PHYSICAL],
        n[SAID_LOOKS_CRITICAL],
        least(0),
        least(1),
        n[SAID_PASSES],
        n[SAID_PASSES_REFUSED_FAILURE],
        n[SAID_PASSES_REFUSED_RESERVE],
        n[SAID_GROWTH],
        n[SAID_GROWTH_REFUSED_FAILURE],
        n[SAID_GROWTH_REFUSED_RESERVE],
        n[SAID_FAILED],
        n[SAID_CRITICAL],
        n[SAID_CRITICAL_ASKED],
        if pressured() { "under pressure" } else { "not under pressure" },
        crate::resource::commit_floor_note(),
    );
}

/// The commit the system has left, sampled at most 32 ms ago.
pub(crate) fn available_commit() -> u64 {
    sample_commit(crate::host::coarse_ms())
}

/// Whether the staging allocator may commit a brand-new OS upload buffer
/// (reusing existing free ranges in already-committed pool blocks stays open
/// whenever `admit_texture_pass` is true).
pub(crate) fn allow_staging_growth(bake: bool) -> bool {
    let now = crate::host::coarse_ms();
    count(SAID_GROWTH);
    if now < RETRY_UPLOAD_AT.load(Ordering::Relaxed) {
        count(SAID_GROWTH_REFUSED_FAILURE);
        return false;
    }
    let allowed = has_growth_reserve(sample_commit(now), bake);
    if !allowed {
        count(SAID_GROWTH_REFUSED_RESERVE);
    }
    allowed
}

pub(crate) fn limited_host_ram() -> bool {
    static LIMITED: OnceLock<bool> = OnceLock::new();
    *LIMITED.get_or_init(|| memory_status().is_some_and(|s| s.ullTotalPhys <= 32 * GIB))
}

fn next_pressure(was: bool, physical: u64, commit: u64) -> bool {
    if was {
        physical < 5 * GIB || commit < 6 * GIB
    } else {
        physical <= 3 * GIB || commit <= 4 * GIB
    }
}

// ---- Host memory relief (2 Dec 2026): brought over from the VIctory Neo tree's residency.rs, where it
// has run since 29 Nov 2026. This build had none, and with the card sizes of a 24 GB card it left the PC 0.5-1.3 GB
// free in both scenes measured on 1 Dec (35 GB private, 23.9 GB of it in memory), where the Neo build, which
// empties its working set once the load lies still, kept 3.6-7.3 GB free.

/// When the working set was last emptied ([`relieve`]; [`crate::host::coarse_ms`], 0: never),
/// and how long to wait before the next time.
static LAST_RELIEF_MS: AtomicU64 = AtomicU64::new(0);
static RELIEF_WAIT_MS: AtomicU64 = AtomicU64::new(RELIEF_WAIT_FIRST_MS);
const RELIEF_WAIT_FIRST_MS: u64 = 60_000;
const RELIEF_WAIT_MOST_MS: u64 = 600_000;

/// The free physical memory under which the process's working set is emptied, in bytes
/// (`LEONIDA_HOST_RELIEF_MB`; 0: never). Unset: 3 GiB on a PC of 32 GiB or less, never on a
/// larger one.
///
/// Most of what this process commits when a scene loads is written once and not looked at
/// again. Measured with the Neo build on a PC of 32 GB (RTX 3090, 2026-11-29): the process went
/// from 12 GB to 26-28 GB private within six seconds of the world loading and on to 32 GB, the
/// PC was left with 0.4-0.9 GB free and frames of 100 ms and more came in most seconds. Emptied
/// once, 40 s after the load, the working set came back to 11.2 GB and stayed there for the five
/// minutes measured, the PC kept 7.1 GB free, and the frame went from 46-68 ms to a steady
/// 43-45 ms. What is in use comes straight back from memory; what is not goes to the page file
/// and stays there.
fn relief_below() -> Option<u64> {
    static BELOW: OnceLock<Option<u64>> = OnceLock::new();
    *BELOW.get_or_init(|| match std::env::var("LEONIDA_HOST_RELIEF_MB").ok().and_then(|v| v.trim().parse::<u64>().ok()) {
        Some(0) => None,
        Some(mb) => Some(mb.saturating_mul(MIB)),
        None => limited_host_ram().then_some(3 * GIB),
    })
}

/// How long to wait after a relief at `now`, given the one before at `last` (0: none) and the
/// wait that held then: a minute, doubled (ten minutes at most) each time the memory ran low
/// again within three waits of the last relief, since then what is in use does not fit and
/// emptying it again only costs the frames it takes to come back.
fn next_relief_wait(last: u64, now: u64, wait: u64) -> u64 {
    if last != 0 && now < last.saturating_add(wait.saturating_mul(3)) {
        wait.saturating_mul(2).min(RELIEF_WAIT_MOST_MS)
    } else {
        RELIEF_WAIT_FIRST_MS
    }
}

/// Free physical memory under which a relief does not wait for the commit to settle, and how
/// long after the last relief it may come again then. Both are choices: at 1 GiB and 8 s the
/// relief came four times in the 30 s of a scene's load on a PC with 22 GB free at the start
/// (2026-11-29), and each time costs the call (0.7-1.8 s) and the faults that bring back what
/// is in use.
const RELIEF_CRITICAL: u64 = 512 * MIB;
const RELIEF_CRITICAL_WAIT_MS: u64 = 20_000;
/// The available commit when it was last noted ([`commit_rising`]), when that was, whether it
/// had gone down by [`COMMIT_RISING`] or more since the note before: the process (or another)
/// is still taking memory.
static LAST_COMMIT: AtomicU64 = AtomicU64::new(u64::MAX);
static COMMIT_AT_MS: AtomicU64 = AtomicU64::new(0);
static COMMIT_ROSE: AtomicBool = AtomicBool::new(false);
const COMMIT_RISING: u64 = 256 * MIB;

/// Whether memory is still being committed: the available commit is noted about once a
/// second (the callers of `refresh` may come more often than that), and compared with the
/// note before.
fn commit_rising(commit: u64, now: u64) -> bool {
    let at = COMMIT_AT_MS.load(Ordering::Relaxed);
    if (at != 0 && now < at.saturating_add(800)) || COMMIT_AT_MS.compare_exchange(at, now, Ordering::Relaxed, Ordering::Relaxed).is_err() {
        return COMMIT_ROSE.load(Ordering::Relaxed);
    }
    let was = LAST_COMMIT.swap(commit, Ordering::Relaxed);
    let rose = was != u64::MAX && was.saturating_sub(commit) > COMMIT_RISING;
    COMMIT_ROSE.store(rose, Ordering::Relaxed);
    rose
}

/// Whether the working set is to be emptied now: the PC's free memory (`physical`) is under
/// `below`, and either the commit has settled (`rising` false) and the wait since the last
/// relief is over (`since_ms`; `None`: there was none), or the free memory is under
/// [`RELIEF_CRITICAL`] and the last relief is [`RELIEF_CRITICAL_WAIT_MS`] back.
///
/// Why the commit must settle: a relief at the start of a scene's load is wasted. Measured
/// 2026-11-29 (RTX 3090, 32 GB of which 9 GB were other programs'): fired at 2.9 GB free as the
/// load began, the working set went from 17.7 to 2.4 GB and was back at 15.5 GB eight seconds
/// later with the process still committing; for the minute the next relief had to wait, the
/// PC had 75-560 MB free and frames of 0.5 and 1.4 s. The call itself stops every thread for
/// about 1.7 s, so it should come once, when what was loaded lies still.
fn relief_due(physical: u64, below: u64, rising: bool, since_ms: Option<u64>, wait: u64) -> bool {
    if physical >= below {
        return false;
    }
    if physical < RELIEF_CRITICAL.min(below) {
        return since_ms.is_none_or(|since| since >= RELIEF_CRITICAL_WAIT_MS);
    }
    !rising && since_ms.is_none_or(|since| since >= wait)
}

/// The PC's memory free now, in bytes (0 if Windows does not say).
pub(crate) fn physical_free() -> u64 {
    memory_status().map_or(0, |s| s.ullAvailPhys)
}

/// Empties this process's working set if [`relief_due`] says so of the PC's free memory
/// (`physical`) and its available commit (`commit`).
fn relieve(physical: u64, commit: u64) {
    let Some(below) = relief_below() else { return };
    let now = crate::host::coarse_ms().max(1);
    let rising = commit_rising(commit, now);
    let (last, wait) = (LAST_RELIEF_MS.load(Ordering::Relaxed), RELIEF_WAIT_MS.load(Ordering::Relaxed));
    if !relief_due(physical, below, rising, (last != 0).then(|| now.saturating_sub(last)), wait) {
        return;
    }
    // (More than one thread may call `refresh`: only the one that moves the time on goes ahead.)
    if LAST_RELIEF_MS.compare_exchange(last, now, Ordering::Relaxed, Ordering::Relaxed).is_err() {
        return;
    }
    let next = next_relief_wait(last, now, wait);
    RELIEF_WAIT_MS.store(next, Ordering::Relaxed);
    let began = std::time::Instant::now();
    // SAFETY: this process's own pseudo handle; the call takes pages out of the working set
    // and frees or changes nothing.
    let ok = unsafe {
        windows_sys::Win32::System::ProcessStatus::K32EmptyWorkingSet(windows_sys::Win32::System::Threading::GetCurrentProcess())
    } != 0;
    tracing::info!(
        ok,
        physical_free_mib_before = physical >> 20,
        physical_free_mib_after = physical_free() >> 20,
        took_ms = began.elapsed().as_millis() as u64,
        next_in_s = next / 1000,
        commit_still_rising = rising,
        "host memory relief: the working set was emptied, what is in use comes back by itself (LEONIDA_HOST_RELIEF_MB=0: never)"
    );
}

/// Called by the once-per-second submission sweep. A failed sample keeps the last good state.
pub(crate) fn refresh() {
    let Some(status) = memory_status() else { return };
    let (physical, commit) = (status.ullAvailPhys, status.ullAvailPageFile);
    HEADROOM.store(physical.min(commit), Ordering::Relaxed);
    relieve(physical, commit);
    let was = pressured();
    let pressure = next_pressure(was, physical, commit);
    count(SAID_LOOKS);
    if pressure {
        count(SAID_PRESSURED);
        if commit > 4 * GIB {
            count(SAID_PRESSURED_PHYSICAL);
        }
    }
    if commit < 1536 * MIB {
        count(SAID_LOOKS_CRITICAL);
    }
    LEAST[0].fetch_min(physical, Ordering::Relaxed);
    LEAST[1].fetch_min(commit, Ordering::Relaxed);
    if pressure != was {
        PRESSURED.store(pressure, Ordering::Relaxed);
        if pressure {
            tracing::warn!(
                pid = std::process::id(),
                frame = crate::frame::current(),
                physical_free_mib = physical >> 20,
                available_commit_mib = commit >> 20,
                buffer_mirror_span_mib = crate::shadow::live_span_bytes() >> 20,
                texture_staging_mib = crate::texture::live_staging_bytes() >> 20,
                spare_scratch_mib = crate::host::ALIVE[4].load(Ordering::Relaxed) >> 20,
                game_filled_gpu_texture_mib = crate::resource::KINDS[1].load(Ordering::Relaxed) >> 20,
                "host memory pressure: limiting texture prefetch and idle upload storage"
            );
        } else {
            tracing::info!(physical_free_mib = physical >> 20, available_commit_mib = commit >> 20, "host memory pressure cleared");
        }
    }
}

pub(crate) fn headroom() -> Option<u64> {
    let bytes = HEADROOM.load(Ordering::Relaxed);
    (bytes != u64::MAX).then_some(bytes)
}

pub(crate) fn pressured() -> bool {
    PRESSURED.load(Ordering::Relaxed)
}

/// True when OS commit headroom is critically low (< 1.5 GiB) or an allocation
/// just failed with `E_OUTOFMEMORY`, requiring emergency throttling.
pub(crate) fn critical_commit() -> bool {
    let now = crate::host::coarse_ms();
    let critical = now < RETRY_UPLOAD_AT.load(Ordering::Relaxed) || sample_commit(now) < 1536 * MIB;
    count(SAID_CRITICAL_ASKED);
    if critical {
        count(SAID_CRITICAL);
    }
    critical
}

/// A soft per-frame admission limit. A single texture can cross it. The
/// queue retains unserved slots so they can be retried on later frames.
pub(crate) fn prefetch_limit(bytes: u64, pressure: bool, critical: bool, limited: bool, staging: u64) -> u64 {
    if critical {
        bytes.min(16 << 20)
    } else if pressure || (limited && staging >= GIB) {
        bytes.min(64 << 20)
    } else {
        bytes
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bake_and_lookahead_leave_room_for_live_game_allocations() {
        for (commit, bake, lookahead, growth) in [
            (128 * MIB, false, false, false),
            (256 * MIB, true, false, false),
            (512 * MIB, true, true, false),
            (768 * MIB, true, true, false),
            (1024 * MIB, true, true, true),
        ] {
            assert_eq!(has_upload_reserve(commit, true), bake);
            assert_eq!(has_upload_reserve(commit, false), lookahead);
            assert_eq!(has_growth_reserve(commit, false), growth);
        }
    }

    #[test]
    fn relief_waits_a_minute_and_longer_when_it_did_not_last() {
        // The first relief, and one long after the last: a minute.
        assert_eq!(next_relief_wait(0, 5_000, RELIEF_WAIT_FIRST_MS), 60_000);
        assert_eq!(next_relief_wait(10_000, 10_000 + 180_000, 60_000), 60_000);
        // Low again within three waits: doubled, up to ten minutes.
        assert_eq!(next_relief_wait(10_000, 10_000 + 61_000, 60_000), 120_000);
        assert_eq!(next_relief_wait(10_000, 10_000 + 179_999, 60_000), 120_000);
        assert_eq!(next_relief_wait(10_000, 10_000 + 400_000, 480_000), 600_000);
        assert_eq!(next_relief_wait(10_000, 10_000 + 700_000, 600_000), 600_000);
    }

    #[test]
    fn a_relief_waits_for_the_commit_to_settle_unless_memory_is_nearly_gone() {
        const BELOW: u64 = 3 * GIB;
        // Enough free memory: never.
        assert!(!relief_due(4 * GIB, BELOW, false, None, 60_000));
        // Low, the first time: only once the commit lies still.
        assert!(!relief_due(2 * GIB, BELOW, true, None, 60_000));
        assert!(relief_due(2 * GIB, BELOW, false, None, 60_000));
        // Low again: after the wait, and still only with the commit settled.
        assert!(!relief_due(2 * GIB, BELOW, false, Some(59_000), 60_000));
        assert!(relief_due(2 * GIB, BELOW, false, Some(60_000), 60_000));
        assert!(!relief_due(2 * GIB, BELOW, true, Some(600_000), 60_000));
        // Nearly gone: at once whatever the commit does, and again twenty seconds on.
        assert!(relief_due(GIB / 4, BELOW, true, None, 60_000));
        assert!(!relief_due(GIB / 4, BELOW, true, Some(19_999), 60_000));
        assert!(relief_due(GIB / 4, BELOW, true, Some(20_000), 60_000));
        // Above a threshold set lower than the critical one: never.
        assert!(!relief_due(GIB / 4, GIB / 8, false, None, 60_000));
    }

    #[test]
    fn either_constraint_enters_pressure_and_both_must_recover() {
        assert!(next_pressure(false, 12 * GIB, 4 * GIB));
        assert!(next_pressure(false, 3 * GIB, 16 * GIB));
        assert!(next_pressure(true, 4 * GIB, 7 * GIB));
        assert!(next_pressure(true, 6 * GIB, 5 * GIB));
        assert!(!next_pressure(true, 5 * GIB, 6 * GIB));
        assert!(!next_pressure(false, 4 * GIB, 5 * GIB));
    }

    #[test]
    fn prefetch_respects_existing_budgets_and_resumes_after_recovery() {
        assert_eq!(prefetch_limit(512 << 20, false, false, true, GIB), 64 << 20);
        assert_eq!(prefetch_limit(512 << 20, false, false, true, GIB - 1), 512 << 20);
        assert_eq!(prefetch_limit(512 << 20, false, false, false, 2 * GIB), 512 << 20);
        assert_eq!(prefetch_limit(0, true, true, false, 0), 0);
        assert_eq!(prefetch_limit(8 << 20, true, true, false, 0), 8 << 20);
        assert_eq!(prefetch_limit(512 << 20, true, false, false, 0), 64 << 20);
        assert_eq!(prefetch_limit(512 << 20, true, true, false, 0), 16 << 20);
        assert_eq!(prefetch_limit(192 << 20, false, false, false, 0), 192 << 20);
    }
}
