//! Performance benchmarks for the language detector

use criterion::{black_box, criterion_group, criterion_main, Criterion};
use detector::{
    types::{Config, Detection, DetectionRequest, Language},
    cache::Cache, Detector, LANGUAGES
};
use std::fs;
use tempfile::TempDir;

fn create_benchmark_project() -> TempDir {
    let temp_dir = TempDir::new().unwrap();
    
    // Create multiple files of different languages
    for i in 0..50 {
        fs::write(
            temp_dir.path().join(format!("file{}.rs", i)),
            format!(r#"
// Rust file {}
fn function_{}() {{
    let x = {};
    let y = x * 2;
    println!("Result: {{}}", y);
}}
"#, i, i, i)
        ).unwrap();
        
        fs::write(
            temp_dir.path().join(format!("script{}.py", i)),
            format!(r#"
# Python file {}
def function_{}():
    x = {}
    y = x * 2
    print(f"Result: {{y}}")
"#, i, i, i)
        ).unwrap();
        
        fs::write(
            temp_dir.path().join(format!("module{}.js", i)),
            format!(r#"
// JavaScript file {}
function function_{}() {{
    const x = {};
    const y = x * 2;
    console.log(`Result: ${{y}}`);
}}
"#, i, i, i)
        ).unwrap();
    }
    
    temp_dir
}

fn bench_language_operations(c: &mut Criterion) {
    let mut group = c.benchmark_group("language_operations");
    
    group.bench_function("create_language", |b| {
        b.iter(|| {
            Language::new(black_box("Rust"))
                .with_stats(black_box(100), black_box(45.5), black_box(1024000))
        });
    });
    
    group.bench_function("add_extensions", |b| {
        b.iter(|| {
            let mut lang = Language::new("Rust");
            for ext in &["rs", "toml", "lock", "md"] {
                lang.add_extension(*ext);
            }
            lang
        });
    });
    
    group.finish();
}

fn bench_detection_operations(c: &mut Criterion) {
    let temp_dir = create_benchmark_project();
    let mut group = c.benchmark_group("detection_operations");
    
    group.bench_function("create_detection", |b| {
        b.iter(|| {
            Detection::new(black_box(temp_dir.path()))
        });
    });
    
    group.bench_function("add_languages", |b| {
        b.iter(|| {
            let mut detection = Detection::new(temp_dir.path());
            for i in 0..10 {
                let lang = Language::new(format!("Language{}", i))
                    .with_stats(i * 10, i as f64 * 5.0, i * 1000);
                detection.add_language(lang);
            }
            detection
        });
    });
    
    group.bench_function("sort_languages", |b| {
        let mut detection = Detection::new(temp_dir.path());
        for i in 0..20 {
            let lang = Language::new(format!("Language{}", i))
                .with_stats(i * 10, (20 - i) as f64 * 5.0, i * 1000);
            detection.add_language(lang);
        }
        
        b.iter(|| {
            black_box(detection.get_sorted_languages())
        });
    });
    
    group.finish();
}

fn bench_cache_operations(c: &mut Criterion) {
    let mut group = c.benchmark_group("cache_operations");
    let cache = Cache::new();
    let temp_dir = create_benchmark_project();
    let detection = Detection::new(temp_dir.path());
    
    group.bench_function("cache_set", |b| {
        b.iter(|| {
            cache.set(black_box(temp_dir.path()), black_box(&detection)).unwrap();
        });
    });
    
    // Populate cache for get benchmark
    cache.set(temp_dir.path(), &detection).unwrap();
    
    group.bench_function("cache_get_hit", |b| {
        b.iter(|| {
            black_box(cache.get(temp_dir.path()).unwrap())
        });
    });
    
    let missing_dir = TempDir::new().unwrap();
    group.bench_function("cache_get_miss", |b| {
        b.iter(|| {
            black_box(cache.get(missing_dir.path()).unwrap())
        });
    });
    
    // Populate cache with many entries for cleanup benchmark
    for i in 0..100 {
        let dir = TempDir::new().unwrap();
        let det = Detection::new(dir.path());
        cache.set(dir.path(), &det).unwrap();
        // Keep temp dirs in scope to prevent deletion
        std::mem::forget(dir);
    }
    
    group.bench_function("cache_cleanup", |b| {
        b.iter(|| {
            black_box(cache.cleanup_expired().unwrap())
        });
    });
    
    group.finish();
}

fn bench_global_state_operations(c: &mut Criterion) {
    let mut group = c.benchmark_group("global_state_operations");
    let temp_dir = create_benchmark_project();
    
    group.bench_function("languages_set", |b| {
        let mut detection = Detection::new(temp_dir.path());
        for i in 0..5 {
            let lang = Language::new(format!("Language{}", i))
                .with_stats(i * 10, i as f64 * 10.0, i * 1000);
            detection.add_language(lang);
        }
        
        b.iter(|| {
            LANGUAGES::set(black_box(detection.clone())).unwrap();
        });
    });
    
    // Setup state for get benchmarks
    let mut detection = Detection::new(temp_dir.path());
    for i in 0..10 {
        let lang = Language::new(format!("Language{}", i))
            .with_stats(i * 10, i as f64 * 5.0, i * 1000);
        detection.add_language(lang);
    }
    LANGUAGES::set(detection).unwrap();
    
    group.bench_function("languages_get_primary", |b| {
        b.iter(|| {
            black_box(LANGUAGES::primary().unwrap())
        });
    });
    
    group.bench_function("languages_get_list", |b| {
        b.iter(|| {
            black_box(LANGUAGES::list().unwrap())
        });
    });
    
    group.bench_function("languages_get_percentage", |b| {
        b.iter(|| {
            black_box(LANGUAGES::percentage("Language9").unwrap())
        });
    });
    
    group.bench_function("languages_to_json", |b| {
        b.iter(|| {
            black_box(LANGUAGES::json().unwrap())
        });
    });
    
    group.finish();
}

fn bench_config_operations(c: &mut Criterion) {
    let mut group = c.benchmark_group("config_operations");
    
    group.bench_function("config_default", |b| {
        b.iter(|| {
            black_box(Config::default())
        });
    });
    
    group.bench_function("config_validation", |b| {
        let config = detector::config::DetectorConfig::default();
        b.iter(|| {
            black_box(config.validate()).unwrap()
        });
    });
    
    group.bench_function("config_merge", |b| {
        let mut base_config = detector::config::DetectorConfig::default();
        let override_config = Config {
            min_percentage: 5.0,
            max_depth: 200,
            include_hidden: true,
            cache_enabled: false,
            cache_ttl_seconds: 7200,
            excluded_dirs: vec!["custom".to_string()],
            excluded_files: vec!["temp.log".to_string()],
        };
        
        b.iter(|| {
            base_config.merge_with(black_box(&override_config));
        });
    });
    
    group.finish();
}

fn bench_detector_initialization(c: &mut Criterion) {
    let mut group = c.benchmark_group("detector_initialization");
    
    group.bench_function("detector_new", |b| {
        b.iter(|| {
            black_box(Detector::new())
        });
    });
    
    group.bench_function("detector_with_config", |b| {
        let config = Config::default();
        b.iter(|| {
            black_box(Detector::new().with_config(config.clone()))
        });
    });
    
    group.finish();
}

criterion_group!(
    benches,
    bench_language_operations,
    bench_detection_operations,
    bench_cache_operations,
    bench_global_state_operations,
    bench_config_operations,
    bench_detector_initialization
);

criterion_main!(benches);
