// An open issue checks for changes made since it was drawn (every few seconds while in view, and when it comes
// back into view). When someone changed it:
//   - a banner says who changed what, with a Reload link
//   - fields in the edit form that this person hasn't changed get the new values, so the form doesn't carry old
//     values back. Saving is safe either way: the server merges a form opened before the change (Merge).
(function () {
  'use strict';

  function init() {
    var holder = document.getElementById('live-issue');
    if (!holder) return;
    var url = holder.getAttribute('data-url');
    var since = holder.getAttribute('data-since') || '';
    var seconds = parseInt(holder.getAttribute('data-seconds'), 10) || 30;
    var labels = JSON.parse(holder.getAttribute('data-labels') || '{}');
    var timer = null;
    var busy = false;
    // When a check was last answered 401 (signed out), or 0. The page then stops checking by itself: a proxy that
    // counts 401s (fail2ban) would shut out the whole address. Coming back to the page checks again, at most every
    // 5 minutes, in case they signed in in another tab.
    var signedOutAt = 0;
    var SIGNED_OUT_WAIT = 300000;
    var shown = '';
    var formCurrent = true;
    var pageCurrent = false;
    var seenLock = null;
    // Fields this person changed. Redmine redraws parts of the form (after a status or tracker change) with their
    // values as the new defaults, so the defaults alone can't tell.
    var touched = {};
    ['input', 'change'].forEach(function (type) {
      document.addEventListener(type, function (e) {
        var el = e.target;
        if (el && el.form && el.form.id === 'issue-form' && el.name) touched[el.name] = true;
      }, true);
    });

    // A field is untouched while it still shows what the page was drawn with (or last set here)
    function untouched(elements) {
      return elements.every(function (el) {
        if (el.tagName === 'SELECT' && !el.multiple) {
          // With no option marked selected, the browser shows the first one
          var initial = Array.prototype.findIndex.call(el.options, function (o) { return o.defaultSelected; });
          return el.selectedIndex === Math.max(initial, 0);
        }
        if (el.tagName === 'SELECT') {
          return Array.prototype.every.call(el.options, function (o) { return o.selected === o.defaultSelected; });
        }
        if (el.type === 'checkbox' || el.type === 'radio') return el.checked === el.defaultChecked;
        return el.value === el.defaultValue;
      });
    }

    function setValue(elements, value) {
      var values = Array.isArray(value) ? value : [value];
      var ok = true;
      elements.forEach(function (el) {
        if (el.tagName === 'SELECT') {
          var found = Array.prototype.some.call(el.options, function (o) { return values.indexOf(o.value) >= 0; });
          if (!found && values.join('') !== '') { ok = false; return; }
          Array.prototype.forEach.call(el.options, function (o) {
            var on = values.indexOf(o.value) >= 0 || (values.join('') === '' && o.value === '' && !el.multiple);
            o.selected = o.defaultSelected = on;
          });
        } else if (el.type === 'checkbox' || el.type === 'radio') {
          el.checked = el.defaultChecked = values.indexOf(el.value) >= 0;
        } else {
          el.value = el.defaultValue = values[0] || '';
        }
      });
      return ok;
    }

    // Brings the edit form's untouched fields up to date. Returns false when one couldn't be (e.g. the new
    // assignee or status isn't offered in this form); the banner then suggests reloading.
    function updateForm(values) {
      var form = document.getElementById('issue-form');
      if (!form) return true;
      var all = true;
      values.forEach(function (v) {
        var elements = Array.prototype.filter.call(form.elements, function (el) {
          return el.name === v.name && el.type !== 'hidden';
        });
        if (!elements.length || touched[v.name] || !untouched(elements)) return;
        if (!setValue(elements, v.value)) all = false;
      });
      return all;
    }

    function escapeHtml(s) {
      var div = document.createElement('div');
      div.textContent = s;
      return div.innerHTML;
    }

    function banner(changes) {
      // One sentence per person, in the order they first changed it
      var people = [];
      var byName = {};
      changes.forEach(function (c) {
        var p = byName[c.user];
        if (!p) { p = byName[c.user] = { name: c.user, fields: [], notes: false }; people.push(p); }
        c.fields.forEach(function (f) { if (p.fields.indexOf(f) < 0) p.fields.push(f); });
        p.notes = p.notes || c.notes;
      });
      var lines = people.map(function (p) {
        var fields = p.fields.length > 1 ? p.fields.slice(0, -1).join(', ') + labels.and + p.fields[p.fields.length - 1] : p.fields[0];
        var label = p.fields.length ? (p.notes ? labels.changedNoted : labels.changed) : labels.noted;
        return label.replace('%{name}', p.name).replace('%{fields}', fields || '');
      });
      var text = lines.join(' ');
      if (text + formCurrent + pageCurrent === shown) return;
      shown = text + formCurrent + pageCurrent;

      var update = document.getElementById('update');
      var html = escapeHtml(text) + (update && update.offsetParent !== null && formCurrent ? ' ' + escapeHtml(labels.updated) : '') +
                 (pageCurrent ? ' ' + escapeHtml(labels.current)
                              : ' <a href="' + escapeHtml(window.location.pathname) + '">' + escapeHtml(labels.reload) + '</a>');
      // Above the issue, and at the top of the edit form (where someone editing is looking)
      var content = document.getElementById('content');
      var issue = content && content.querySelector('div.issue');
      [[issue, 'live-issue-banner'], [update, 'live-issue-banner-form']].forEach(function (spot) {
        if (!spot[0]) return;
        var div = document.getElementById(spot[1]);
        if (!div) {
          div = document.createElement('div');
          div.id = spot[1];
          div.className = 'flash warning live-issue-banner';
          div.setAttribute('role', 'status');
          if (spot[0] === update) update.insertBefore(div, update.firstChild);
          else issue.parentNode.insertBefore(div, issue);
        }
        div.innerHTML = html;
      });
    }

    // Runs the scripts in freshly swapped-in markup (markup parsed by DOMParser doesn't run them)
    function runScripts(node) {
      node.querySelectorAll('script').forEach(function (old) {
        var script = document.createElement('script');
        Array.prototype.forEach.call(old.attributes, function (a) { script.setAttribute(a.name, a.value); });
        script.textContent = old.textContent;
        old.parentNode.replaceChild(script, old);
      });
    }

    // Shows the issue as it is now without reloading: swaps in the status, subject, fields, description and
    // history from a fresh copy of the page. Leaves alone what someone may be typing in (the edit form, notes
    // boxes, relation fields) and the history tab they picked. Resolves true when the page is up to date.
    function refreshPage() {
      return fetch(window.location.pathname + window.location.search, { credentials: 'same-origin' })
        .then(function (r) { return r.ok ? r.text() : null; })
        .then(function (html) {
          if (!html) return false;
          var fresh = new DOMParser().parseFromString(html, 'text/html');
          var root = document.querySelector('#content > div.issue');
          var freshRoot = fresh.querySelector('#content > div.issue');
          if (!root || !freshRoot) return false;
          root.className = freshRoot.className;
          [['#content > .badge', fresh], ['.subject', freshRoot], ['.attributes', freshRoot], ['.description', freshRoot]]
            .forEach(function (part) {
              var mine = part[0].charAt(0) === '#' ? document.querySelector(part[0]) : root.querySelector(':scope > ' + part[0]);
              var theirs = part[1].querySelector(part[0].charAt(0) === '#' ? part[0] : ':scope > ' + part[0]);
              if (!mine || !theirs) return;
              var copy = document.importNode(theirs, true);
              mine.replaceWith(copy);
              runScripts(copy);
            });
          var history = document.getElementById('tab-content-history');
          var freshHistory = fresh.getElementById('tab-content-history');
          if (history && freshHistory) {
            history.innerHTML = freshHistory.innerHTML;
            runScripts(history);
            // Keep the history tab they picked (Notes, Property changes)
            var tab = document.querySelector('#history .tabs a.selected');
            var name = tab && tab.id.replace(/^tab-/, '');
            if (tab && /^(history|notes|properties)$/.test(name) && window.showIssueHistory) window.showIssueHistory(name, tab.href);
          }
          document.title = fresh.title || document.title;
          return true;
        })
        .catch(function () { return false; });
    }

    function schedule() {
      window.clearTimeout(timer);
      if (!signedOutAt && document.visibilityState === 'visible') timer = window.setTimeout(check, seconds * 1000);
    }

    function check() {
      if (busy || (signedOutAt && Date.now() - signedOutAt < SIGNED_OUT_WAIT)) return;
      busy = true;
      fetch(url + '?since=' + encodeURIComponent(since), { credentials: 'same-origin', headers: { 'Accept': 'application/json' } })
        .then(function (r) {
          signedOutAt = r.status === 401 ? Date.now() : 0;
          return r.ok ? r.json() : null;
        })
        .then(function (data) {
          if (!data || !data.changes.length) return;
          formCurrent = updateForm(data.values || []) && formCurrent;
          if (data.lock_version === seenLock) return;
          seenLock = data.lock_version;
          return refreshPage().then(function (ok) {
            pageCurrent = ok;
            banner(data.changes);
          });
        })
        .catch(function () {})
        .then(function () { busy = false; schedule(); });
    }

    document.addEventListener('visibilitychange', function () {
      if (document.visibilityState === 'visible') check(); else window.clearTimeout(timer);
    });
    schedule();
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
