function registerContextMenu() {
  chrome.contextMenus.removeAll(() => {
    chrome.contextMenus.create({
      id: 'download-media',
      title: 'Download video / GIF',
      contexts: ['page', 'video', 'image', 'link']
    });
  });
}

chrome.runtime.onInstalled.addListener(registerContextMenu);
chrome.runtime.onStartup.addListener(registerContextMenu);

async function triggerDownload(tabId, targetUrl) {
  if (!tabId || !/^https?:\/\//i.test(targetUrl || '')) return;
  const protocolUri = `ytdlp://download?url=${encodeURIComponent(targetUrl)}`;

  try {
    await chrome.scripting.executeScript({
      target: { tabId },
      func: (uri) => {
        const a = document.createElement('a');
        a.href = uri;
        a.style.display = 'none';
        document.body.appendChild(a);
        a.click();
        a.remove();
      },
      args: [protocolUri]
    });
  } catch (_) {
    try {
      await chrome.tabs.update(tabId, { url: protocolUri });
    } catch (__) {
      // Restricted browser page (chrome://, etc.)
    }
  }
}

chrome.action.onClicked.addListener((tab) => {
  if (tab && tab.id) {
    triggerDownload(tab.id, tab.url);
  }
});

chrome.contextMenus.onClicked.addListener((info, tab) => {
  if (!tab || !tab.id) return;
  const srcIsDirectMedia = info.srcUrl && /^https?:\/\/.+\.(gif|gifv|mp4|webm)(\?.*|#.*)?$/i.test(info.srcUrl);
  const targetUrl = srcIsDirectMedia
    ? info.srcUrl
    : (info.linkUrl && /^https?:\/\//i.test(info.linkUrl) ? info.linkUrl : tab.url);
  if (targetUrl) {
    triggerDownload(tab.id, targetUrl);
  }
});

chrome.commands.onCommand.addListener(async (command) => {
  if (command !== 'download-media') return;
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (tab && tab.id) {
    triggerDownload(tab.id, tab.url);
  }
});
