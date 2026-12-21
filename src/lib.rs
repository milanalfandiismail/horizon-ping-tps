//! Ping & TPS Tablist: server-only Tab-list footer and per-player ping suffix.

mod format;

use mod_api::{self, Hooks, ServerHost, ServerTickEvent, ServerTickPhase, Text};

const REFRESH_TICKS: u64 = 20;

#[derive(Default)]
struct Mod;

#[mod_api::horizon_mod]
impl Hooks for Mod {
    fn server_tick(&self, host: &mut dyn ServerHost, event: &mut ServerTickEvent<'_>) {
        if is_refresh_tick(event) {
            refresh_tab_list(host);
        }
    }
}

fn is_refresh_tick(event: &ServerTickEvent<'_>) -> bool {
    matches!(event.phase, ServerTickPhase::ServerTickStart { .. })
        && refresh_due(event.context.tick.get())
}

fn refresh_due(tick: u64) -> bool {
    tick % REFRESH_TICKS == 0
}

fn refresh_tab_list(host: &mut dyn ServerHost) {
    let (target_rate, average_tick_ms) = host.tick_stats();
    let tps = format::ticks_per_second(target_rate, average_tick_ms);

    for player in host.players().server_players() {
        let Some(latency) = player.latency(host) else {
            continue;
        };
        let Some(name) = shown_name(player, host) else {
            continue;
        };

        let footer = Text::literal(format::footer_text(tps, Some(latency)));
        let _ = player.tab_list(host, &Text::literal(""), &footer);

        let entry = Text::literal(format::player_text(&name, Some(latency)));
        let _ = player.set_list_name(host, Some(entry));
    }
}

fn shown_name(player: mod_api::PlayerRef, host: &dyn ServerHost) -> Option<String> {
    match player.nickname(host)? {
        Some(nickname) => Some(nickname),
        None => player.name(host),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn refreshes_every_twenty_ticks() {
        assert!(refresh_due(0));
        assert!(!refresh_due(1));
        assert!(!refresh_due(19));
        assert!(refresh_due(20));
        assert!(!refresh_due(39));
        assert!(refresh_due(40));
    }
}
