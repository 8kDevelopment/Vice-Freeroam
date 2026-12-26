/* Vice Freeroam: modified from StreetKings by 919DESIGN & Envi-Scripts (Apache-2.0). See NOTICE. */
(function (window) {
  'use strict';

  var VF = window.ViceFreeroam;

  function fmt(n) {
    return '$' + Math.floor(n).toLocaleString('en-US');
  }

  window.VFPhone.registerApp('Bank', function () {
    VF.nui.post('phone:bank:getData').done(function (data) {
      window.VFPhone.setCashBalance(data.cash);
      document.getElementById('bankAlias').textContent  = data.alias  || '—';
      document.getElementById('bankLevel').textContent  = 'LVL ' + data.level;
      document.getElementById('bankCash').textContent   = fmt(data.cash);
      document.getElementById('bankBalance').textContent = fmt(data.bank);
      document.getElementById('bankTotal').textContent  = fmt(data.cash + data.bank);
    });
  });
})(window);
