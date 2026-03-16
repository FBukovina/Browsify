mod adblock;
mod bookmarks;
mod settings;

use std::{
    borrow::Cow,
    sync::{Arc, Mutex},
};

use serde::{Deserialize, Serialize};
use tao::{
    dpi::{LogicalPosition, LogicalSize},
    event::{Event, KeyEvent, WindowEvent},
    event_loop::{ControlFlow, EventLoopBuilder, EventLoopProxy},
    keyboard::ModifiersState,
    window::{Window, WindowBuilder},
};
use url::Url;
use wry::{
    http::{header::CONTENT_TYPE, Request, Response},
    Rect, WebView, WebViewBuilder,
};

#[cfg(target_os = "macos")]
use tao::platform::macos::{WindowBuilderExtMacOS, WindowExtMacOS};
#[cfg(not(target_os = "macos"))]
use tao::{event::ElementState, keyboard::Key};

use self::{
    adblock::AdBlocker,
    bookmarks::Bookmark,
    settings::{AppearanceSettings, ChromeDensity, SearchEngine, Settings, StartPageSettings},
};

const CHROME_HEIGHT_COMPACT: u32 = 116;
const CHROME_HEIGHT_COZY: u32 = 136;
const APP_SCHEME: &str = "browsify";
const APP_HOST: &str = "app";
#[cfg(target_os = "macos")]
const TRAFFIC_LIGHT_X: f64 = 16.0;
#[cfg(target_os = "macos")]
const TRAFFIC_LIGHT_Y: f64 = 14.0;

const CHROME_HTML: &str = include_str!("../assets/chrome.html");
const THEME_CSS: &str = include_str!("../assets/theme.css");
const CHROME_CSS: &str = include_str!("../assets/chrome.css");
const CHROME_JS: &str = include_str!("../assets/chrome.js");
const INTERNAL_CSS: &str = include_str!("../assets/internal.css");
const INTERNAL_JS: &str = include_str!("../assets/internal.js");
const SETTINGS_HTML: &str = include_str!("../assets/settings.html");
const BOOKMARKS_HTML: &str = include_str!("../assets/bookmarks.html");
const START_HTML: &str = include_str!("../assets/start.html");
const INFO_HTML: &str = include_str!("../assets/info.html");
const CREATOR_NAME: &str = "Filip Bukovina";
const CREATOR_HANDLE: &str = "FBukovina";

pub fn run() -> ! {
    let event_loop = EventLoopBuilder::<UserEvent>::with_user_event().build();
    let proxy = event_loop.create_proxy();

    let mut window_builder = WindowBuilder::new()
        .with_title("Browsify")
        .with_inner_size(LogicalSize::new(1400.0, 920.0))
        .with_min_inner_size(LogicalSize::new(960.0, 700.0))
        .with_decorations(true);

    #[cfg(target_os = "macos")]
    {
        window_builder = window_builder
            .with_titlebar_transparent(true)
            .with_title_hidden(true)
            .with_fullsize_content_view(true)
            .with_movable_by_window_background(false)
            .with_traffic_light_inset(LogicalPosition::new(TRAFFIC_LIGHT_X, TRAFFIC_LIGHT_Y));
    }

    let window = window_builder
        .build(&event_loop)
        .expect("failed to create window");

    #[cfg(target_os = "macos")]
    {
        window.set_titlebar_transparent(true);
        window.set_fullsize_content_view(true);
        window.set_traffic_light_inset(LogicalPosition::new(TRAFFIC_LIGHT_X, TRAFFIC_LIGHT_Y));
        window.set_allows_automatic_window_tabbing(false);
    }

    #[cfg(target_os = "macos")]
    let menu = install_platform_shortcut_menu(proxy.clone());

    let settings = Settings::load();
    let bookmarks = bookmarks::load();
    let adblock = Arc::new(AdBlocker::new());
    let adblock_enabled = Arc::new(Mutex::new(settings.adblock_enabled));

    let chrome = build_chrome(&window, proxy.clone()).expect("failed to build chrome webview");
    let mut app = App::new(
        window,
        chrome,
        proxy.clone(),
        settings,
        bookmarks,
        adblock,
        adblock_enabled,
        #[cfg(target_os = "macos")]
        menu,
    );
    app.open_tab(Some(app.settings.homepage.clone()), true)
        .expect("failed to open initial tab");
    app.refresh_layout();
    app.sync_chrome();

    event_loop.run(move |event, _, control_flow| {
        *control_flow = ControlFlow::Wait;

        match event {
            Event::WindowEvent {
                event: WindowEvent::CloseRequested,
                ..
            } => {
                app.persist();
                *control_flow = ControlFlow::Exit;
            }
            Event::WindowEvent {
                event: WindowEvent::Resized(_),
                ..
            } => {
                app.refresh_layout();
            }
            Event::WindowEvent {
                event: WindowEvent::ModifiersChanged(modifiers),
                ..
            } => {
                app.modifiers = modifiers;
            }
            Event::WindowEvent {
                event: WindowEvent::KeyboardInput { event, .. },
                ..
            } => {
                if let Err(error) = app.handle_keyboard_shortcut(&event) {
                    eprintln!("Browsify shortcut error: {error}");
                }
            }
            Event::UserEvent(user_event) => {
                if let Err(error) = app.handle_user_event(user_event) {
                    eprintln!("Browsify event error: {error}");
                }
            }
            _ => {}
        }
    });
}

#[derive(Debug)]
enum UserEvent {
    ChromeIpc(String),
    ContentIpc {
        tab_id: u64,
        body: String,
    },
    NavigationStarted {
        tab_id: u64,
        url: String,
    },
    #[cfg(target_os = "macos")]
    MenuAction(MenuAction),
}

#[cfg(target_os = "macos")]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(i64)]
enum MenuAction {
    Settings = 1,
    NewTab = 2,
    OpenLocation = 3,
    CloseTab = 4,
    Reload = 5,
    Back = 6,
    Forward = 7,
    Home = 8,
    ToggleBookmark = 9,
    ShowBookmarks = 10,
    PreviousTab = 11,
    NextTab = 12,
    AboutPage = 13,
    PrivacyPage = 14,
    CreatorPage = 15,
}

#[cfg(target_os = "macos")]
impl MenuAction {
    fn from_tag(tag: isize) -> Option<Self> {
        match tag {
            1 => Some(Self::Settings),
            2 => Some(Self::NewTab),
            3 => Some(Self::OpenLocation),
            4 => Some(Self::CloseTab),
            5 => Some(Self::Reload),
            6 => Some(Self::Back),
            7 => Some(Self::Forward),
            8 => Some(Self::Home),
            9 => Some(Self::ToggleBookmark),
            10 => Some(Self::ShowBookmarks),
            11 => Some(Self::PreviousTab),
            12 => Some(Self::NextTab),
            13 => Some(Self::AboutPage),
            14 => Some(Self::PrivacyPage),
            15 => Some(Self::CreatorPage),
            _ => None,
        }
    }

    fn tag(self) -> isize {
        self as isize
    }
}

#[derive(Debug, Deserialize)]
#[serde(tag = "kind", rename_all = "kebab-case")]
enum ChromeCommand {
    Navigate { value: String },
    NewTab,
    SwitchTab { id: u64 },
    CloseTab { id: u64 },
    Back,
    Forward,
    Reload,
    Home,
    ToggleBookmark,
    OpenSettings,
    OpenBookmarks,
    DragWindow,
}

#[derive(Debug, Deserialize)]
#[serde(tag = "kind", rename_all = "kebab-case")]
enum ContentCommand {
    PageInfo { url: String, title: String },
    RequestSettings,
    RequestInfoPage,
    PreviewCustomization { preview: PreviewSettings },
    SettingsSave { settings: IncomingSettings },
    RequestBookmarks,
    RequestStartData,
    OpenSettings,
    OpenBookmarks,
    OpenUrl { url: String },
    RemoveBookmark { id: u64 },
}

