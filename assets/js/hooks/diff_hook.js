// Character-level LCS diff between original and corrected Japanese text.
// Used to highlight additions (green) and deletions (red strikethrough)
// in the corrected text panel.

function charDiff(orig, corr) {
  const m = orig.length;
  const n = corr.length;

  // Skip diff for very long texts to avoid O(m*n) hang
  if (m + n > 3000) return null;

  // LCS DP table (Uint16 caps at 65535 chars — more than enough)
  const dp = Array.from({ length: m + 1 }, () => new Uint16Array(n + 1));
  for (let i = 1; i <= m; i++) {
    for (let j = 1; j <= n; j++) {
      dp[i][j] =
        orig[i - 1] === corr[j - 1]
          ? dp[i - 1][j - 1] + 1
          : Math.max(dp[i - 1][j], dp[i][j - 1]);
    }
  }

  // Backtrack to produce edit operations
  const ops = [];
  let i = m, j = n;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0 && orig[i - 1] === corr[j - 1]) {
      ops.unshift({ t: '=', c: corr[j - 1] });
      i--; j--;
    } else if (j > 0 && (i === 0 || dp[i][j - 1] >= dp[i - 1][j])) {
      ops.unshift({ t: '+', c: corr[j - 1] });
      j--;
    } else {
      ops.unshift({ t: '-', c: orig[i - 1] });
      i--;
    }
  }
  return ops;
}

function escape(text) {
  return text
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

function renderDiff(ops) {
  let html = '';
  let i = 0;
  while (i < ops.length) {
    const t = ops[i].t;
    let run = '';
    while (i < ops.length && ops[i].t === t) {
      run += ops[i].c;
      i++;
    }
    const esc = escape(run);
    if (t === '=') {
      html += esc;
    } else if (t === '+') {
      html += `<mark class="diff-add">${esc}</mark>`;
    } else {
      html += `<del class="diff-del">${esc}</del>`;
    }
  }
  return html;
}

const DiffHook = {
  mounted() { this._apply(); },
  updated() { this._apply(); },

  _apply() {
    const orig = this.el.dataset.original || '';
    const corr = this.el.dataset.corrected || '';

    if (!corr) { this.el.textContent = ''; return; }
    if (orig === corr) { this.el.textContent = corr; return; }

    const ops = charDiff(orig, corr);
    if (ops === null) {
      // Text too long — fall back to plain display
      this.el.textContent = corr;
      return;
    }

    this.el.innerHTML = renderDiff(ops);
  },
};

export default DiffHook;
