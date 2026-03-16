const state = {
  tabs: [],
  active_tab_id: null,
  active_url: "",
  active_title: "New Tab",
  active_host: "No page loaded",
  is_loading: false,
  tab_count: 0,
  can_go_back: false,
  can_go_forward: false,
  is_bookmarked: false,
  appearance: {
    theme: "graphite",
    chrome_density: "cozy",
  },
};

const addressBarState = {
  isEditing: false,
};

const send = (kind, payload = {}) => {
  window.ipc.postMessage(JSON.stringify({ kind, ...payload }));
};

function applyAppearance(appearance) {
  document.documentElement.dataset.theme = appearance?.theme || "graphite";
  document.documentElement.dataset.density = appearance?.chrome_density || "cozy";
}

function isInternal(url) {
  return String(url || "").startsWith("browsify://");
}

function formatTabCount(count) {
  if (!count) {
    return "No tabs";
  }
  return count === 1 ? "1 tab" : `${count} tabs`;
}

function activePillState() {
  if (state.is_loading) {
    return { text: "Loading", tone: "loading" };
  }
  if (isInternal(state.active_url)) {
    return { text: "App page", tone: "app" };
  }
  return { text: "Live", tone: "live" };
}

function renderAddressMeta() {
  const pill = activePillState();
  const addressShell = document.getElementById("address-shell");
  const addressInput = document.getElementById("address-input");
  const activeTitle = state.active_title || "New Tab";
  const activeHost = state.active_host || "No page loaded";

  addressShell.classList.toggle("is-editing", addressBarState.isEditing);
  document.getElementById("page-pill").textContent = pill.text;
  document.getElementById("page-pill").dataset.tone = pill.tone;
  document.getElementById("drag-page-title").textContent = activeTitle;
  document.getElementById("titlebar-host").textContent = activeHost;
  document.getElementById("address-title").textContent = activeTitle;
  document.getElementById("tab-count").textContent = formatTabCount(state.tab_count);
  document.getElementById("address-host").textContent = activeHost;
  document.getElementById("strip-count").textContent = String(state.tab_count || 0);

  if (!addressBarState.isEditing) {
    addressInput.value = state.active_url || "";
  }
}

function tabBadge(tab) {
  if (tab.is_loading) {
    return "Loading";
  }
  if (tab.is_internal) {
    return "App";
  }
  return "";
}

function scrollActiveTabIntoView() {
  const active = document.querySelector(".tab.active");
  if (active) {
    active.scrollIntoView({ behavior: "smooth", block: "nearest", inline: "center" });
  }
}

function renderTabs() {
  const tabsHost = document.getElementById("tabs");
  tabsHost.innerHTML = "";

  const fragment = document.createDocumentFragment();

  state.tabs.forEach((tab) => {
    const el = document.createElement("div");
    el.className = `tab ${tab.id === state.active_tab_id ? "active" : ""} ${tab.is_loading ? "tab-loading" : ""}`;
    el.title = tab.title || tab.url || "New Tab";
    el.addEventListener("click", () => send("switch-tab", { id: tab.id }));

    const copy = document.createElement("div");
    copy.className = "tab-copy";

    const titleRow = document.createElement("div");
    titleRow.className = "tab-title-row";

    const title = document.createElement("span");
    title.className = "tab-title";
    title.textContent = tab.title || tab.url || "New Tab";

    const badgeValue = tabBadge(tab);
    if (badgeValue) {
      const badge = document.createElement("span");
      badge.className = "tab-badge";
      badge.textContent = badgeValue;
      titleRow.appendChild(badge);
    }

    titleRow.prepend(title);

    const meta = document.createElement("div");
    meta.className = "tab-meta";

    const host = document.createElement("span");
    host.className = "tab-host";
    host.textContent = tab.host_label || tab.url || "New Tab";

    const stateLabel = document.createElement("span");
    stateLabel.className = "tab-state";
    stateLabel.textContent = tab.is_loading ? "Updating" : (tab.is_internal ? "Built in" : "Ready");

    meta.appendChild(host);
    meta.appendChild(stateLabel);
    copy.appendChild(titleRow);
    copy.appendChild(meta);

    const close = document.createElement("button");
    close.className = "tab-close";
    close.type = "button";
    close.textContent = "x";
    close.title = "Close tab";
    close.addEventListener("click", (event) => {
      event.stopPropagation();
      send("close-tab", { id: tab.id });
    });

    el.appendChild(copy);
    el.appendChild(close);
    fragment.appendChild(el);
  });

  tabsHost.appendChild(fragment);
  requestAnimationFrame(scrollActiveTabIntoView);
}

function bindStaticEvents() {
  const addressInput = document.getElementById("address-input");
  const dragStrip = document.getElementById("drag-strip");

  dragStrip.addEventListener("mousedown", (event) => {
    if (event.button === 0) {
      send("drag-window");
    }
  });

  dragStrip.addEventListener("touchstart", () => {
    send("drag-window");
  }, { passive: true });

  addressInput.addEventListener("focus", () => {
    addressBarState.isEditing = true;
    renderAddressMeta();
  });

  addressInput.addEventListener("blur", () => {
    addressBarState.isEditing = false;
    renderAddressMeta();
  });

  addressInput.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      addressBarState.isEditing = false;
      addressInput.blur();
      renderAddressMeta();
    }
  });

  document.getElementById("address-form").addEventListener("submit", (event) => {
    event.preventDefault();
    addressBarState.isEditing = false;
    send("navigate", { value: addressInput.value });
    renderAddressMeta();
  });

  document.getElementById("back-btn").addEventListener("click", () => send("back"));
  document.getElementById("forward-btn").addEventListener("click", () => send("forward"));
  document.getElementById("reload-btn").addEventListener("click", () => send("reload"));
  document.getElementById("home-btn").addEventListener("click", () => send("home"));
  document.getElementById("new-tab-btn").addEventListener("click", () => send("new-tab"));
  document.getElementById("settings-btn").addEventListener("click", () => send("open-settings"));
  document.getElementById("bookmarks-btn").addEventListener("click", () => send("open-bookmarks"));
  document.getElementById("bookmark-btn").addEventListener("click", () => send("toggle-bookmark"));
}

window.Browsify = {
  focusAddressBar() {
    const addressInput = document.getElementById("address-input");
    addressBarState.isEditing = true;
    addressInput.focus();
    addressInput.select();
    renderAddressMeta();
  },
  render(nextState) {
    Object.assign(state, nextState);
    applyAppearance(state.appearance);
    renderAddressMeta();

    document.getElementById("back-btn").disabled = !state.can_go_back;
    document.getElementById("forward-btn").disabled = !state.can_go_forward;
    document.getElementById("reload-btn").classList.toggle("is-active", state.is_loading);

    const bookmarkButton = document.getElementById("bookmark-btn");
    bookmarkButton.classList.toggle("is-active", state.is_bookmarked);
    bookmarkButton.querySelector(".action-icon").innerHTML = state.is_bookmarked ? "&#9733;" : "&#9734;";
    bookmarkButton.querySelector(".action-label").textContent = state.is_bookmarked ? "Saved" : "Save";

    renderTabs();
  },
};

bindStaticEvents();
