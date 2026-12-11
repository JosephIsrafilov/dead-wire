use md5::{Digest as Md5Digest, Md5};
use rayon::prelude::*;
use sha2::{Digest as Sha2Digest, Sha256};
use std::collections::HashSet;
use std::env;
use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::time::Instant;
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipWriter};

const PCK_MAGIC: &[u8; 4] = b"GDPC";
const PCK_FORMAT_VERSION: u32 = 4;
const PCK_ENTRY_FLAG_ENCRYPTED: u32 = 1;
const PCK_ENTRY_FLAG_RELATIVE_OFFSET: u32 = 2;

const UNSHIPPABLE_PREFIXES: &[&str] = &[
    "audio/music/temp/",
    "assets/third_party/",
    ".godot/imported/long_note_one.",
    "models/third_party/",
    "graphify-out/",
    "addons/",
    "screenshots/",
    "conductor.json",
    "output/",
];

const LEGACY_PREFIXES: &[&str] = &[
    "audio/sfx/foley/footstep_wood.wav",
    ".godot/imported/footstep_wood.wav-",
    ".godot/imported/footstep_wood_1.wav-",
    ".godot/imported/footstep_wood_2.wav-",
    ".godot/imported/footstep_wood_3.wav-",
    ".godot/imported/footstep_wood_4.wav-",
    ".godot/imported/footstep_wood_5.wav-",
    ".godot/imported/footstep_wood_beta.wav-",
];

const SURFACE_BANKS: &[(&str, usize)] = &[
    ("wood_saloon", 4),
    ("boardwalk", 3),
    ("wood_bridge", 3),
    ("stairs", 3),
    ("carpet", 4),
    ("wet_mud", 6),
    ("dirt", 4),
    ("ballast", 4),
    ("rail", 4),
    ("stone", 4),
];

struct PckEntry {
    path: String,
    offset: usize,
    size: usize,
    md5: [u8; 16],
}

fn read_u32_le(blob: &[u8], off: usize) -> u32 {
    u32::from_le_bytes(blob[off..off + 4].try_into().unwrap())
}

fn read_u64_le(blob: &[u8], off: usize) -> u64 {
    u64::from_le_bytes(blob[off..off + 8].try_into().unwrap())
}

fn parse_and_validate_pck(pck_path: &Path) -> Result<(usize, String), String> {
    let blob = fs::read(pck_path).map_err(|e| format!("read {}: {e}", pck_path.display()))?;
    if blob.len() < 40 || &blob[0..4] != PCK_MAGIC {
        return Err("Not an unencrypted Godot PCK (bad magic)".into());
    }
    let version = read_u32_le(&blob, 4);
    let flags = read_u32_le(&blob, 20);
    if version != PCK_FORMAT_VERSION {
        return Err(format!("Unsupported PCK version {version} (expected {PCK_FORMAT_VERSION})"));
    }
    if (flags & PCK_ENTRY_FLAG_ENCRYPTED) != 0 {
        return Err("Encrypted PCK is not supported".into());
    }
    let file_base = read_u64_le(&blob, 24) as usize;
    let dir_offset = read_u64_le(&blob, 32) as usize;
    if dir_offset + 4 > blob.len() {
        return Err(format!("PCK directory offset {dir_offset} out of bounds"));
    }
    let count = read_u32_le(&blob, dir_offset) as usize;
    if count > 1_000_000 {
        return Err(format!("Implausible PCK entry count {count}"));
    }

    let mut cursor = dir_offset + 4;
    let mut entries = Vec::with_capacity(count);
    for _ in 0..count {
        if cursor + 4 > blob.len() {
            return Err(format!("Truncated PCK directory at {cursor}"));
        }
        let len = read_u32_le(&blob, cursor) as usize;
        cursor += 4;
        if len == 0 || len >= 4096 || cursor + len + 36 > blob.len() {
            return Err(format!("Corrupt PCK entry at {cursor}"));
        }
        let raw_path = &blob[cursor..cursor + len];
        let path_str = String::from_utf8_lossy(raw_path)
            .trim_end_matches('\0')
            .to_string();
        cursor += len;
        let rel_offset = read_u64_le(&blob, cursor) as usize;
        let size = read_u64_le(&blob, cursor + 8) as usize;
        let mut md5 = [0u8; 16];
        md5.copy_from_slice(&blob[cursor + 16..cursor + 32]);
        let entry_flags = read_u32_le(&blob, cursor + 32);
        cursor += 36;

        let abs_offset = if (entry_flags & PCK_ENTRY_FLAG_RELATIVE_OFFSET) != 0 || (flags & PCK_ENTRY_FLAG_RELATIVE_OFFSET) != 0 {
            file_base + rel_offset
        } else {
            file_base + rel_offset
        };
        if abs_offset.saturating_add(size) > blob.len() {
            return Err(format!("Entry '{path_str}' payload out of bounds"));
        }
        entries.push(PckEntry {
            path: path_str,
            offset: abs_offset,
            size,
            md5,
        });
    }

    // Parallel MD5 verification of every entry payload across all CPU cores
    let md5_errors: Vec<String> = entries
        .par_iter()
        .filter_map(|e| {
            let mut hasher = Md5::new();
            hasher.update(&blob[e.offset..e.offset + e.size]);
            let actual: [u8; 16] = hasher.finalize().into();
            if actual != e.md5 {
                Some(format!("MD5 mismatch: {}", e.path))
            } else {
                None
            }
        })
        .collect();
    if !md5_errors.is_empty() {
        return Err(format!(
            "{} MD5 failures (first: {})",
            md5_errors.len(),
            md5_errors[0]
        ));
    }

    // Contract checks: forbidden paths + required footstep surface banks
    let mut normalized_paths = HashSet::with_capacity(entries.len());
    let mut blocked = Vec::new();
    for e in &entries {
        let p = e.path.strip_prefix("res://").unwrap_or(&e.path);
        normalized_paths.insert(p.to_string());
        for bad in UNSHIPPABLE_PREFIXES.iter().chain(LEGACY_PREFIXES.iter()) {
            if p.starts_with(bad) || p == *bad {
                blocked.push(p.to_string());
            }
        }
    }
    if !blocked.is_empty() {
        return Err(format!(
            "Unshippable/legacy paths inside PCK ({}): {}",
            blocked.len(),
            blocked[0]
        ));
    }

    let mut missing_banks = Vec::new();
    for &(surface, count) in SURFACE_BANKS {
        for idx in 1..=count {
            let prefix = format!(".godot/imported/{surface}_{idx}.wav-");
            if !normalized_paths.iter().any(|p| p.starts_with(&prefix)) {
                missing_banks.push(format!("{surface}_{idx}"));
            }
        }
    }
    if !missing_banks.is_empty() {
        return Err(format!(
            "Missing required footstep surface samples: {}",
            missing_banks.join(", ")
        ));
    }

    // Compute deterministic manifest SHA-256 over sorted paths + md5
    let mut sorted_idx: Vec<usize> = (0..entries.len()).collect();
    sorted_idx.sort_by(|&a, &b| entries[a].path.cmp(&entries[b].path));
    let mut manifest_hash = Sha256::new();
    for idx in sorted_idx {
        manifest_hash.update(entries[idx].path.as_bytes());
        manifest_hash.update(&entries[idx].md5);
    }
    let digest: String = manifest_hash
        .finalize()
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect();

    Ok((entries.len(), digest))
}

