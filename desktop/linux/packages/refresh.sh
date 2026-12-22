#!/bin/sh
# After installing or removing: the menu, the icons and Ubuntu's sandbox profile. None of them is worth failing for.
if command -v update-desktop-database >/dev/null; then update-desktop-database -q /usr/share/applications || true; fi
if command -v gtk-update-icon-cache >/dev/null; then gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor 2>/dev/null || true; fi
if [ -f /etc/apparmor.d/yor-browser ] && [ -d /sys/kernel/security/apparmor ] && command -v apparmor_parser >/dev/null; then
  apparmor_parser -r -T -W /etc/apparmor.d/yor-browser 2>/dev/null || true
fi
# Cra's, as Yor was called: dpkg leaves a settings file behind.
if [ -f /etc/apparmor.d/cra-browser ] && [ ! -e /opt/cra/cra-browser ]; then
  if command -v apparmor_parser >/dev/null; then apparmor_parser -R /etc/apparmor.d/cra-browser 2>/dev/null || true; fi
  rm -f /etc/apparmor.d/cra-browser
fi
exit 0
