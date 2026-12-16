// SPDX-License-Identifier: MPL-2.0
// Compile against both modules from the patched checkout, not a model of them.
mod coeff;
mod window;

use coeff::Coeff;
use window::max_delay_secs;

const BUDGET: u64 = (1_u64 << 40) - 1;
const OBSERVED: [u64; 2] = [11_502_563_800, 11_601_039_060];

#[test]
#[should_panic(expected = "max_multiplier")]
fn previous_window_reproduces_the_assertion() {
    let freq = OBSERVED[0];
    let _ = Coeff::new(1_000_000_000, freq, 100 * freq);
}

#[test]
fn normal_rates_keep_the_same_conversion() {
    for freq in [1_000_000_000, 3_905_225_470, BUDGET / 100] {
        assert_eq!(max_delay_secs(freq), 100);
        let old = Coeff::new(1_000_000_000, freq, 100 * freq);
        let new = Coeff::new(1_000_000_000, freq, max_delay_secs(freq) * freq);
        assert_eq!((old.mult(), old.shift()), (new.mult(), new.shift()));
    }
}

#[test]
fn observed_and_boundary_rates_fit_the_budget() {
    for (freq, expected) in [
        (BUDGET / 100 + 1, 99),
        (OBSERVED[0], 95),
        (OBSERVED[1], 94),
        (BUDGET, 1),
    ] {
        let span = max_delay_secs(freq);
        assert_eq!(span, expected);
        assert!(span * freq <= BUDGET);
        assert!((span + 1) * freq > BUDGET);
        let coeff = Coeff::new(1_000_000_000, freq, span * freq);
        let nanos = coeff * (span * freq);
        assert!(nanos.abs_diff(span * 1_000_000_000) < 100_000);
    }
}

#[test]
#[should_panic(expected = "invalid TSC frequency")]
fn zero_rate_is_not_a_valid_clock() {
    let _ = max_delay_secs(0);
}

#[test]
#[should_panic(expected = "invalid TSC frequency")]
fn subsecond_window_is_not_representable() {
    let _ = max_delay_secs(BUDGET + 1);
}
