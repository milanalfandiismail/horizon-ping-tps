/// Format a ping in milliseconds. Zero means the server has not received a
/// keep-alive answer yet, so it is shown as unavailable rather than `0ms`.
pub fn ping_label(latency_ms: Option<i32>) -> String {
    match latency_ms {
        Some(ms) if ms > 0 => format!("{ms}ms"),
        _ => "--".to_owned(),
    }
}

/// TPS is capped at the target tick rate; once the average tick takes longer
/// than `1000 / target`, the measured rate is `1000 / average_tick_ms`.
pub fn ticks_per_second(target_rate: f32, average_tick_ms: f64) -> f64 {
    if !average_tick_ms.is_finite() || average_tick_ms <= 0.0 {
        return target_rate as f64;
    }
    (target_rate as f64).min(1000.0 / average_tick_ms)
}

pub fn footer_text(tps: f64, latency_ms: Option<i32>) -> String {
    format!("TPS: {tps:.1} | Ping: {}", ping_label(latency_ms))
}

pub fn player_text(name: &str, latency_ms: Option<i32>) -> String {
    format!("{name} | {}", ping_label(latency_ms))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ping_labels_show_milliseconds_or_placeholder() {
        assert_eq!(ping_label(Some(20)), "20ms");
        assert_eq!(ping_label(Some(150)), "150ms");
        assert_eq!(ping_label(Some(0)), "--");
        assert_eq!(ping_label(Some(-1)), "--");
        assert_eq!(ping_label(None), "--");
    }

    #[test]
    fn tps_is_capped_at_target_rate_until_server_falls_behind() {
        assert!((ticks_per_second(20.0, 40.0) - 20.0).abs() < 1e-9);
        assert!((ticks_per_second(20.0, 60.0) - (1000.0 / 60.0)).abs() < 1e-9);
        assert!((ticks_per_second(10.0, 50.0) - 10.0).abs() < 1e-9);
        assert!((ticks_per_second(10.0, 150.0) - (1000.0 / 150.0)).abs() < 1e-9);
    }

    #[test]
    fn tps_falls_back_to_target_for_invalid_average() {
        assert_eq!(ticks_per_second(20.0, 0.0), 20.0);
        assert_eq!(ticks_per_second(20.0, -5.0), 20.0);
        assert_eq!(ticks_per_second(20.0, f64::NAN), 20.0);
        assert_eq!(ticks_per_second(20.0, f64::INFINITY), 20.0);
    }

    #[test]
    fn footer_shows_tps_and_own_ping() {
        assert_eq!(footer_text(19.9, Some(20)), "TPS: 19.9 | Ping: 20ms");
        assert_eq!(footer_text(20.0, None), "TPS: 20.0 | Ping: --");
        assert_eq!(footer_text(20.0, Some(0)), "TPS: 20.0 | Ping: --");
    }

    #[test]
    fn entry_name_shows_name_and_ping() {
        assert_eq!(player_text("milannn", Some(20)), "milannn | 20ms");
        assert_eq!(player_text("Alex", None), "Alex | --");
        assert_eq!(player_text("Alex", Some(0)), "Alex | --");
    }
}
