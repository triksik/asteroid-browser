# zlib.net moved 1.3.2 to fossils/ and now serves an HTML page (HTTP 200)
# at the old URL, so the fetcher gets a checksum mismatch and does not
# fall through to the recipe's PREMIRRORS entry. Point SRC_URI at the
# fossils/ copy directly (sha256 verified identical to the recipe's).
SRC_URI = "https://zlib.net/fossils/${BP}.tar.gz \
           file://run-ptest \
           "
