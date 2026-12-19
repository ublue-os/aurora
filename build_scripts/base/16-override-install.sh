#!/usr/bin/bash

set -eoux pipefail

# Copy Files to Container
rsync -rvKl /ctx/system_files/shared/ /

# refresh the icon cache so that the new icons are picked up
# https://invent.kde.org/frameworks/kiconthemes/-/merge_requests/222
gtk-update-icon-cache -f -t /usr/share/icons/hicolor

# this removes the enablement for brew-up{d,gr}ade.timer, we use uupd
rm -f /usr/lib/systemd/system-preset/01-homebrew.preset

# Footgun, See: https://github.com/ublue-os/main/issues/598
rm -f /usr/bin/chsh /usr/bin/lchsh

# Add linuxbrew to the list of paths usable by `sudo`
# not a sudoers.d override because we want to get updates from upstream and not break everything
sed -Ei "s/secure_path = (.*)/secure_path = \1:\/home\/linuxbrew\/.linuxbrew\/bin/" /etc/sudoers

# KDE Documentation is available online
rm -rf /usr/share/doc/HTML

rm -f /usr/lib64/qt6/plugins/kf6/krunner/krunner_appstream.so

# xdg-mime doesn't natively support using /usr/share/applications/mimeapps.list and would instead change /root/.config/mimeapps.list, so we do a little
# trickery to change default applications
XDG_CONFIG_HOME=/usr/share/applications xdg-mime default org.mozilla.thunderbird.desktop x-scheme-handler/mailto
XDG_CONFIG_HOME=/usr/share/applications xdg-mime default io.github.kolunmi.Bazaar.desktop application/vnd.flatpak.ref

rm -f /etc/profile.d/gnome-ssh-askpass.{csh,sh} # This shouldn't be pulled in

# Make Samba usershares work OOTB
mkdir -p /var/lib/samba/usershares
chown -R root:usershares /var/lib/samba/usershares
firewall-offline-cmd --service=samba --service=samba-client
setsebool -P samba_enable_home_dirs=1
setsebool -P samba_export_all_ro=1
setsebool -P samba_export_all_rw=1
sed -i '/^\[homes\]/,/^\[/{/^\[homes\]/d;/^\[/!d}' /etc/samba/smb.conf

# So we can bind offline docs to a shortcut
ln -s /usr/share/applications/dev.getaurora.offline-docs.desktop /usr/share/kglobalaccel/

# Meta+Enter rules
desktop-file-edit --set-key=X-KDE-Shortcuts --set-value='Ctrl+Alt+T,Meta+Return' /usr/share/applications/org.kde.konsole.desktop
ln -sf /usr/share/applications/org.kde.konsole.desktop /usr/share/kglobalaccel/org.kde.konsole.desktop

# Show the Aurora logo instead of the KDE logo for plasma-welcome (window icon and app launcher)
desktop-file-edit --set-icon=distributor-logo /usr/share/applications/org.kde.plasma-welcome.desktop

# we don't want them to show up graphically
for file in htop nvtop; do
  if [[ -f "/usr/share/applications/${file}.desktop" ]]; then
    desktop-file-edit --set-key=Hidden --set-value=true /usr/share/applications/${file}.desktop
  fi
done

# we want aurora icons and not bazzite one's
desktop-file-edit --set-icon=aurora-update /usr/share/applications/io.github.rfrench3.bazzite-updater.desktop
cp /usr/share/icons/hicolor/scalable/apps/aurora-update.svg /usr/share/icons/hicolor/scalable/apps/io.github.rfrench3.bazzite-updater.svg
