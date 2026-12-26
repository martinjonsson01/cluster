// Keeps the conversation of an open issue or pull request page up to date.
// Relies on Forgejo's markup. If something it needs is missing, it stops and
// the page works as usual.
(() => {
  const marker = document.getElementById('insert-timeline');
  if (!marker || !window.$?.fn?.dropdown) return;

  const interval = 20_000;
  const maxInterval = 300_000;
  const reactionButtons = '.select-reaction .item.reaction, .comment-reaction-button';

  let delay = interval;
  let timer;
  let polling = false;
  let seen; // the last fetched page, as the server sent it
  let initialState;
  let linkedItems;

  const hint = document.createElement('div');
  hint.className = 'ui warning message tw-text-center';
  hint.setAttribute('role', 'status');
  hint.innerHTML = 'State changed, <button type="button" class="ui mini button">reload</button>';
  hint.querySelector('button').addEventListener('click', () => location.reload());

  const reviewLink = document.createElement('a');
  reviewLink.className = 'ui small basic button tw-mb-4';
  reviewLink.textContent = 'Changes since your last review';

  // Items without an id, such as commit lists, get one from the item before them.
  function timelineItems(doc) {
    const end = doc.getElementById('insert-timeline');
    const siblings = [...end.parentElement.children];
    const items = siblings.slice(0, siblings.indexOf(end)).filter((el) => el.matches('[class*="timeline-item"]'));
    items.forEach((el, i) => { el.id ||= `${items[i - 1].id}-next`; });
    return items;
  }

  function pushCount(doc) {
    return doc.querySelectorAll('.timeline .octicon-repo-push').length;
  }

  // State label, merge box with checks and head commit, and number of pushes.
  function pageState(doc) {
    const parts = [...doc.querySelectorAll('.issue-state-label, .merge.box')].map((el) => el.outerHTML);
    return parts.join() + pushCount(doc);
  }

  function inUse(el) {
    return el.contains(document.activeElement) ||
      el.querySelector('details.dropdown[open], .ui.dropdown.visible') ||
      [...el.querySelectorAll('textarea')].some((textarea) => textarea.getClientRects().length);
  }

  function activate(root) {
    window.$(root).find('.ui.dropdown').dropdown();
    for (const button of root.querySelectorAll(reactionButtons)) button.addEventListener('click', react);
  }

  async function react(event) {
    event.preventDefault();
    const button = event.currentTarget;
    const reaction = button.dataset.reactionContent;
    const comment = button.closest('.content');
    const current = [...comment.querySelectorAll('.comment-reaction-button')]
      .find((el) => el.dataset.reactionContent === reaction);
    const action = current?.dataset.hasReacted === 'true' ? 'unreact' : 'react';
    const url = `${button.closest('[data-action-url]').dataset.actionUrl}/${action}`;
    const response = await fetch(url, {method: 'POST', body: new URLSearchParams({content: reaction})});
    if (!response.ok) return;
    const {html} = await response.json();
    comment.querySelector('.segment.reactions')?.remove();
    if (!html) return;
    comment.insertAdjacentHTML('beforeend', html);
    activate(comment.lastElementChild);
  }

  function refreshTimeline(doc) {
    let previous;
    for (const item of timelineItems(doc)) {
      const live = document.getElementById(item.id);
      const old = seen.getElementById(item.id);
      if (live && (!old || old.outerHTML === item.outerHTML)) {
        previous = live;
        continue;
      }
      if (live && inUse(live)) {
        item.replaceWith(old); // still differs at the next poll, which tries again
        previous = live;
        continue;
      }
      const added = document.importNode(item, true);
      // Keep unchanged text, because diagrams and formulas in it are already rendered.
      for (const text of added.querySelectorAll('.render-content[id]')) {
        const liveText = document.getElementById(text.id);
        if (liveText && seen.getElementById(text.id)?.outerHTML === text.outerHTML) text.replaceWith(liveText);
      }
      if (live) live.replaceWith(added);
      else previous.after(added);
      activate(added);
      previous = added;
    }
    for (const {id} of timelineItems(seen)) {
      const live = document.getElementById(id);
      if (live && !doc.getElementById(id) && !inUse(live)) live.remove();
    }
  }

  // Not every browser keeps the scroll position when content above it changes.
  function keepScrollPosition(change) {
    const root = document.documentElement;
    const anchor = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
    const top = anchor?.getBoundingClientRect().top;
    root.style.overflowAnchor = 'none';
    change();
    if (anchor?.isConnected) scrollBy({top: anchor.getBoundingClientRect().top - top, behavior: 'instant'});
    root.style.overflowAnchor = '';
  }

  // A review on the page of one commit names that commit, although the user saw the pull request with a
  // later head. This returns that head, or the named commit if it is not clear that the head contains it.
  async function reviewedHead(repo, items, commits, reviewed) {
    const user = document.querySelector('.comment.form .timeline-avatar')?.getAttribute('href');
    const review = items.findLastIndex((el) => el.matches('.timeline-item-group') &&
      el.querySelector('.timeline-avatar')?.getAttribute('href') === user &&
      el.querySelector('.badge :is(.octicon-check, .octicon-comment, .octicon-diff)'));
    if (review < 0) return reviewed;
    const commitOf = (link) => link?.getAttribute('href').split('/').pop().split('..')[0];
    const firstPushed = (el) => commitOf(el.querySelector('.singular-commit .shabox a'));
    let chain = commits.map(({id}) => id);
    const push = items.slice(review).find((el) => el.querySelector('.forced-push') || el.matches('.commits-list'));
    if (push) {
      const replaced = commitOf(push.querySelector('.compare a'));
      const response = await fetch(`${repo}/commits/commit/${replaced ?? firstPushed(push)}`, {signal: AbortSignal.timeout(30_000)});
      const doc = new DOMParser().parseFromString(await response.text(), 'text/html');
      chain = [...doc.querySelectorAll('#commits-table .sha a')].map(commitOf);
      if (!replaced) chain.shift();
    }
    const position = chain.indexOf(reviewed);
    // The named commit was the head itself if the one after it came with a later push.
    const wasHead = items.some((el) => el.matches('.commits-list') && firstPushed(el) === chain[position - 1]);
    return position > 0 && !wasHead ? chain[0] : reviewed;
  }

  // Links the commit of the user's last review to the head commit. This also works after a force-push.
  async function updateReviewLink(doc) {
    const repo = location.pathname.match(/^(.+)\/pulls\/\d+$/)?.[1];
    const items = timelineItems(doc);
    const ids = items.map(({id}) => id).join();
    if (!repo || ids === linkedItems) return;
    linkedItems = ids;
    let range;
    try {
      const response = await fetch(`${location.pathname}/commits/list`, {signal: AbortSignal.timeout(30_000)});
      const {commits, last_review_commit_sha: reviewed} = await response.json();
      const head = commits[0].id;
      const start = reviewed && await reviewedHead(repo, items, commits, reviewed);
      if (start && start !== head) range = `${start}..${head}`;
    } catch {
      linkedItems = undefined; // no link until the next poll, which tries again
    }
    reviewLink.href = `${repo}/compare/${range}`;
    keepScrollPosition(() => {
      if (range) document.querySelector('.issue-title-header')?.after(reviewLink);
      else reviewLink.remove();
    });
  }

  function refresh(doc) {
    timelineItems(document);
    timelineItems(doc);
    initialState ??= pageState(doc);
    keepScrollPosition(() => {
      if (seen) refreshTimeline(doc);
      if (pageState(doc) === initialState) hint.remove();
      else if (!hint.isConnected) marker.after(hint);
    });
    seen = doc;

    updateReviewLink(doc);
  }

  // Returns null after a temporary error. Throws on a sign-in redirect or a missing page.
  async function fetchPage() {
    let response, html;
    try {
      response = await fetch(location.pathname, {redirect: 'manual', signal: AbortSignal.timeout(30_000)});
      html = await response.text();
    } catch {
      return null;
    }
    if (response.ok) return new DOMParser().parseFromString(html, 'text/html');
    if (response.status >= 500 || response.status === 429) return null;
    throw new Error(`Cannot refresh, status ${response.status}`);
  }

  async function poll() {
    clearTimeout(timer);
    if (polling || document.hidden) return;
    polling = true;
    try {
      const doc = await fetchPage();
      if (doc) refresh(doc);
      delay = doc ? interval : Math.min(delay * 2, maxInterval);
      timer = setTimeout(poll, delay);
    } catch (error) {
      document.removeEventListener('visibilitychange', poll);
      console.warn('Live refresh stopped:', error);
    } finally {
      polling = false;
    }
  }

  document.addEventListener('visibilitychange', poll);
  poll();
})();