#[derive(Debug, Deserialize)]
struct IncomingSettings {
    homepage: String,
    search_engine: SearchEngine,
    adblock_enabled: bool,
    appearance: AppearanceSettings,
    start_page: StartPageSettings,
}

impl IncomingSettings {
    fn into_settings(self) -> Settings {
        Settings {
            homepage: self.homepage,
            search_engine: self.search_engine,
            adblock_enabled: self.adblock_enabled,
            appearance: self.appearance,
            start_page: self.start_page,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
struct PreviewSettings {
    appearance: AppearanceSettings,
    start_page: StartPageSettings,
}

impl PreviewSettings {
    fn from_settings(settings: &Settings) -> Self {
        Self {
            appearance: settings.appearance.clone(),
            start_page: settings.start_page.clone(),
        }
    }
}

#[derive(Serialize)]
struct ChromeState<'a> {
    tabs: Vec<TabSummary<'a>>,
    active_tab_id: Option<u64>,
    active_url: String,
    active_title: String,
    active_host: String,
    is_loading: bool,
    tab_count: usize,
    can_go_back: bool,
    can_go_forward: bool,
    is_bookmarked: bool,
    appearance: AppearanceSettings,
}

#[derive(Serialize)]
struct TabSummary<'a> {
    id: u64,
    title: &'a str,
    url: &'a str,
    is_internal: bool,
    is_loading: bool,
    host_label: String,
}

#[derive(Serialize)]
struct StartPageState<'a> {
    bookmarks: &'a [Bookmark],
    settings: StartSettings<'a>,
}

#[derive(Serialize)]
struct StartSettings<'a> {
    homepage: Cow<'a, str>,
    search_engine_label: Cow<'a, str>,
    appearance: AppearanceSettings,
    start_page: StartPageSettings,
}

#[derive(Serialize)]
struct BookmarksPageState<'a> {
    bookmarks: &'a [Bookmark],
    appearance: AppearanceSettings,
}

#[derive(Serialize)]
struct InfoPageState<'a> {
    appearance: AppearanceSettings,
    creator_name: &'a str,
    creator_handle: &'a str,
}

struct App {
    window: Window,
    chrome: WebView,
    proxy: EventLoopProxy<UserEvent>,
    modifiers: ModifiersState,
    tabs: Vec<Tab>,
    active_tab: usize,
    next_tab_id: u64,
    next_bookmark_id: u64,
    settings: Settings,
    preview_settings: Option<PreviewSettings>,
    bookmarks: Vec<Bookmark>,
    adblock: Arc<AdBlocker>,
    adblock_enabled: Arc<Mutex<bool>>,
    #[cfg(target_os = "macos")]
    menu: PlatformMenu,
}

struct Tab {
    id: u64,
    title: String,
    url: String,
    is_loading: bool,
    history: Vec<String>,
    history_index: usize,
    pending_navigation: Option<String>,
    suppress_next_history: Option<String>,
    webview: WebView,
    source_for_blocking: Arc<Mutex<String>>,
}

impl App {
    fn new(
        window: Window,
        chrome: WebView,
        proxy: EventLoopProxy<UserEvent>,
        settings: Settings,
        bookmarks: Vec<Bookmark>,
        adblock: Arc<AdBlocker>,
        adblock_enabled: Arc<Mutex<bool>>,
        #[cfg(target_os = "macos")] menu: PlatformMenu,
    ) -> Self {
        let next_bookmark_id = bookmarks
            .iter()
            .map(|bookmark| bookmark.id)
            .max()
            .unwrap_or(0)
            + 1;

        Self {
            window,
            chrome,
            proxy,
            modifiers: ModifiersState::default(),
            tabs: Vec::new(),
            active_tab: 0,
            next_tab_id: 1,
            next_bookmark_id,
            settings,
            preview_settings: None,
            bookmarks,
            adblock,
            adblock_enabled,
            #[cfg(target_os = "macos")]
            menu,
        }
    }

    fn handle_user_event(&mut self, user_event: UserEvent) -> wry::Result<()> {
        match user_event {
            UserEvent::ChromeIpc(body) => self.handle_chrome_ipc(&body),
            UserEvent::ContentIpc { tab_id, body } => self.handle_content_ipc(tab_id, &body),
            UserEvent::NavigationStarted { tab_id, url } => {
                self.handle_navigation_started(tab_id, url)
            }
            #[cfg(target_os = "macos")]
            UserEvent::MenuAction(action) => self.handle_menu_action(action),
        }
    }

    fn handle_chrome_ipc(&mut self, body: &str) -> wry::Result<()> {
        let Ok(command) = serde_json::from_str::<ChromeCommand>(body) else {
            return Ok(());
        };

        match command {
            ChromeCommand::Navigate { value } => {
                let url = normalize_input(&value, &self.settings);
                self.navigate_active_to(url, true)?;
            }
            ChromeCommand::NewTab => {
                self.open_home_tab()?;
            }
            ChromeCommand::SwitchTab { id } => self.switch_to_tab(id)?,
            ChromeCommand::CloseTab { id } => self.close_tab(id)?,
            ChromeCommand::Back => self.go_back()?,
            ChromeCommand::Forward => self.go_forward()?,
            ChromeCommand::Reload => self.reload_active_tab()?,
            ChromeCommand::Home => self.navigate_active_to(self.settings.homepage.clone(), true)?,
            ChromeCommand::ToggleBookmark => self.toggle_bookmark(),
            ChromeCommand::OpenSettings => self.navigate_to_internal("settings")?,
            ChromeCommand::OpenBookmarks => self.navigate_to_internal("bookmarks")?,
            ChromeCommand::DragWindow => {
                let _ = self.window.drag_window();
            }
        }

        self.sync_chrome();
        Ok(())
    }

