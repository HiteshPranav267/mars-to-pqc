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
}

// A global that can change. RefCell checks at run time that only one user has it at once.
std::thread_local! {
    static PHOTO: std::cell::RefCell<PhotoState> = std::cell::RefCell::default();
}

/// Loads the Mars photo that is built into the program. Returns its width.
#[unsafe(no_mangle)]
pub extern "C" fn ui_photo_built_in() -> usize {
    let photo = photo::read_pgm(include_bytes!("../../photo/nirgal-vallis.pgm"));
    PHOTO.with_borrow_mut(|state| state.original = photo.pixels);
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
    PHOTO.with_borrow_mut(|state| state.original = photo::grey_from_rgba(&state.rgba));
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
