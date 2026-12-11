use image::{ImageBuffer, Rgb, RgbImage};
use rayon::prelude::*;
use sha2::{Digest, Sha256};
use std::env;
use std::fs::{self, File};
use std::io::Read;
use std::path::Path;
use std::time::Instant;

const BAYER_4X4: [[f32; 4]; 4] = [
    [0.0 / 16.0 - 0.5, 8.0 / 16.0 - 0.5, 2.0 / 16.0 - 0.5, 10.0 / 16.0 - 0.5],
    [12.0 / 16.0 - 0.5, 4.0 / 16.0 - 0.5, 14.0 / 16.0 - 0.5, 6.0 / 16.0 - 0.5],
    [3.0 / 16.0 - 0.5, 11.0 / 16.0 - 0.5, 1.0 / 16.0 - 0.5, 9.0 / 16.0 - 0.5],
    [15.0 / 16.0 - 0.5, 7.0 / 16.0 - 0.5, 13.0 / 16.0 - 0.5, 5.0 / 16.0 - 0.5],
];

fn box_blur_3x3(src: &[f32], w: usize, h: usize) -> Vec<f32> {
    let mut dst = vec![0.0f32; w * h * 3];
    dst.par_chunks_mut(w * 3)
        .enumerate()
        .for_each(|(y, row)| {
            let y0 = y.saturating_sub(1);
            let y2 = (y + 1).min(h - 1);
            for x in 0..w {
                let x0 = x.saturating_sub(1);
                let x2 = (x + 1).min(w - 1);
                let mut acc = [0.0f32; 3];
                for yy in [y0, y, y2] {
                    for xx in [x0, x, x2] {
                        let idx = (yy * w + xx) * 3;
                        acc[0] += src[idx];
                        acc[1] += src[idx + 1];
                        acc[2] += src[idx + 2];
                    }
                }
                let out_idx = x * 3;
                row[out_idx] = acc[0] / 9.0;
                row[out_idx + 1] = acc[1] / 9.0;
                row[out_idx + 2] = acc[2] / 9.0;
            }
        });
    dst
}

fn box_downsample(src: &[f32], w: usize, h: usize, out_w: usize, out_h: usize) -> Vec<f32> {
    if w == out_w && h == out_h {
        return src.to_vec();
    }
    let mut dst = vec![0.0f32; out_w * out_h * 3];
    let sx = w as f32 / out_w as f32;
    let sy = h as f32 / out_h as f32;
    dst.par_chunks_mut(out_w * 3)
        .enumerate()
        .for_each(|(oy, row)| {
            let y_start = (oy as f32 * sy).floor() as usize;
            let y_end = (((oy + 1) as f32 * sy).ceil() as usize).clamp(y_start + 1, h);
            for ox in 0..out_w {
                let x_start = (ox as f32 * sx).floor() as usize;
                let x_end = (((ox + 1) as f32 * sx).ceil() as usize).clamp(x_start + 1, w);
                let mut acc = [0.0f32; 3];
                let mut count = 0.0f32;
                for y in y_start..y_end {
                    for x in x_start..x_end {
                        let idx = (y * w + x) * 3;
                        acc[0] += src[idx];
                        acc[1] += src[idx + 1];
                        acc[2] += src[idx + 2];
                        count += 1.0;
                    }
                }
                let inv = 1.0 / count.max(1.0);
                let out_idx = ox * 3;
                row[out_idx] = acc[0] * inv;
                row[out_idx + 1] = acc[1] * inv;
                row[out_idx + 2] = acc[2] * inv;
            }
        });
    dst
}

