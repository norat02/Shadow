use base64::Engine;
use sha2::{Digest, Sha256};

/// Compute SHA-256 hash of input bytes, returned as hex string.
pub fn sha256_hex(input: Vec<u8>) -> String {
    let mut hasher = Sha256::new();
    hasher.update(&input);
    hex::encode(hasher.finalize())
}

/// Base64-encode input bytes.
pub fn base64_encode(input: Vec<u8>) -> String {
    base64::engine::general_purpose::STANDARD.encode(&input)
}

/// Base64-decode input string; returns empty vec on failure.
pub fn base64_decode(input: String) -> Vec<u8> {
    base64::engine::general_purpose::STANDARD
        .decode(input.as_bytes())
        .unwrap_or_default()
}

/// XOR two byte buffers (useful for simple keystream). Returns empty if lengths differ.
pub fn xor_bytes(a: Vec<u8>, b: Vec<u8>) -> Vec<u8> {
    if a.len() != b.len() {
        return Vec::new();
    }
    a.iter().zip(b.iter()).map(|(x, y)| x ^ y).collect()
}
