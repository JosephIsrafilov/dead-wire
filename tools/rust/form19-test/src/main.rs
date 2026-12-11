use std::collections::{HashMap, VecDeque};
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant, SystemTime};

const DEFAULT_WINDOWS_GODOT: &str =
    r"C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe";

struct Config {
    godot_bin: String,
    project_root: PathBuf,
    filter: Option<String>,
    workers: usize,
    timeout_secs: u64,
    retries: usize,
    list_only: bool,
    watch: bool,
    gate: bool,
}

#[derive(Clone)]
struct SuiteResult {
    rel_path: String,
    passed: bool,
    pass_count: usize,
    fail_count: usize,
    script_errors: usize,
    exit_code: Option<i32>,
    timed_out: bool,
    retried_crash: bool,
    duration: Duration,
    failure_excerpt: Vec<String>,
}

fn parse_args() -> Config {
    let cpus = thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(4);
    let mut cfg = Config {
        godot_bin: env::var("GODOT_BIN").unwrap_or_else(|_| {
            if Path::new(DEFAULT_WINDOWS_GODOT).exists() {
                DEFAULT_WINDOWS_GODOT.to_string()
            } else {
                "godot".to_string()
            }
        }),
        project_root: env::current_dir().unwrap_or_else(|_| PathBuf::from(".")),
        filter: None,
        workers: (cpus / 2).clamp(2, 8),
        timeout_secs: 90,
        retries: 1,
        list_only: false,
        watch: false,
        gate: false,
    };

    let args: Vec<String> = env::args().skip(1).collect();
    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "-h" | "--help" => {
                println!(
                    "form19-test — Parallel Godot test runner for FORM 19\n\
                     Usage: form19-test [OPTIONS]\n\
                     \n\
                     Options:\n\
                       -f, --filter <SUBSTR>   Run only test paths containing SUBSTR\n\
                       -j, --jobs <N>          Parallel worker threads (default: {})\n\
                       -t, --timeout <SECS>    Per-suite timeout in seconds (default: 90)\n\
                       -r, --retries <N>       Auto-retries on native 0xC0000005 teardown crash (default: 1)\n\
                       --godot <PATH>          Path to Godot console executable\n\
                       --root <DIR>            Project root directory (default: cwd)\n\
                       --watch                 Watch scripts/ & tests/ and re-run on save\n\
                       --gate                  Run gdlint + parallel test suites as one gate\n\
                       --list                  List matching test suites without running",
                    cfg.workers
                );
                std::process::exit(0);
            }
            "-f" | "--filter" if i + 1 < args.len() => {
                cfg.filter = Some(args[i + 1].clone());
                i += 1;
            }
            "-j" | "--jobs" if i + 1 < args.len() => {
                if let Ok(n) = args[i + 1].parse::<usize>() {
                    cfg.workers = n.max(1);
                }
                i += 1;
            }
            "-t" | "--timeout" if i + 1 < args.len() => {
                if let Ok(s) = args[i + 1].parse::<u64>() {
                    cfg.timeout_secs = s.max(5);
                }
                i += 1;
            }
            "-r" | "--retries" if i + 1 < args.len() => {
                if let Ok(r) = args[i + 1].parse::<usize>() {
                    cfg.retries = r;
                }
                i += 1;
            }
            "--godot" if i + 1 < args.len() => {
                cfg.godot_bin = args[i + 1].clone();
                i += 1;
            }
            "--root" if i + 1 < args.len() => {
                cfg.project_root = PathBuf::from(&args[i + 1]);
                i += 1;
            }
            "--list" => {
                cfg.list_only = true;
            }
            "--watch" | "watch" => {
                cfg.watch = true;
            }
            "--gate" | "gate" => {
                cfg.gate = true;
            }
            other if !other.starts_with('-') && cfg.filter.is_none() => {
                cfg.filter = Some(other.to_string());
            }
            _ => {}
        }
        i += 1;
    }
    cfg
}

