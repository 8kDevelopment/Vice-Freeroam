/* Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE. */
(function (window) {
  'use strict';

  var VF = window.ViceFreeroam || {};
  var controllerGlyphs = VF.controllerGlyphs;

  // -- Race chooser ---------------------------------------------------------
  var elChooser       = document.getElementById('vfRaceChooser');
  var elChooserTitle  = document.getElementById('vfRaceChooserTitle');
  var elChooserSub    = document.getElementById('vfRaceChooserSub');
  var elChooserKicker = document.getElementById('vfRaceChooserKicker');
  var elChooserCancel     = document.getElementById('vfRaceChooserCancel');
  var elChooserMaxPlayers = document.getElementById('vfRaceChooserMaxPlayers');
  var chooserCards    = elChooser ? elChooser.querySelectorAll('.vf-race-chooser-card') : [];
  var chooserChoice   = 'singleplayer';
  var chooserOpen     = false;

  function setChooserChoice(choice) {
    chooserChoice = choice;
    for (var i = 0; i < chooserCards.length; i++) {
      var card = chooserCards[i];
      card.classList.toggle('is-hovered', card.dataset.choice === choice);
    }
    if (elChooserCancel) {
      elChooserCancel.classList.toggle('is-hovered', choice === 'cancel');
    }
  }

  function showChooser(payload) {
    chooserOpen = true;
    elChooserTitle.textContent  = payload.title  || '';
    elChooserSub.textContent    = payload.sub    || '';
    elChooserKicker.textContent = payload.kicker || 'Race';
    if (elChooserMaxPlayers && payload.maxPlayers) {
      elChooserMaxPlayers.textContent = payload.maxPlayers;
    }
    setChooserChoice(payload.choice || 'singleplayer');
    elChooser.classList.add('is-active');
    elChooser.setAttribute('aria-hidden', 'false');
  }

  function hideChooser() {
    chooserOpen = false;
    elChooser.classList.remove('is-active');
    elChooser.setAttribute('aria-hidden', 'true');
  }

  for (var i = 0; i < chooserCards.length; i++) {
    (function (card) {
      card.addEventListener('mouseenter', function () {
        setChooserChoice(card.dataset.choice);
      });
      card.addEventListener('click', function () {
        if (!chooserOpen) return;
        VF.nui.post('raceChooser:confirm', { choice: card.dataset.choice });
        hideChooser();
      });
    })(chooserCards[i]);
  }

  if (elChooserCancel) {
    elChooserCancel.addEventListener('mouseenter', function () {
      setChooserChoice('cancel');
    });
    elChooserCancel.addEventListener('click', function () {
      if (!chooserOpen) return;
      VF.nui.post('raceChooser:cancel', {});
      hideChooser();
    });
  }

  // -- Multiplayer setup ------------------------------------------------------
  var elSetup = document.getElementById('vfMpSetup');
  var elSetupTitle = document.getElementById('vfMpSetupTitle');
  var elSetupSub = document.getElementById('vfMpSetupSub');
  var elSetupKicker = document.getElementById('vfMpSetupKicker');
  var elSetupLapsRow = elSetup ? elSetup.querySelector('[data-key="laps"]') : null;
  var elSetupLapsValue = document.getElementById('vfMpSetupLapsValue');
  var elSetupCollisionValue = document.getElementById('vfMpSetupCollisionValue');
  var elSetupNitrousValue = document.getElementById('vfMpSetupNitrousValue');
  var elSetupTrafficValue = document.getElementById('vfMpSetupTrafficValue');
  var elSetupTimeoutValue = document.getElementById('vfMpSetupTimeoutValue');
  var setupRows = elSetup ? elSetup.querySelectorAll('[data-key]') : [];
  var setupFocusKey = 'laps';
  var setupOpen = false;

  function formatTimeoutMinutes(seconds) {
    return Math.max(1, Math.floor((seconds || 0) / 60)) + 'm';
  }

  function formatSetupLaps(laps) {
    return laps === 1 ? '1 Lap' : laps + ' Laps';
  }

  function formatSetupCollision(enabled) {
    return enabled ? 'On' : 'Off';
  }

  function formatSetupNitrous(enabled) {
    return enabled ? 'On' : 'Off';
  }

  function formatTrafficDensity(pct) {
    var value = pct == null ? 20 : pct;
    return Math.max(0, Math.min(100, Math.floor(value))) + '%';
  }

  function setSetupFocus(key) {
    setupFocusKey = key;
    for (var i = 0; i < setupRows.length; i++) {
      var row = setupRows[i];
      row.classList.toggle('is-hovered', row.dataset.key === key);
    }
  }

  function applySetupState(payload) {
    if (elSetupTitle) elSetupTitle.textContent = payload.title || '';
    if (elSetupSub) elSetupSub.textContent = payload.sub || '';
    if (elSetupKicker) elSetupKicker.textContent = payload.kicker || 'Multiplayer Setup';
    if (elSetupLapsRow) {
      elSetupLapsRow.style.display = payload.showLaps === false ? 'none' : '';
    }
    if (elSetupLapsValue) elSetupLapsValue.textContent = formatSetupLaps(payload.laps || 1);
    if (elSetupCollisionValue) elSetupCollisionValue.textContent = formatSetupCollision(payload.collision !== false);
    if (elSetupNitrousValue) elSetupNitrousValue.textContent = formatSetupNitrous(payload.nitrousEnabled !== false);
    if (elSetupTrafficValue) elSetupTrafficValue.textContent = formatTrafficDensity(payload.trafficDensityPct);
    if (elSetupTimeoutValue) elSetupTimeoutValue.textContent = formatTimeoutMinutes(payload.lobbyTimeoutSeconds || 180);
    setSetupFocus(payload.focusKey || (payload.showLaps === false ? 'collision' : 'laps'));
  }

  function showSetup(payload) {
    setupOpen = true;
    applySetupState(payload || {});
    elSetup.classList.add('is-active');
    elSetup.setAttribute('aria-hidden', 'false');
  }

  function hideSetup() {
    setupOpen = false;
    elSetup.classList.remove('is-active');
    elSetup.setAttribute('aria-hidden', 'true');
  }

  for (var j = 0; j < setupRows.length; j++) {
    (function (row) {
      row.addEventListener('mouseenter', function () {
        if (!setupOpen) return;
        setSetupFocus(row.dataset.key);
        if (row.dataset.key !== 'confirm' && row.dataset.key !== 'cancel') {
          VF.nui.post('multiplayerSetup:setFocus', { key: row.dataset.key });
        }
      });
      row.addEventListener('click', function () {
        if (!setupOpen) return;
        if (row.dataset.key === 'confirm') {
          VF.nui.post('multiplayerSetup:confirm', {});
          hideSetup();
          return;
        }
        if (row.dataset.key === 'cancel') {
          VF.nui.post('multiplayerSetup:cancel', {});
          hideSetup();
          return;
        }
        VF.nui.post('multiplayerSetup:adjust', { key: row.dataset.key, delta: 1 });
      });
    })(setupRows[j]);
  }

  // -- Multiplayer lobby HUD ------------------------------------------------
  var elLobby        = document.getElementById('vfMpLobby');
  var elLobbyTitle   = document.getElementById('vfMpLobbyTitle');
  var elLobbyType    = document.getElementById('vfMpLobbyType');
  var elLobbyClass   = document.getElementById('vfMpLobbyClass');
  var elLobbyCount   = document.getElementById('vfMpLobbyCount');
  var elLobbyLaps    = document.getElementById('vfMpLobbyLaps');
  var elLobbyCollision = document.getElementById('vfMpLobbyCollision');
  var elLobbyNitrous = document.getElementById('vfMpLobbyNitrous');
  var elLobbyTraffic = document.getElementById('vfMpLobbyTraffic');
  var elLobbyTimeout = document.getElementById('vfMpLobbyTimeout');
  var elLobbyPlayers = document.getElementById('vfMpLobbyPlayers');
  var elLobbyLabel   = document.getElementById('vfMpLobbyFooterLabel');
  var elLobbyValue   = document.getElementById('vfMpLobbyFooterValue');

  function escapeHtml(str) {
    var el = document.createElement('span');
    el.appendChild(document.createTextNode(str == null ? '' : String(str)));
    return el.innerHTML;
  }

  function formatMmSs(seconds) {
    var total = Math.max(0, Math.floor(seconds || 0));
    var m = Math.floor(total / 60);
    var s = total % 60;
    return (m < 10 ? '0' + m : m) + ':' + (s < 10 ? '0' + s : s);
  }

  function renderLobbyPlayers(players, selfServerId) {
    var html = '';
    for (var i = 0; i < players.length; i++) {
      var p = players[i];
      var isSelf = p.source === selfServerId;
      html += '<div class="vf-mp-lobby-player' + (isSelf ? ' is-self' : '') + '">'
        + '<span class="vf-mp-lobby-player-alias">' + escapeHtml(p.alias) + '</span>'
        + (p.isHost ? '<span class="vf-mp-lobby-player-badge">Host</span>' : '')
        + '</div>';
    }
    elLobbyPlayers.innerHTML = html;
  }

  function applyLobbyData(data) {
    elLobbyTitle.textContent = data.eventName || '';
    elLobbyType.textContent  = data.eventTypeLabel || 'Race';
    elLobbyClass.textContent = (data.vehicleClass || '—') + ' Class';
    elLobbyCount.textContent = (data.playerCount || 0) + ' / ' + (data.maxPlayers || 2);
    if (elLobbyLaps) elLobbyLaps.textContent = formatSetupLaps(data.raceOptions && data.raceOptions.laps || 1);
    if (elLobbyCollision) elLobbyCollision.textContent = formatSetupCollision(!data.raceOptions || data.raceOptions.collision !== false);
    if (elLobbyNitrous) elLobbyNitrous.textContent = formatSetupNitrous(!data.raceOptions || data.raceOptions.nitrousEnabled !== false);
    if (elLobbyTraffic) elLobbyTraffic.textContent = formatTrafficDensity(data.raceOptions && data.raceOptions.trafficDensityPct);
    if (elLobbyTimeout) elLobbyTimeout.textContent = formatTimeoutMinutes(data.raceOptions && data.raceOptions.lobbyTimeoutSeconds || 180);
    renderLobbyPlayers(data.players || [], data.selfServerId);

    if (data.phase === 'starting' && typeof data.startsInSeconds === 'number') {
      elLobbyLabel.textContent = 'Starts in';
      elLobbyValue.textContent = formatMmSs(data.startsInSeconds);
      elLobbyValue.classList.remove('is-expiring');
    } else {
      elLobbyLabel.textContent = 'Closes in';
      elLobbyValue.textContent = formatMmSs(data.expiresInSeconds || 0);
      elLobbyValue.classList.toggle('is-expiring', (data.expiresInSeconds || 0) <= 30);
    }
  }

  function showLobby(data) {
    applyLobbyData(data);
    elLobby.classList.add('is-active');
    elLobby.setAttribute('aria-hidden', 'false');
  }

  function updateLobby(data) {
    if (!elLobby.classList.contains('is-active')) {
      showLobby(data);
      return;
    }
    applyLobbyData(data);
  }

  function hideLobby() {
    elLobby.classList.remove('is-active');
    elLobby.setAttribute('aria-hidden', 'true');
    elLobbyPlayers.innerHTML = '';
  }

  // -- Multiplayer standings (during race) ----------------------------------
  function formatRaceTime(ms) {
    var totalSec = ms / 1000;
    var m  = Math.floor(totalSec / 60);
    var s  = Math.floor(totalSec % 60);
    var cs = Math.floor((totalSec % 1) * 100);
    return m + ':' + (s < 10 ? '0' : '') + s + '.' + (cs < 10 ? '0' : '') + cs;
  }

  var elStandings      = document.getElementById('vfMpStandings');
  var elStandingsList  = document.getElementById('vfMpStandingsList');
  var elStandingsTotal = document.getElementById('vfMpStandingsTotal');

  function showStandings(entries, totalPlayers) {
    renderStandings(entries, totalPlayers);
    elStandings.classList.add('is-active');
    elStandings.setAttribute('aria-hidden', 'false');
  }

  function renderStandings(entries, totalPlayers) {
    if (elStandingsTotal) {
      elStandingsTotal.textContent = (totalPlayers || entries.length) + ' racers';
    }
    var html = '';
    for (var i = 0; i < entries.length; i++) {
      var e = entries[i];
      var classes = 'vf-mp-standings-row';
      if (e.isSelf) classes += ' is-self';
      if (e.finished) classes += ' is-finished';
      if (e.forfeited) classes += ' is-forfeit';
      var cpText;
      if (e.finished) {
        cpText = e.elapsedMs ? formatRaceTime(e.elapsedMs) : 'FIN';
      } else if (e.forfeited) {
        cpText = 'OUT';
      } else {
        cpText = 'CP ' + (e.cpIndex || 0) + '/' + (e.cpTotal || 0);
      }
      html += '<div class="' + classes + '">'
        + '<span class="vf-mp-standings-rank">' + (i + 1) + '</span>'
        + '<span class="vf-mp-standings-alias">' + escapeHtml(e.alias) + '</span>'
        + '<span class="vf-mp-standings-cp">' + cpText + '</span>'
        + '</div>';
    }
    elStandingsList.innerHTML = html;
  }

  function hideStandings() {
    elStandings.classList.remove('is-active');
    elStandings.setAttribute('aria-hidden', 'true');
    elStandingsList.innerHTML = '';
  }

  // -- Message router -------------------------------------------------------
  window.addEventListener('message', function (e) {
    var d = e.data;
    if (!d || !d.type) return;

    if (d.type === 'raceChooser:show')       { showChooser(d); }
    else if (d.type === 'raceChooser:setChoice') { setChooserChoice(d.choice); }
    else if (d.type === 'raceChooser:hide')  { hideChooser(); }
    else if (d.type === 'multiplayerSetup:show') { showSetup(d); }
    else if (d.type === 'multiplayerSetup:update') { applySetupState(d); }
    else if (d.type === 'multiplayerSetup:hide') { hideSetup(); }

    else if (d.type === 'mp:lobbyShow')      { showLobby(d.lobby || {}); }
    else if (d.type === 'mp:lobbyUpdate')    { updateLobby(d.lobby || {}); }
    else if (d.type === 'mp:lobbyHide')      { hideLobby(); }

    else if (d.type === 'mp:standingsShow')  { showStandings(d.entries || [], d.totalPlayers); }
    else if (d.type === 'mp:standingsUpdate') { renderStandings(d.entries || [], d.totalPlayers); }
    else if (d.type === 'mp:standingsHide')  { hideStandings(); }
  });
})(window);
