use std::{fs, path::PathBuf};

extern "C" {
    fn run_clock();
}
fn main() {
    unsafe { run_clock() }
}

// Coordinates are points relative to the display origin, independent of screen arrangement.
#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Settings {
    display: u32,
    face: u32,
    size: u32,
    color: u32,
    x: f64,
    y: f64,
}

impl Settings {
    fn encode(self) -> String {
        format!(
            "1 {} {} {} {} {} {}\n",
            self.display, self.face, self.size, self.color, self.x, self.y
        )
    }
    fn decode(text: &str) -> Option<Self> {
        let mut fields = text.split_whitespace();
        if fields.next()? != "1" {
            return None;
        }
        let s = Self {
            display: fields.next()?.parse().ok()?,
            face: fields.next()?.parse().ok()?,
            size: fields.next()?.parse().ok()?,
            color: fields.next()?.parse().ok()?,
            x: fields.next()?.parse().ok()?,
            y: fields.next()?.parse().ok()?,
        };
        (fields.next().is_none()
            && (s.face as usize) < FACES.len()
            && s.size < 3
            && s.color < 2
            && s.x.is_finite()
            && s.y.is_finite())
        .then_some(s)
    }
}

fn settings_path() -> Option<PathBuf> {
    Some(
        PathBuf::from(std::env::var_os("HOME")?)
            .join("Library/Application Support/DesktopClock/settings"),
    )
}

#[no_mangle]
pub extern "C" fn load_settings(out: &mut Settings) -> bool {
    let saved = settings_path()
        .and_then(|p| fs::read_to_string(p).ok())
        .and_then(|t| Settings::decode(&t));
    if let Some(s) = saved {
        *out = s;
    }
    saved.is_some()
}

#[no_mangle]
pub extern "C" fn save_settings(s: Settings) -> bool {
    let Some(path) = settings_path() else {
        return false;
    };
    let tmp = path.with_extension("tmp");
    fs::create_dir_all(path.parent().unwrap())
        .and_then(|_| fs::write(&tmp, s.encode()))
        .and_then(|_| fs::rename(tmp, path))
        .is_ok()
}

#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Frame {
    x: f64,
    y: f64,
    w: f64,
    h: f64,
}

#[no_mangle]
pub extern "C" fn fit_clock(s: Settings, area: Frame, width: f64, height: f64) -> Frame {
    let zoom = [0.75_f64, 1., 1.4][s.size as usize]
        .min(area.w / width)
        .min(area.h / height);
    let w = (width * zoom).min(area.w);
    let h = (height * zoom).min(area.h);
    Frame {
        x: area.x + (s.x - area.x - w / 2.).max(0.).min(area.w - w),
        y: area.y + (s.y - area.y - h / 2.).max(0.).min(area.h - h),
        w,
        h,
    }
}

/// Recalculate from wall time after every wake so late callbacks never accumulate drift.
#[no_mangle]
pub extern "C" fn next_tick(now: f64) -> f64 {
    60. - now.rem_euclid(60.)
}

// Index into ClockView’s localized strings, point size, gap above this row and tracking.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct Line {
    source: u32,
    points: f64,
    gap: f64,
    tracking: f64,
}
const fn line(source: u32, points: f64, gap: f64, tracking: f64) -> Line {
    Line {
        source,
        points,
        gap,
        tracking,
    }
}
const WEEKDAY: &[Line] = &[
    line(0, 52., 0., 5.),
    line(1, 20., 6., 0.6),
    line(2, 14., 6., 0.7),
];
const FACES: &[&[Line]] = &[
    WEEKDAY,
    &[line(3, 62., 0., 0.), line(4, 17., 3., 0.4)],
    &[line(5, 24., 0., 0.4)],
    WEEKDAY,
];

#[no_mangle]
pub extern "C" fn face_line(face: u32, index: u32, out: &mut Line) -> bool {
    if let Some(l) = FACES[face as usize].get(index as usize) {
        *out = *l;
        true
    } else {
        false
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const S: Settings = Settings {
        display: 2,
        face: 0,
        size: 1,
        color: 0,
        x: 150.,
        y: 100.,
    };
    const AREA: Frame = Frame {
        x: 0.,
        y: 10.,
        w: 300.,
        h: 180.,
    };
    #[test]
    fn settings_round_trip() {
        for face in 0..FACES.len() as u32 {
            let settings = Settings { face, ..S };
            assert_eq!(Settings::decode(&settings.encode()), Some(settings));
        }
        for bad in ["", "1 2 4 1 0 0 0", "1 2 0 1 0 NaN 0", "2 2 0 1 0 0 0"] {
            assert_eq!(Settings::decode(bad), None);
        }
    }
    #[test]
    fn center_and_edges() {
        assert_eq!(
            fit_clock(S, AREA, 100., 40.),
            Frame {
                x: 100.,
                y: 80.,
                w: 100.,
                h: 40.
            }
        );
        assert_eq!(
            fit_clock(
                Settings {
                    x: -40.,
                    y: 300.,
                    ..S
                },
                AREA,
                100.,
                40.
            ),
            Frame {
                x: 0.,
                y: 150.,
                w: 100.,
                h: 40.
            }
        );
    }
    #[test]
    fn long_weekday() {
        assert_eq!(
            fit_clock(S, AREA, 600., 100.),
            Frame {
                x: 0.,
                y: 75.,
                w: 300.,
                h: 50.
            }
        );
    }
    #[test]
    fn faces_match_native_rows() {
        let mut row = line(0, 0., 0., 0.);
        for (face, sources) in [vec![0, 1, 2], vec![3, 4], vec![5], vec![0, 1, 2]]
            .iter()
            .enumerate()
        {
            for (i, source) in sources.iter().enumerate() {
                assert!(face_line(face as u32, i as u32, &mut row));
                assert_eq!(row.source, *source);
                assert!(row.points > 0.);
            }
            assert!(!face_line(face as u32, sources.len() as u32, &mut row));
        }
    }

    #[test]
    fn all_sizes_fit_an_offset_desktop() {
        let screen = Frame {
            x: 65.,
            y: 30.,
            w: 940.,
            h: 700.,
        };
        for size in 0..3 {
            for (x, y) in [(-50., 0.), (1100., 900.), (500., 350.)] {
                let f = fit_clock(Settings { size, x, y, ..S }, screen, 320., 120.);
                assert!(f.x >= 65. && f.y >= 30.);
                assert!(f.x + f.w <= 1005. && f.y + f.h <= 730.);
                assert_eq!(f.w, [240., 320., 448.][size as usize]);
            }
        }
    }

    #[test]
    fn boundary() {
        assert_eq!(next_tick(120.), 60.);
        assert_eq!(next_tick(179.75), 0.25);
    }
}