fn collect_tests(dir: &Path, root: &Path, filter: Option<&str>, out: &mut Vec<String>) {
    let entries = match fs::read_dir(dir) {
        Ok(e) => e,
        Err(_) => return,
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            collect_tests(&path, root, filter, out);
        } else if let Some(name) = path.file_name().and_then(|s| s.to_str()) {
            if name.ends_with("_test.gd") {
                if let Ok(rel) = path.strip_prefix(root) {
                    let rel_str = rel.to_string_lossy().replace('\\', "/");
                    if let Some(f) = filter {
                        if !rel_str.to_lowercase().contains(&f.to_lowercase()) {
                            continue;
                        }
                    }
                    out.push(rel_str);
                }
            }
        }
    }
}

fn run_once(
    godot_bin: &str,
    root: &Path,
    rel_path: &str,
    timeout_secs: u64,
    worker_id: usize,
) -> SuiteResult {
    let start = Instant::now();
    let settings_dir = root
        .join("test_logs")
        .join("rust_workers")
        .join(format!("w{worker_id}"));
    fs::create_dir_all(&settings_dir).expect("create worker scratch dir");
    let settings_file = settings_dir.join("settings.cfg");
    let log_file = settings_dir.join("godot.log");
    let out_file_path = settings_dir.join("output.txt");
    let _ = fs::remove_file(&settings_file);
    let _ = fs::remove_file(&log_file);
    let _ = fs::remove_file(&out_file_path);
    let out_file = fs::File::create(&out_file_path).expect("create worker output file");
    let err_file = out_file.try_clone().expect("clone worker output file");
    let res_script = format!("res://{rel_path}");
    let mut child = match Command::new(godot_bin)
        .current_dir(root)
        .args([
            "--headless",
            "--audio-driver",
            "Dummy",
            "--log-file",
            &log_file.to_string_lossy(),
            "--path",
            ".",
            "--script",
            &res_script,
        ])
        .env("APPDATA", &settings_dir)
        .env("DEAD_WIRE_SETTINGS_PATH", &settings_file)
        .stdout(Stdio::from(out_file))
        .stderr(Stdio::from(err_file))
        .spawn()
    {
        Ok(c) => c,
        Err(e) => {
            return SuiteResult {
                rel_path: rel_path.to_string(),
                passed: false,
                pass_count: 0,
                fail_count: 0,
                script_errors: 0,
                exit_code: None,
                timed_out: false,
                retried_crash: false,
                duration: start.elapsed(),
                failure_excerpt: vec![format!("Failed to spawn Godot: {e}")],
            };
        }
    };

    let deadline = Duration::from_secs(timeout_secs);
    let mut timed_out = false;
    let exit_status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Some(status),
            Ok(None) => {
                if start.elapsed() >= deadline {
                    timed_out = true;
                    let _ = child.kill();
                    let _ = child.wait();
                    break None;
                }
                thread::sleep(Duration::from_millis(25));
            }
            Err(_) => break None,
        }
    };

    let stdout_text = fs::read_to_string(&out_file_path).unwrap_or_default();
    let stderr_text = String::new();

    let mut pass_count = 0usize;
    let mut fail_count = 0usize;
    let mut script_errors = 0usize;
    let mut excerpt = Vec::new();

    for line in stdout_text.lines().chain(stderr_text.lines()) {
        let trimmed = line.trim_start();
        if trimmed.starts_with("PASS:") {
            pass_count += 1;
        } else if trimmed.starts_with("FAIL:") {
            fail_count += 1;
            if excerpt.len() < 12 {
                excerpt.push(trimmed.to_string());
            }
        } else if line.contains("SCRIPT ERROR") {
            script_errors += 1;
            if excerpt.len() < 12 {
                excerpt.push(line.trim().to_string());
            }
        }
    }

    let exit_code = exit_status.and_then(|s| s.code());
    let passed = !timed_out
        && exit_code == Some(0)
        && fail_count == 0
        && script_errors == 0;

    if !passed && excerpt.is_empty() {
        if timed_out {
            excerpt.push(format!("Timed out after {}s", timeout_secs));
        } else if let Some(code) = exit_code {
            excerpt.push(format!("Non-zero exit code: {code} (0x{:08X})", code as u32));
        }
        for line in stdout_text
            .lines()
            .chain(stderr_text.lines())
            .filter(|l| !l.trim().is_empty())
            .take(6)
        {
            excerpt.push(format!("OUT: {}", line.trim()));
        }
    }

    SuiteResult {
        rel_path: rel_path.to_string(),
        passed,
        pass_count,
        fail_count,
        script_errors,
        exit_code,
        timed_out,
        retried_crash: false,
        duration: start.elapsed(),
        failure_excerpt: excerpt,
    }
}

