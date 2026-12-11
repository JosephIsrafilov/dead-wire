use rayon::prelude::*;
use rustfft::{num_complex::Complex, FftPlanner};
use std::env;
use std::f32::consts::PI;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::Instant;

const BANDS: [(&str, f32, f32); 4] = [
    ("low", 20.0, 300.0),
    ("speech", 300.0, 3400.0),
    ("telegraph", 1800.0, 5500.0),
    ("air", 5500.0, 16000.0),
];
const SAFE_SEPARATION_DB: f32 = 12.0;
const TIGHT_SEPARATION_DB: f32 = 6.0;

struct AudioMetrics {
    path: String,
    duration_s: f32,
    sample_rate: u32,
    peak_dbfs: f32,
    rms_dbfs: f32,
    seam_db: f32,
    loops: bool,
    bands_db: [f32; 4],
}

fn read_wav_mono(path: &Path) -> Result<(Vec<f32>, u32), String> {
    let mut reader = hound::WavReader::open(path).map_err(|e| format!("{e}"))?;
    let spec = reader.spec();
    let ch = spec.channels.max(1) as usize;
    let raw: Vec<f32> = match spec.sample_format {
        hound::SampleFormat::Float => reader
            .samples::<f32>()
            .map(|s| s.unwrap_or(0.0))
            .collect(),
        hound::SampleFormat::Int => {
            let max_val = ((1i64 << (spec.bits_per_sample.saturating_sub(1))) as f32).max(1.0);
            reader
                .samples::<i32>()
                .map(|s| s.unwrap_or(0) as f32 / max_val)
                .collect()
        }
    };
    let frames = raw.len() / ch;
    let mut mono = Vec::with_capacity(frames);
    let inv_ch = 1.0 / ch as f32;
    for f in 0..frames {
        let mut sum = 0.0f32;
        for c in 0..ch {
            sum += raw[f * ch + c];
        }
        mono.push(sum * inv_ch);
    }
    Ok((mono, spec.sample_rate))
}

fn loops_in_engine(path: &Path) -> bool {
    let mut s = path.as_os_str().to_os_string();
    s.push(".import");
    if let Ok(text) = fs::read_to_string(PathBuf::from(s)) {
        return text.contains("edit/loop_mode=1") || text.contains("loop=true");
    }
    false
}

fn compute_bands(signal: &[f32], sr: u32) -> [f32; 4] {
    let mut frame = 4096usize;
    while frame > 64 && signal.len() < frame * 2 {
        frame /= 2;
    }
    if signal.len() < frame {
        return [-120.0; 4];
    }
    let window: Vec<f32> = (0..frame)
        .map(|i| 0.5 * (1.0 - (2.0 * PI * i as f32 / (frame - 1) as f32).cos()))
        .collect();
    let mut planner = FftPlanner::<f32>::new();
    let fft = planner.plan_fft_forward(frame);
    let mut buf = vec![Complex::new(0.0f32, 0.0f32); frame];
    let hop = frame / 2;
    let half = frame / 2 + 1;
    let hz_per_bin = sr as f32 / frame as f32;

    let mut total_power = 0.0f64;
    let mut band_power = [0.0f64; 4];

    let mut pos = 0usize;
    while pos + frame <= signal.len() {
        for i in 0..frame {
            buf[i] = Complex::new(signal[pos + i] * window[i], 0.0);
        }
        fft.process(&mut buf);
        for bin in 0..half {
            let p = (buf[bin].re * buf[bin].re + buf[bin].im * buf[bin].im) as f64;
            total_power += p;
            let freq = bin as f32 * hz_per_bin;
            for (bi, &(_, lo, hi)) in BANDS.iter().enumerate() {
                if freq >= lo && freq < hi {
                    band_power[bi] += p;
                }
            }
        }
        pos += hop;
    }

    if total_power <= 1e-20 {
        return [-120.0; 4];
    }
    let mut out = [-120.0f32; 4];
    for i in 0..4 {
        out[i] = (10.0 * (band_power[i].max(1e-20) / total_power).log10()) as f32;
    }
    out
}

fn analyze_wav(path: &Path) -> Result<AudioMetrics, String> {
    let (mono, sr) = read_wav_mono(path)?;
    if mono.is_empty() {
        return Err("empty wav".to_string());
    }
    let mut peak = 0.0f32;
    let mut sq_sum = 0.0f64;
    for &s in &mono {
        let a = s.abs();
        if a > peak {
            peak = a;
        }
        sq_sum += (s as f64) * (s as f64);
    }
    let rms = (sq_sum / mono.len() as f64).sqrt() as f32;
    let peak_dbfs = 20.0 * peak.max(1e-10).log10();
    let rms_dbfs = 20.0 * rms.max(1e-10).log10();

    // Seam discontinuity between last sample and first sample
    let seam_jump = (mono[0] - mono[mono.len() - 1]).abs();
    let seam_db = 20.0 * seam_jump.max(1e-10).log10();
    let bands_db = compute_bands(&mono, sr);

    Ok(AudioMetrics {
        path: path.to_string_lossy().replace('\\', "/"),
        duration_s: mono.len() as f32 / sr.max(1) as f32,
        sample_rate: sr,
        peak_dbfs,
        rms_dbfs,
        seam_db,
        loops: loops_in_engine(path),
        bands_db,
    })
}

