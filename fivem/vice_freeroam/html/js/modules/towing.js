/* Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE. */
(function (window) {
  'use strict';

  var VF = window.ViceFreeroam;
  var garageButton = document.getElementById('phoneTowingGarage');
  var recoverButton = document.getElementById('phoneTowingRecover');
  var busy = false;

  function setBusy(nextBusy) {
    busy = nextBusy;
    if (garageButton) garageButton.disabled = nextBusy;
    if (recoverButton) recoverButton.disabled = nextBusy;
  }

  function runAction(action) {
    if (busy) return;
    setBusy(true);
    VF.nui.post(action).always(function () {
      setBusy(false);
    });
  }

  if (garageButton) {
    garageButton.addEventListener('click', function () {
      runAction('phone:towing:lastGarage');
    });
  }

  if (recoverButton) {
    recoverButton.addEventListener('click', function () {
      runAction('phone:towing:recover');
    });
  }

  window.VFPhone.registerApp('Towing', function () {
    setBusy(false);
  });
})(window);
