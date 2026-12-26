/* Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE. */
(function (window, $) {
  'use strict';

  var $player = null;
  var $cluster = null;
  var $playerContent = null;
  var $trackTitle = null;
  var $trackTitleText = null;
  var $trackCurrent = null;
  var $trackDuration = null;
  var $trackProgress = null;
  var playerVisible = false;
  var playerHideTimer = null;
  var playerShowFrame = 0;
  var currentTitle = null;

  function clearPlayerTimers() {
    if (playerHideTimer) {
      window.clearTimeout(playerHideTimer);
      playerHideTimer = null;
    }

    if (playerShowFrame) {
      window.cancelAnimationFrame(playerShowFrame);
      playerShowFrame = 0;
    }
  }

  function formatTime(ms) {
    var totalSeconds = Math.max(0, Math.floor(ms / 1000));
    var minutes = Math.floor(totalSeconds / 60);
    var seconds = totalSeconds % 60;
    return String(minutes).padStart(2, '0') + ':' + String(seconds).padStart(2, '0');
  }

  function resetPlayerContent() {
    var titleEl = $trackTitle[0];
    currentTitle = null;
    $playerContent.removeClass('vf-soundtrack-player-content--loading');
    $trackTitle.removeClass('vf-soundtrack-player-title--small vf-soundtrack-player-title--tiny vf-soundtrack-player-title--marquee');
    titleEl.style.removeProperty('--vf-soundtrack-title-shift');
    titleEl.style.removeProperty('--vf-soundtrack-title-duration');
    $trackTitleText.text('');
    $trackCurrent.text('00:00');
    $trackDuration.text('00:00');
    $trackProgress.css('width', '0%');
  }

  function hidePlayer(animated) {
    clearPlayerTimers();

    if (!animated) {
      playerVisible = false;
      $player
        .addClass('vf-soundtrack-player--hidden')
        .removeClass('vf-soundtrack-player--disc-only');
      resetPlayerContent();
      return;
    }

    if (!playerVisible && $player.hasClass('vf-soundtrack-player--hidden')) {
      $player.addClass('vf-soundtrack-player--disc-only');
      resetPlayerContent();
      return;
    }

    playerVisible = false;
    $player.addClass('vf-soundtrack-player--disc-only');
    playerHideTimer = window.setTimeout(function () {
      $player.addClass('vf-soundtrack-player--hidden');
      resetPlayerContent();
      playerHideTimer = null;
    }, 280);
  }

  function showPlayer(animated) {
    clearPlayerTimers();

    if (!animated) {
      playerVisible = true;
      $player
        .removeClass('vf-soundtrack-player--hidden vf-soundtrack-player--disc-only');
      return;
    }

    if (playerVisible && !$player.hasClass('vf-soundtrack-player--hidden')) {
      return;
    }

    playerVisible = true;
    $player
      .removeClass('vf-soundtrack-player--hidden')
      .addClass('vf-soundtrack-player--disc-only');

    playerShowFrame = window.requestAnimationFrame(function () {
      playerShowFrame = window.requestAnimationFrame(function () {
        $player.removeClass('vf-soundtrack-player--disc-only');
        playerShowFrame = 0;
      });
    });
  }

  function fitTrackTitle() {
    var titleEl = $trackTitle[0];
    $trackTitle.removeClass('vf-soundtrack-player-title--small vf-soundtrack-player-title--tiny vf-soundtrack-player-title--marquee');
    titleEl.style.removeProperty('--vf-soundtrack-title-shift');
    titleEl.style.removeProperty('--vf-soundtrack-title-duration');

    if (titleEl.scrollWidth > titleEl.clientWidth) {
      $trackTitle.addClass('vf-soundtrack-player-title--small');
    }

    if (titleEl.scrollWidth > titleEl.clientWidth) {
      $trackTitle.addClass('vf-soundtrack-player-title--tiny');
    }

    var overflow = Math.max(0, $trackTitleText[0].scrollWidth - titleEl.clientWidth);
    if (overflow > 0) {
      $trackTitle.addClass('vf-soundtrack-player-title--marquee');
      titleEl.style.setProperty('--vf-soundtrack-title-shift', overflow + 'px');
      titleEl.style.setProperty('--vf-soundtrack-title-duration', Math.max(5, overflow / 28).toFixed(2) + 's');
    }
  }

  $(function () {
    $cluster = $('.vf-speedo-cluster');
    $player = $('#vfSoundtrackPlayer');
    $playerContent = $player.find('.vf-soundtrack-player-content');
    $trackTitle = $('#vfSoundtrackTitle');
    $trackTitleText = $('#vfSoundtrackTitleText');
    $trackCurrent = $('#vfSoundtrackCurrent');
    $trackDuration = $('#vfSoundtrackDuration');
    $trackProgress = $('#vfSoundtrackProgress');
  });

  window.addEventListener('message', function (e) {
    var d = e.data;
    if (d.type === 'speedometer:hide') {
      hidePlayer(false);
      return;
    }

    if (d.type !== 'soundtrack:player') {
      return;
    }

    $player.toggleClass('vf-soundtrack-player--garage', !!d.garage);
    $cluster.toggleClass('vf-speedo-cluster--garage', !!d.garage);

    if (!d.visible) {
      hidePlayer(!d.garage);
      return;
    }

    var durationMs = Math.max(1, d.durationMs || 0);
    var currentMs = Math.max(0, Math.min(d.currentMs || 0, durationMs));
    var progress = (currentMs / durationMs) * 100;

    var wasVisible = playerVisible;
    showPlayer(!d.garage);

    if (d.title !== currentTitle) {
      currentTitle = d.title;
      $trackTitleText.text(d.title || '');
      if (wasVisible) {
        fitTrackTitle();
      } else {
        $playerContent.addClass('vf-soundtrack-player-content--loading');
        window.setTimeout(function () {
          fitTrackTitle();
          $playerContent.removeClass('vf-soundtrack-player-content--loading');
        }, 310);
      }
    }
    $trackCurrent.text(formatTime(currentMs));
    $trackDuration.text(formatTime(durationMs));
    $trackProgress.css('width', progress.toFixed(2) + '%');
  });

})(window, jQuery);
