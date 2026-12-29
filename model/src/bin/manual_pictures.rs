//! Makes the pictures of the manual that show received data: the strip that opens each chapter,
//! the three photos of chapter 1, and Mars on the two covers. Nothing is retouched. What looks
//! broken went through the same channel and decoder as everywhere else in this project.
//! Run from model/: cargo run --release --bin manual_pictures

use mars_to_pqc::photo::*;
use std::fs;

const FOLDER: &str = "../docs/manual/pictures";
const SEED: u64 = 1971;
const PAPER: [u8; 3] = [0xef, 0xe7, 0xd6];
const OXIDE: [u8; 3] = [0xa2, 0x3a, 0x1c];
const INK: [u8; 3] = [0x17, 0x12, 0x0e];

/// Static while each chapter is sent, in percent. No code, so the reader sees all of it.
const CHAPTERS: [u32; 11] = [42, 32, 24, 17, 12, 8, 5, 3, 2, 1, 0];
/// The strip shows these lines of the photo.
const STRIP: std::ops::Range<usize> = 74..154;

fn mix(a: [u8; 3], b: [u8; 3], t: f64) -> [u8; 3] {
    std::array::from_fn(|i| (a[i] as f64 + (b[i] as f64 - a[i] as f64) * t).round() as u8)
}

/// Grey levels 0-63 to ink colours: black, then red oxide, then paper.
fn three_inks(level: u8) -> [u8; 3] {
    let t = level as f64 / 63.0;
    if t < 0.45 {
        mix(INK, OXIDE, t / 0.45)
    } else {
        mix(OXIDE, PAPER, (t - 0.45) / 0.55)
    }
}

fn two_inks(level: u8) -> [u8; 3] {
    mix(INK, PAPER, level as f64 / 63.0)
}

/// Raw red, green, blue bytes. Typst can read them without any picture format.
fn save(name: &str, pixels: &[u8], ink: fn(u8) -> [u8; 3]) {
    let bytes: Vec<u8> = pixels.iter().flat_map(|&p| ink(p)).collect();
    fs::write(format!("{FOLDER}/{name}.rgb"), bytes).unwrap();
}

/// Mars as a ball: the photo wrapped around a globe and lit from the upper left.
fn globe(photo: &Picture, columns: usize, rows: usize, centre: (f64, f64), radius: f64) -> Vec<u8> {
    let mut dots = vec![0; columns * rows];
    for (index, dot) in dots.iter_mut().enumerate() {
        let x = ((index % columns) as f64 - centre.0) / radius;
        let y = ((index / columns) as f64 - centre.1) / radius;
        let rest = 1.0 - x * x - y * y;
        if rest <= 0.0 {
            continue; // black space
        }
        let z = rest.sqrt();
        let across = x.atan2(z) / std::f64::consts::PI + 0.5;
        let down = y.asin() / std::f64::consts::PI + 0.5;
        let u = (across * (photo.width - 1) as f64) as usize;
        let v = (down * (photo.height - 1) as f64) as usize;
        let ground = photo.pixels[v * photo.width + u] as f64;
        let light = (0.78 * z - 0.50 * x - 0.38 * y).max(0.05);
        *dot = ((1.25 * ground - 2.0) * light).clamp(1.0, 63.0) as u8;
    }
    dots
}

fn numbers(dots: &[u8]) -> String {
    let text: Vec<String> = dots.iter().map(u8::to_string).collect();
    text.join(",")
}

fn main() {
    fs::create_dir_all(FOLDER).unwrap();
    let photo = read_pgm(&fs::read("../photo/nirgal-vallis.pgm").unwrap());

    let mut strips = Vec::new();
    let part = &photo.pixels[STRIP.start * photo.width..STRIP.end * photo.width];
    for (n, percent) in CHAPTERS.iter().enumerate() {
        let received = transmit(part, Scheme::Plain, *percent as f64 / 100.0, SEED);
        save(&format!("strip-{}", n + 1), &received, three_inks);
        let wrong = 100.0 * wrong_pixels(part, &received) as f64 / part.len() as f64;
        strips.push(format!("{{\"static\":{percent},\"wrong\":{wrong:.1}}}"));
    }

    save("sent", &photo.pixels, two_inks);
    save(
        "bare",
        &transmit(&photo.pixels, Scheme::Plain, 0.1, SEED),
        two_inks,
    );
    save(
        "coded",
        &transmit(&photo.pixels, Scheme::ReedMuller, 0.1, SEED),
        two_inks,
    );

    // The front cover. The first lines travel with the code. Then it is switched off while the
    // static grows, and the last lines have not arrived yet.
    let (columns, rows, good, all) = (142, 100, 58, 72);
    let mars = globe(&photo, columns, rows, (93.0, 50.0), 46.0);
    let mut front = transmit(&mars[..good * columns], Scheme::ReedMuller, 0.1, SEED);
    for row in good..all {
        let rate = 0.02 + 0.38 * (row - good) as f64 / (all - good) as f64;
        let line = &mars[row * columns..(row + 1) * columns];
        front.extend(transmit(line, Scheme::Plain, rate, SEED + row as u64));
    }
    // The back cover: everything arrived, at the same static as the first lines of the front.
    let small = globe(&photo, 60, 60, (29.5, 29.5), 29.0);
    let back = transmit(&small, Scheme::ReedMuller, 0.1, SEED);

    fs::write(
        format!("{FOLDER}/data.json"),
        format!(
            "{{\"strip\":{{\"width\":{},\"height\":{}}},\n\"photo\":{{\"width\":{},\"height\":{}}},\n\
             \"strips\":[{}],\n\"front\":{{\"columns\":{columns},\"rows\":{rows},\"good\":{good},\"dots\":[{}]}},\n\
             \"back\":{{\"columns\":60,\"dots\":[{}]}}}}\n",
            photo.width,
            STRIP.len(),
            photo.width,
            photo.height,
            strips.join(","),
            numbers(&front),
            numbers(&back),
        ),
    )
    .unwrap();
    println!("wrote {FOLDER}");
}