    #[cfg(not(target_os = "macos"))]
    fn handle_keyboard_shortcut(&mut self, event: &KeyEvent) -> wry::Result<()> {
        if event.state != ElementState::Pressed
            || event.repeat
            || !primary_shortcut_active(self.modifiers)
        {
            return Ok(());
        }

        match event.key_without_modifiers() {
            Key::Character("l") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.focus_address_bar();
            }
            Key::Character("t") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.open_home_tab()?;
                self.sync_chrome();
            }
            Key::Character("w") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.close_active_tab()?;
                self.sync_chrome();
            }
            Key::Character("r") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.reload_active_tab()?;
                self.sync_chrome();
            }
            Key::Character(",") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.navigate_to_internal("settings")?;
                self.sync_chrome();
            }
            Key::Character("[") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.go_back()?;
            }
            Key::Character("]") if !self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.go_forward()?;
            }
            Key::Character("[") if self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.select_previous_tab();
                self.sync_chrome();
            }
            Key::Character("]") if self.modifiers.shift_key() && !self.modifiers.alt_key() => {
                self.select_next_tab();
                self.sync_chrome();
            }
            _ => {}
        }

        Ok(())
    }

    #[cfg(target_os = "macos")]
    fn handle_keyboard_shortcut(&mut self, _: &KeyEvent) -> wry::Result<()> {
        Ok(())
    }

    #[cfg(target_os = "macos")]
    fn handle_menu_action(&mut self, action: MenuAction) -> wry::Result<()> {
        match action {
            MenuAction::Settings => self.navigate_to_internal("settings")?,
            MenuAction::NewTab => self.open_home_tab()?,
            MenuAction::OpenLocation => self.focus_address_bar(),
            MenuAction::CloseTab => self.close_active_tab()?,
            MenuAction::Reload => self.reload_active_tab()?,
            MenuAction::Back => self.go_back()?,
            MenuAction::Forward => self.go_forward()?,
            MenuAction::Home => self.navigate_active_to(self.settings.homepage.clone(), true)?,
            MenuAction::ToggleBookmark => self.toggle_bookmark(),
            MenuAction::ShowBookmarks => self.navigate_to_internal("bookmarks")?,
            MenuAction::PreviousTab => self.select_previous_tab(),
            MenuAction::NextTab => self.select_next_tab(),
            MenuAction::AboutPage => self.navigate_to_internal("about")?,
            MenuAction::PrivacyPage => self.navigate_to_internal("privacy")?,
            MenuAction::CreatorPage => self.navigate_to_internal("creator")?,
        }

        self.sync_chrome();
        Ok(())
    }

    fn handle_content_ipc(&mut self, tab_id: u64, body: &str) -> wry::Result<()> {
        let Ok(command) = serde_json::from_str::<ContentCommand>(body) else {
            return Ok(());
        };

        match command {
            ContentCommand::PageInfo { url, title } => {
                self.update_page_info(tab_id, url, title);
                self.sync_chrome();
            }
            ContentCommand::RequestSettings => self.send_settings_to_tab(tab_id)?,
            ContentCommand::RequestInfoPage => self.send_info_page_to_tab(tab_id)?,
            ContentCommand::PreviewCustomization { preview } => {
                self.preview_settings = Some(preview);
                self.refresh_layout();
                self.sync_chrome();
                self.sync_previewable_tabs();
            }
            ContentCommand::SettingsSave { settings } => {
                self.apply_settings(settings);
                self.sync_chrome();
                self.sync_all_internal_tabs();
            }
            ContentCommand::RequestBookmarks => self.send_bookmarks_to_tab(tab_id)?,
            ContentCommand::RequestStartData => self.send_start_data_to_tab(tab_id)?,
            ContentCommand::OpenSettings => {
                self.navigate_tab_to(tab_id, internal_url("settings"), true)?;
                self.sync_chrome();
            }
            ContentCommand::OpenBookmarks => {
                self.navigate_tab_to(tab_id, internal_url("bookmarks"), true)?;
                self.sync_chrome();
            }
            ContentCommand::OpenUrl { url } => {
                self.navigate_tab_to(tab_id, normalize_input(&url, &self.settings), true)?;
                self.sync_chrome();
            }
            ContentCommand::RemoveBookmark { id } => {
                self.bookmarks.retain(|bookmark| bookmark.id != id);
                bookmarks::save(&self.bookmarks);
                self.sync_chrome();
                self.sync_bookmark_related_tabs();
            }
        }

        Ok(())
    }

    fn handle_navigation_started(&mut self, tab_id: u64, url: String) -> wry::Result<()> {
        let next_url = normalize_input(&url, &self.settings);

        if let Some(tab) = self.tabs.iter_mut().find(|tab| tab.id == tab_id) {
            tab.url = next_url.clone();
            tab.is_loading = true;
            tab.pending_navigation = Some(next_url.clone());
            if is_internal(&next_url) {
                tab.title = internal_title(&next_url);
            }

            if let Ok(mut source) = tab.source_for_blocking.lock() {
                *source = next_url;
            }
        }

        self.discard_preview_if_settings_closed();
        self.sync_chrome();
        Ok(())
    }

    fn open_tab(&mut self, initial_url: Option<String>, activate: bool) -> wry::Result<u64> {
        let tab_id = self.next_tab_id;
        self.next_tab_id += 1;

        let initial_url = initial_url.unwrap_or_else(|| self.settings.homepage.clone());
        let source_for_blocking = Arc::new(Mutex::new(initial_url.clone()));
        let webview = build_content_webview(
            &self.window,
            &self.proxy,
            tab_id,
            &initial_url,
            self.adblock.clone(),
            self.adblock_enabled.clone(),
            source_for_blocking.clone(),
            self.hidden_bounds(),
        )?;

        let title = if is_internal(&initial_url) {
            internal_title(&initial_url)
        } else {
            initial_url.clone()
        };

        self.tabs.push(Tab {
            id: tab_id,
            title,
            url: initial_url.clone(),
            is_loading: true,
            history: vec![initial_url.clone()],
            history_index: 0,
            pending_navigation: Some(initial_url.clone()),
            suppress_next_history: Some(initial_url),
            webview,
            source_for_blocking,
        });

        if activate {
            self.active_tab = self.tabs.len() - 1;
            self.refresh_layout();
        }

        Ok(tab_id)
    }

    fn switch_to_tab(&mut self, id: u64) -> wry::Result<()> {
        if let Some(index) = self.tabs.iter().position(|tab| tab.id == id) {
            self.active_tab = index;
            self.refresh_layout();
        }
        Ok(())
    }

    fn close_tab(&mut self, id: u64) -> wry::Result<()> {
        if let Some(index) = self.tabs.iter().position(|tab| tab.id == id) {
            self.tabs.remove(index);

            if self.tabs.is_empty() {
                self.open_tab(Some(self.settings.homepage.clone()), true)?;
            } else if self.active_tab >= self.tabs.len() {
                self.active_tab = self.tabs.len() - 1;
            } else if index <= self.active_tab && self.active_tab > 0 {
                self.active_tab -= 1;
            }

            self.refresh_layout();
        }
        self.discard_preview_if_settings_closed();
        Ok(())
    }

    fn open_home_tab(&mut self) -> wry::Result<()> {
        self.open_tab(Some(self.settings.homepage.clone()), true)?;
        Ok(())
    }

    fn close_active_tab(&mut self) -> wry::Result<()> {
        if let Some(tab_id) = self.active_tab().map(|tab| tab.id) {
            self.close_tab(tab_id)?;
        }
        Ok(())
    }

    fn reload_active_tab(&mut self) -> wry::Result<()> {
        if let Some((tab_id, url)) = self.active_tab().map(|tab| (tab.id, tab.url.clone())) {
            self.handle_navigation_started(tab_id, url)?;
            if let Some(tab) = self.active_tab_mut() {
                tab.webview.reload()?;
            }
        }
        Ok(())
    }

    fn navigate_to_internal(&mut self, route: &str) -> wry::Result<()> {
        self.navigate_active_to(internal_url(route), true)
    }

    fn navigate_active_to(&mut self, url: String, push_history: bool) -> wry::Result<()> {
        if let Some(tab_id) = self.active_tab().map(|tab| tab.id) {
            self.navigate_tab_to(tab_id, url, push_history)?;
        }
        Ok(())
    }

    fn navigate_tab_to(&mut self, tab_id: u64, url: String, push_history: bool) -> wry::Result<()> {
        if let Some(tab) = self.tabs.iter_mut().find(|tab| tab.id == tab_id) {
            let url = normalize_input(&url, &self.settings);

            if push_history {
                if tab.history.get(tab.history_index).map(String::as_str) != Some(url.as_str()) {
                    tab.history.truncate(tab.history_index + 1);
                    tab.history.push(url.clone());
                    tab.history_index = tab.history.len() - 1;
                }
            }

            tab.is_loading = true;
            tab.pending_navigation = Some(url.clone());
            tab.suppress_next_history = Some(url.clone());
            tab.url = url.clone();
            if is_internal(&url) {
                tab.title = internal_title(&url);
            }

            if let Ok(mut source) = tab.source_for_blocking.lock() {
                *source = url.clone();
            }

            tab.webview.load_url(&url)?;
        }

        if let Some(index) = self.tabs.iter().position(|tab| tab.id == tab_id) {
            self.active_tab = index;
            self.refresh_layout();
        }

        self.discard_preview_if_settings_closed();

        Ok(())
    }

    fn go_back(&mut self) -> wry::Result<()> {
        if let Some(tab) = self.active_tab_mut() {
            if tab.history_index > 0 {
                tab.history_index -= 1;
                let target = tab.history[tab.history_index].clone();
                tab.is_loading = true;
                tab.pending_navigation = Some(target.clone());
                tab.suppress_next_history = Some(target.clone());
                tab.url = target.clone();
                if let Ok(mut source) = tab.source_for_blocking.lock() {
                    *source = target.clone();
                }
                tab.webview.load_url(&target)?;
            }
        }
        self.discard_preview_if_settings_closed();
        self.sync_chrome();
        Ok(())
    }

    fn go_forward(&mut self) -> wry::Result<()> {
        if let Some(tab) = self.active_tab_mut() {
            if tab.history_index + 1 < tab.history.len() {
                tab.history_index += 1;
                let target = tab.history[tab.history_index].clone();
                tab.is_loading = true;
                tab.pending_navigation = Some(target.clone());
                tab.suppress_next_history = Some(target.clone());
                tab.url = target.clone();
                if let Ok(mut source) = tab.source_for_blocking.lock() {
                    *source = target.clone();
                }
                tab.webview.load_url(&target)?;
            }
        }
        self.discard_preview_if_settings_closed();
        self.sync_chrome();
        Ok(())
    }

    fn update_page_info(&mut self, tab_id: u64, url: String, title: String) {
        if let Some(tab) = self.tabs.iter_mut().find(|tab| tab.id == tab_id) {
            if let Ok(mut source) = tab.source_for_blocking.lock() {
                *source = url.clone();
            }

            tab.url = url.clone();
            tab.is_loading = false;
            tab.title = if title.trim().is_empty() {
                if is_internal(&url) {
                    internal_title(&url)
                } else {
                    url.clone()
                }
            } else {
                title
            };

            let pending_navigation = tab.pending_navigation.take();
            let should_skip_push = tab.suppress_next_history.as_deref() == Some(url.as_str());
            if should_skip_push {
                tab.suppress_next_history = None;
            } else if should_replace_pending_history(
                tab.history.get(tab.history_index).map(String::as_str),
                pending_navigation.as_deref(),
                &url,
            ) {
                if let Some(current) = tab.history.get_mut(tab.history_index) {
                    *current = url.clone();
                }
                tab.suppress_next_history = None;
            } else if tab.history.get(tab.history_index).map(String::as_str) != Some(url.as_str()) {
                tab.history.truncate(tab.history_index + 1);
                tab.history.push(url);
                tab.history_index = tab.history.len() - 1;
            } else {
                tab.suppress_next_history = None;
            }
        }

        self.discard_preview_if_settings_closed();
    }

    fn toggle_bookmark(&mut self) {
        let Some(tab) = self.active_tab() else {
            return;
        };

        if let Some(index) = self
            .bookmarks
            .iter()
            .position(|bookmark| bookmark.url == tab.url)
        {
            self.bookmarks.remove(index);
        } else {
            let title = if tab.title.trim().is_empty() {
                tab.url.clone()
            } else {
                tab.title.clone()
            };
            self.bookmarks
                .push(Bookmark::new(self.next_bookmark_id, title, tab.url.clone()));
            self.next_bookmark_id += 1;
        }

        bookmarks::save(&self.bookmarks);
        self.sync_chrome();
        self.sync_bookmark_related_tabs();
    }

    fn apply_settings(&mut self, incoming: IncomingSettings) {
        let mut next_settings = incoming.into_settings();
        next_settings.homepage = if next_settings.homepage.trim().is_empty() {
            internal_url("start")
        } else {
            normalize_input(&next_settings.homepage, &next_settings)
        };

        self.settings = next_settings;
        self.preview_settings = None;
        if let Ok(mut enabled) = self.adblock_enabled.lock() {
            *enabled = self.settings.adblock_enabled;
        }
        self.settings.save();
        self.refresh_layout();
    }

    fn focus_address_bar(&self) {
        let _ = self.chrome.evaluate_script(
            "window.Browsify && window.Browsify.focusAddressBar && window.Browsify.focusAddressBar();",
        );
    }

    fn refresh_layout(&self) {
        let _ = self.chrome.set_bounds(self.chrome_bounds());
        for (index, tab) in self.tabs.iter().enumerate() {
            let bounds = if index == self.active_tab {
                self.content_bounds()
            } else {
                self.hidden_bounds()
            };
            let _ = tab.webview.set_bounds(bounds);
        }
    }

    fn sync_chrome(&self) {
        let effective_settings = self.effective_settings();
        let active_tab = self.active_tab();
        let is_bookmarked = active_tab
            .map(|tab| {
                self.bookmarks
                    .iter()
                    .any(|bookmark| bookmark.url == tab.url)
            })
            .unwrap_or(false);
        let can_go_back = active_tab.map(|tab| tab.history_index > 0).unwrap_or(false);
        let can_go_forward = active_tab
            .map(|tab| tab.history_index + 1 < tab.history.len())
            .unwrap_or(false);
        let state = ChromeState {
            tabs: self
                .tabs
                .iter()
                .map(|tab| TabSummary {
                    id: tab.id,
                    title: &tab.title,
                    url: &tab.url,
                    is_internal: is_internal(&tab.url),
                    is_loading: tab.is_loading,
                    host_label: url_host_label(&tab.url),
                })
                .collect(),
            active_tab_id: active_tab.map(|tab| tab.id),
            active_url: active_tab.map(|tab| tab.url.clone()).unwrap_or_default(),
            active_title: active_tab
                .map(|tab| tab.title.clone())
                .unwrap_or_else(|| "New Tab".to_string()),
            active_host: active_tab
                .map(|tab| url_host_label(&tab.url))
                .unwrap_or_else(|| "No page loaded".to_string()),
            is_loading: active_tab.map(|tab| tab.is_loading).unwrap_or(false),
            tab_count: self.tabs.len(),
            can_go_back,
            can_go_forward,
            is_bookmarked,
            appearance: effective_settings.appearance,
        };

        if let Ok(serialized) = serde_json::to_string(&state) {
            let script = format!("window.Browsify && window.Browsify.render({serialized});");
            let _ = self.chrome.evaluate_script(&script);
        }

        #[cfg(target_os = "macos")]
        self.menu.sync(PlatformMenuState {
            can_go_back,
            can_go_forward,
            can_close_tab: active_tab.is_some(),
            is_bookmarked,
        });
    }

    fn send_settings_to_tab(&self, tab_id: u64) -> wry::Result<()> {
        let Some(tab) = self.tabs.iter().find(|tab| tab.id == tab_id) else {
            return Ok(());
        };
        let settings = self.effective_settings();

        let script = format!(
            "window.BrowsifySettings && window.BrowsifySettings.populate({});",
            serde_json::to_string(&settings).unwrap_or_else(|_| "{}".to_string())
        );
        tab.webview.evaluate_script(&script)
    }

    fn send_settings_preview_to_tab(&self, tab_id: u64) -> wry::Result<()> {
        let Some(tab) = self.tabs.iter().find(|tab| tab.id == tab_id) else {
            return Ok(());
        };
        let preview = self.effective_preview();

        let script = format!(
            "window.BrowsifySettings && window.BrowsifySettings.applyPreview({});",
            serde_json::to_string(&preview).unwrap_or_else(|_| "{}".to_string())
        );
        tab.webview.evaluate_script(&script)
    }

    fn send_bookmarks_to_tab(&self, tab_id: u64) -> wry::Result<()> {
        let Some(tab) = self.tabs.iter().find(|tab| tab.id == tab_id) else {
            return Ok(());
        };
        let effective_settings = self.effective_settings();
        let state = BookmarksPageState {
            bookmarks: &self.bookmarks,
            appearance: effective_settings.appearance,
        };

        let script = format!(
            "window.BrowsifyBookmarks && window.BrowsifyBookmarks.populate({});",
            serde_json::to_string(&state).unwrap_or_else(|_| "{}".to_string())
        );
        tab.webview.evaluate_script(&script)
    }

    fn send_info_page_to_tab(&self, tab_id: u64) -> wry::Result<()> {
        let Some(tab) = self.tabs.iter().find(|tab| tab.id == tab_id) else {
            return Ok(());
        };
        let effective_settings = self.effective_settings();
        let state = InfoPageState {
            appearance: effective_settings.appearance,
            creator_name: CREATOR_NAME,
            creator_handle: CREATOR_HANDLE,
        };

        let script = format!(
            "window.BrowsifyInfo && window.BrowsifyInfo.populate({});",
            serde_json::to_string(&state).unwrap_or_else(|_| "{}".to_string())
        );
        tab.webview.evaluate_script(&script)
    }

    fn send_start_data_to_tab(&self, tab_id: u64) -> wry::Result<()> {
        let Some(tab) = self.tabs.iter().find(|tab| tab.id == tab_id) else {
            return Ok(());
        };
        let effective_settings = self.effective_settings();

        let state = StartPageState {
            bookmarks: &self.bookmarks,
            settings: StartSettings {
                homepage: Cow::Owned(self.settings.homepage.clone()),
                search_engine_label: Cow::Borrowed(self.settings.search_engine.as_label()),
                appearance: effective_settings.appearance,
                start_page: effective_settings.start_page,
            },
        };

        let script = format!(
            "window.BrowsifyStart && window.BrowsifyStart.populate({});",
            serde_json::to_string(&state).unwrap_or_else(|_| "{}".to_string())
        );
        tab.webview.evaluate_script(&script)
    }

    fn sync_all_internal_tabs(&self) {
        for tab in &self.tabs {
            match internal_page_kind(&tab.url) {
                Some(InternalPageKind::Settings) => {
                    let _ = self.send_settings_to_tab(tab.id);
                }
                Some(InternalPageKind::Bookmarks) => {
                    let _ = self.send_bookmarks_to_tab(tab.id);
                }
                Some(InternalPageKind::Start) => {
                    let _ = self.send_start_data_to_tab(tab.id);
                }
                Some(InternalPageKind::About)
                | Some(InternalPageKind::Privacy)
                | Some(InternalPageKind::Creator) => {
                    let _ = self.send_info_page_to_tab(tab.id);
                }
                _ => {}
            }
        }
    }

    fn sync_previewable_tabs(&self) {
        for tab in &self.tabs {
            match internal_page_kind(&tab.url) {
                Some(InternalPageKind::Settings) => {
                    let _ = self.send_settings_preview_to_tab(tab.id);
                }
                Some(InternalPageKind::Bookmarks) => {
                    let _ = self.send_bookmarks_to_tab(tab.id);
                }
                Some(InternalPageKind::Start) => {
                    let _ = self.send_start_data_to_tab(tab.id);
                }
                Some(InternalPageKind::About)
                | Some(InternalPageKind::Privacy)
                | Some(InternalPageKind::Creator) => {
                    let _ = self.send_info_page_to_tab(tab.id);
                }
                _ => {}
            }
        }
    }

    fn sync_bookmark_related_tabs(&self) {
        for tab in &self.tabs {
            match internal_page_kind(&tab.url) {
                Some(InternalPageKind::Bookmarks) => {
                    let _ = self.send_bookmarks_to_tab(tab.id);
                }
                Some(InternalPageKind::Start) => {
                    let _ = self.send_start_data_to_tab(tab.id);
                }
                _ => {}
            }
        }
    }

    fn effective_settings(&self) -> Settings {
        let mut settings = self.settings.clone();
        if let Some(preview) = &self.preview_settings {
            settings.appearance = preview.appearance.clone();
            settings.start_page = preview.start_page.clone();
        }
        settings
    }

    fn effective_preview(&self) -> PreviewSettings {
        self.preview_settings
            .clone()
            .unwrap_or_else(|| PreviewSettings::from_settings(&self.settings))
    }

    fn discard_preview_if_settings_closed(&mut self) {
        if self.preview_settings.is_some() && !self.has_settings_tab() {
            self.preview_settings = None;
            self.refresh_layout();
            self.sync_chrome();
            self.sync_previewable_tabs();
        }
    }

    fn has_settings_tab(&self) -> bool {
        self.tabs
            .iter()
            .any(|tab| internal_page_kind(&tab.url) == Some(InternalPageKind::Settings))
    }

    fn persist(&self) {
        self.settings.save();
        bookmarks::save(&self.bookmarks);
    }

    fn active_tab(&self) -> Option<&Tab> {
        self.tabs.get(self.active_tab)
    }

    fn active_tab_mut(&mut self) -> Option<&mut Tab> {
        self.tabs.get_mut(self.active_tab)
    }

    fn select_previous_tab(&mut self) {
        if self.tabs.is_empty() {
            return;
        }
        self.active_tab = if self.active_tab == 0 {
            self.tabs.len() - 1
        } else {
            self.active_tab - 1
        };
        self.refresh_layout();
    }

    fn select_next_tab(&mut self) {
        if self.tabs.is_empty() {
            return;
        }
        self.active_tab = (self.active_tab + 1) % self.tabs.len();
        self.refresh_layout();
    }

    fn chrome_height(&self) -> u32 {
        chrome_height_for_density(self.effective_settings().appearance.chrome_density)
    }

    fn chrome_bounds(&self) -> Rect {
        let size = self
            .window
            .inner_size()
            .to_logical::<u32>(self.window.scale_factor());
        Rect {
            position: LogicalPosition::new(0, 0).into(),
            size: LogicalSize::new(size.width, self.chrome_height()).into(),
        }
    }

    fn content_bounds(&self) -> Rect {
        let size = self
            .window
            .inner_size()
            .to_logical::<u32>(self.window.scale_factor());
        let chrome_height = self.chrome_height();
        Rect {
            position: LogicalPosition::new(0, chrome_height).into(),
            size: LogicalSize::new(size.width, size.height.saturating_sub(chrome_height)).into(),
        }
    }

    fn hidden_bounds(&self) -> Rect {
        Rect {
            position: LogicalPosition::new(-20_000, self.chrome_height() as i32).into(),
            size: LogicalSize::new(1, 1).into(),
        }
    }
}

