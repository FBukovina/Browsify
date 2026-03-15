const state = {
  tabs: [],
  active_tab_id: null,
  active_url: '',
  active_title: 'New Tab',
  can_go_back: false,
  can_go_forward: false,
  is_bookmarked: false,
  appearance: {
    theme: 'graphite',
    chrome_density: 'cozy',
  },
};

const addressBarState = {
  isEditing: false,
};

const send = (kind, payload = {}) => {
  window.ipc.postMessage(JSON.stringify({ kind, ...payload }));
};

function applyAppearance(appearance) {
  const root = document.documentElement;
  root.dataset.theme = appearance?.theme || 'graphite';
  root.dataset.density = appearance?.chrome_density || 'cozy';
}

function bindStaticEvents() {
  const addressInput = document.getElementById('address-input');

  addressInput.addEventListener('focus', () => {
    addressBarState.isEditing = true;
  });

  addressInput.addEventListener('blur', () => {
    addressBarState.isEditing = false;
    addressInput.value = state.active_url || '';
  });

  document.getElementById('address-form').addEventListener('submit', (event) => {
    event.preventDefault();
    addressBarState.isEditing = false;
    send('navigate', { value: addressInput.value });
  });

  document.getElementById('back-btn').addEventListener('click', () => send('back'));
  document.getElementById('forward-btn').addEventListener('click', () => send('forward'));
  document.getElementById('reload-btn').addEventListener('click', () => send('reload'));
  document.getElementById('home-btn').addEventListener('click', () => send('home'));
  document.getElementById('new-tab-btn').addEventListener('click', () => send('new-tab'));
  document.getElementById('settings-btn').addEventListener('click', () => send('open-settings'));
  document.getElementById('bookmarks-btn').addEventListener('click', () => send('open-bookmarks'));
  document.getElementById('bookmark-btn').addEventListener('click', () => send('toggle-bookmark'));
}

function renderTabs() {
  const tabsHost = document.getElementById('tabs');
  tabsHost.innerHTML = '';

  state.tabs.forEach((tab) => {
    const el = document.createElement('div');
    el.className = `tab ${tab.id === state.active_tab_id ? 'active' : ''}`;
    el.title = tab.title || tab.url || 'New Tab';
    el.addEventListener('click', () => send('switch-tab', { id: tab.id }));

    const title = document.createElement('div');
    title.className = 'tab-title';
    title.textContent = tab.title || tab.url || 'New Tab';

    const badge = document.createElement('div');
    badge.className = 'status-badge';
    badge.textContent = tab.is_internal ? 'App' : '';

    const close = document.createElement('button');
    close.className = 'tab-close';
    close.textContent = '×';
    close.title = 'Close tab';
    close.addEventListener('click', (event) => {
      event.stopPropagation();
      send('close-tab', { id: tab.id });
    });

    el.appendChild(title);
    el.appendChild(badge);
    el.appendChild(close);
    tabsHost.appendChild(el);
  });
}

window.Browsify = {
  focusAddressBar() {
    const addressInput = document.getElementById('address-input');
    addressBarState.isEditing = true;
    addressInput.focus();
    addressInput.select();
  },
  render(nextState) {
    Object.assign(state, nextState);
    applyAppearance(state.appearance);
    const addressInput = document.getElementById('address-input');
    if (!addressBarState.isEditing) {
      addressInput.value = state.active_url || '';
    }
    document.getElementById('back-btn').disabled = !state.can_go_back;
    document.getElementById('forward-btn').disabled = !state.can_go_forward;
    document.getElementById('bookmark-btn').textContent = state.is_bookmarked ? '★' : '☆';
    renderTabs();
  }
};

bindStaticEvents();