fn synthesize_sobel_normal(rgb: &[f32], w: usize, h: usize, strength: f32) -> RgbImage {
    let mut lum = vec![0.0f32; w * h];
    lum.par_iter_mut().enumerate().for_each(|(i, v)| {
        let j = i * 3;
        *v = 0.299 * rgb[j] + 0.587 * rgb[j + 1] + 0.114 * rgb[j + 2];
    });

    let mut out = vec![0u8; w * h * 3];
    out.par_chunks_mut(w * 3)
        .enumerate()
        .for_each(|(y, row)| {
            let ym = y.saturating_sub(1);
            let yp = (y + 1).min(h - 1);
            for x in 0..w {
                let xm = x.saturating_sub(1);
                let xp = (x + 1).min(w - 1);
                let tl = lum[ym * w + xm];
                let tc = lum[ym * w + x];
                let tr = lum[ym * w + xp];
                let ml = lum[y * w + xm];
                let mr = lum[y * w + xp];
                let bl = lum[yp * w + xm];
                let bc = lum[yp * w + x];
                let br = lum[yp * w + xp];

                let gx = (-tl + tr - 2.0 * ml + 2.0 * mr - bl + br) * strength;
                let gy = (-tl - 2.0 * tc - tr + bl + 2.0 * bc + br) * strength;
                let nz = 1.0f32;
                let inv = 1.0 / (gx * gx + gy * gy + nz * nz + 1e-8).sqrt();
                let nx = (-gx * inv * 0.5 + 0.5).clamp(0.0, 1.0);
                let ny = (-gy * inv * 0.5 + 0.5).clamp(0.0, 1.0);
                let nzb = (nz * inv * 0.5 + 0.5).clamp(0.0, 1.0);

                let oi = x * 3;
                row[oi] = (nx * 255.0 + 0.5) as u8;
                row[oi + 1] = (ny * 255.0 + 0.5) as u8;
                row[oi + 2] = (nzb * 255.0 + 0.5) as u8;
            }
        });

    ImageBuffer::<Rgb<u8>, Vec<u8>>::from_raw(w as u32, h as u32, out)
        .expect("normal image dimensions mismatch")
}

fn cmd_grade(args: &[String]) {
    if args.len() < 2 {
        eprintln!(
            "Usage: form19-psx grade <input> <output> [--size N] [--desat F] [--green-tame F] [--value F] [--bayer N] [--normal-out PATH] [--normal-strength F]"
        );
        std::process::exit(2);
    }
    let input = &args[0];
    let output = &args[1];
    let mut size: Option<usize> = None;
    let mut desat: f32 = 0.22;
    let mut green_tame: f32 = 0.18;
    let mut value_scale: f32 = 0.88;
    let mut bayer_levels: usize = 0;
    let mut normal_out: Option<String> = None;
    let mut normal_strength: f32 = 1.15;

    let mut i = 2;
    while i < args.len() {
        match args[i].as_str() {
            "--size" if i + 1 < args.len() => {
                size = args[i + 1].parse().ok();
                i += 1;
            }
            "--desat" if i + 1 < args.len() => {
                desat = args[i + 1].parse().unwrap_or(desat);
                i += 1;
            }
            "--green-tame" if i + 1 < args.len() => {
                green_tame = args[i + 1].parse().unwrap_or(green_tame);
                i += 1;
            }
            "--value" if i + 1 < args.len() => {
                value_scale = args[i + 1].parse().unwrap_or(value_scale);
                i += 1;
            }
            "--bayer" if i + 1 < args.len() => {
                bayer_levels = args[i + 1].parse().unwrap_or(bayer_levels);
                i += 1;
            }
            "--normal-out" if i + 1 < args.len() => {
                normal_out = Some(args[i + 1].clone());
                i += 1;
            }
            "--normal-strength" if i + 1 < args.len() => {
                normal_strength = args[i + 1].parse().unwrap_or(normal_strength);
                i += 1;
            }
            _ => {}
        }
        i += 1;
    }

    let t0 = Instant::now();
    let img = image::ImageReader::open(input)
        .and_then(|r| r.with_guessed_format())
        .map_err(|e| format!("{e}"))
        .and_then(|r| r.decode().map_err(|e| format!("{e}")))
        .unwrap_or_else(|e| {
            eprintln!("Failed to open {input}: {e}");
            std::process::exit(1);
        })
        .to_rgb8();
    let w = img.width() as usize;
    let h = img.height() as usize;
    let raw_f32: Vec<f32> = img.as_raw().par_iter().map(|&b| b as f32 / 255.0).collect();

    // Two-scale unsharp mask
    let blur1 = box_blur_3x3(&raw_f32, w, h);
    let blur2 = box_blur_3x3(&blur1, w, h);
    let sharp: Vec<f32> = raw_f32
        .par_iter()
        .enumerate()
        .map(|(idx, &v)| (v + 0.55 * (v - blur1[idx]) + 0.35 * (v - blur2[idx])).clamp(0.0, 1.0))
        .collect();

    let (ow, oh) = match size {
        Some(s) => (s, s),
        None => (w, h),
    };
    let mut small = box_downsample(&sharp, w, h, ow, oh);

    // 1890 Colorado mineral palette grading + optional 4x4 Bayer
    small.par_chunks_mut(ow * 3).enumerate().for_each(|(y, row)| {
        for x in 0..ow {
            let idx = x * 3;
            let mut r = row[idx];
            let mut g = row[idx + 1];
            let mut b = row[idx + 2];

            let green_excess = (g - r.max(b)).clamp(0.0, 1.0);
            g -= green_excess * green_tame;
            r = (r + green_excess * (green_tame * 0.22)).clamp(0.0, 1.0);
            b = (b - green_excess * (green_tame * 0.12)).clamp(0.0, 1.0);

            let lum = 0.299 * r + 0.587 * g + 0.114 * b;
            r = r * (1.0 - desat) + lum * desat;
            g = g * (1.0 - desat) + lum * desat;
            b = b * (1.0 - desat) + lum * desat;

            r = (r * 0.99 * value_scale).clamp(0.0, 1.0).powf(0.96);
            g = (g * 0.95 * value_scale).clamp(0.0, 1.0).powf(0.96);
            b = (b * 0.89 * value_scale).clamp(0.0, 1.0).powf(0.96);

            if bayer_levels > 0 {
                let d = BAYER_4X4[y & 3][x & 3] / bayer_levels as f32;
                let lv = (bayer_levels.max(8) - 1) as f32;
                r = ((r + d).clamp(0.0, 1.0) * lv + 0.5).floor() / lv;
                g = ((g + d).clamp(0.0, 1.0) * lv + 0.5).floor() / lv;
                b = ((b + d).clamp(0.0, 1.0) * lv + 0.5).floor() / lv;
            }

            row[idx] = r;
            row[idx + 1] = g;
            row[idx + 2] = b;
        }
    });

    let out_bytes: Vec<u8> = small
        .par_iter()
        .map(|&v| (v.clamp(0.0, 1.0) * 255.0 + 0.5) as u8)
        .collect();
    let out_img = ImageBuffer::<Rgb<u8>, Vec<u8>>::from_raw(ow as u32, oh as u32, out_bytes)
        .expect("output dimensions mismatch");
    if let Some(parent) = Path::new(output).parent() {
        let _ = fs::create_dir_all(parent);
    }
    out_img.save(output).unwrap_or_else(|e| {
        eprintln!("Failed to save {output}: {e}");
        std::process::exit(1);
    });

    if let Some(norm_path) = normal_out {
        let raw_small = box_downsample(&raw_f32, w, h, ow, oh);
        let norm_img = synthesize_sobel_normal(&raw_small, ow, oh, normal_strength);
        if let Some(parent) = Path::new(&norm_path).parent() {
            let _ = fs::create_dir_all(parent);
        }
        norm_img.save(&norm_path).unwrap_or_else(|e| {
            eprintln!("Failed to save normal map {norm_path}: {e}");
            std::process::exit(1);
        });
    }

    println!(
        "GRADED {} -> {} ({}x{}) in {:.0} ms",
        input,
        output,
        ow,
        oh,
        t0.elapsed().as_secs_f64() * 1000.0
    );
}