fn build_chrome(window: &Window, proxy: EventLoopProxy<UserEvent>) -> wry::Result<WebView> {
    WebViewBuilder::new()
        .with_bounds(Rect {
            position: LogicalPosition::new(0, 0).into(),
            size: LogicalSize::new(100, CHROME_HEIGHT_COZY).into(),
        })
        .with_custom_protocol(APP_SCHEME.into(), protocol_handler)
        .with_url(internal_url("chrome"))
        .with_ipc_handler(move |request: Request<String>| {
            let _ = proxy.send_event(UserEvent::ChromeIpc(request.body().to_string()));
        })
        .with_accept_first_mouse(true)
        .build_as_child(window)
}

fn build_content_webview(
    window: &Window,
    proxy: &EventLoopProxy<UserEvent>,
    tab_id: u64,
    initial_url: &str,
    adblock: Arc<AdBlocker>,
    adblock_enabled: Arc<Mutex<bool>>,
    source_for_blocking: Arc<Mutex<String>>,
    bounds: Rect,
) -> wry::Result<WebView> {
    let page_ipc_proxy = proxy.clone();
    let page_nav_proxy = proxy.clone();
    let page_nav_source = source_for_blocking.clone();
    let page_adblock = adblock.clone();
    let page_adblock_enabled = adblock_enabled.clone();

    WebViewBuilder::new()
        .with_bounds(bounds)
        .with_custom_protocol(APP_SCHEME.into(), protocol_handler)
        .with_url(initial_url)
        .with_initialization_script(content_init_script(&adblock.blocked_hosts_json()))
        .with_navigation_handler(move |target_url| {
            let target_url = target_url.to_string();
            let enabled = page_adblock_enabled
                .lock()
                .map(|value| *value)
                .unwrap_or(true);
            let allowed = if !enabled {
                true
            } else {
                let source_url = page_nav_source
                    .lock()
                    .map(|value| value.clone())
                    .unwrap_or_else(|_| String::new());

                !page_adblock.should_block(&target_url, &source_url)
            };

            if allowed {
                let _ = page_nav_proxy.send_event(UserEvent::NavigationStarted {
                    tab_id,
                    url: target_url,
                });
            }

            allowed
        })
        .with_ipc_handler(move |request: Request<String>| {
            let _ = page_ipc_proxy.send_event(UserEvent::ContentIpc {
                tab_id,
                body: request.body().to_string(),
            });
        })
        .build_as_child(window)
}