fn is_teardown_crash(res: &SuiteResult) -> bool {
    if res.timed_out || res.fail_count > 0 || res.script_errors > 0 || res.pass_count == 0 {
        return false;
    }
    res.exit_code == Some(-1073741819)
}

fn scan_gd_mtimes(dir: &Path, out: &mut HashMap<PathBuf, SystemTime>) {
    let entries = match fs::read_dir(dir) {
        Ok(e) => e,
        Err(_) => return,
    };
    for entry in entries.flatten() {
        let p = entry.path();
        if p.is_dir() {
            scan_gd_mtimes(&p, out);
        } else if p.extension().and_then(|s| s.to_str()) == Some("gd") {
            if let Ok(meta) = p.metadata() {
                if let Ok(modified) = meta.modified() {
                    out.insert(p, modified);
                }
            }
        }
    }
}

fn run_gdlint(root: &Path) -> bool {
    let win_lint = root.join(".venv-tools/Scripts/gdlint.exe");
    let unix_lint = root.join(".venv-tools/bin/gdlint");
    let bin = if win_lint.is_file() {
        win_lint
    } else if unix_lint.is_file() {
        unix_lint
    } else {
        println!("GATE: gdlint not found in .venv-tools, skipping lint step.");
        return true;
    };
    let t0 = Instant::now();
    let status = Command::new(&bin)
        .current_dir(root)
        .arg("scripts/")
        .status();
    match status {
        Ok(s) if s.success() => {
            println!("GATE: gdlint scripts/ OK ({:.2}s)", t0.elapsed().as_secs_f64());
            true
        }
        _ => {
            eprintln!("GATE: gdlint scripts/ FAILED");
            false
        }
    }
}

fn run_suites(cfg: &Config, suites: Vec<String>) -> bool {
    let total = suites.len();
    println!(
        "FORM 19 Rust Parallel Test Runner | {} suites | {} workers | timeout {}s",
        total, cfg.workers, cfg.timeout_secs
    );

    let wall_start = Instant::now();
    let queue = Arc::new(Mutex::new(VecDeque::from(suites)));
    let results = Arc::new(Mutex::new(Vec::<SuiteResult>::with_capacity(total)));
    let done_counter = Arc::new(AtomicUsize::new(0));
    let godot_bin = Arc::new(cfg.godot_bin.clone());
    let project_root = Arc::new(cfg.project_root.clone());

    let mut handles = Vec::with_capacity(cfg.workers);
    for worker_id in 0..cfg.workers {
        let q = Arc::clone(&queue);
        let res_vec = Arc::clone(&results);
        let done = Arc::clone(&done_counter);
        let bin = Arc::clone(&godot_bin);
        let root = Arc::clone(&project_root);
        let timeout_secs = cfg.timeout_secs;
        let retries = cfg.retries;

        handles.push(thread::spawn(move || loop {
            let next = {
                let mut guard = q.lock().unwrap();
                guard.pop_front()
            };
            let rel_path = match next {
                Some(p) => p,
                None => break,
            };

            let mut r = run_once(&bin, &root, &rel_path, timeout_secs, worker_id);
            let mut attempts = 0;
            while !r.passed && attempts < retries && is_teardown_crash(&r) {
                attempts += 1;
                let mut retry_r = run_once(&bin, &root, &rel_path, timeout_secs, worker_id);
                retry_r.retried_crash = true;
                r = retry_r;
            }

            let idx = done.fetch_add(1, Ordering::Relaxed) + 1;
            let status = if r.passed {
                if r.retried_crash { "PASS(retry)" } else { "PASS" }
            } else if r.timed_out {
                "TIMEOUT"
            } else {
                "FAIL"
            };
            println!(
                "[{:>3}/{:<3}] {:<11} {:>4} pass | {:>5.1}s | {}",
                idx,
                total,
                status,
                r.pass_count,
                r.duration.as_secs_f64(),
                r.rel_path
            );

            res_vec.lock().unwrap().push(r);
        }));
    }

    for h in handles {
        let _ = h.join();
    }

    let wall = wall_start.elapsed();
    let mut final_results = results.lock().unwrap().clone();
    final_results.sort_by(|a, b| a.rel_path.cmp(&b.rel_path));

    let passed_suites = final_results.iter().filter(|r| r.passed).count();
    let failed_suites = total - passed_suites;
    let total_pass: usize = final_results.iter().map(|r| r.pass_count).sum();
    let total_fail: usize = final_results.iter().map(|r| r.fail_count).sum();
    let total_err: usize = final_results.iter().map(|r| r.script_errors).sum();
    let sum_cpu: f64 = final_results.iter().map(|r| r.duration.as_secs_f64()).sum();
    let speedup = if wall.as_secs_f64() > 0.01 {
        sum_cpu / wall.as_secs_f64()
    } else {
        1.0
    };

    println!("\n==================== SUMMARY ====================");
    println!(
        "Suites: {}/{} passed ({} failed)",
        passed_suites, total, failed_suites
    );
    println!(
        "Assertions: {} PASS | {} FAIL | {} SCRIPT ERROR",
        total_pass, total_fail, total_err
    );
    println!(
        "Time: {:.2}s wall | {:.1}s total CPU ({:.2}x parallel speedup)",
        wall.as_secs_f64(),
        sum_cpu,
        speedup
    );

    if failed_suites > 0 {
        println!("\n--- FAILED SUITES ---");
        for r in final_results.iter().filter(|r| !r.passed) {
            println!(
                "FAIL {} (exit={:?}, pass={}, fail={}, script_err={})",
                r.rel_path, r.exit_code, r.pass_count, r.fail_count, r.script_errors
            );
            for line in &r.failure_excerpt {
                println!("  {line}");
            }
        }
        return false;
    }
    true
}