fn sha256_file(path: &Path) -> Result<String, String> {
    let mut file = File::open(path).map_err(|e| format!("{e}"))?;
    let mut hasher = Sha256::new();
    let mut buf = [0u8; 65536];
    loop {
        let n = file.read(&mut buf).map_err(|e| format!("{e}"))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    let digest = hasher.finalize();
    Ok(digest.iter().map(|b| format!("{b:02X}")).collect())
}

fn cmd_verify_sha(args: &[String]) {
    if args.is_empty() {
        eprintln!("Usage: form19-psx verify-sha <csv-path>");
        std::process::exit(2);
    }
    let t0 = Instant::now();
    let content = fs::read_to_string(&args[0]).unwrap_or_else(|e| {
        eprintln!("Cannot read {}: {e}", args[0]);
        std::process::exit(1);
    });
    let rows: Vec<(String, String)> = content
        .lines()
        .skip(1)
        .filter_map(|line| {
            let parts: Vec<&str> = line.split(',').map(|s| s.trim().trim_matches('"')).collect();
            if parts.len() >= 2 && !parts[0].is_empty() && !parts[1].is_empty() {
                // Support both (Hash, Path) and (Path, Hash) CSV layouts
                if parts[0].len() == 64 && parts[0].chars().all(|c| c.is_ascii_hexdigit()) {
                    Some((parts[1].to_string(), parts[0].to_uppercase()))
                } else {
                    Some((parts[0].to_string(), parts[1].to_uppercase()))
                }
            } else {
                None
            }
        })
        .collect();

    let results: Vec<(String, bool, String)> = rows
        .par_iter()
        .map(|(path, expected)| match sha256_file(Path::new(path)) {
            Ok(actual) => (path.clone(), actual == *expected, actual),
            Err(e) => (path.clone(), false, format!("ERR: {e}")),
        })
        .collect();

    let ok_count = results.iter().filter(|(_, ok, _)| *ok).count();
    for (path, ok, actual) in &results {
        if !ok {
            println!("MISMATCH: {path} (got {actual})");
        }
    }
    println!(
        "SHA-256 verified: {}/{} OK in {:.1} ms",
        ok_count,
        results.len(),
        t0.elapsed().as_secs_f64() * 1000.0
    );
    if ok_count != results.len() {
        std::process::exit(1);
    }
}

fn hash2d(x: i32, y: i32, seed: u32) -> f32 {
    let mut h = (x as u32)
        .wrapping_mul(374761393)
        .wrapping_add((y as u32).wrapping_mul(668265263))
        .wrapping_add(seed.wrapping_mul(1442695041));
    h = (h ^ (h >> 13)).wrapping_mul(1274126177);
    ((h ^ (h >> 16)) & 0x00FF_FFFF) as f32 / 16777215.0
}

fn tile_noise(u: f32, v: f32, period: i32, seed: u32) -> f32 {
    let x = u * period as f32;
    let y = v * period as f32;
    let x0 = x.floor() as i32;
    let y0 = y.floor() as i32;
    let fx = x - x0 as f32;
    let fy = y - y0 as f32;
    let sx = fx * fx * (3.0 - 2.0 * fx);
    let sy = fy * fy * (3.0 - 2.0 * fy);
    let p = period.max(1);
    let x0m = x0.rem_euclid(p);
    let x1m = (x0 + 1).rem_euclid(p);
    let y0m = y0.rem_euclid(p);
    let y1m = (y0 + 1).rem_euclid(p);
    let n00 = hash2d(x0m, y0m, seed);
    let n10 = hash2d(x1m, y0m, seed);
    let n01 = hash2d(x0m, y1m, seed);
    let n11 = hash2d(x1m, y1m, seed);
    let nx0 = n00 + (n10 - n00) * sx;
    let nx1 = n01 + (n11 - n01) * sx;
    nx0 + (nx1 - nx0) * sy
}

fn cmd_gen_surface(args: &[String]) {
    if args.len() < 2 {
        eprintln!("Usage: form19-psx gen-surface <wood|stone|plaster> <out_prefix> [--size N]");
        std::process::exit(2);
    }
    let kind = args[0].as_str();
    let prefix = &args[1];
    let mut size = 256usize;
    let mut i = 2;
    while i < args.len() {
        if args[i] == "--size" && i + 1 < args.len() {
            size = args[i + 1].parse().unwrap_or(256);
            i += 1;
        }
        i += 1;
    }

    let t0 = Instant::now();
    let mut albedo = vec![0.0f32; size * size * 3];
    let mut rough = vec![0u8; size * size * 3];

    albedo
        .par_chunks_mut(size * 3)
        .zip(rough.par_chunks_mut(size * 3))
        .enumerate()
        .for_each(|(y, (a_row, r_row))| {
            let v = y as f32 / size as f32;
            for x in 0..size {
                let u = x as f32 / size as f32;
                let (r, g, b, rg) = match kind {
                    "wood" => {
                        let plank = (y * 8 / size) as i32;
                        let seam = ((y * 8) % size) < 2;
                        let grain = tile_noise(u, v * 0.25, 16, 1890 + plank as u32) * 0.6
                            + tile_noise(u, v, 64, 7) * 0.4;
                        let tone = 0.85 + hash2d(plank, 1, 99) * 0.22;
                        let s = if seam { 0.42 } else { 1.0 };
                        let br = (0.44 + grain * 0.14) * tone * s;
                        let bg = (0.36 + grain * 0.11) * tone * s;
                        let bb = (0.27 + grain * 0.08) * tone * s;
                        let rf = if seam { 0.98 } else { (0.86 + (1.0 - grain) * 0.10).clamp(0.78, 0.98) };
                        (br, bg, bb, rf)
                    }
                    "stone" => {
                        let f1 = tile_noise(u, v, 8, 11);
                        let f2 = tile_noise(u, v, 24, 23);
                        let f3 = tile_noise(u, v, 64, 37);
                        let h = f1 * 0.55 + f2 * 0.30 + f3 * 0.15;
                        let mortar = h < 0.28;
                        let s = if mortar { 0.62 } else { 0.85 + h * 0.25 };
                        (0.45 * s, 0.42 * s, 0.37 * s, if mortar { 0.99 } else { 0.92 })
                    }
                    _ => {
                        let f1 = tile_noise(u, v, 6, 41);
                        let f2 = tile_noise(u, v, 32, 53);
                        let h = f1 * 0.65 + f2 * 0.35;
                        (0.68 + h * 0.10, 0.64 + h * 0.09, 0.56 + h * 0.08, 0.93)
                    }
                };
                let oi = x * 3;
                a_row[oi] = r.clamp(0.0, 1.0);
                a_row[oi + 1] = g.clamp(0.0, 1.0);
                a_row[oi + 2] = b.clamp(0.0, 1.0);
                let rb = (rg * 255.0 + 0.5) as u8;
                r_row[oi] = rb;
                r_row[oi + 1] = rb;
                r_row[oi + 2] = rb;
            }
        });

    let a_bytes: Vec<u8> = albedo.par_iter().map(|&v| (v * 255.0 + 0.5) as u8).collect();
    let a_img = ImageBuffer::<Rgb<u8>, Vec<u8>>::from_raw(size as u32, size as u32, a_bytes).unwrap();
    let r_img = ImageBuffer::<Rgb<u8>, Vec<u8>>::from_raw(size as u32, size as u32, rough).unwrap();
    let n_img = synthesize_sobel_normal(&albedo, size, size, 2.0);

    let a_path = format!("{prefix}_albedo.png");
    let n_path = format!("{prefix}_normal.png");
    let r_path = format!("{prefix}_roughness.png");
    if let Some(p) = Path::new(&a_path).parent() {
        let _ = fs::create_dir_all(p);
    }
    a_img.save(&a_path).unwrap();
    n_img.save(&n_path).unwrap();
    r_img.save(&r_path).unwrap();
    println!(
        "GENERATED PBR triplet ({kind}, {size}x{size}) -> {prefix}_*.png in {:.1} ms",
        t0.elapsed().as_secs_f64() * 1000.0
    );
}

fn cmd_batch_grade(args: &[String]) {
    if args.len() < 2 {
        eprintln!("Usage: form19-psx batch-grade <in_dir> <out_dir> [--size N]");
        std::process::exit(2);
    }
    let in_dir = Path::new(&args[0]);
    let out_dir = Path::new(&args[1]);
    let extra: Vec<String> = args[2..].to_vec();
    let _ = fs::create_dir_all(out_dir);
    let t0 = Instant::now();
    let files: Vec<std::path::PathBuf> = fs::read_dir(in_dir)
        .unwrap_or_else(|e| {
            eprintln!("Cannot read {}: {e}", in_dir.display());
            std::process::exit(1);
        })
        .flatten()
        .map(|e| e.path())
        .filter(|p| {
            p.is_file()
                && matches!(
                    p.extension().and_then(|s| s.to_str()).map(|s| s.to_lowercase()).as_deref(),
                    Some("png") | Some("jpg") | Some("jpeg") | Some("webp")
                )
        })
        .collect();

    files.par_iter().for_each(|p| {
        let stem = p.file_stem().unwrap().to_string_lossy();
        let out_p = out_dir.join(format!("{stem}.png"));
        let mut call_args = vec![
            p.to_string_lossy().into_owned(),
            out_p.to_string_lossy().into_owned(),
        ];
        call_args.extend(extra.iter().cloned());
        cmd_grade(&call_args);
    });
    println!(
        "BATCH GRADED {} files in {:.0} ms",
        files.len(),
        t0.elapsed().as_secs_f64() * 1000.0
    );
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.is_empty() {
        println!(
            "form19-psx — Multithreaded Rust PSX texture & asset tool\n\
             Commands:\n\
               grade <in> <out> [--size N] [--desat F] [--green-tame F] [--value F] [--bayer N] [--normal-out PATH] [--normal-strength F]\n\
               batch-grade <in_dir> <out_dir> [--size N] [...]\n\
               gen-surface <wood|stone|plaster> <out_prefix> [--size 256]\n\
               verify-sha <sha256.csv>"
        );
        return;
    }
    match args[0].as_str() {
        "grade" => cmd_grade(&args[1..]),
        "batch-grade" => cmd_batch_grade(&args[1..]),
        "gen-surface" => cmd_gen_surface(&args[1..]),
        "verify-sha" => cmd_verify_sha(&args[1..]),
        other => {
            eprintln!("Unknown command: {other}");
            std::process::exit(2);
        }
    }
}