fn collect_wavs(target: &Path, out: &mut Vec<PathBuf>) {
    if target.is_file() {
        if target
            .extension()
            .and_then(|s| s.to_str())
            .map(|e| e.eq_ignore_ascii_case("wav"))
            .unwrap_or(false)
        {
            out.push(target.to_path_buf());
        }
        return;
    }
    if let Ok(entries) = fs::read_dir(target) {
        for e in entries.flatten() {
            let p = e.path();
            if p.is_dir() {
                collect_wavs(&p, out);
            } else if p
                .extension()
                .and_then(|s| s.to_str())
                .map(|ext| ext.eq_ignore_ascii_case("wav"))
                .unwrap_or(false)
            {
                out.push(p);
            }
        }
    }
}

fn cmd_measure(args: &[String]) {
    if args.is_empty() {
        eprintln!("Usage: form19-audio measure <wav-or-dir> [more...]");
        std::process::exit(2);
    }
    let t0 = Instant::now();
    let mut files = Vec::new();
    for a in args {
        collect_wavs(Path::new(a), &mut files);
    }
    files.sort();
    if files.is_empty() {
        eprintln!("No .wav files found.");
        std::process::exit(1);
    }

    let results: Vec<Result<AudioMetrics, (String, String)>> = files
        .par_iter()
        .map(|p| analyze_wav(p).map_err(|e| (p.to_string_lossy().into_owned(), e)))
        .collect();

    println!(
        "{:<46} {:>5} {:>6} {:>6} {:>6} | {:>5} {:>5} {:>5} {:>5} | {}",
        "FILE", "DUR", "RMS", "PEAK", "SEAM", "LOW", "SPCH", "TELE", "AIR", "LOOP"
    );
    println!("{}", "-".repeat(106));
    let mut ok = 0usize;
    for r in results {
        match r {
            Ok(m) => {
                ok += 1;
                let seam_flag = if m.loops && m.seam_db > -36.0 {
                    "CLICK?"
                } else if m.loops {
                    "loop"
                } else {
                    "-"
                };
                println!(
                    "{:<46} {:>4.1}s {:>6.1} {:>6.1} {:>6.1} | {:>5.1} {:>5.1} {:>5.1} {:>5.1} | {}",
                    m.path,
                    m.duration_s,
                    m.rms_dbfs,
                    m.peak_dbfs,
                    m.seam_db,
                    m.bands_db[0],
                    m.bands_db[1],
                    m.bands_db[2],
                    m.bands_db[3],
                    seam_flag
                );
            }
            Err((p, e)) => {
                eprintln!("ERR {p}: {e}");
            }
        }
    }
    println!(
        "\nMeasured {}/{} WAV files in {:.1} ms",
        ok,
        files.len(),
        t0.elapsed().as_secs_f64() * 1000.0
    );
}

fn cmd_mask(args: &[String]) {
    let mut bed = String::new();
    let mut target = String::new();
    let mut bed_gain = 0.0f32;
    let mut target_gain = 0.0f32;

    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--bed" if i + 1 < args.len() => {
                bed = args[i + 1].clone();
                i += 1;
            }
            "--target" if i + 1 < args.len() => {
                target = args[i + 1].clone();
                i += 1;
            }
            "--bed-gain-db" if i + 1 < args.len() => {
                bed_gain = args[i + 1].parse().unwrap_or(0.0);
                i += 1;
            }
            "--target-gain-db" if i + 1 < args.len() => {
                target_gain = args[i + 1].parse().unwrap_or(0.0);
                i += 1;
            }
            _ => {}
        }
        i += 1;
    }

    if bed.is_empty() || target.is_empty() {
        eprintln!(
            "Usage: form19-audio mask --bed <wav> --target <wav> [--bed-gain-db F] [--target-gain-db F]"
        );
        std::process::exit(2);
    }

    let t0 = Instant::now();
    let bed_m = analyze_wav(Path::new(&bed)).unwrap_or_else(|e| {
        eprintln!("Bed error: {e}");
        std::process::exit(1);
    });
    let tgt_m = analyze_wav(Path::new(&target)).unwrap_or_else(|e| {
        eprintln!("Target error: {e}");
        std::process::exit(1);
    });

    let bed_tele = bed_m.rms_dbfs + bed_gain + bed_m.bands_db[2];
    let tgt_tele = tgt_m.rms_dbfs + target_gain + tgt_m.bands_db[2];
    let sep = tgt_tele - bed_tele;
    let verdict = if sep >= SAFE_SEPARATION_DB {
        "SAFE (telegraph clear)"
    } else if sep >= TIGHT_SEPARATION_DB {
        "TIGHT (check with headphones)"
    } else {
        "MASKED (bed fights telegraph!)"
    };

    println!("Bed:    {} (RMS {:.1} dBFS, gain {:+.1} dB, tele_band {:.1} dB => {:.1} dB)",
        bed_m.path, bed_m.rms_dbfs, bed_gain, bed_m.bands_db[2], bed_tele);
    println!("Target: {} (RMS {:.1} dBFS, gain {:+.1} dB, tele_band {:.1} dB => {:.1} dB)",
        tgt_m.path, tgt_m.rms_dbfs, target_gain, tgt_m.bands_db[2], tgt_tele);
    println!(
        "Telegraph-band separation (1800-5500 Hz): {:+.1} dB -> {} ({:.1} ms)",
        sep,
        verdict,
        t0.elapsed().as_secs_f64() * 1000.0
    );
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.is_empty() {
        println!(
            "form19-audio — Fast multithreaded Rust audio analyzer for FORM 19\n\
             Commands:\n\
               measure <wav-or-dir> [...]\n\
               mask --bed <wav> --target <wav> [--bed-gain-db F] [--target-gain-db F]"
        );
        return;
    }
    match args[0].as_str() {
        "measure" => cmd_measure(&args[1..]),
        "mask" => cmd_mask(&args[1..]),
        other => {
            eprintln!("Unknown command: {other}");
            std::process::exit(2);
        }
    }
}
