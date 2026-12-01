import 'dart:convert';

/// JavaScript helpers for Contineo Parents Portal (`https://parents.msrit.edu/newparents/`).
class PortalScraperJs {
  PortalScraperJs._();

  static const String portalUrl = 'https://parents.msrit.edu/newparents/';

  /// Auto-fills USN and password on the Contineo login page and focuses the
  /// Security code (CAPTCHA) field so the user only types the CAPTCHA and submits.
  static String buildAutoFillScript({
    required String usn,
    required String password,
  }) {
    final safeUsn = jsonEncode(usn);
    final safePass = jsonEncode(password);
    return '''
(function() {
  try {
    var usnVal = $safeUsn;
    var passVal = $safePass;

    var usnInput = document.querySelector('#username, input[name="username"], input[name*="usn" i], input[placeholder*="USN" i], input[type="text"]');
    var passInput = document.querySelector('#password, input[name="password"], input[name="passwd"], input[type="password"]');

    function setNativeValue(el, value) {
      if (!el) return;
      var setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
      if (setter) {
        setter.call(el, value);
      } else {
        el.value = value;
      }
      el.dispatchEvent(new Event('input', { bubbles: true }));
      el.dispatchEvent(new Event('change', { bubbles: true }));
    }

    if (usnInput && usnVal) {
      setNativeValue(usnInput, usnVal);
    }
    if (passInput && passVal) {
      setNativeValue(passInput, passVal);
    }

    var captchaInput = document.querySelector('input[name*="captcha" i], input[id*="captcha" i], input[placeholder*="Security" i], input[placeholder*="code" i]');
    if (!captchaInput) {
      var textInputs = Array.prototype.slice.call(document.querySelectorAll('input[type="text"]'));
      for (var i = 0; i < textInputs.length; i++) {
        if (textInputs[i] !== usnInput) {
          captchaInput = textInputs[i];
          break;
        }
      }
    }
    if (captchaInput) {
      captchaInput.focus();
    }
    return JSON.stringify({ filled: !!(usnInput && passInput) });
  } catch (e) {
    return JSON.stringify({ filled: false, error: String(e) });
  }
})();
''';
  }

  /// Checks if the WebView has navigated to the authenticated Contineo dashboard
  /// and extracts attendance & CIE tables from the DOM.
  static const String extractDashboardScript = r'''
(function() {
  try {
    var url = window.location.href || '';
    var bodyText = (document.body && document.body.innerText) ? document.body.innerText : '';
    var hasPasswordField = !!document.querySelector('input[type="password"]');
    var hasLogout = /logout|sign\s*out/i.test(bodyText) || !!document.querySelector('a[href*="logout" i]');
    var tables = Array.prototype.slice.call(document.querySelectorAll('table'));

    var isDashboard = !hasPasswordField && (
      hasLogout ||
      /studentdashboard|dashboard|attendance|cie/i.test(url) ||
      tables.length > 0
    );

    if (!isDashboard) {
      return JSON.stringify({ isDashboard: false, courses: [] });
    }

    var coursesMap = {};
    function ensureCourse(code, name) {
      var cleanCode = (code || '').trim().toUpperCase();
      if (!cleanCode) return null;
      if (!coursesMap[cleanCode]) {
        coursesMap[cleanCode] = {
          course_code: cleanCode,
          course_name: (name || cleanCode).trim(),
          attended_classes: 0,
          total_classes: 0,
          cie_components: [],
          cie_total: null,
          cie_max: null
        };
      } else if (name && coursesMap[cleanCode].course_name === cleanCode) {
        coursesMap[cleanCode].course_name = name.trim();
      }
      return coursesMap[cleanCode];
    }

    tables.forEach(function(table) {
      var headers = Array.prototype.slice.call(table.querySelectorAll('thead th, tr:first-child th'))
        .map(function(th) { return (th.innerText || '').trim().toLowerCase(); });
      var rows = Array.prototype.slice.call(table.querySelectorAll('tbody tr, tr'));

      rows.forEach(function(row) {
        var cells = Array.prototype.slice.call(row.querySelectorAll('td'))
          .map(function(td) { return (td.innerText || '').trim(); });
        if (cells.length < 3) return;

        // Heuristic: course code usually matches 2-5 letters + 2-4 digits (e.g. CS61, 21CS61, CSL66)
        var codeIdx = cells.findIndex(function(c) { return /^[A-Z0-9]{4,10}$/i.test(c) && /\d/.test(c); });
        if (codeIdx === -1) return;

        var code = cells[codeIdx];
        var name = (codeIdx + 1 < cells.length) ? cells[codeIdx + 1] : code;
        var course = ensureCourse(code, name);
        if (!course) return;

        var headerJoined = headers.join(' ');
        if (/attend|present|conducted|total/i.test(headerJoined) || cells.some(function(c) { return /%$/.test(c); })) {
          // Extract numeric attendance counts
          var nums = [];
          for (var i = codeIdx + 1; i < cells.length; i++) {
            var m = cells[i].match(/^(\d+)(?:\s*\/\s*(\d+))?$/);
            if (m) {
              nums.push(parseInt(m[1], 10));
              if (m[2]) nums.push(parseInt(m[2], 10));
            }
          }
          if (nums.length >= 2) {
            // Handle either [attended, total] or [total, attended]
            var a = nums[0];
            var b = nums[1];
            if (a <= b) {
              course.attended_classes = a;
              course.total_classes = b;
            } else {
              course.attended_classes = b;
              course.total_classes = a;
            }
          }
        } else if (/cie|ia|marks|internal|test|quiz/i.test(headerJoined)) {
          var cieNums = [];
          for (var j = codeIdx + 2; j < cells.length; j++) {
            var val = parseFloat(cells[j]);
            if (!isNaN(val)) {
              var label = headers[j] ? headers[j].toUpperCase() : ('CIE ' + (cieNums.length + 1));
              cieNums.push({ label: label, scored: val, max_marks: 50 });
            }
          }
          if (cieNums.length > 0) {
            var last = cieNums[cieNums.length - 1];
            course.cie_total = last.scored;
            course.cie_max = 50;
            course.cie_components = cieNums.slice(0, Math.max(1, cieNums.length - 1));
          }
        }
      });
    });

    var courses = Object.keys(coursesMap).map(function(k) { return coursesMap[k]; });
    return JSON.stringify({
      isDashboard: isDashboard && courses.length > 0,
      hasDashboardMarkers: isDashboard,
      courses: courses
    });
  } catch (e) {
    return JSON.stringify({ isDashboard: false, courses: [], error: String(e) });
  }
})();
''';
}