fn main() {
    let cfg = parse_args();
    let tests_dir = cfg.project_root.join("tests");
    if !tests_dir.is_dir() {
        eprintln!("ERROR: tests/ directory not found in {}", cfg.project_root.display());
        std::process::exit(2);
    }

    let mut suites = Vec::new();
    collect_tests(&tests_dir, &cfg.project_root, cfg.filter.as_deref(), &mut suites);
    suites.sort();

    if suites.is_empty() {
        eprintln!("No matching *_test.gd suites found.");
        std::process::exit(1);
    }

    if cfg.list_only {
        for s in &suites {
            println!("{s}");
        }
        println!("Total: {} suites", suites.len());
        return;
    }

    if cfg.watch {
        println!(
            "FORM 19 Watch Mode | watching scripts/ & tests/ ({} matching suites) | Ctrl+C to stop",
            suites.len()
        );
        let mut snapshot = HashMap::new();
        scan_gd_mtimes(&cfg.project_root.join("scripts"), &mut snapshot);
        scan_gd_mtimes(&tests_dir, &mut snapshot);
        let _ = run_suites(&cfg, suites.clone());
        loop {
            thread::sleep(Duration::from_millis(350));
            let mut next = HashMap::new();
            scan_gd_mtimes(&cfg.project_root.join("scripts"), &mut next);
            scan_gd_mtimes(&tests_dir, &mut next);
            let changed: Vec<PathBuf> = next
                .iter()
                .filter(|(p, t)| snapshot.get(*p) != Some(*t))
                .map(|(p, _)| p.clone())
                .collect();
            if !changed.is_empty() {
                snapshot = next;
                println!("\n[WATCH] Detected {} changed file(s) -> re-running...", changed.len());
                if cfg.gate {
                    let _ = run_gdlint(&cfg.project_root);
                }
                let mut current = Vec::new();
                collect_tests(&tests_dir, &cfg.project_root, cfg.filter.as_deref(), &mut current);
                current.sort();
                let _ = run_suites(&cfg, current);
            }
        }
    }

    if cfg.gate && !run_gdlint(&cfg.project_root) {
        std::process::exit(1);
    }

    if !run_suites(&cfg, suites) {
        std::process::exit(1);
    }
}
