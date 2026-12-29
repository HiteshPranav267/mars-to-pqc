//! Functions the web page can call. Only plain numbers cross the boundary, so each
//! function returns one number and the page calls it once per value it wants to show.
//! `extern "C"` and `no_mangle` do the same job as `extern "C"` in C++: the function
//! keeps its plain name, so JavaScript can find it.

use crate::*;

#[unsafe(no_mangle)]
pub extern "C" fn ui_parity(x: u8) -> u8 {
    parity(x)
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_encode(message: u8) -> u8 {
    encode(message)
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_decode(received: u8) -> u8 {
    decode(received)
}

/// One number from the transform. Column 0 is the input, column 3 the result.
#[unsafe(no_mangle)]
pub extern "C" fn ui_value(received: u8, column: usize, position: usize) -> i32 {
    hadamard_columns(to_signs(received))[column][position]
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_pair_top(stage: usize, k: usize) -> usize {
    butterfly_pair(stage, k).0
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_pair_bottom(stage: usize, k: usize) -> usize {
    butterfly_pair(stage, k).1
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_peak(received: u8) -> usize {
    find_peak(hadamard(to_signs(received)))
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_tied(received: u8) -> u8 {
    tied_positions(received)
}

/// The message that one entry of the result stands for.
#[unsafe(no_mangle)]
pub extern "C" fn ui_message_for_entry(received: u8, position: usize) -> u8 {
    message_for_entry(position, hadamard(to_signs(received))[position])
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_distance(a: u8, b: u8) -> u32 {
    distance(a, b)
}

// ---- RM(1,5), the Mariner 9 page ------------------------------------------------

#[unsafe(no_mangle)]
pub extern "C" fn ui15_encode(message: u8) -> u32 {
    rm15::encode(message)
}

#[unsafe(no_mangle)]
pub extern "C" fn ui15_decode(received: u32) -> u8 {
    rm15::decode(received)
}

#[unsafe(no_mangle)]
pub extern "C" fn ui15_score(received: u32, position: usize) -> i16 {
    rm15::scores(received)[position]
}

#[unsafe(no_mangle)]
pub extern "C" fn ui15_peak(received: u32) -> usize {
    transform::find_peak(&rm15::scores(received))
}

#[unsafe(no_mangle)]
pub extern "C" fn ui15_distance(a: u32, b: u32) -> u32 {
    (a ^ b).count_ones()
}

// ---- The photo page -------------------------------------------------------------
//
// A picture is too big to pass as numbers. The page asks for the address of a Vec inside
// WebAssembly memory and reads or writes the bytes there.

#[derive(Default)]
struct PhotoState {
    rgba: Vec<u8>,
    original: Vec<u8>,
    received: Vec<u8>,
    // For the console page: the same picture sent bare and with the code, and painted damage.
    bare: Vec<u8>,
    coded: Vec<u8>,
    damage: Vec<u8>,
    rate: f64,
    seed: u64,
}

impl PhotoState {
    fn new_picture(&mut self, pixels: Vec<u8>) {
        self.bare = vec![0; pixels.len()];
        self.coded = vec![0; pixels.len()];
        self.damage = vec![0; pixels.len()];
        self.original = pixels;
    }

    fn deliver(&self, index: usize, scheme: photo::Scheme) -> photo::Delivery {
        let rate = photo::rate_with_damage(self.rate, self.damage[index]);
        photo::send_pixel(self.original[index], index, scheme, rate, self.seed)
    }
}

// A global that can change. RefCell checks at run time that only one user has it at once.
std::thread_local! {
    static PHOTO: std::cell::RefCell<PhotoState> = std::cell::RefCell::default();
}

/// Loads the Mars photo that is built into the program. Returns its width.
#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_built_in() -> usize {
    let photo = photo::read_pgm(include_bytes!("../../photo/nirgal-vallis.pgm"));
    PHOTO.with_borrow_mut(|state| state.new_picture(photo.pixels));
    photo.width
}

/// Makes room for the user's own picture and returns the address to write it to.
#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_rgba(pixels: usize) -> *mut u8 {
    PHOTO.with_borrow_mut(|state| {
        state.rgba = vec![0; pixels * 4];
        state.rgba.as_mut_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_use_rgba() {
    PHOTO.with_borrow_mut(|state| state.new_picture(photo::grey_from_rgba(&state.rgba)));
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_pixels() -> usize {
    PHOTO.with_borrow(|state| state.original.len())
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_original() -> *const u8 {
    PHOTO.with_borrow(|state| state.original.as_ptr())
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_received() -> *const u8 {
    PHOTO.with_borrow(|state| state.received.as_ptr())
}

/// Sends the picture. scheme: 0 = no code, 1 = five copies, 2 = RM(1,5).
/// Returns the number of wrong pixels.
#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_send(scheme: u32, error_rate: f64, seed: u32) -> usize {
    let scheme = match scheme {
        0 => photo::Scheme::Plain,
        1 => photo::Scheme::Repeat5,
        _ => photo::Scheme::ReedMuller,
    };
    PHOTO.with_borrow_mut(|state| {
        state.received = photo::transmit(&state.original, scheme, error_rate, seed as u64);
        photo::wrong_pixels(&state.original, &state.received)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_equal_energy_rate(coded_rate: f64) -> f64 {
    photo::plain_rate_with_equal_energy(coded_rate)
}

// ---- The console page ------------------------------------------------------------
//
// The picture is sent twice with the same noise level: bare (6 bits per pixel) and with the
// code (32 bits per pixel). `coded` is 0 or 1 and says which of the two a question is about.

fn scheme(coded: u32) -> photo::Scheme {
    if coded == 0 {
        photo::Scheme::Plain
    } else {
        photo::Scheme::ReedMuller
    }
}

/// Sets the noise for everything below. Nothing is sent yet.
#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_noise(error_rate: f64, seed: u32) {
    PHOTO.with_borrow_mut(|state| (state.rate, state.seed) = (error_rate, seed as u64));
}

/// Sends pixels `first` to `last` (not included) both ways. After painting damage only the
/// rows that were touched need this.
#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_send(first: usize, last: usize) {
    PHOTO.with_borrow_mut(|state| {
        for index in first..last.min(state.original.len()) {
            state.bare[index] = state.deliver(index, scheme(0)).decoded;
            state.coded[index] = state.deliver(index, scheme(1)).decoded;
        }
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_picture(coded: u32) -> *const u8 {
    PHOTO.with_borrow(|state| [&state.bare, &state.coded][coded as usize].as_ptr())
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_wrong(coded: u32) -> usize {
    PHOTO.with_borrow(|state| {
        photo::wrong_pixels(&state.original, [&state.bare, &state.coded][coded as usize])
    })
}

/// Paints a round spot of damage: inside it, `percent` of the bits flip. 0 percent wipes it clean.
#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_damage(width: usize, x: i32, y: i32, radius: i32, percent: u8) {
    PHOTO.with_borrow_mut(|state| {
        photo::paint_damage(&mut state.damage, width, x, y, radius, percent)
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_clear_damage() {
    PHOTO.with_borrow_mut(|state| state.damage.fill(0));
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_damaged() -> usize {
    PHOTO.with_borrow(|state| state.damage.iter().filter(|&&d| d > 0).count())
}

/// Wrong pixels inside the painted damage only.
#[unsafe(no_mangle)]
pub extern "C" fn ui_shot_wrong_damaged(coded: u32) -> usize {
    PHOTO.with_borrow(|state| {
        let received = [&state.bare, &state.coded][coded as usize];
        (0..received.len())
            .filter(|&i| state.damage[i] > 0 && received[i] != state.original[i])
            .count()
    })
}

/// One pixel: the bits that were sent (6 or 32 of them).
#[unsafe(no_mangle)]
pub extern "C" fn ui_dot_sent(index: usize, coded: u32) -> u32 {
    PHOTO.with_borrow(|state| state.deliver(index, scheme(coded)).sent)
}

/// One pixel: a 1 for every bit that flipped.
#[unsafe(no_mangle)]
pub extern "C" fn ui_dot_flips(index: usize, coded: u32) -> u32 {
    PHOTO.with_borrow(|state| state.deliver(index, scheme(coded)).flips)
}

// ---- The HQC page ---------------------------------------------------------------

#[derive(Default)]
struct HqcState {
    sent: u8,
    copies: Vec<u128>,
}

std::thread_local! {
    static HQC: std::cell::RefCell<HqcState> = std::cell::RefCell::default();
}

/// Encodes a byte, repeats it and flips each bit with the given probability.
#[unsafe(no_mangle)]
pub extern "C" fn ui17_send(byte: u8, copies: usize, error_rate: f64, seed: u32) {
    let mut random = photo::Random::new(seed as u64);
    let mut words = vec![rm17::encode(byte); copies];
    for word in &mut words {
        for i in 0..rm17::LENGTH {
            if random.chance(error_rate) {
                *word ^= 1 << i;
            }
        }
    }
    HQC.set(HqcState {
        sent: byte,
        copies: words,
    });
}

/// Loads one noisy block from the official HQC-1 test file. Returns the byte that was sent.
#[unsafe(no_mangle)]
pub extern "C" fn ui17_official(block: usize) -> u8 {
    let file = include_str!("../tests/hqc/hqc-1.txt");
    // A byte of one line of the file. Each byte is 2 hex digits.
    let byte = |name: &str, index: usize| {
        let line = file.lines().find_map(|l| l.strip_prefix(name)).unwrap();
        u8::from_str_radix(&line[2 * index..2 * index + 2], 16).unwrap()
    };
    let sent = byte("encoder_in ", block);
    let copies = (0..rm17::HQC1_COPIES)
        .map(|copy| {
            let start = (block * rm17::HQC1_COPIES + copy) * 16;
            rm17::from_bytes(std::array::from_fn(|i| byte("decoder_in ", start + i)))
        })
        .collect();
    HQC.set(HqcState { sent, copies });
    sent
}

#[unsafe(no_mangle)]
pub extern "C" fn ui17_copies() -> usize {
    HQC.with_borrow(|state| state.copies.len())
}

#[unsafe(no_mangle)]
pub extern "C" fn ui17_bit(copy: usize, position: usize) -> u32 {
    HQC.with_borrow(|state| (state.copies[copy] >> position) as u32 & 1)
}

/// 1 if this bit was flipped on the way.
#[unsafe(no_mangle)]
pub extern "C" fn ui17_flipped(copy: usize, position: usize) -> u32 {
    HQC.with_borrow(|state| {
        ((state.copies[copy] ^ rm17::encode(state.sent)) >> position) as u32 & 1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn ui17_errors(copy: usize) -> u32 {
    HQC.with_borrow(|state| (state.copies[copy] ^ rm17::encode(state.sent)).count_ones())
}

#[unsafe(no_mangle)]
pub extern "C" fn ui17_score(position: usize) -> i16 {
    HQC.with_borrow(|state| rm17::scores(&state.copies)[position])
}

#[unsafe(no_mangle)]
pub extern "C" fn ui17_decode() -> u8 {
    HQC.with_borrow(|state| rm17::decode(&state.copies))
}

/// What the decoder would say if only this copy had arrived.
#[unsafe(no_mangle)]
pub extern "C" fn ui17_decode_one(copy: usize) -> u8 {
    HQC.with_borrow(|state| rm17::decode(&state.copies[copy..=copy]))
}

// ---- The hardware page ------------------------------------------------------------

#[unsafe(no_mangle)]
pub extern "C" fn uihw_register(received: u32, done: usize, position: usize) -> i16 {
    hardware::butterfly_registers(received, done)[position]
}

#[unsafe(no_mangle)]
pub extern "C" fn uihw_top(n: usize) -> usize {
    hardware::butterfly_positions(n).0
}

#[unsafe(no_mangle)]
pub extern "C" fn uihw_bottom(n: usize) -> usize {
    hardware::butterfly_positions(n).1
}

#[unsafe(no_mangle)]
pub extern "C" fn uihw_best_size(received: u32, done: usize) -> i16 {
    hardware::best_so_far(received, done).map_or(0, |(size, _)| size)
}

#[unsafe(no_mangle)]
pub extern "C" fn uihw_best_message(received: u32, done: usize) -> u8 {
    hardware::best_so_far(received, done).map_or(0, |(_, message)| message)
}
