use adblock::{lists::ParseOptions, request::Request, Engine, FilterSet};

const FILTERS: &str = r#"
||doubleclick.net^
||googlesyndication.com^
||googleadservices.com^
||adservice.google.com^
||adnxs.com^
||ads.yahoo.com^
||taboola.com^
||outbrain.com^
||scorecardresearch.com^
||zedo.com^
||criteo.com^
||quantserve.com^
||pubmatic.com^
||rubiconproject.com^
||2mdn.net^
||amazon-adsystem.com^
||advertising.com^
||adsrvr.org^
||moatads.com^
||media.net^
"#;

const BLOCKED_HOSTS: &[&str] = &[
    "doubleclick.net",
    "googlesyndication.com",
    "googleadservices.com",
    "adservice.google.com",
    "adnxs.com",
    "ads.yahoo.com",
    "taboola.com",
    "outbrain.com",
    "scorecardresearch.com",
    "zedo.com",
    "criteo.com",
    "quantserve.com",
    "pubmatic.com",
    "rubiconproject.com",
    "2mdn.net",
    "amazon-adsystem.com",
    "advertising.com",
    "adsrvr.org",
    "moatads.com",
    "media.net",
];

pub struct AdBlocker {
    engine: Engine,
}

impl AdBlocker {
    pub fn new() -> Self {
        let mut filter_set = FilterSet::new(false);
        filter_set.add_filter_list(FILTERS, ParseOptions::default());

        Self {
            engine: Engine::from_filter_set(filter_set, true),
        }
    }

    pub fn should_block(&self, url: &str, source_url: &str) -> bool {
        Request::new(url, source_url, "document")
            .map(|request| self.engine.check_network_request(&request).matched)
            .unwrap_or(false)
    }

    pub fn blocked_hosts_json(&self) -> String {
        serde_json::to_string(BLOCKED_HOSTS).unwrap_or_else(|_| "[]".to_string())
    }
}