fn protocol_handler(
    _: wry::WebViewId<'_>,
    request: Request<Vec<u8>>,
) -> Response<Cow<'static, [u8]>> {
    let path = request.uri().path();
    let (mime, content) = match path {
        "/chrome" => ("text/html", CHROME_HTML.as_bytes().to_vec()),
        "/theme.css" => ("text/css", THEME_CSS.as_bytes().to_vec()),
        "/chrome.css" => ("text/css", CHROME_CSS.as_bytes().to_vec()),
        "/chrome.js" => ("text/javascript", CHROME_JS.as_bytes().to_vec()),
        "/internal.css" => ("text/css", INTERNAL_CSS.as_bytes().to_vec()),
        "/internal.js" => ("text/javascript", INTERNAL_JS.as_bytes().to_vec()),
        "/settings" => ("text/html", SETTINGS_HTML.as_bytes().to_vec()),
        "/bookmarks" => ("text/html", BOOKMARKS_HTML.as_bytes().to_vec()),
        "/about" | "/privacy" | "/creator" => ("text/html", INFO_HTML.as_bytes().to_vec()),
        "/start" | "/" => ("text/html", START_HTML.as_bytes().to_vec()),
        _ => ("text/plain", format!("Not found: {path}").into_bytes()),
    };

    Response::builder()
        .header(CONTENT_TYPE, mime)
        .body(Cow::Owned(content))
        .expect("failed to build protocol response")
}

