apt-get update
apt-get install lxde-core lightdm slick-greeter celluloid xinit lxsession -y
apt-get install lxde --no-install-recommends -y
apt-get remove lxpanel lxpanel-data -y
apt-get install ./pkg/lxpanel_0.11.1-olinux_amd64.deb -y
apt-get install libwnck-3-0 libwnck-3-common -y
apt-get install lxde --no-install-recommends -y
apt-get install lxpolkit network-manager-gnome notification-daemon -y
dpkg-reconfigure lightdm

# this is necessary for lightdm to work
systemctl set-default graphical.target

# install some other things
apt-get install gnome-disk-utility xscreensaver -y

# nuke ts because we dont even need it like wtf
apt-get autoremove xterm -y

# install fonts
apt-get install fonts-noto-core fonts-noto-color-emoji fonts-liberation -y