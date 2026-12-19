# libsoup mit Fix für HTTP/2-Trailers-HEADERS-Frames mit END_STREAM.
# Ohne den Patch bleibt der Body-InputStream bei Antworten wie dem Dropbox-
# OAuth-302 (kurzer Body + Trailers-HEADERS) offen — WebKit wartet beim
# Redirect auf EOF und der OAuth-Flow hängt. Patch:
# assets/patches/libsoup-h2-trailers.patch. Wird nicht global als libsoup_3
# ersetzt (das würde WebKit neu bauen), sondern per LD_LIBRARY_PATH in den
# epiphany-Wrapper injiziert.
{
  libsoup_3,
}:

libsoup_3.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ../assets/patches/libsoup-h2-trailers.patch ];
  doCheck = false;
})