fn content_init_script(blocked_hosts_json: &str) -> String {
    format!(
        r#"
const BROWSIFY_BLOCKED_HOSTS = new Set({blocked_hosts_json});
(function() {{
  const normalizeHost = (value) => String(value || '').replace(/^www\./, '');
  const hostOf = (value, base) => {{
    try {{
      return normalizeHost(new URL(value, base || window.location.href).hostname);
    }} catch (_) {{
      return '';
    }}
  }};
  const isBlocked = (value) => {{
    const host = hostOf(value);
    if (!host) return false;
    for (const blocked of BROWSIFY_BLOCKED_HOSTS) {{
      if (host === blocked || host.endsWith('.' + blocked)) {{
        return true;
      }}
    }}
    return false;
  }};

  const report = () => {{
    try {{
      window.ipc.postMessage(JSON.stringify({{
        kind: 'page-info',
        url: window.location.href,
        title: document.title || window.location.href,
      }}));
    }} catch (_) {{}}
  }};

  const wrapHistoryMethod = (name) => {{
    const original = window.history && window.history[name];
    if (!original) return;
    window.history[name] = function(...args) {{
      const result = original.apply(this, args);
      queueMicrotask(report);
      return result;
    }};
  }};

  const originalFetch = window.fetch;
  if (originalFetch) {{
    window.fetch = function(input, init) {{
      const target = typeof input === 'string' ? input : (input && input.url) || '';
      if (isBlocked(target)) {{
        return Promise.reject(new Error('Blocked by Browsify ad blocker'));
      }}
      return originalFetch.call(this, input, init);
    }};
  }}

  const originalOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function(method, url, ...rest) {{
    if (isBlocked(url)) {{
      throw new Error('Blocked by Browsify ad blocker');
    }}
    return originalOpen.call(this, method, url, ...rest);
  }};

  const inspectNode = (node) => {{
    if (!node || !node.tagName) return;
    const target = node.src || node.href || (node.getAttribute && (node.getAttribute('src') || node.getAttribute('href')));
    if (target && isBlocked(target)) {{
      node.remove();
    }}
  }};

  wrapHistoryMethod('pushState');
  wrapHistoryMethod('replaceState');

  new MutationObserver((mutations) => {{
    mutations.forEach((mutation) => mutation.addedNodes.forEach(inspectNode));
  }}).observe(document.documentElement, {{ childList: true, subtree: true }});

  document.addEventListener('readystatechange', report);
  document.addEventListener('DOMContentLoaded', report);
  window.addEventListener('load', report);
  window.addEventListener('hashchange', report);
  window.addEventListener('popstate', report);
  setInterval(report, 1200);
  report();
}})();
"#
    )
}

fn normalize_input(input: &str, settings: &Settings) -> String {
    let trimmed = input.trim();
    if trimmed.is_empty() {
        return settings.homepage.clone();
    }

    if trimmed.starts_with(&format!("{APP_SCHEME}://")) {
        return trimmed.to_string();
    }

    if Url::parse(trimmed).is_ok() {
        return trimmed.to_string();
    }

    if looks_like_host(trimmed) {
        return format!("https://{trimmed}");
    }

    settings.search_engine.search_url(trimmed)
}

fn looks_like_host(value: &str) -> bool {
    value.contains('.') && !value.contains(' ') && !value.starts_with("about:")
}

fn chrome_height_for_density(density: ChromeDensity) -> u32 {
    match density {
        ChromeDensity::Compact => CHROME_HEIGHT_COMPACT,
        ChromeDensity::Cozy => CHROME_HEIGHT_COZY,
    }
}

fn should_replace_pending_history(
    current_entry: Option<&str>,
    pending_navigation: Option<&str>,
    next_url: &str,
) -> bool {
    matches!(
        pending_navigation,
        Some(pending_url) if pending_url != next_url && current_entry == Some(pending_url)
    )
}

fn url_host_label(url: &str) -> String {
    if is_internal(url) {
        return internal_title(url);
    }

    Url::parse(url)
        .ok()
        .and_then(|parsed| {
            parsed
                .host_str()
                .map(|host| host.trim_start_matches("www.").to_string())
        })
        .filter(|host| !host.is_empty())
        .unwrap_or_else(|| url.to_string())
}

#[cfg(not(target_os = "macos"))]
fn primary_shortcut_active(modifiers: ModifiersState) -> bool {
    modifiers.control_key()
}

fn internal_url(path: &str) -> String {
    format!("{APP_SCHEME}://{APP_HOST}/{path}")
}

