//! Sends a picture through a noisy channel, with and without a code.
//! A pixel is 6 bits (0-63), the same as one RM(1,5) message.

use crate::rm15;

/// Ways to send a 6-bit pixel. An enum with no data is like `enum class` in C++.
#[derive(Clone, Copy, Debug)]
pub enum Scheme {
    /// The 6 bits as they are.
    Plain,
    /// Every bit 5 times, majority vote at the other end. 30 bits.
    Repeat5,
    /// One RM(1,5) codeword. 32 bits.
    ReedMuller,
}

impl Scheme {
    pub fn bits_sent(self) -> u32 {
        // `match` is a switch that must cover every case, or it does not compile.
        match self {
            Scheme::Plain => 6,
            Scheme::Repeat5 => 30,
            Scheme::ReedMuller => 32,
        }
    }

    fn encode(self, pixel: u8) -> u32 {
        match self {
            Scheme::Plain => pixel as u32,
            // Five copies side by side: a 1 at bits 0, 6, 12, 18 and 24.
            Scheme::Repeat5 => pixel as u32 * 0b000001_000001_000001_000001_000001,
            Scheme::ReedMuller => rm15::encode(pixel),
        }
    }

    fn decode(self, word: u32) -> u8 {
        match self {
            Scheme::Plain => word as u8,
            Scheme::Repeat5 => majority_of_5(word),
            Scheme::ReedMuller => rm15::decode(word),
        }
    }
}

fn majority_of_5(word: u32) -> u8 {
    let mut pixel = 0;
    for bit in 0..6 {
        let votes: u32 = (0..5).map(|copy| (word >> (copy * 6 + bit)) & 1).sum();
        if votes >= 3 {
            pixel |= 1 << bit;
        }
    }
    pixel
}

/// SplitMix64: a small repeatable random number generator. Same seed, same noise.
pub struct Random(u64);

const STEP: u64 = 0x9e37_79b9_7f4a_7c15;

impl Random {
    pub fn new(seed: u64) -> Self {
        Random(seed)
    }

    /// Jumps over `count` numbers without working them out. The state only ever grows by the
    /// same step, so `count` steps are one multiplication.
    pub fn skip(&mut self, count: u64) {
        self.0 = self.0.wrapping_add(STEP.wrapping_mul(count));
    }

    pub fn next_u64(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(STEP);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    }

    /// True with the given probability.
    pub fn chance(&mut self, probability: f64) -> bool {
        // The top 53 bits make an even spread of numbers from 0 up to 1.
        let x = (self.next_u64() >> 11) as f64 / (1u64 << 53) as f64;
        x < probability
    }
}

/// Everything that happened to one pixel on its way.
pub struct Delivery {
    /// The bits as they were sent.
    pub sent: u32,
    /// A 1 wherever the channel flipped a bit.
    pub flips: u32,
    /// The pixel the receiver ends up with.
    pub decoded: u8,
}

/// Sends pixel number `index`. Each sent bit flips with probability `error_rate`, separately
/// from the others. Any pixel can be asked for on its own, in any order, because the random
/// numbers it uses can be reached with one jump. The answer is always the same.
pub fn send_pixel(
    pixel: u8,
    index: usize,
    scheme: Scheme,
    error_rate: f64,
    seed: u64,
) -> Delivery {
    let bits = scheme.bits_sent();
    let mut random = Random::new(seed);
    random.skip(index as u64 * bits as u64);
    let sent = scheme.encode(pixel);
    let mut flips = 0;
    for bit in 0..bits {
        if random.chance(error_rate) {
            flips |= 1 << bit;
        }
    }
    Delivery {
        sent,
        flips,
        decoded: scheme.decode(sent ^ flips),
    }
}

/// Sends every pixel and returns the picture that comes out.
pub fn transmit(pixels: &[u8], scheme: Scheme, error_rate: f64, seed: u64) -> Vec<u8> {
    let send = |(index, &pixel)| send_pixel(pixel, index, scheme, error_rate, seed).decoded;
    pixels.iter().enumerate().map(send).collect()
}

