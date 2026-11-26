# these are tools. i added some of them for convenience, but other stuff depend on them
apt install htop wget git sox fastfetch software-properties-common -y

# xarchiver will need these to extract most files
apt install 7zip xz-utils unrar unzip zstd lz4 -y

# MY apps will need this
apt install python3-gi python3-gi-cairo gir1.2-gtk-4.0 gir1.2-gtk-3.0 -y

# filesystem drivers and tools for convenience
apt install exfatprogs ntfs-3g btrfs-progs xfsprogs -y

# a script
mkdir /usr/share/ol-tools
cp -rf gh-aratio /usr/share/ol-tools/
