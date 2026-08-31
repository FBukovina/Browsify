import Foundation
import BrowsifyKernel

enum PageScripts {
    static let bootstrap = """
    const BROWSIFY_BLOCKED_HOSTS = new Set(\(AdBlockList.hosts.map { "\"\($0)\"" }.joined(separator: ",")));
    (function() {
      const normalizeHost = (value) => String(value || '').replace(/^www\\./, '');
      const hostOf = (value, base) => {
        try { return normalizeHost(new URL(value, base || window.location.href).hostname); }
        catch (_) { return ''; }
      };
      const isBlocked = (value) => {
        const host = hostOf(value);
        if (!host) return false;
        for (const blocked of BROWSIFY_BLOCKED_HOSTS) {
          if (host === blocked || host.endsWith('.' + blocked)) return true;
        }
        return false;
      };
      const originalFetch = window.fetch;
      if (originalFetch) {
        window.fetch = function(input, init) {
          const target = typeof input === 'string' ? input : (input && input.url) || '';
          if (isBlocked(target)) return Promise.reject(new Error('Blocked by Browsify ad blocker'));
          return originalFetch.call(this, input, init);
        };
      }
      const originalOpen = XMLHttpRequest.prototype.open;
      XMLHttpRequest.prototype.open = function(method, url, ...rest) {
        if (isBlocked(url)) throw new Error('Blocked by Browsify ad blocker');
        return originalOpen.call(this, method, url, ...rest);
      };
    })();
    """

    static let snapshot = """
    (function() {
      const selector = 'a, button, input, textarea, select, summary, [role="button"], [role="link"], [role="textbox"], [role="checkbox"], [role="menuitem"], [contenteditable="true"]';
      const nodes = Array.from(document.querySelectorAll(selector));
      const refs = [];
      nodes.forEach((el, index) => {
        if (!(el instanceof HTMLElement)) return;
        const style = window.getComputedStyle(el);
        const visible = style.display !== 'none' && style.visibility !== 'hidden' && el.getClientRects().length > 0;
        const id = 'e' + (index + 1);
        el.setAttribute('data-browsify-ref', id);
        const role = el.getAttribute('role') || el.tagName.toLowerCase();
        const name = (el.getAttribute('aria-label') || el.innerText || el.getAttribute('alt') || el.getAttribute('placeholder') || el.getAttribute('name') || '').trim().slice(0, 200);
        refs.push({
          id: id,
          role: role,
          name: name,
          tag: el.tagName,
          value: ('value' in el && el.value) ? String(el.value).slice(0, 200) : null,
          href: el.href || null,
          placeholder: el.placeholder || null,
          disabled: !!el.disabled,
          visible: visible
        });
      });
      return { url: location.href, title: document.title || '', refs: refs };
    })();
    """

    static func script(for action: PageAction) -> String {
        switch action {
        case let .click(ref):
            return actJS("click", ref: ref)
        case let .hover(ref):
            return actJS("hover", ref: ref)
        case let .type(ref, text, submit):
            return """
            (function() {
              const el = document.querySelector('[data-browsify-ref=' + \(json(ref)) + ']');
              if (!el) return { ok: false, error: 'ref not found' };
              el.scrollIntoView({ block: 'center', inline: 'nearest' });
              el.focus();
              const text = \(json(text));
              if ('value' in el) {
                const proto = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(el), 'value')
                  || Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value');
                if (proto && proto.set) proto.set.call(el, text);
                else el.value = text;
                el.dispatchEvent(new Event('input', { bubbles: true }));
                el.dispatchEvent(new Event('change', { bubbles: true }));
              } else if (el.isContentEditable) {
                el.textContent = text;
                el.dispatchEvent(new Event('input', { bubbles: true }));
              }
              if (\(submit ? "true" : "false")) {
                if (el.form) el.form.requestSubmit ? el.form.requestSubmit() : el.form.submit();
                else el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
              }
              return { ok: true };
            })();
            """
        case let .select(ref, value):
            return """
            (function() {
              const el = document.querySelector('[data-browsify-ref=' + \(json(ref)) + ']');
              if (!el) return { ok: false, error: 'ref not found' };
              el.value = \(json(value));
              el.dispatchEvent(new Event('input', { bubbles: true }));
              el.dispatchEvent(new Event('change', { bubbles: true }));
              return { ok: true };
            })();
            """
        case let .press(key):
            return """
            (function() {
              const target = document.activeElement || document.body;
              target.dispatchEvent(new KeyboardEvent('keydown', { key: \(json(key)), bubbles: true }));
              target.dispatchEvent(new KeyboardEvent('keyup', { key: \(json(key)), bubbles: true }));
              return { ok: true };
            })();
            """
        }
    }

    private static func actJS(_ type: String, ref: String) -> String {
        """
        (function() {
          const el = document.querySelector('[data-browsify-ref=' + \(json(ref)) + ']');
          if (!el) return { ok: false, error: 'ref not found' };
          el.scrollIntoView({ block: 'center', inline: 'nearest' });
          const box = el.getBoundingClientRect();
          const eventInit = { bubbles: true, cancelable: true, view: window, clientX: box.left + box.width / 2, clientY: box.top + box.height / 2 };
          if (\(json(type)) === 'hover') {
            el.dispatchEvent(new MouseEvent('mouseover', eventInit));
            el.dispatchEvent(new MouseEvent('mouseenter', eventInit));
            return { ok: true };
          }
          if (typeof el.click === 'function') el.click();
          else el.dispatchEvent(new MouseEvent('click', eventInit));
          return { ok: true };
        })();
        """
    }

    private static func json(_ value: String) -> String {
        let data = try? JSONEncoder().encode(value)
        return String(data: data ?? Data("\"\"".utf8), encoding: .utf8) ?? "\"\""
    }
}