fn is_internal(url: &str) -> bool {
    url.starts_with(&format!("{APP_SCHEME}://"))
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum InternalPageKind {
    Settings,
    Bookmarks,
    Start,
    About,
    Privacy,
    Creator,
    Chrome,
}

fn internal_page_kind(url: &str) -> Option<InternalPageKind> {
    if !is_internal(url) {
        return None;
    }

    match Url::parse(url)
        .ok()
        .and_then(|parsed| {
            parsed
                .path_segments()
                .and_then(|mut it| it.next().map(str::to_string))
        })
        .as_deref()
    {
        Some("settings") => Some(InternalPageKind::Settings),
        Some("bookmarks") => Some(InternalPageKind::Bookmarks),
        Some("about") => Some(InternalPageKind::About),
        Some("privacy") => Some(InternalPageKind::Privacy),
        Some("creator") => Some(InternalPageKind::Creator),
        Some("chrome") => Some(InternalPageKind::Chrome),
        Some("start") | Some("") | None => Some(InternalPageKind::Start),
        _ => None,
    }
}

fn internal_title(url: &str) -> String {
    match internal_page_kind(url) {
        Some(InternalPageKind::Settings) => "Settings".to_string(),
        Some(InternalPageKind::Bookmarks) => "Bookmarks".to_string(),
        Some(InternalPageKind::About) => "About Browsify".to_string(),
        Some(InternalPageKind::Privacy) => "Privacy".to_string(),
        Some(InternalPageKind::Creator) => "Creator".to_string(),
        Some(InternalPageKind::Chrome) => "Browsify".to_string(),
        _ => "Start Page".to_string(),
    }
}

#[cfg(target_os = "macos")]
struct PlatformMenuState {
    can_go_back: bool,
    can_go_forward: bool,
    can_close_tab: bool,
    is_bookmarked: bool,
}

#[cfg(target_os = "macos")]
impl Default for PlatformMenuState {
    fn default() -> Self {
        Self {
            can_go_back: false,
            can_go_forward: false,
            can_close_tab: false,
            is_bookmarked: false,
        }
    }
}

#[cfg(target_os = "macos")]
pub struct PlatformMenuTargetIvars {
    proxy: EventLoopProxy<UserEvent>,
}

#[cfg(target_os = "macos")]
mod menu_target {
    use super::{MenuAction, PlatformMenuTargetIvars, UserEvent};
    use objc2::{define_class, msg_send, runtime::NSObject, DefinedClass, MainThreadOnly};
    use objc2_app_kit::NSMenuItem;
    use objc2_foundation::{MainThreadMarker, NSObjectProtocol};

    define_class!(
        #[unsafe(super = NSObject)]
        #[thread_kind = MainThreadOnly]
        #[ivars = PlatformMenuTargetIvars]
        pub struct PlatformMenuTarget;

        unsafe impl NSObjectProtocol for PlatformMenuTarget {}

        impl PlatformMenuTarget {
            #[unsafe(method(handleMenuAction:))]
            fn handle_menu_action(&self, sender: &NSMenuItem) {
                if let Some(action) = MenuAction::from_tag(sender.tag()) {
                    let _ = self.ivars().proxy.send_event(UserEvent::MenuAction(action));
                }
            }
        }
    );

    impl PlatformMenuTarget {
        pub fn new(
            proxy: tao::event_loop::EventLoopProxy<UserEvent>,
            mtm: MainThreadMarker,
        ) -> objc2::rc::Retained<Self> {
            let this = Self::alloc(mtm).set_ivars(PlatformMenuTargetIvars { proxy });
            unsafe { msg_send![super(this), init] }
        }
    }
}

#[cfg(target_os = "macos")]
use menu_target::PlatformMenuTarget;

#[cfg(target_os = "macos")]
struct PlatformMenu {
    _target: objc2::rc::Retained<PlatformMenuTarget>,
    back_item: objc2::rc::Retained<objc2_app_kit::NSMenuItem>,
    forward_item: objc2::rc::Retained<objc2_app_kit::NSMenuItem>,
    close_tab_item: objc2::rc::Retained<objc2_app_kit::NSMenuItem>,
    bookmark_toggle_item: objc2::rc::Retained<objc2_app_kit::NSMenuItem>,
}

#[cfg(target_os = "macos")]
impl PlatformMenu {
    fn sync(&self, state: PlatformMenuState) {
        use objc2_foundation::NSString;

        self.back_item.setEnabled(state.can_go_back);
        self.forward_item.setEnabled(state.can_go_forward);
        self.close_tab_item.setEnabled(state.can_close_tab);
        self.bookmark_toggle_item.setEnabled(state.can_close_tab);

        let bookmark_title = if state.is_bookmarked {
            "Remove Current Page"
        } else {
            "Add Current Page"
        };
        let bookmark_title = NSString::from_str(bookmark_title);
        self.bookmark_toggle_item.setTitle(&bookmark_title);
    }
}

#[cfg(target_os = "macos")]
fn install_platform_shortcut_menu(proxy: EventLoopProxy<UserEvent>) -> PlatformMenu {
    use objc2::{rc::Retained, sel, MainThreadOnly};
    use objc2_app_kit::{NSApplication, NSEventModifierFlags, NSMenu, NSMenuItem};
    use objc2_foundation::{ns_string, MainThreadMarker, NSString};

    fn submenu_item(
        mtm: MainThreadMarker,
        title: &objc2_foundation::NSString,
    ) -> Retained<NSMenuItem> {
        unsafe {
            NSMenuItem::initWithTitle_action_keyEquivalent(
                NSMenuItem::alloc(mtm),
                title,
                None,
                ns_string!(""),
            )
        }
    }

    fn selector_item(
        mtm: MainThreadMarker,
        title: &objc2_foundation::NSString,
        action: objc2::runtime::Sel,
        key: &objc2_foundation::NSString,
        modifiers: NSEventModifierFlags,
    ) -> Retained<NSMenuItem> {
        let item = unsafe {
            NSMenuItem::initWithTitle_action_keyEquivalent(
                NSMenuItem::alloc(mtm),
                title,
                Some(action),
                key,
            )
        };
        item.setKeyEquivalentModifierMask(modifiers);
        item
    }

    fn custom_item(
        mtm: MainThreadMarker,
        title: &objc2_foundation::NSString,
        action: MenuAction,
        key: &objc2_foundation::NSString,
        modifiers: NSEventModifierFlags,
        target: &PlatformMenuTarget,
    ) -> Retained<NSMenuItem> {
        let item = selector_item(mtm, title, sel!(handleMenuAction:), key, modifiers);
        item.setTag(action.tag());
        unsafe {
            item.setTarget(Some(target));
        }
        item
    }

    let mtm = MainThreadMarker::new().expect("main thread marker unavailable");
    let app = NSApplication::sharedApplication(mtm);
    let target = PlatformMenuTarget::new(proxy, mtm);
    let main_menu = NSMenu::new(mtm);

    let app_menu_item = submenu_item(mtm, ns_string!("Browsify"));
    let app_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("Browsify"));
    app_menu.addItem(&selector_item(
        mtm,
        ns_string!("About Browsify"),
        sel!(orderFrontStandardAboutPanel:),
        ns_string!(""),
        NSEventModifierFlags::empty(),
    ));
    app_menu.addItem(&NSMenuItem::separatorItem(mtm));
    app_menu.addItem(&custom_item(
        mtm,
        &NSString::from_str("Settings..."),
        MenuAction::Settings,
        ns_string!(","),
        NSEventModifierFlags::Command,
        &target,
    ));
    app_menu.addItem(&NSMenuItem::separatorItem(mtm));
    app_menu.addItem(&selector_item(
        mtm,
        ns_string!("Hide Browsify"),
        sel!(hide:),
        ns_string!("h"),
        NSEventModifierFlags::Command,
    ));
    app_menu.addItem(&selector_item(
        mtm,
        ns_string!("Hide Others"),
        sel!(hideOtherApplications:),
        ns_string!("h"),
        NSEventModifierFlags::Command | NSEventModifierFlags::Option,
    ));
    app_menu.addItem(&selector_item(
        mtm,
        ns_string!("Show All"),
        sel!(unhideAllApplications:),
        ns_string!(""),
        NSEventModifierFlags::empty(),
    ));
    app_menu.addItem(&NSMenuItem::separatorItem(mtm));
    app_menu.addItem(&selector_item(
        mtm,
        ns_string!("Quit Browsify"),
        sel!(terminate:),
        ns_string!("q"),
        NSEventModifierFlags::Command,
    ));
    app_menu_item.setSubmenu(Some(&app_menu));
    main_menu.addItem(&app_menu_item);

    let file_menu_item = submenu_item(mtm, ns_string!("File"));
    let file_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("File"));
    file_menu.addItem(&custom_item(
        mtm,
        ns_string!("New Tab"),
        MenuAction::NewTab,
        ns_string!("t"),
        NSEventModifierFlags::Command,
        &target,
    ));
    file_menu.addItem(&custom_item(
        mtm,
        ns_string!("Open Location"),
        MenuAction::OpenLocation,
        ns_string!("l"),
        NSEventModifierFlags::Command,
        &target,
    ));
    let close_tab_item = custom_item(
        mtm,
        ns_string!("Close Tab"),
        MenuAction::CloseTab,
        ns_string!("w"),
        NSEventModifierFlags::Command,
        &target,
    );
    file_menu.addItem(&close_tab_item);
    file_menu_item.setSubmenu(Some(&file_menu));
    main_menu.addItem(&file_menu_item);

    let edit_menu_item = submenu_item(mtm, ns_string!("Edit"));
    let edit_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("Edit"));
    edit_menu.addItem(&selector_item(
        mtm,
        ns_string!("Undo"),
        sel!(undo:),
        ns_string!("z"),
        NSEventModifierFlags::Command,
    ));
    edit_menu.addItem(&selector_item(
        mtm,
        ns_string!("Redo"),
        sel!(redo:),
        ns_string!("z"),
        NSEventModifierFlags::Command | NSEventModifierFlags::Shift,
    ));
    edit_menu.addItem(&NSMenuItem::separatorItem(mtm));
    edit_menu.addItem(&selector_item(
        mtm,
        ns_string!("Cut"),
        sel!(cut:),
        ns_string!("x"),
        NSEventModifierFlags::Command,
    ));
    edit_menu.addItem(&selector_item(
        mtm,
        ns_string!("Copy"),
        sel!(copy:),
        ns_string!("c"),
        NSEventModifierFlags::Command,
    ));
    edit_menu.addItem(&selector_item(
        mtm,
        ns_string!("Paste"),
        sel!(paste:),
        ns_string!("v"),
        NSEventModifierFlags::Command,
    ));
    edit_menu.addItem(&selector_item(
        mtm,
        ns_string!("Select All"),
        sel!(selectAll:),
        ns_string!("a"),
        NSEventModifierFlags::Command,
    ));
    edit_menu_item.setSubmenu(Some(&edit_menu));
    main_menu.addItem(&edit_menu_item);

    let view_menu_item = submenu_item(mtm, ns_string!("View"));
    let view_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("View"));
    view_menu.addItem(&custom_item(
        mtm,
        ns_string!("Reload"),
        MenuAction::Reload,
        ns_string!("r"),
        NSEventModifierFlags::Command,
        &target,
    ));
    view_menu.addItem(&selector_item(
        mtm,
        ns_string!("Enter Full Screen"),
        sel!(toggleFullScreen:),
        ns_string!("f"),
        NSEventModifierFlags::Command | NSEventModifierFlags::Control,
    ));
    view_menu_item.setSubmenu(Some(&view_menu));
    main_menu.addItem(&view_menu_item);

    let history_menu_item = submenu_item(mtm, ns_string!("History"));
    let history_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("History"));
    let back_item = custom_item(
        mtm,
        ns_string!("Back"),
        MenuAction::Back,
        ns_string!("["),
        NSEventModifierFlags::Command,
        &target,
    );
    let forward_item = custom_item(
        mtm,
        ns_string!("Forward"),
        MenuAction::Forward,
        ns_string!("]"),
        NSEventModifierFlags::Command,
        &target,
    );
    history_menu.addItem(&back_item);
    history_menu.addItem(&forward_item);
    history_menu.addItem(&custom_item(
        mtm,
        ns_string!("Home"),
        MenuAction::Home,
        ns_string!("h"),
        NSEventModifierFlags::Command | NSEventModifierFlags::Shift,
        &target,
    ));
    history_menu_item.setSubmenu(Some(&history_menu));
    main_menu.addItem(&history_menu_item);

    let bookmarks_menu_item = submenu_item(mtm, ns_string!("Bookmarks"));
    let bookmarks_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("Bookmarks"));
    let bookmark_toggle_item = custom_item(
        mtm,
        ns_string!("Add Current Page"),
        MenuAction::ToggleBookmark,
        ns_string!("d"),
        NSEventModifierFlags::Command,
        &target,
    );
    bookmarks_menu.addItem(&bookmark_toggle_item);
    bookmarks_menu.addItem(&custom_item(
        mtm,
        ns_string!("Show All Bookmarks"),
        MenuAction::ShowBookmarks,
        ns_string!("b"),
        NSEventModifierFlags::Command | NSEventModifierFlags::Option,
        &target,
    ));
    bookmarks_menu_item.setSubmenu(Some(&bookmarks_menu));
    main_menu.addItem(&bookmarks_menu_item);

    let window_menu_item = submenu_item(mtm, ns_string!("Window"));
    let window_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("Window"));
    window_menu.addItem(&selector_item(
        mtm,
        ns_string!("Minimize"),
        sel!(performMiniaturize:),
        ns_string!("m"),
        NSEventModifierFlags::Command,
    ));
    window_menu.addItem(&selector_item(
        mtm,
        ns_string!("Zoom"),
        sel!(performZoom:),
        ns_string!(""),
        NSEventModifierFlags::empty(),
    ));
    window_menu.addItem(&NSMenuItem::separatorItem(mtm));
    window_menu.addItem(&custom_item(
        mtm,
        ns_string!("Previous Tab"),
        MenuAction::PreviousTab,
        ns_string!("["),
        NSEventModifierFlags::Command | NSEventModifierFlags::Shift,
        &target,
    ));
    window_menu.addItem(&custom_item(
        mtm,
        ns_string!("Next Tab"),
        MenuAction::NextTab,
        ns_string!("]"),
        NSEventModifierFlags::Command | NSEventModifierFlags::Shift,
        &target,
    ));
    window_menu.addItem(&NSMenuItem::separatorItem(mtm));
    window_menu.addItem(&selector_item(
        mtm,
        ns_string!("Bring All to Front"),
        sel!(arrangeInFront:),
        ns_string!(""),
        NSEventModifierFlags::empty(),
    ));
    window_menu_item.setSubmenu(Some(&window_menu));
    main_menu.addItem(&window_menu_item);

    let help_menu_item = submenu_item(mtm, ns_string!("Help"));
    let help_menu = NSMenu::initWithTitle(NSMenu::alloc(mtm), ns_string!("Help"));
    help_menu.addItem(&custom_item(
        mtm,
        ns_string!("About Page"),
        MenuAction::AboutPage,
        ns_string!(""),
        NSEventModifierFlags::empty(),
        &target,
    ));
    help_menu.addItem(&custom_item(
        mtm,
        ns_string!("Privacy"),
        MenuAction::PrivacyPage,
        ns_string!(""),
        NSEventModifierFlags::empty(),
        &target,
    ));
    help_menu.addItem(&custom_item(
        mtm,
        ns_string!("Creator"),
        MenuAction::CreatorPage,
        ns_string!(""),
        NSEventModifierFlags::empty(),
        &target,
    ));
    help_menu_item.setSubmenu(Some(&help_menu));
    main_menu.addItem(&help_menu_item);

    app.setMainMenu(Some(&main_menu));
    app.setWindowsMenu(Some(&window_menu));
    app.setHelpMenu(Some(&help_menu));

    let menu = PlatformMenu {
        _target: target,
        back_item,
        forward_item,
        close_tab_item,
        bookmark_toggle_item,
    };
    menu.sync(PlatformMenuState::default());
    menu
}

