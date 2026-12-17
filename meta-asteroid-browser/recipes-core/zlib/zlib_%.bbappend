# zlib.net moved 1.3.2 to fossils/ and serves an HTML page (HTTP 200) at
# the old URL; the fossils/ URL then failed to fetch from GitHub runners
# (run #7, 2026-12-17). Use the upstream GitHub release tarball instead
# (sha256 verified identical to the recipe's bb329a0a...).
SRC_URI = "https://github.com/madler/zlib/releases/download/v${PV}/${BP}.tar.gz \
           file://run-ptest \
           "
