{
  runCommand,
  writers,
}:
# Native-Messaging-Host für kdbx-keychain (ADR-010): stellt das agenix-Keyfile
# (/run/agenix/kdbx-export-key.key) per chrome-NM-Protokoll bereit. Nichts liegt im
# Build und nichts im Nix-Store; die Bytes landen ausschließlich in der
# storage.session der Extension (ADR-004).
#
# ZWEI Manifeste (empirisch, Firefox 161): Firefox lehnt das Chrome-only-Feld
# allowed_origins beim Manifest-Schema-Check ab und verwirft dann das gesamte
# Manifest — außen sichtbar nur als clean disconnect ohne lastError. Firefox
# bekommt deshalb ein Manifest OHNE allowed_origins, Chrome eines MIT
# (Chrome adressiert Extensions über allowed_origins, nicht allowed_extensions).
# Beide werden aus einem Basis-Attributset erzeugt, damit Name/Pfad nur einmal
# dastehen.
#
# Deployment:
#   Firefox: wrapper-Option nativeMessagingHosts (hosts/jannis/home.nix)
#   Chrome/Chromium/Helium: home.file → ~/.config/<browser>/NativeMessagingHosts/
let
  name = "kdbx_keychain_keyfile";
  host = writers.writePython3Bin "kdbx-keychain-keyfile-host" {
    flakeIgnore = [
      "E265"
      "E501"
      "W291"
      "W292"
      "W293"
    ];
  } ./host.py;

  # Platzhalter: der Pfad zeigt auf $out dieses Derivations, nicht auf ein
  # writeText-Zwischenprodukt — wird deshalb erst im Builder ersetzt.
  binPath = "@hostPath@";
  base = {
    inherit name;
    description = "liefert das agenix-Keyfile an kdbx-keychain (ADR-010)";
    path = binPath;
    type = "stdio";
    allowed_extensions = [ "kdbx-keychain@nix-dev.link" ];
  };
  firefoxManifest = builtins.toJSON base;
  chromeManifest = builtins.toJSON (
    base // { allowed_origins = [ "chrome-extension://giaekmmanecjlcpifjmleemimokmeoka/" ]; }
  );
in
runCommand "kdbx-keychain-keyfile-host"
  {
    meta.description = "Native-Messaging-Host: agenix-Keyfile für kdbx-keychain";
    passthru.manifest = "lib/mozilla/native-messaging-hosts/${name}.json";
    passthru.manifestChrome = "share/native-messaging-hosts/chrome/${name}.json";
  }
  ''
    install -Dm755 ${host}/bin/kdbx-keychain-keyfile-host $out/bin/kdbx-keychain-keyfile-host

    mkdir -p $out/lib/mozilla/native-messaging-hosts $out/share/native-messaging-hosts/chrome
    cat > $out/lib/mozilla/native-messaging-hosts/${name}.json <<JSON
    ${firefoxManifest}
    JSON
    cat > $out/share/native-messaging-hosts/chrome/${name}.json <<JSON
    ${chromeManifest}
    JSON

    # Ein Platzhalter, zwei Manifeste: der Host-Pfad steht erst jetzt fest.
    sed -i "s|${binPath}|$out/bin/kdbx-keychain-keyfile-host|g" \
      $out/lib/mozilla/native-messaging-hosts/${name}.json \
      $out/share/native-messaging-hosts/chrome/${name}.json
  ''
