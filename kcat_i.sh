#!/usr/bin/env bash
set -euo pipefail

# -------------------------------
# 1️⃣ Install dependencies
# -------------------------------
sudo apt update
sudo apt install -y build-essential autoconf automake libtool pkg-config \
    libssl-dev libzstd-dev liblz4-dev libsnappy-dev \
    libcurl4-openssl-dev libjansson-dev zlib1g-dev uuid-dev git

# -------------------------------
# 2️⃣ Build librdkafka
# -------------------------------
cd ~/Downloads
if [ ! -d librdkafka ]; then
    git clone https://github.com/edenhill/librdkafka.git
fi
cd librdkafka
git checkout master
./configure
make -j$(nproc)
sudo make install
sudo ldconfig

# -------------------------------
# 3️⃣ Build libserdes
# -------------------------------
cd ~/Downloads
if [ ! -d libserdes ]; then
    git clone https://github.com/confluentinc/libserdes.git
fi
cd libserdes
git checkout v6.2.0

# Clean previous builds
make clean || true
rm -rf src/*.o src/*.so src/*.a

# Configure and build with -fPIC
CFLAGS="-fPIC" CXXFLAGS="-fPIC" ./configure
make -j$(nproc)
sudo make install
sudo ldconfig

# -------------------------------
# 4️⃣ Generate serdes.pc if missing
# -------------------------------
PC_FILE="/usr/local/lib/pkgconfig/serdes.pc"
if [ ! -f "$PC_FILE" ]; then
    sudo tee "$PC_FILE" > /dev/null <<'EOF'
prefix=/usr/local
exec_prefix=${prefix}
libdir=${exec_prefix}/lib
includedir=${prefix}/include/libserdes

Name: libserdes
Description: Confluent Schema-Registry C/C++ client library with Avro serialization
Version: 6.2.0
Libs: -L${libdir} -lserdes -lavro -lz -lrdkafka++ -ljansson -lcurl -lpthread -lrt
Cflags: -I${includedir}
EOF
fi

export PKG_CONFIG_PATH=/usr/local/lib/pkgconfig:$PKG_CONFIG_PATH

# Verify libserdes detection
pkg-config --modversion serdes

# -------------------------------
# 5️⃣ Build kcat
# -------------------------------
cd ~/Downloads
if [ ! -d kcat ]; then
    git clone https://github.com/edenhill/kcat.git
fi
cd kcat
git checkout master

make clean || true
./bootstrap.sh
./configure
make -j$(nproc)
sudo make install
sudo ldconfig

# -------------------------------
# 6️⃣ Verify
# -------------------------------
echo "✅ Build complete. Checking kcat version:"
kcat -V