fn sha256_file(path: &Path) -> Result<String, String> {
    let mut f = File::open(path).map_err(|e| format!("{e}"))?;
    let mut hasher = Sha256::new();
    let mut buf = [0u8; 65536];
    loop {
        let n = f.read(&mut buf).map_err(|e| format!("{e}"))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(hasher.finalize().iter().map(|b| format!("{b:02x}")).collect())
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.is_empty() || args[0] == "-h" || args[0] == "--help" {
        println!(
            "form19-pack — Fast Rust Godot PCK v4 validator & Windows Beta packager\n\
             Usage:\n\
               form19-pack <export_dir> [--output <out_dir>] [--validate-only]"
        );
        return;
    }

    let export_dir = PathBuf::from(&args[0]);
    let mut out_dir = PathBuf::from("builds/windows-beta");
    let mut validate_only = false;

    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "--output" | "-o" if i + 1 < args.len() => {
                out_dir = PathBuf::from(&args[i + 1]);
                i += 1;
            }
            "--validate-only" => {
                validate_only = true;
            }
            _ => {}
        }
        i += 1;
    }

    let t0 = Instant::now();
    let exe_path = export_dir.join("FORM19.exe");
    let pck_path = export_dir.join("FORM19.pck");
    if !exe_path.is_file() || !pck_path.is_file() {
        eprintln!(
            "ERROR: export_dir must contain FORM19.exe and FORM19.pck ({})",
            export_dir.display()
        );
        std::process::exit(1);
    }

    let (entry_count, manifest_sha) = match parse_and_validate_pck(&pck_path) {
        Ok(v) => v,
        Err(e) => {
            eprintln!("PCK VALIDATION FAILED: {e}");
            std::process::exit(1);
        }
    };
    let short_id = &manifest_sha[..12];
    println!(
        "PCK v4 VALIDATED: {} entries, all MD5 OK, 0 blocked paths, all 10 surface banks present | id={} ({:.0} ms)",
        entry_count,
        short_id,
        t0.elapsed().as_secs_f64() * 1000.0
    );

    if validate_only {
        return;
    }

    let _ = fs::create_dir_all(&out_dir);
    let zip_name = format!("windows-beta-form19-{short_id}.zip");
    let zip_path = out_dir.join(&zip_name);

    let files = [exe_path, pck_path];
    let hashes: Vec<(String, String)> = files
        .par_iter()
        .map(|p| {
            let name = p.file_name().unwrap().to_string_lossy().into_owned();
            let h = sha256_file(p).unwrap_or_default();
            (name, h)
        })
        .collect();

    let zip_file = File::create(&zip_path).unwrap_or_else(|e| {
        eprintln!("Failed to create {}: {e}", zip_path.display());
        std::process::exit(1);
    });
    let mut zip = ZipWriter::new(zip_file);
    let opts = SimpleFileOptions::default()
        .compression_method(CompressionMethod::Deflated)
        .compression_level(Some(6));

    for path in &files {
        let name = path.file_name().unwrap().to_string_lossy();
        zip.start_file(format!("FORM19/{name}"), opts).unwrap();
        let data = fs::read(path).unwrap();
        zip.write_all(&data).unwrap();
    }

    let mut sums = String::new();
    for (name, h) in &hashes {
        sums.push_str(&format!("{h}  {name}\n"));
    }
    zip.start_file("FORM19/SHA256SUMS.txt", opts).unwrap();
    zip.write_all(sums.as_bytes()).unwrap();
    zip.finish().unwrap();

    let zip_size_mb = fs::metadata(&zip_path)
        .map(|m| m.len() as f64 / (1024.0 * 1024.0))
        .unwrap_or(0.0);
    println!(
        "PACKAGED {} ({:.1} MB) in {:.2}s",
        zip_path.display(),
        zip_size_mb,
        t0.elapsed().as_secs_f64()
    );
}
