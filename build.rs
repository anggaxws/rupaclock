use std::{env, process::Command};

fn main() {
    let object = format!("{}/clock.o", env::var("OUT_DIR").unwrap());
    assert!(Command::new("clang")
        .args([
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
    println!("cargo:rustc-link-arg={object}");
    for framework in ["AppKit", "Foundation", "CoreGraphics"] {
        println!("cargo:rustc-link-lib=framework={framework}");
    }
}
