use std::{env, process::Command};

fn main() {
    let object = format!("{}/clock.o", env::var("OUT_DIR").unwrap());
    let arch = match env::var("CARGO_CFG_TARGET_ARCH").unwrap().as_str() {
        "aarch64" => "arm64",
        "x86_64" => "x86_64",
        other => panic!("Unsupported Mac architecture: {other}"),
    };
    assert!(Command::new("clang")
        .args([
            "-arch",
            arch,
            "-fobjc-arc",
            "-Wall",
            "-O2",
            "-c",
            "src/Clock.m",
            "-o",
            &object
        ])
        .status()
        .unwrap()
        .success());
    println!("cargo:rerun-if-changed=src/Clock.m");
    println!("cargo:rerun-if-changed=src/Orbit.h");
    println!("cargo:rerun-if-changed=src/Widgets.h");
    println!("cargo:rerun-if-changed=src/GlassCalendar.h");
    println!("cargo:rustc-link-arg={object}");
    for framework in [
        "AppKit",
        "Foundation",
        "CoreGraphics",
        "IOKit",
        "QuartzCore",
    ] {
        println!("cargo:rustc-link-lib=framework={framework}");
    }
}