#[cfg(not(target_os = "macos"))]
fn install_platform_shortcut_menu(_: EventLoopProxy<UserEvent>) {}

#[cfg(test)]
mod tests {
    use super::*;

    fn settings_with(engine: SearchEngine) -> Settings {
        Settings {
            search_engine: engine,
            ..Settings::default()
        }
    }

    #[test]
    fn normalize_input_returns_homepage_for_blank_input() {
        let settings = Settings {
            homepage: "https://start.example".to_string(),
            ..Settings::default()
        };

        assert_eq!(normalize_input("   ", &settings), "https://start.example");
    }

    #[test]
    fn normalize_input_promotes_host_to_https_url() {
        let settings = Settings::default();

        assert_eq!(
            normalize_input("example.com/path", &settings),
            "https://example.com/path"
        );
    }

    #[test]
    fn normalize_input_uses_selected_search_engine_for_queries() {
        let settings = settings_with(SearchEngine::Bing);

        assert_eq!(
            normalize_input("rust browser shell", &settings),
            "https://www.bing.com/search?q=rust+browser+shell"
        );
    }

    #[test]
    fn internal_helpers_resolve_known_routes() {
        let privacy_url = internal_url("privacy");
        let start_url = internal_url("start");

        assert_eq!(
            internal_page_kind(&privacy_url),
            Some(InternalPageKind::Privacy)
        );
        assert_eq!(internal_title(&privacy_url), "Privacy");
        assert_eq!(internal_title(&start_url), "Start Page");
    }

    #[test]
    fn url_host_label_prefers_clean_host_or_internal_title() {
        assert_eq!(
            url_host_label("https://www.example.com/docs"),
            "example.com"
        );
        assert_eq!(url_host_label(&internal_url("bookmarks")), "Bookmarks");
    }

    #[test]
    fn pending_redirect_replaces_requested_history_entry() {
        assert!(should_replace_pending_history(
            Some("https://example.com/login"),
            Some("https://example.com/login"),
            "https://example.com/app"
        ));
        assert!(!should_replace_pending_history(
            Some("https://example.com/old"),
            Some("https://example.com/login"),
            "https://example.com/app"
        ));
    }

    #[test]
    fn chrome_height_tracks_density() {
        assert_eq!(chrome_height_for_density(ChromeDensity::Compact), 116);
        assert_eq!(chrome_height_for_density(ChromeDensity::Cozy), 136);
    }
}
