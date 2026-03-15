use std::{fs, path::PathBuf};

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(default)]
pub struct Settings {
    pub homepage: String,
    pub search_engine: SearchEngine,
    pub adblock_enabled: bool,
    pub appearance: AppearanceSettings,
    pub start_page: StartPageSettings,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            homepage: "browsify://app/start".to_string(),
            search_engine: SearchEngine::DuckDuckGo,
            adblock_enabled: true,
            appearance: AppearanceSettings::default(),
            start_page: StartPageSettings::default(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum SearchEngine {
    Google,
    DuckDuckGo,
    Brave,
    Bing,
}

impl Default for SearchEngine {
    fn default() -> Self {
        Self::DuckDuckGo
    }
}

impl SearchEngine {
    pub fn search_url(&self, query: &str) -> String {
        let escaped = query.trim().replace(' ', "+");
        match self {
            SearchEngine::Google => format!("https://www.google.com/search?q={escaped}"),
            SearchEngine::DuckDuckGo => format!("https://duckduckgo.com/?q={escaped}"),
            SearchEngine::Brave => format!("https://search.brave.com/search?q={escaped}"),
            SearchEngine::Bing => format!("https://www.bing.com/search?q={escaped}"),
        }
    }

    pub fn as_label(&self) -> &'static str {
        match self {
            SearchEngine::Google => "Google",
            SearchEngine::DuckDuckGo => "DuckDuckGo",
            SearchEngine::Brave => "Brave",
            SearchEngine::Bing => "Bing",
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(default)]
pub struct AppearanceSettings {
    pub theme: ThemePreset,
    pub chrome_density: ChromeDensity,
}

impl Default for AppearanceSettings {
    fn default() -> Self {
        Self {
            theme: ThemePreset::Graphite,
            chrome_density: ChromeDensity::Cozy,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(default)]
pub struct StartPageSettings {
    pub show_quick_tips: bool,
    pub show_homepage_card: bool,
    pub show_search_engine_card: bool,
    pub show_bookmarks: bool,
    pub bookmarks_layout: BookmarksLayout,
}

impl Default for StartPageSettings {
    fn default() -> Self {
        Self {
            show_quick_tips: true,
            show_homepage_card: true,
            show_search_engine_card: true,
            show_bookmarks: true,
            bookmarks_layout: BookmarksLayout::Grid,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum ThemePreset {
    Graphite,
    Paper,
    Forest,
    Sunset,
}

impl Default for ThemePreset {
    fn default() -> Self {
        Self::Graphite
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum ChromeDensity {
    Compact,
    Cozy,
}

impl Default for ChromeDensity {
    fn default() -> Self {
        Self::Cozy
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum BookmarksLayout {
    Grid,
    List,
}

impl Default for BookmarksLayout {
    fn default() -> Self {
        Self::Grid
    }
}

impl Settings {
    pub fn load() -> Self {
        let path = settings_path();
        match fs::read_to_string(path) {
            Ok(contents) => serde_json::from_str(&contents).unwrap_or_default(),
            Err(_) => Self::default(),
        }
    }

    pub fn save(&self) {
        let path = settings_path();
        if let Some(parent) = path.parent() {
            let _ = fs::create_dir_all(parent);
        }

        if let Ok(contents) = serde_json::to_string_pretty(self) {
            let _ = fs::write(path, contents);
        }
    }
}

fn settings_path() -> PathBuf {
    app_dir().join("settings.json")
}

fn app_dir() -> PathBuf {
    dirs::config_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join("Browsify")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn legacy_settings_json_defaults_new_customization_fields() {
        let legacy = r#"{
            "homepage": "https://example.com",
            "search_engine": "brave",
            "adblock_enabled": false
        }"#;

        let decoded: Settings = serde_json::from_str(legacy).expect("legacy settings should load");

        assert_eq!(decoded.homepage, "https://example.com");
        assert_eq!(decoded.search_engine, SearchEngine::Brave);
        assert!(!decoded.adblock_enabled);
        assert_eq!(decoded.appearance, AppearanceSettings::default());
        assert_eq!(decoded.start_page, StartPageSettings::default());
    }

    #[test]
    fn settings_round_trip_preserves_customization_values() {
        let settings = Settings {
            homepage: "https://example.com".to_string(),
            search_engine: SearchEngine::Google,
            adblock_enabled: false,
            appearance: AppearanceSettings {
                theme: ThemePreset::Sunset,
                chrome_density: ChromeDensity::Compact,
            },
            start_page: StartPageSettings {
                show_quick_tips: false,
                show_homepage_card: true,
                show_search_engine_card: false,
                show_bookmarks: true,
                bookmarks_layout: BookmarksLayout::List,
            },
        };

        let encoded = serde_json::to_string(&settings).expect("settings should serialize");
        let decoded: Settings =
            serde_json::from_str(&encoded).expect("settings should deserialize");

        assert_eq!(decoded, settings);
    }
}