/// The error rate at a spot where somebody also painted damage (in percent, 0 for none).
/// The worse of the two counts.
pub fn rate_with_damage(error_rate: f64, damage: u8) -> f64 {
    error_rate.max(damage as f64 / 100.0)
}

/// Paints a round spot of damage. x and y may lie outside the picture.
pub fn paint_damage(damage: &mut [u8], width: usize, x: i32, y: i32, radius: i32, percent: u8) {
    for (index, spot) in damage.iter_mut().enumerate() {
        let across = (index % width) as i32 - x;
        let down = (index / width) as i32 - y;
        if across * across + down * down <= radius * radius {
            *spot = percent;
        }
    }
}

pub fn wrong_pixels(a: &[u8], b: &[u8]) -> usize {
    a.iter().zip(b).filter(|(x, y)| x != y).count()
}

// ---- A fair comparison: same total energy --------------------------------------
//
// A code sends more bits. With the same transmitter and the same time per picture, each
// coded bit gets less energy. So we also ask: what if the plain picture spent all that
// energy on its few bits? For a bit sent as a +/- pulse in Gaussian noise the error rate is
// Q(s), where s grows with the square root of the energy.

/// Q(x): the chance that a normal random number is above x. Area under the bell curve,
/// added up in thin slices (Simpson's rule).
pub fn q(x: f64) -> f64 {
    const SLICES: usize = 2000;
    let width = 12.0 / SLICES as f64; // beyond x + 12 there is nothing left to add
    let bell = |t: f64| (-t * t / 2.0).exp() / (2.0 * std::f64::consts::PI).sqrt();
    let mut sum = bell(x) + bell(x + 12.0);
    for i in 1..SLICES {
        let weight = if i % 2 == 1 { 4.0 } else { 2.0 };
        sum += weight * bell(x + i as f64 * width);
    }
    sum * width / 3.0
}

/// The x for which q(x) = p, found by halving the range. For p between 0 and 0.5.
pub fn q_inverse(p: f64) -> f64 {
    let (mut low, mut high) = (0.0, 12.0);
    for _ in 0..60 {
        let middle = (low + high) / 2.0;
        // Q falls as x grows.
        if q(middle) > p {
            low = middle;
        } else {
            high = middle;
        }
    }
    (low + high) / 2.0
}

/// Error rate per bit if the plain picture gets the same total energy as the coded one.
pub fn plain_rate_with_equal_energy(coded_rate: f64) -> f64 {
    if coded_rate <= 0.0 {
        return 0.0;
    }
    let energy = Scheme::ReedMuller.bits_sent() as f64 / Scheme::Plain.bits_sent() as f64;
    q(energy.sqrt() * q_inverse(coded_rate))
}

// ---- Reading the picture file ---------------------------------------------------

pub struct Picture {
    pub width: usize,
    pub height: usize,
    pub pixels: Vec<u8>,
}

/// Reads a PGM file with 64 grey levels: "P5", width, height, 63, then one byte per pixel.
pub fn read_pgm(file: &[u8]) -> Picture {
    let mut parts = file.splitn(4, |&b| b == b'\n' || b == b' ');
    let mut text = || std::str::from_utf8(parts.next().unwrap()).unwrap();
    assert_eq!(text(), "P5");
    let width = text().parse().unwrap();
    let height = text().parse().unwrap();
    let rest = parts.next().unwrap();
    let pixels = rest.strip_prefix(b"63\n").expect("expected 64 grey levels");
    assert_eq!(pixels.len(), width * height);
    Picture {
        width,
        height,
        pixels: pixels.to_vec(),
    }
}

/// Colour picture (red, green, blue, alpha bytes) to 64 grey levels.
/// The weights are the usual ones from ITU-R BT.601: the eye sees green best.
pub fn grey_from_rgba(rgba: &[u8]) -> Vec<u8> {
    rgba.as_chunks::<4>()
        .0 // whole groups of 4. Part 1 would be any bytes left over
        .iter()
        .map(|p| {
            let (r, g, b) = (p[0] as u32, p[1] as u32, p[2] as u32);
            let grey = (299 * r + 587 * g + 114 * b) / 1000; // 0-255
            (grey / 4) as u8
        })
        .collect()
}
